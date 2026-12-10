--!nocheck
--[[
    Safe · 回调保护
    用户写的 Callback 报错时，不要让整个 UI 崩掉，也不要让错误悄悄消失：
    统一打一条带 traceback 的警告，并记录到 Safe.LastError。
]]

local Safe = {}

Safe.LastError = nil

-- 某些环境没有 warn（例如 luau CLI），退回 print
local function report(message)
	if type(warn) == "function" then
		warn(message)
	else
		print(message)
	end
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
		report("[MyUI] 回调报错：\n" .. tostring(result))
	end

	return ok, result
end

return Safe
