--!nocheck
--[[
    MyUI Loader · 带镜像、带日志的加载器
    ─────────────────────────────────────────────
    只改下面 3 行（你的 GitHub 用户名 / 仓库名 / 分支），然后整段复制进执行器。

    它会按顺序尝试：
      1. jsDelivr（CDN，国内可通，适合正式发布）
      2. raw.githubusercontent（GitHub 原始文件，适合开发期）
      3. 本地 http 服务器（有就试，没有就跳过）
    每一步都会打印结果，不会"没反应"——失败时你会看到是哪一步、什么错。
]]

local USER = "kuqidexiaohai-ops" -- ← 你的 GitHub 用户名
local REPO = "myui" -- ← 仓库名
local BRANCH = "main" -- ← 分支（main 或 master）
-- 缓存说明：jsDelivr 由 publish.ps1 自动 purge，推完立刻生效；
--           GitHub Raw 按路径缓存约 5 分钟，?t= 不一定能绕过。
local BUST = "?t=" .. os.time() -- 破缓存

local MIRRORS = {
	{ name = "jsDelivr", url = ("https://cdn.jsdelivr.net/gh/%s/%s@%s/dist/MyUI.luau%s"):format(USER, REPO, BRANCH, BUST) },
	{ name = "GitHub Raw", url = ("https://raw.githubusercontent.com/%s/%s/%s/dist/MyUI.luau%s"):format(USER, REPO, BRANCH, BUST) },
	{ name = "localhost", url = "http://127.0.0.1:8088/dist/MyUI.luau" .. BUST },
}

local function say(message)
	print("[MyUI] " .. message)
end

-- 执行器环境里找函数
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

-- 三种下载方式，谁通用谁
local function download(url)
	local errors = {}

	-- 1) game:HttpGet（最通用）
	local ok, body = pcall(function()
		return game:HttpGet(url)
	end)
	if ok and type(body) == "string" and #body > 1000 then
		return body
	end
	table.insert(errors, "HttpGet: " .. (ok and ("内容过短 " .. tostring(body and #body)) or tostring(body)))

	-- 2) request / http_request（部分执行器只给这个）
	local requestFn = globalFn("request") or globalFn("http_request") or globalFn("httprequest")
	if requestFn then
		local ok2, response = pcall(requestFn, { Url = url, Method = "GET" })
		if ok2 and type(response) == "table" and response.Body and #response.Body > 1000 then
			return response.Body
		end
		table.insert(errors, "request: " .. tostring(response))
	end

	-- 3) httpget 变体
	local httpFn = globalFn("httpget") or globalFn("HttpGet") or globalFn("http_get")
	if httpFn then
		local ok3, body3 = pcall(httpFn, url)
		if ok3 and type(body3) == "string" and #body3 > 1000 then
			return body3
		end
		table.insert(errors, "httpget: " .. tostring(body3))
	end

	return nil, errors
end

if type(loadstring) ~= "function" then
	return warn("[MyUI] 你的执行器没有 loadstring，无法加载")
end

local source, lastErrors

for _, mirror in ipairs(MIRRORS) do
	say(("尝试 %s …"):format(mirror.name))
	local body, errors = download(mirror.url)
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
	warn("[MyUI] 全部镜像都失败。常见原因：")
	warn("  1. 执行器只允许 https（本地 http://127.0.0.1 会被拦）")
	warn("  2. 仓库还是私有 / 分支名不是 main")
	warn("  3. 文件路径不对（必须是 dist/MyUI.luau）")
	if lastErrors then
		for _, message in ipairs(lastErrors) do
			warn("  " .. message)
		end
	end
	return
end

local chunk, compileError = loadstring(source, "=MyUI")
if not chunk then
	return warn("[MyUI] 编译失败：" .. tostring(compileError))
end

local ok, result = pcall(chunk)
if not ok then
	return warn("[MyUI] 运行时报错：" .. tostring(result))
end

say("✓ 加载完成，版本 " .. tostring(result and result.Version))
return result
