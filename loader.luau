--!nocheck
--[[
    MyUI Loader · 永远拿到最新版
    ─────────────────────────────────────────────
    为什么这么写：
      jsDelivr 的 @main 分支地址会被 CDN 缓存（实测可以落后好几个版本，
      purge 也不一定生效）；而「带提交 SHA 的地址」是不可变缓存，永远正确。
      所以这里先用 GitHub API 查最新提交，再拉那个提交的固定地址。

    顺序：
      1. GitHub API → 最新 commit sha
      2. jsDelivr@<sha>   （快、国内可通、永久正确）
      3. jsDelivr@main    （API 挂了时的兜底）
      4. GitHub Raw       （再兜底）
      5. 本地 8088        （开发用）
    每一步都会打印结果，不会"没反应"。
]]

local USER = "kuqidexiaohai-ops"
local REPO = "myui"
local BRANCH = "main"

local function noCache(url)
	-- 加时间戳 + 随机数，绕开执行器/CDN 对 API 与 raw 的缓存
	return url .. (string.find(url, "?", 1, true) and "&" or "?")
		.. "_=" .. tostring(os.time()) .. math.random(1000, 9999)
end

local API_URL = noCache(("https://api.github.com/repos/%s/%s/commits/%s"):format(USER, REPO, BRANCH))

local function cdnUrl(revision)
	return ("https://cdn.jsdelivr.net/gh/%s/%s@%s/dist/MyUI.luau"):format(USER, REPO, revision)
end

local function rawUrl()
	return ("https://raw.githubusercontent.com/%s/%s/%s/dist/MyUI.luau"):format(USER, REPO, BRANCH)
end

local function say(message)
	print("[MyUI] " .. message)
end

local function globalFn(name)
	local ok, fn = pcall(function()
		return _G[name]
	end)
	if ok and type(fn) == "function" then
		return fn
	end
	local ok2, fn2 = pcall(function()
		return getfenv(0)[name]
	end)
	if ok2 and type(fn2) == "function" then
		return fn2
	end
	return nil
end

-- 三种下载方式，按可用性依次尝试；minLength 用来区分"内容不对"和"网络失败"
local function download(url, minLength)
	local minimum = minLength or 1000
	local errors = {}

	local ok, body = pcall(function()
		return game:HttpGet(url)
	end)
	if ok and type(body) == "string" and #body >= minimum then
		return body
	end
	table.insert(errors, "HttpGet: " .. (ok and ("内容过短 " .. tostring(body and #body)) or tostring(body)))

	local requestFn = globalFn("request") or globalFn("http_request") or globalFn("httprequest")
	if requestFn then
		local ok2, response = pcall(requestFn, { Url = url, Method = "GET" })
		if ok2 and type(response) == "table" and response.Body and #response.Body >= minimum then
			return response.Body
		end
		table.insert(errors, "request: " .. tostring(response))
	end

	local httpFn = globalFn("httpget") or globalFn("HttpGet") or globalFn("http_get")
	if httpFn then
		local ok3, body3 = pcall(httpFn, url)
		if ok3 and type(body3) == "string" and #body3 >= minimum then
			return body3
		end
		table.insert(errors, "httpget: " .. tostring(body3))
	end

	return nil, errors
end

if type(loadstring) ~= "function" then
	return warn("[MyUI] 执行器没有 loadstring，无法加载")
end

-- ===== 1. 查最新提交 =====
local commit
local apiBody = download(API_URL, 40)
if apiBody then
	commit = string.match(apiBody, '"sha"%s*:%s*"(%x+)"')
end

if commit then
	say(("最新提交 %s"):format(string.sub(commit, 1, 7)))
else
	say("查不到最新提交（API 失败/限流），退回分支地址")
end

-- ===== 2. 组装镜像 =====
local mirrors = {}

if commit then
	mirrors[#mirrors + 1] = {
		name = "jsDelivr@" .. string.sub(commit, 1, 7),
		url = cdnUrl(commit),
	}
end
mirrors[#mirrors + 1] = { name = "jsDelivr@main", url = cdnUrl(BRANCH) }
mirrors[#mirrors + 1] = { name = "GitHub Raw", url = rawUrl() .. "?t=" .. os.time() }
mirrors[#mirrors + 1] = { name = "localhost", url = "http://127.0.0.1:8088/dist/MyUI.luau" }

-- ===== 3. 拉取 =====
local source
local lastErrors

for _, mirror in ipairs(mirrors) do
	say(("尝试 %s …"):format(mirror.name))
	local body, errors = download(mirror.url, 1000)
	if body then
		source = body
		say(("✓ %s 成功，%d 字节"):format(mirror.name, #body))
		break
	end
	say(("✗ %s 失败"):format(mirror.name))
	for _, message in ipairs(errors) do
		say("    " .. message)
	end
	lastErrors = errors
end

if not source then
	warn("[MyUI] 全部镜像都失败。检查：")
	warn("  1. 仓库是否公开、分支是否是 " .. BRANCH)
	warn("  2. 执行器是否允许 https 请求")
	warn("  3. dist/MyUI.luau 是否已提交")
	if lastErrors then
		for _, message in ipairs(lastErrors) do
			warn("  " .. message)
		end
	end
	return
end

-- ===== 4. 执行 =====
local chunk, compileError = loadstring(source, "=MyUI")
if not chunk then
	return warn("[MyUI] 编译失败：" .. tostring(compileError))
end

local ok, result = pcall(chunk)
if not ok then
	return warn("[MyUI] 运行时报错：" .. tostring(result))
end

say(("✓ 加载完成 v%s"):format(tostring(result and result.Version)))
say("库已就绪，但还没有窗口。接下来这样建界面：")
say('    local W = result:Window{ Title = "MyUI", Size = UDim2.fromOffset(620, 420) }')
say('    local T = W:Tab{ Name = "Main" }   T:Toggle{ Text = "Enabled" }')
say("想看完整 demo：loadstring(game:HttpGet(\"https://raw.githubusercontent.com/"
	.. USER
	.. "/"
	.. REPO
	.. "/"
	.. BRANCH
	.. "/example.luau\"))()")
return result
