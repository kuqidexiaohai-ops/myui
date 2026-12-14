--!nocheck
--[[
    Env · 执行器能力探测（整个库里唯一允许出现 gethui 的地方）
    体检结果已知：Potassium 有 gethui / cloneref / writefile / getcustomasset
    但别的执行器可能没有，所以这里全部做降级。
]]

local Players = game:GetService("Players")

local Env = {}

-- 按名字从执行器全局环境取函数
-- 顺序：getgenv()（执行器标准）→ _G → getfenv(0)/getfenv(1)
-- 很多执行器的 writefile/readfile/listfiles 只在 getgenv() 里，_G 是 Roblox 的共享表，取不到。
local ALIASES = {
	writefile = { "writefile", "write_file" },
	readfile = { "readfile", "read_file" },
	isfile = { "isfile", "file_exists", "is_file" },
	isfolder = { "isfolder", "folder_exists", "is_folder" },
	makefolder = { "makefolder", "make_folder", "create_folder" },
	listfiles = { "listfiles", "list_files" },
	delfile = { "delfile", "deletefile", "delete_file" },
}

local function lookupIn(env, name)
	if env == nil or (type(env) ~= "table" and type(env) ~= "userdata") then
		return nil
	end
	local ok, value = pcall(function()
		return env[name]
	end)
	if ok then
		return value
	end
	return nil
end

function Env.Global(name)
	local names = ALIASES[name] or { name }
	local value

	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok then
			for _, candidate in ipairs(names) do
				value = lookupIn(env, candidate)
				if value ~= nil then
					break
				end
			end
		end
	end

	if value == nil then
		for _, candidate in ipairs(names) do
			local ok, v = pcall(function()
				return _G[candidate]
			end)
			if ok and v ~= nil then
				value = v
				break
			end
		end
	end

	if value == nil and type(getfenv) == "function" then
		for level = 0, 1 do
			local ok, env = pcall(getfenv, level)
			if ok and env ~= nil then
				for _, candidate in ipairs(names) do
					local v = lookupIn(env, candidate)
					if v ~= nil then
						value = v
						break
					end
				end
				if value ~= nil then
					break
				end
			end
		end
	end

	return value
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
