--!nocheck
--[[
    Safe · 回调保护
    用户 Callback 报错时：不崩 UI、弹一条通知、控制台打一行干净的错误。
    完整 traceback 只在 Safe.Debug = true 时打印（默认关闭，避免刷屏）。
]]

local Safe = {}

Safe.LastError = nil
Safe.Debug = false

local function report(message)
	if type(warn) == "function" then
		warn(message)
	else
		print(message)
	end
end

-- "路径:175: 错误信息" → "错误信息"
local function cleanMessage(message)
	local text = tostring(message or "")
	local firstLine = string.match(text, "([^\n]+)") or text
	local stripped = string.match(firstLine, "^.-:%d+:%s*(.+)$")
	return stripped or firstLine
end

function Safe.Call(callback, ...)
	if type(callback) ~= "function" then
		return false
	end

	local ok, result = xpcall(callback, function(err)
		return debug.traceback(tostring(err), 2)
	end, ...)

	if not ok then
		Safe.LastError = tostring(result)

		-- 控制台只打一行，去掉内部包装帧，避免看起来像"库自己崩了"
		report("[MyUI] 回调报错: " .. cleanMessage(result))

		if Safe.Debug then
			report(tostring(result))
		end

		if Safe.OnError then
			pcall(Safe.OnError, cleanMessage(result))
		end
	end

	return ok, result
end

return Safe
