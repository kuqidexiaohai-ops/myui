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
		Position = UDim2.fromOffset(Tokens.Padding, 0),
		Size = UDim2.new(1, -200, 1, 0),
		Parent = self.TitleBar,
	})

	self.CloseButton = Creator.New("TextButton", {
		Name = "Close",
		Text = "×",
		FontFace = Creator.Font(),
		TextSize = 15,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(24, Tokens.TitleHeight),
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
		self:Destroy()
	end)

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

	-- ===== Tab 栏（横向可滚动，Tab 多了不会挤爆）=====
	self.TabBar = Creator.New("ScrollingFrame", {
		Name = "TabBar",
		Size = UDim2.new(1, 0, 0, Tokens.TabHeight),
		Position = UDim2.fromOffset(0, Tokens.TitleHeight + 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		ScrollingEnabled = true,
		Parent = self.Root,
	})
	Creator.List(self.TabBar, 0, Enum.FillDirection.Horizontal)

	-- ===== 内容区 =====
	local contentTop = Tokens.TitleHeight + 1 + Tokens.TabHeight + 1
	self.Content = Creator.New("ScrollingFrame", {
		Name = "Content",
		Size = UDim2.new(1, 0, 1, -contentTop),
		Position = UDim2.fromOffset(0, contentTop),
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
	Creator.Pad(self.Content, Device.Padding())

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

	-- ===== 右下角缩放 =====
	self.MinSize = Vector2.new(480, 320)

	self.ResizeHandle = Creator.New("TextButton", {
		Name = "ResizeHandle",
		Size = UDim2.fromOffset(16, 16),
		Position = UDim2.new(1, -16, 1, -16),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		ZIndex = 5,
		Parent = self.Root,
	})
	for index = 1, 3 do
		Creator.New("Frame", {
			Size = UDim2.fromOffset(2, 2),
			Position = UDim2.new(1, -4 - index * 4, 1, -4 - index * 4),
			BackgroundColor3 = Theme.TextMuted,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			ZIndex = 5,
			Parent = self.Root,
		})
	end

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
		self.Separator.BackgroundColor3 = Theme.Separator
		self.Separator.BackgroundTransparency = Theme.SeparatorTransparency
		self.Content.ScrollBarImageColor3 = Theme.Scrollbar
		self.Content.ScrollBarImageTransparency = Theme.ScrollbarTransparency

		if self.RestoreButton then
			self.RestoreButton.BackgroundColor3 = Theme.TitleBg
			self.RestoreButton.TextColor3 = Theme.Text
		end

		self:SetFocused(self.Focused, true)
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

function Window:SetFocused(focused, force)
	if self.Focused == focused and not force then
		return
	end
	self.Focused = focused
	Motion.To(self.TitleBar, {
		BackgroundColor3 = focused and Theme.TitleBgActive or Theme.TitleBg,
		BackgroundTransparency = focused and Theme.TitleBgActiveTransparency or Theme.TitleBgTransparency,
	})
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

-- 跳到某个控件：切 Tab → 等一帧布局 → 滚动 → 高亮闪一下
function Window:Reveal(entry)
	if not entry or not entry.Frame or not entry.Frame.Parent then
		return false
	end

	self:SelectTab(entry.Tab)

	local function apply()
		local frame = entry.Frame
		if not frame or not frame.Parent then
			return
		end

		print(("[MyUI][search] 跳转 → %s  (%s)"):format(tostring(entry.Text), tostring(entry.Path)))

		local content = self.Content

		-- 滚动：AutomaticCanvasSize 会晚一两帧才更新，所以滚三次校正
		local function scrollTo()
			if not frame.Parent or content.AbsoluteSize.Y <= 0 then
				return
			end
			local target = (frame.AbsolutePosition.Y - content.AbsolutePosition.Y) + content.CanvasPosition.Y
			local canvasHeight = content.AbsoluteCanvasSize and content.AbsoluteCanvasSize.Y or 0
			local maxScroll = math.max(canvasHeight - content.AbsoluteSize.Y, 0)
			local y = math.clamp(target - 40, 0, math.max(maxScroll, 0))
			content.CanvasPosition = Vector2.new(0, y)
		end

		scrollTo()
		if type(task) == "table" and type(task.delay) == "function" then
			task.delay(0.1, scrollTo)
			task.delay(0.3, scrollTo)
		end

		-- 高光：描边 + 背景闪一下（只加描边太不明显）
		local highlight = Creator.New("UIStroke", {
			Name = "SearchHighlight",
			Thickness = 2,
			Color = Theme.Accent,
			Transparency = 0,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = frame,
		})

		if frame:IsA("GuiObject") then
			frame.BackgroundTransparency = 0.55
		end

		Motion.To(highlight, { Transparency = 1 }, 0.9)
		if frame:IsA("GuiObject") then
			Motion.To(frame, { BackgroundTransparency = 1 }, 0.9)
		end

		if type(task) == "table" and type(task.delay) == "function" then
			task.delay(1, function()
				if highlight and highlight.Parent then
					highlight:Destroy()
				end
			end)
		else
			highlight:Destroy()
		end
	end

	-- 切 Tab 后布局要到下一帧才生效，直接量会是 0
	if type(task) == "table" and type(task.wait) == "function" then
		task.spawn(function()
			task.wait()
			apply()
		end)
	else
		apply()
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
