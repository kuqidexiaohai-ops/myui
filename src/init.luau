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
local Creator = require("./Core/Creator")
local Env = require("./Core/Env")
local State = require("./Core/State")
local Safe = require("./Core/Safe")
local Device = require("./Core/Device")
local Window = require("./Components/Window")
local Toast = require("./Components/Toast")
local SaveManager = require("./Addons/SaveManager")
local ThemeEditor = require("./Addons/ThemeEditor")
local Watermark = require("./Addons/Watermark")
local Version = require("./Version")

local UserInputService = game:GetService("UserInputService")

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
	Watermarks = {},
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
function Library:RefreshTheme()
	for _, window in ipairs(self.Windows) do
		window:RefreshTheme()
	end
	Toast.RefreshTheme()
end

function Library:SetTheme(name)
	local ok, err = ThemeManager.Apply(name)
	if not ok then
		return false, err
	end
	self:RefreshTheme()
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

-- ===== 通知 =====
-- Library:Notify{ Title = "已保存", Content = "配置 pvp", Duration = 3, Type = "success" }
-- Type: nil(普通) / "success" / "error"
function Library:Notify(config)
	return Toast.Push(config)
end

Library.Toast = Library.Notify

-- 回调报错时自动弹一条通知（不只是打到控制台）
Safe.OnError = function(message)
	pcall(function()
		local firstLine = string.match(tostring(message), "([^\n]+)") or tostring(message)
		Library:Notify {
			Title = "回调报错",
			Content = firstLine,
			Duration = 6,
			Type = "error",
		}
	end)
end

-- ===== 水印 =====
function Library:Watermark(config)
	local widget = Watermark.new(self, config)
	table.insert(self.Watermarks, widget)
	return widget
end

-- ===== 显示 / 隐藏 =====
-- 隐藏后屏幕右侧会出现一个 44×44 的 "UI" 按钮，点它恢复
Library.UIVisible = true
Library.ToggleKey = Enum.KeyCode.RightControl

local toggleGui
local toggleHandle
local toggleKeyConnection

-- 经典风格：屏幕最左侧一个竖长的倒三角把手，点一下收起、再点一下展开
local function ensureToggleHandle()
	if toggleGui and toggleGui.Parent then
		return toggleHandle
	end

	toggleGui = Creator.New("ScreenGui", {
		Name = "MyUI_Toggle",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1002,
	})
	toggleGui.Parent = Env.Container()

	toggleHandle = Creator.New("TextButton", {
		Name = "Handle",
		Text = "▼",
		FontFace = Creator.Font(),
		TextSize = 10,
		TextColor3 = Theme.TextMuted,
		TextTransparency = 0,
		BackgroundColor3 = Theme.TitleBg,
		BackgroundTransparency = Theme.TitleBgTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Size = UDim2.fromOffset(20, 46),
		Position = UDim2.new(0, 0, 0.5, -23),
		Parent = toggleGui,
	})
	Creator.Corner(toggleHandle, Tokens.Radius)
	Creator.Stroke(toggleHandle, Theme.Border, Theme.BorderTransparency)

	toggleHandle.MouseButton1Click:Connect(function()
		Library:ToggleUI()
	end)

	Library.ToggleHandle = toggleHandle
	return toggleHandle
end

function Library:SetUIVisible(visible)
	visible = visible ~= false
	self.UIVisible = visible

	for _, window in ipairs(self.Windows) do
		if window.Root then
			window.Root.Visible = visible
		end
	end

	local handle = ensureToggleHandle()
	-- ▼ = 点击收起；▲ = 点击展开
	handle.Text = visible and "▼" or "▲"
	handle.TextColor3 = visible and Theme.TextMuted or Theme.Text
	return visible
end

function Library:ToggleUI()
	return self:SetUIVisible(not self.UIVisible)
end

function Library:SetToggleKey(key)
	if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode then
		self.ToggleKey = key
		return true
	end
	return false
end

toggleKeyConnection = UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode ~= Library.ToggleKey then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	if #Library.Windows == 0 then
		return
	end
	Library:ToggleUI()
end)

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

	for index = #self.Watermarks, 1, -1 do
		local widget = self.Watermarks[index]
		if widget and widget.Destroy then
			pcall(widget.Destroy, widget)
		end
	end
	table.clear(self.Watermarks)

	if toggleKeyConnection then
		toggleKeyConnection:Disconnect()
		toggleKeyConnection = nil
	end
	if toggleGui then
		toggleGui:Destroy()
		toggleGui = nil
		toggleHandle = nil
		Library.ToggleHandle = nil
	end

	Toast.Destroy()
	state:Clear()
end

Library.SaveManager = SaveManager.new(Library)
Library.ThemeEditor = ThemeEditor.new(Library)

return Library
