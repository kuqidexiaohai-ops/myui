--!nocheck
--[[
    MyUI · 入口
    A 风格（Iris 工具风）UI 库

    组成：
      State        所有控件的值都在这儿（存档 / 联动 / 反向驱动的基础）
      Options      兼容层：Library.Options[name] 读写等同于 State 读写
      Theme        当前调色板（原地改写，所以能热切换）
      SaveManager  配置存档（writefile）
      Safe         用户回调统一保护（出错不会炸 UI）
]]

local Theme = require("./Theme")
local ThemeManager = require("./Core/ThemeManager")
local Tokens = require("./Tokens")
local State = require("./Core/State")
local Safe = require("./Core/Safe")
local Device = require("./Core/Device")
local Window = require("./Components/Window")
local SaveManager = require("./Addons/SaveManager")
local Version = require("./Version")

local state = State.new()

local Library = {
	Version = Version,
	Theme = Theme,
	ThemeManager = ThemeManager,
	Tokens = Tokens,
	State = state,
	Safe = Safe,
	Device = Device,
	Windows = {},
}

-- 兼容层：老的 Library.Options[name] 写法继续能用
Library.Options = setmetatable({}, {
	__index = function(_, key)
		return state:Get(key)
	end,
	__newindex = function(_, key, value)
		state:Set(key, value)
	end,
	__iter = function()
		local snapshot = state:Snapshot()
		return next, snapshot, nil
	end,
})

function Library:SafeCallback(callback, ...)
	return Safe.Call(callback, ...)
end

-- ===== 主题 =====
-- 热切换：原地改写 palette → 通知每个窗口重新应用颜色（不重建 UI、不丢状态）
function Library:SetTheme(name)
	local ok, err = ThemeManager.Apply(name)
	if not ok then
		return false, err
	end
	for _, window in ipairs(self.Windows) do
		window:RefreshTheme()
	end
	return true
end

function Library:RegisterTheme(name, palette)
	return ThemeManager.Register(name, palette)
end

function Library:Themes()
	return ThemeManager.Names()
end

function Library:GetTheme()
	return ThemeManager.Current()
end

-- 热重载：如果上一次注入还在，先销毁（这样改完代码重跑不会叠出两个窗口）
-- 注意：某些环境（如 luau CLI / 部分执行器）的 _G 是只读表，必须 pcall + getgenv 兜底
local function globalEnv()
	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and type(env) == "table" then
			return env
		end
	end
	return _G
end

local env = globalEnv()
local previous = rawget(env, "__MyUI")
if previous and type(previous.Destroy) == "function" then
	pcall(previous.Destroy, previous)
end
pcall(rawset, env, "__MyUI", Library)

function Library:Window(config)
	config = config or {}
	config.Library = self
	local window = Window.new(config)
	table.insert(self.Windows, window)
	return window
end

Library.CreateWindow = Library.Window
Library.AddWindow = Library.Window

function Library:Destroy()
	for index = #self.Windows, 1, -1 do
		local window = self.Windows[index]
		if window and not window.Destroyed then
			window:Destroy()
		end
	end
	table.clear(self.Windows)
	state:Clear()
end

Library.SaveManager = SaveManager.new(Library)

return Library
