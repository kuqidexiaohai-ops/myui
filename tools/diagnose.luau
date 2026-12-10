--!nocheck
--[[
    下载诊断 · 10 秒定位"为什么注入没反应"
    把整段粘进执行器，看输出。哪一行是 OK，就用哪种方式。
]]

local url = "http://127.0.0.1:8088/dist/MyUI.luau?t=" .. os.time()

print("=== MyUI 下载诊断 ===")
print("loadstring :", type(loadstring))
print("request    :", type(request), type(http_request), type(httpget))

print("--- 1) game:HttpGet (http) ---")
print(pcall(function()
	return #game:HttpGet(url)
end))

print("--- 2) game:HttpGet (https 测试) ---")
print(pcall(function()
	return #game:HttpGet("https://raw.githubusercontent.com/luau-lang/luau/master/README.md")
end))

print("--- 3) request ---")
local requestFn = request or http_request
if requestFn then
	print(pcall(function()
		local response = requestFn({ Url = url, Method = "GET" })
		return response.StatusCode, #tostring(response.Body)
	end))
else
	print("没有 request")
end

print("--- 4) httpget ---")
if httpget then
	print(pcall(function()
		return #httpget(url)
	end))
else
	print("没有 httpget")
end

print("=== 结束 ===")
print("提示：如果只有 https 那行 OK，说明你的执行器禁止 http://，本地服务器用不了，必须走 GitHub。")
