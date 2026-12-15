--!nocheck
--[[
    Window · 窗口主体
    结构：
      ScreenGui
        └ Root (Frame, 透明)
            ├ Backdrop   底板（颜色 + 描边）
            ├ TitleBar   标题栏（可拖动 / 聚焦变蓝 / × 关闭 / 手机端 − 隐藏）
            ├ TabBar     横向可滚动 Tab 栏
            ├ Content    ScrollingFrame（每个 Tab 一个容器）
            └ Overlay    浮层（下拉 / 取色器 / 搜索结果）
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Device = require("../Core/Device")
local Env = require("../Core/Env")
local Motion = require("../Core/Motion")
local Registry = require("../Core/Registry")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")
local Backdrop = require("./Backdrop")
local Tab = require("./Tab")

local Window = {}
Window.__index = Window

local function centeredPosition(size, viewport)
	local x = math.max(0, math.floor((viewport.X - size.X.Offset) / 2))
	local y = math.max(0, math.floor((viewport.Y - size.Y.Offset) / 2))
	return UDim2.fromOffset(x, y)
end

function Window.new(config)
	local self = setmetatable({}, Window)
	self._reg = Registry.new()
	self._tabs = {}
	self._themeAppliers = {}
	self._searchIndex = {}
	self.Library = config.Library
	self.CurrentTab = nil
	self.Focused = false
	self.Minimized = false

	local size = config.Size or Device.DefaultWindowSize()
	local viewport = Device.Viewport()

	self.Gui = Creator.New("ScreenGui", {
		Name = config.Name or "MyUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = config.DisplayOrder or 100,
	})
	self.Gui.Parent = Env.Container()

	if config.Library and type(config.Library.RaiseWindow) == "function" then
		config.Library:RaiseWindow(self)
	end

	self.Root = Creator.New("Frame", {
		Name = "Root",
		Size = size,
		Position = config.Position or centeredPosition(size, viewport),
		BackgroundTransparency = 1,
		Visible = true,
		Parent = self.Gui,
	})

	local backdrop = Backdrop({
		Parent = self.Root,
		Size = UDim2.fromScale(1, 1),
	})
	self.Backdrop = backdrop.Frame
	self.BackdropStroke = backdrop.Stroke

	-- ===== 标题栏 =====
	self.TitleBar = Creator.New("Frame", {
		Name = "TitleBar",
		Size = UDim2.new(1, 0, 0, Tokens.TitleHeight),
		BackgroundColor3 = Theme.TitleBg,
		BackgroundTransparency = Theme.TitleBgTransparency,
		BorderSizePixel = 0,
		Parent = self.Root,
	})
	Creator.Corner(self.TitleBar, Tokens.Radius)

	self.Title = Creator.New("TextLabel", {
		Name = "Title",
		Text = config.Title or "MyUI",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(24, 0),
		Size = UDim2.new(1, -220, 1, 0),
		Parent = self.TitleBar,
	})

	-- 左上角收起/展开：收起后只留标题+搜索这一行
	self.Collapsed = false
	self.CollapseButton = Creator.New("TextButton", {
		Name = "Collapse",
		Text = "▼",
		FontFace = Creator.Font(),
		TextSize = 9,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(18, Tokens.TitleHeight),
		Position = UDim2.fromOffset(3, 0),
		Parent = self.TitleBar,
	})
	self._reg:Connect(self.CollapseButton.MouseButton1Click, function()
		self:ToggleCollapsed()
	end)

	self.CloseButton = Creator.New("TextButton", {
		Name = "Close",
		Text = "×",
		FontFace = Creator.Font(),
		TextSize = 20,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(30, Tokens.TitleHeight),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Parent = self.TitleBar,
	})

	self._reg:Connect(self.CloseButton.MouseEnter, function()
		Motion.Set(self.CloseButton, { TextColor3 = Theme.Text })
	end)
	self._reg:Connect(self.CloseButton.MouseLeave, function()
		Motion.Set(self.CloseButton, { TextColor3 = Theme.TextMuted })
	end)
	self._reg:Connect(self.CloseButton.MouseButton1Click, function()
		local window = self
		window:Dialog {
			Title = "关闭界面",
			Content = "确定要关闭这个界面吗？关闭后需要重新注入才能打开。",
			Buttons = {
				{
					Title = "确定",
					Callback = function()
						window:Destroy()
					end,
				},
				{ Title = "取消" },
			},
		}
	end)

	-- 标题栏文字描边：收起（透明）时白字配深色描边，保证在任何背景上都看得清
	self.TitleStroke = Creator.New("UIStroke", {
		Thickness = 1,
		Color = Color3.fromRGB(0, 0, 0),
		Transparency = 1,
		Parent = self.Title,
	})
	self.CollapseStroke = Creator.New("UIStroke", {
		Thickness = 1,
		Color = Color3.fromRGB(0, 0, 0),
		Transparency = 1,
		Parent = self.CollapseButton,
	})
	self.CloseStroke = Creator.New("UIStroke", {
		Thickness = 1,
		Color = Color3.fromRGB(0, 0, 0),
		Transparency = 1,
		Parent = self.CloseButton,
	})

	-- 手机端：没有键盘，给一个"−"用来隐藏
	if Device.IsMobile() then
		self.HideButton = Creator.New("TextButton", {
			Name = "Hide",
			Text = "−",
			FontFace = Creator.Font(),
			TextSize = 15,
			TextColor3 = Theme.TextMuted,
			TextTransparency = Theme.TextMutedTransparency,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(24, Tokens.TitleHeight),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -24, 0, 0),
			Parent = self.TitleBar,
		})
		self._reg:Connect(self.HideButton.MouseButton1Click, function()
			self:Minimize()
		end)
	end

	-- 标题栏底部分隔线
	self.Separator = Creator.New("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = self.TitleBar,
	})

	-- ===== 左侧竖排 Tab 栏 =====
	local tabWidth = tonumber(config.TabWidth) or 150
	self.TabWidth = tabWidth

	self.TabBar = Creator.New("ScrollingFrame", {
		Name = "TabBar",
		Size = UDim2.new(0, tabWidth, 1, -(Tokens.TitleHeight + 1)),
		Position = UDim2.fromOffset(0, Tokens.TitleHeight + 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 0,
		ScrollingEnabled = true,
		Parent = self.Root,
	}, {
		Creator.New("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}),
	})
	Creator.List(self.TabBar, 4)

	-- 侧栏与内容之间的分隔线
	self.TabBarLine = Creator.New("Frame", {
		Name = "TabBarLine",
		Size = UDim2.new(0, 1, 1, -(Tokens.TitleHeight + 1)),
		Position = UDim2.fromOffset(tabWidth, Tokens.TitleHeight + 1),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = self.Root,
	})

	-- ===== 内容区（在侧栏右侧）=====
	local contentLeft = tabWidth + 1
	local contentTop = Tokens.TitleHeight + 1
	self.Content = Creator.New("ScrollingFrame", {
		Name = "Content",
		Size = UDim2.new(1, -contentLeft, 1, -contentTop),
		Position = UDim2.fromOffset(contentLeft, contentTop),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = Tokens.Scrollbar,
		ScrollBarImageColor3 = Theme.Scrollbar,
		ScrollBarImageTransparency = Theme.ScrollbarTransparency,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = self.Root,
	})
	Creator.List(self.Content, Tokens.Gap)
	-- 内容滚到底时也避开右下角 L 形缩放把手，留出完整的操作间距。
	local contentPadding = Device.Padding()
	Creator.New("UIPadding", {
		PaddingTop = UDim.new(0, contentPadding),
		PaddingBottom = UDim.new(0, contentPadding + 22),
		PaddingLeft = UDim.new(0, contentPadding),
		PaddingRight = UDim.new(0, contentPadding + 18),
		Parent = self.Content,
	})

	-- ===== 浮层 =====
	self.Overlay = Creator.New("Frame", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		ZIndex = 20,
		Parent = self.Root,
	})

	self._activeDropdown = nil
	self._activeColorpicker = nil

	-- 弹窗与右键菜单（各自每窗口一份）
	self.DialogHost = require("./Dialog")(self)
	self.ContextMenu = require("./ContextMenu")(self)

	-- ===== 右下角缩放（一条 L 形细线，不挡内容）=====
	self.MinSize = Vector2.new(480, 320)

	self.ResizeHandle = Creator.New("TextButton", {
		Name = "ResizeHandle",
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(1, -14, 1, -14),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		ZIndex = 5,
		Parent = self.Root,
	})

	self.ResizeCornerH = Creator.New("Frame", {
		Size = UDim2.new(0, 8, 0, 1),
		Position = UDim2.new(1, -9, 1, -2),
		BackgroundColor3 = Theme.TextMuted,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = self.Root,
	})

	self.ResizeCornerV = Creator.New("Frame", {
		Size = UDim2.new(0, 1, 0, 8),
		Position = UDim2.new(1, -2, 1, -9),
		BackgroundColor3 = Theme.TextMuted,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = self.Root,
	})

	-- ===== 搜索（标题栏输入框 + 结果面板）=====
	self.SearchUI = require("./Search")(self)

	-- ===== 手机端恢复按钮 =====
	if Device.IsMobile() then
		self.RestoreButton = Creator.New("TextButton", {
			Name = "Restore",
			Text = "UI",
			FontFace = Creator.Font(),
			TextSize = 12,
			TextColor3 = Theme.Text,
			BackgroundColor3 = Theme.TitleBg,
			BackgroundTransparency = Theme.TitleBgTransparency,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(44, 44),
			Position = UDim2.new(1, -60, 0.5, -22),
			Visible = false,
			Parent = self.Gui,
		})
		Creator.Corner(self.RestoreButton, Tokens.Radius)
		Creator.Stroke(self.RestoreButton, Theme.Border, Theme.BorderTransparency)
		self._reg:Connect(self.RestoreButton.MouseButton1Click, function()
			self:Minimize()
		end)
	end

	-- ===== 聚焦 =====
	self._reg:Connect(UserInputService.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local position = input.Position
		local absolute = self.Root.AbsolutePosition
		local absoluteSize = self.Root.AbsoluteSize
		local inside = position.X >= absolute.X
			and position.X <= absolute.X + absoluteSize.X
			and position.Y >= absolute.Y
			and position.Y <= absolute.Y + absoluteSize.Y
		self:SetFocused(inside)
	end)

	self:_enableDrag()
	self:_enableResize()
	self:_enableMinimizeKey(config.MinimizeKey or Enum.KeyCode.RightControl)

	-- ===== 主题重新应用 =====
	self:OnTheme(function()
		self.Backdrop.BackgroundColor3 = Theme.Bg
		self.Backdrop.BackgroundTransparency = Theme.BgTransparency
		self.BackdropStroke.Color = Theme.Border
		self.BackdropStroke.Transparency = Theme.BorderTransparency

		self.Title.TextColor3 = Theme.Text
		self.Title.TextTransparency = Theme.TextTransparency
		self.CloseButton.TextColor3 = Theme.TextMuted
		self.CollapseButton.TextColor3 = Theme.TextMuted
		self.Separator.BackgroundColor3 = Theme.Separator
		self.Separator.BackgroundTransparency = Theme.SeparatorTransparency

		self.Content.ScrollBarImageColor3 = Theme.Scrollbar
		self.Content.ScrollBarImageTransparency = Theme.ScrollbarTransparency

		if self.RestoreButton then
			self.RestoreButton.BackgroundColor3 = Theme.TitleBg
			self.RestoreButton.TextColor3 = Theme.Text
		end

		if self.ResizeCornerH then
			self.ResizeCornerH.BackgroundColor3 = Theme.TextMuted
			self.ResizeCornerV.BackgroundColor3 = Theme.TextMuted
		end

		if self.TabBarLine then
			self.TabBarLine.BackgroundColor3 = Theme.Separator
			self.TabBarLine.BackgroundTransparency = Theme.SeparatorTransparency
		end

		-- 标题栏：展开时用主题色；收起时是透明白体
		self:_applyTitleBarStyle()
	end)

	return self
end

function Window:OnTheme(applier)	table.insert(self._themeAppliers, applier)
	return function()
		local index = table.find(self._themeAppliers, applier)
		if index then
			table.remove(self._themeAppliers, index)
		end
	end
end

function Window:RefreshTheme()	if self.Destroyed then
		return
	end
	for _, applier in ipairs(self._themeAppliers) do
		Safe.Call(applier)
	end
end

-- 标题栏样式：展开 = 主题标题色；收起 = 透明白体
function Window:_applyTitleBarStyle()
	if self.Collapsed then
		-- 收起：标题栏完全透明（窗口底已隐藏），白字 + 深色描边保证可读
		self.TitleBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		self.TitleBar.BackgroundTransparency = 1
		self.Title.TextColor3 = Color3.fromRGB(255, 255, 255)
		self.Title.TextTransparency = 0
		self.CloseButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		self.CollapseButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		self.TitleStroke.Transparency = 0.35
		self.CloseStroke.Transparency = 0.35
		self.CollapseStroke.Transparency = 0.35
		if self.SearchUI and type(self.SearchUI.SetIconColor) == "function" then
			self.SearchUI:SetIconColor(Color3.fromRGB(255, 255, 255))
		end
	else
		self.TitleBar.BackgroundColor3 = Theme.TitleBg
		self.TitleBar.BackgroundTransparency = Theme.TitleBgTransparency
		self.Title.TextColor3 = Theme.Text
		self.Title.TextTransparency = Theme.TextTransparency
		self.CloseButton.TextColor3 = Theme.TextMuted
		self.CollapseButton.TextColor3 = Theme.TextMuted
		self.TitleStroke.Transparency = 1
		self.CloseStroke.Transparency = 1
		self.CollapseStroke.Transparency = 1
		if self.SearchUI and type(self.SearchUI.SetIconColor) == "function" then
			self.SearchUI:SetIconColor(Theme.TextMuted)
		end
	end
end

-- 收起 / 展开：只保留标题栏（搜索框那一行）
function Window:SetCollapsed(value, force)
	if self.Collapsed == value and not force then
		return
	end
	self.Collapsed = value

	if value then
		if self.SearchUI then
			self.SearchUI:Close()
		end
		self._expandedSize = self.Root.Size
		self.Root.Size = UDim2.fromOffset(self.Root.Size.X.Offset, Tokens.TitleHeight + 1)
		self.TabBar.Visible = false
		self.TabBarLine.Visible = false
		self.Content.Visible = false
		self.ResizeHandle.Visible = false
		self.ResizeCornerH.Visible = false
		self.ResizeCornerV.Visible = false
		self.CollapseButton.Text = "▶"
		-- 收起时把窗口底整体藏掉，只留透明标题栏 → 直接看到游戏画面
		self.Backdrop.Visible = false
	else
		self.Backdrop.Visible = true
		if self._expandedSize then
			self.Root.Size = self._expandedSize
		end
		self.TabBar.Visible = true
		self.TabBarLine.Visible = true
		self.Content.Visible = true
		self.ResizeHandle.Visible = true
		self.ResizeCornerH.Visible = true
		self.ResizeCornerV.Visible = true
		self.CollapseButton.Text = "▼"
	end

	-- 收起 = 透明白体，展开 = 主题标题色
	self:_applyTitleBarStyle()
end

function Window:ToggleCollapsed()
	self:SetCollapsed(not self.Collapsed)
end

function Window:SetFocused(focused, force)
	if self.Focused == focused and not force then
		return
	end
	self.Focused = focused
	if focused and self.Library and type(self.Library.RaiseWindow) == "function" then
		self.Library:RaiseWindow(self)
	end

	-- 标题栏始终跟随状态：展开用主题色，收起用透明白体
	self:_applyTitleBarStyle()
end

function Window:_enableDrag()
	local dragging = false
	local dragStart = nil
	local startPosition = nil

	self._reg:Connect(self.TitleBar.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			dragStart = input.Position
			startPosition = self.Root.Position
		end
	end)

	self._reg:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)

	self._reg:Connect(UserInputService.InputChanged, function(input)
		if not dragging or not dragStart or not startPosition then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local delta = input.Position - dragStart
		local viewport = Device.Viewport()
		local width = self.Root.AbsoluteSize.X

		local minX = math.min(-width + 80, viewport.X - width)
		local maxX = math.max(viewport.X - 80, 0)
		local x = math.clamp(startPosition.X.Offset + delta.X, minX, maxX)
		local y = math.clamp(startPosition.Y.Offset + delta.Y, 0, math.max(viewport.Y - Tokens.TitleHeight, 0))

		self.Root.Position = UDim2.fromOffset(x, y)
	end)
