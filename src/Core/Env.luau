--!nocheck
--[[
    Env · 执行器能力探测（整个库里唯一允许出现 gethui 的地方）
    体检结果已知：Potassium 有 gethui / cloneref / writefile / getcustomasset
    但别的执行器可能没有，所以这里全部做降级。
]]

local Players = game:GetService("Players")

local Env = {}

-- 按名字从执行器全局环境取函数
function Env.Global(name)
	local ok, value = pcall(function()
		return _G[name]
	end)
	if ok and value ~= nil then
		return value
	end
	local ok2, value2 = pcall(function()
		return getfenv(0)[name]
	end)
	if ok2 then
		return value2
	end
	return nil
end

-- UI 容器：gethui 优先，否则 PlayerGui
function Env.Container()
	local gethui = Env.Global("gethui")
	if type(gethui) == "function" then
		local ok, ui = pcall(gethui)
		if ok and ui then
			return ui
		end
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- 服务引用去混淆（没有就原样返回）
function Env.Service(name)
	local service = game:GetService(name)
	local cloneref = Env.Global("cloneref") or Env.Global("clonereference")
	if type(cloneref) == "function" then
		local ok, ref = pcall(cloneref, service)
		if ok and ref then
			return ref
		end
	end
	return service
end

return Env