end

function Window:_enableResize()
	local resizing = false
	local startSize = nil
	local startPosition = nil

	self._reg:Connect(self.ResizeHandle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			resizing = true
			startSize = self.Root.Size
			startPosition = input.Position
		end
	end)

	self._reg:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			resizing = false
		end
	end)

	self._reg:Connect(UserInputService.InputChanged, function(input)
		if not resizing or not startSize or not startPosition then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local delta = input.Position - startPosition
		local viewport = Device.Viewport()

		local width = math.clamp(
			startSize.X.Offset + delta.X,
			self.MinSize.X,
			math.max(viewport.X - 20, self.MinSize.X)
		)
		local height = math.clamp(
			startSize.Y.Offset + delta.Y,
			self.MinSize.Y,
			math.max(viewport.Y - 20, self.MinSize.Y)
		)

		self.Root.Size = UDim2.fromOffset(math.floor(width), math.floor(height))
	end)
end

-- 位置/尺寸（存档用）
function Window:GetGeometry()
	return {
		X = math.floor(self.Root.Position.X.Offset),
		Y = math.floor(self.Root.Position.Y.Offset),
		Width = math.floor(self.Root.Size.X.Offset),
		Height = math.floor(self.Root.Size.Y.Offset),
	}
end

function Window:SetGeometry(geometry)
	if type(geometry) ~= "table" then
		return false
	end
	local viewport = Device.Viewport()

	local width = math.clamp(tonumber(geometry.Width) or 640, self.MinSize.X, math.max(viewport.X - 20, self.MinSize.X))
	local height = math.clamp(tonumber(geometry.Height) or 460, self.MinSize.Y, math.max(viewport.Y - 20, self.MinSize.Y))
	local x = tonumber(geometry.X) or 0
	local y = tonumber(geometry.Y) or 0

	self.Root.Size = UDim2.fromOffset(math.floor(width), math.floor(height))
	self.Root.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	return true
end

function Window:_enableMinimizeKey(key)
	if not key or Device.IsMobile() then
		return
	end
	self._reg:Connect(UserInputService.InputBegan, function(input)
		if input.KeyCode ~= key then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end
		self:Minimize()
	end)
end

function Window:Dialog(config)
	return self.DialogHost:New(config)
end

-- 拖拽排序：把某个 Tab 移到指定位置
function Window:MoveTab(tab, targetIndex)
	local index = table.find(self._tabs, tab)
	if not index then
		return false
	end

	targetIndex = math.clamp(targetIndex, 1, #self._tabs)
	if index == targetIndex then
		return false
	end

	table.remove(self._tabs, index)
	table.insert(self._tabs, targetIndex, tab)

	for order, item in ipairs(self._tabs) do
		item.TabButton.LayoutOrder = order
	end
	return true
end

function Window:Tab(config)
	local tab = Tab.new(self, config or {})
	self._tabs[#self._tabs + 1] = tab
	if not self.CurrentTab then
		self:SelectTab(tab)
	end
	return tab
end

-- ===== 搜索索引 =====
-- 每个控件创建时登记一次：文字 + 所在 Tab/Section + 用于跳转的 Frame
function Window:RegisterSearchable(entry)
	if not entry or not entry.Frame then
		return nil
	end

	local tabName = entry.Tab and entry.Tab.Name or ""
	local section = entry.Section or ""

	entry.Path = section ~= "" and (tabName .. " › " .. section) or tabName
	entry.Query = string.lower(table.concat({ tostring(entry.Text or ""), section, tabName }, " "))

	table.insert(self._searchIndex, entry)
	return entry
end

function Window:Search(query)
	local text = string.lower(tostring(query or ""))
	local out = {}
	if text == "" then
		return out
	end

	for _, entry in ipairs(self._searchIndex) do
		if entry.Frame and entry.Frame.Parent and string.find(entry.Query, text, 1, true) then
			out[#out + 1] = entry
		end
	end

	-- 前缀匹配优先，然后按文字排序
	table.sort(out, function(left, right)
		local leftPrefix = string.sub(left.Query, 1, #text) == text
		local rightPrefix = string.sub(right.Query, 1, #text) == text
		if leftPrefix ~= rightPrefix then
			return leftPrefix
		end
		return tostring(left.Text) < tostring(right.Text)
	end)

	local limited = {}
	for index = 1, math.min(#out, 24) do
		limited[index] = out[index]
	end
	return limited
end

-- 跳到某个控件：切 Tab → 反复校正滚动直到它真的可见 → 高亮
-- 不再用「绝对滚动量」，因为画布尺寸/布局都可能是晚一帧才更新，算出来会偏
function Window:Reveal(entry)
	if not entry or not entry.Frame then
		print("[MyUI][search] 跳转失败：没有目标控件")
		return false
	end
	if not entry.Frame.Parent then
		print("[MyUI][search] 跳转失败：目标控件已被销毁")
		return false
	end

	self:SelectTab(entry.Tab)

	local function ensureVisible()
		local content = self.Content
		if content.AbsoluteSize.Y <= 0 then
			return false
		end

		local moved = false
		for _ = 1, 6 do
			local frame = entry.Frame
			if not frame or not frame.Parent then
				return false
			end

			local viewTop = content.AbsolutePosition.Y
			local viewBottom = viewTop + content.AbsoluteSize.Y
			local frameTop = frame.AbsolutePosition.Y
			local frameBottom = frameTop + frame.AbsoluteSize.Y

			if frameTop < viewTop + 8 then
				content.CanvasPosition = content.CanvasPosition - Vector2.new(0, (viewTop + 8) - frameTop)
				moved = true
			elseif frameBottom > viewBottom - 8 then
				content.CanvasPosition = content.CanvasPosition + Vector2.new(0, frameBottom - (viewBottom - 8))
				moved = true
			else
				return true
			end
		end

		return moved
	end

	local function highlight()
		local frame = entry.Frame
		if not frame or not frame.Parent then
			return
		end

		local stroke = Creator.New("UIStroke", {
			Name = "SearchHighlight",
			Thickness = 2,
			Color = Theme.Accent,
			Transparency = 0,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = frame,
		})

		Motion.To(stroke, { Transparency = 1 }, 1.2)

		if type(task) == "table" and type(task.delay) == "function" then
			task.delay(1.3, function()
				if stroke and stroke.Parent then
					stroke:Destroy()
				end
			end)
		else
			stroke:Destroy()
		end
	end

	local function run()
		ensureVisible()
		print(("[MyUI][search] 跳转 → %s  (%s)"):format(tostring(entry.Text), tostring(entry.Path)))
		highlight()

		if self.Library and type(self.Library.Notify) == "function" then
			pcall(function()
				self.Library:Notify {
					Title = "已跳转",
					Content = tostring(entry.Text) .. (entry.Path ~= "" and ("  ·  " .. entry.Path) or ""),
					Duration = 2,
				}
			end)
		end
	end

	-- 切 Tab 后要等一帧布局，然后每帧再校正几次（画布尺寸可能延迟）
	if type(task) == "table" and type(task.spawn) == "function" then
		task.spawn(function()
			task.wait()
			run()

			for _ = 1, 3 do
				task.wait()
				ensureVisible()
			end
		end)
	else
		run()
	end

	return true
end

function Window:SelectTab(tab)
	if self.CurrentTab == tab then
		return
	end
	if self._activeDropdown then
		self._activeDropdown:Close()
	end
	if self._activeColorpicker then
		self._activeColorpicker:Close()
	end
	if self.CurrentTab then
		self.CurrentTab:SetSelected(false)
	end
	self.CurrentTab = tab
	tab:SetSelected(true)
end

function Window:Minimize()
	self.Minimized = not self.Minimized
	self.Root.Visible = not self.Minimized
	if self.RestoreButton then
		self.RestoreButton.Visible = self.Minimized
	end
	if self.Minimized and not self._hintShown and not Device.IsMobile() then
		self._hintShown = true
		print("[MyUI] 窗口已隐藏，再按一次最小化键可恢复")
	end
	return self.Minimized
end

function Window:Destroy()
	self._reg:Destroy()
	table.clear(self._themeAppliers)
	if self.Gui then
		self.Gui:Destroy()
	end
	if self.Library and self.Library.Windows then
		local index = table.find(self.Library.Windows, self)
		if index then
			table.remove(self.Library.Windows, index)
		end
	end
	self.Destroyed = true
end

return Window
