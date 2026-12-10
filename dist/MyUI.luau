--!nocheck
--[[
    MyUI v0.2.0  |  A 风格（Iris 工具风）
    构建时间: 2026-12-10 09:13 UTC
    模块数量: 17
    由 build/bundle.py 生成，请勿手工修改（改 src/）
]]

local __M = {}
local __C = {}

local function __require(id)
	local cached = __C[id]
	if cached ~= nil then
		return cached
	end
	local factory = __M[id]
	if not factory then
		error("MyUI: 模块 " .. tostring(id) .. " 不存在", 2)
	end
	local value = factory()
	__C[id] = value
	return value
end

__M[1] = function() --[[ init ]]
--!nocheck
--[[
    MyUI · 入口
    A 风格（Iris 工具风）UI 库 / v0.1
    用法见 example.luau
]]

local Theme = __require(15)
local Tokens = __require(16)
local Window = __require(6)

local Library = {
	Version = __require(17),
	Theme = Theme,
	Tokens = Tokens,
	Options = {},
	Windows = {},
}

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
	table.clear(self.Options)
end

return Library
end

__M[2] = function() --[[ Components/Backdrop ]]
--!nocheck
--[[
    Backdrop · 窗口底板（A 风格：纯色 + 1px 描边 + 直角）
    只有 3 个实例：Frame + UIStroke（Radius=0 时不建 UICorner）
    想加渐变/阴影：在这个函数里加子节点即可，其它代码不用改。
]]

local Creator = __require(7)
local Theme = __require(15)
local Tokens = __require(16)

return function(config)
	local frame = Creator.New("Frame", {
		Name = "Backdrop",
		Size = config.Size or UDim2.fromScale(1, 1),
		Position = config.Position,
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.BgTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = config.Parent,
	})

	Creator.Corner(frame, Tokens.Radius)
	Creator.Stroke(frame, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	return frame
end
end

__M[3] = function() --[[ Components/Card ]]
--!nocheck
--[[
    Card · 一行设置的壳
    ┌──────────────────────────────────────────────┐
    │ Enabled                              [开关]  │   ← 左边文字，右边 Slot
    └──────────────────────────────────────────────┘
    所有控件（Toggle/Slider/…）都是往 card.Slot 里塞东西。
]]

local Creator = __require(7)
local Motion = __require(9)
local Theme = __require(15)
local Tokens = __require(16)

return function(parent, config, registry, library, window)
	local card = Creator.New("TextButton", {
		Size = UDim2.new(1, 0, 0, Tokens.RowHeight),
		BackgroundColor3 = Theme.RowHover,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = parent,
	})

	local label = Creator.New("TextLabel", {
		Text = config.Text or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(Tokens.Padding, 0),
		Size = UDim2.new(1, -160, 1, 0),
		Parent = card,
	})

	-- 右侧控件槽：自动撑开宽度，内容靠右
	local slot = Creator.New("Frame", {
		Name = "Slot",
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(1, -Tokens.Padding, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		Creator.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	if registry then
		registry:Connect(card.MouseEnter, function()
			Motion.To(card, { BackgroundTransparency = Theme.RowHoverTransparency }, Tokens.AnimFast)
		end)
		registry:Connect(card.MouseLeave, function()
			Motion.To(card, { BackgroundTransparency = 1 }, Tokens.AnimFast)
		end)
		registry:Connect(card.MouseButton1Down, function()
			Motion.To(card, { BackgroundTransparency = Theme.RowPressTransparency }, Tokens.AnimFast)
		end)
		registry:Connect(card.MouseButton1Up, function()
			Motion.To(card, { BackgroundTransparency = Theme.RowHoverTransparency }, Tokens.AnimFast)
		end)
	end

	return {
		Frame = card,
		Label = label,
		Slot = slot,
		Registry = registry,
		Library = library,
		Window = window,
	}
end
end

__M[4] = function() --[[ Components/Section ]]
--!nocheck
--[[
    Section · 分组（一个标题 + 一串 Card）
    用法：
        local sec = tab:Section("Aimbot")
        sec:Toggle{ Text = "Enabled" }
]]

local Creator = __require(7)
local Theme = __require(15)
local Tokens = __require(16)

local Section = {}
Section.__index = Section

local sectionOrder = 0

function Section.new(tab, title)
	local self = setmetatable({}, Section)
	sectionOrder = sectionOrder + 1
	self.Tab = tab

	self.Frame = Creator.New("Frame", {
		Name = "Section",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = sectionOrder,
		Parent = tab.Container,
	})
	Creator.List(self.Frame, Tokens.Gap)

	if type(title) == "string" and #title > 0 then
		Creator.New("TextLabel", {
			Text = title,
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.TextMuted,
			TextTransparency = Theme.TextMutedTransparency,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 1,
			Parent = self.Frame,
		})
	end

	self.Body = Creator.New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = self.Frame,
	})
	Creator.List(self.Body, Tokens.Gap)

	return self
end

function Section:Card(config)
	local Card = __require(3)
	return Card(self.Body, config, self.Tab.Window._reg, self.Tab.Window.Library, self.Tab.Window)
end

function Section:Toggle(config)
	local card = self:Card(config)
	return __require(14)(card, config)
end

function Section:Slider(config)
	local card = self:Card(config)
	return __require(13)(card, config)
end

function Section:Dropdown(config)
	local card = self:Card(config)
	return __require(12)(card, config)
end

function Section:Button(config)
	return __require(11)(self.Body, config, self.Tab.Window._reg)
end

return Section
end

__M[5] = function() --[[ Components/Tab ]]
--!nocheck
--[[
    Tab · 一个标签页
    由「上方按钮」+「下方容器」两部分组成，容器里放 Section。
]]

local Creator = __require(7)
local Motion = __require(9)
local Theme = __require(15)
local Tokens = __require(16)
local Section = __require(4)

local Tab = {}
Tab.__index = Tab

function Tab.new(window, config)
	local self = setmetatable({}, Tab)
	self.Window = window
	self.Name = config.Name or "Tab"

	self.Button = Creator.New("TextButton", {
		Name = self.Name,
		Text = self.Name,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		BackgroundColor3 = Theme.Tab,
		BackgroundTransparency = Theme.TabTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = window.TabBar,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
		Creator.New("UISizeConstraint", {
			MinSize = Vector2.new(64, 0),
		}),
	})

	self.Container = Creator.New("Frame", {
		Name = self.Name .. "Content",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
		Parent = window.Content,
	})
	Creator.List(self.Container, Tokens.Gap)

	window._reg:Connect(self.Button.MouseButton1Click, function()
		window:SelectTab(self)
	end)

	window._reg:Connect(self.Button.MouseEnter, function()
		if window.CurrentTab ~= self then
			Motion.To(self.Button, { BackgroundTransparency = Theme.TabHoverTransparency }, Tokens.AnimFast)
		end
	end)

	window._reg:Connect(self.Button.MouseLeave, function()
		if window.CurrentTab ~= self then
			Motion.To(self.Button, { BackgroundTransparency = Theme.TabTransparency }, Tokens.AnimFast)
		end
	end)

	self:SetSelected(false)
	return self
end

function Tab:SetSelected(selected)
	if selected then
		self.Button.TextColor3 = Theme.Text
		Motion.To(self.Button, {
			BackgroundColor3 = Theme.TabActive,
			BackgroundTransparency = Theme.TabActiveTransparency,
		})
		self.Container.Visible = true
	else
		self.Button.TextColor3 = Theme.TextMuted
		Motion.To(self.Button, {
			BackgroundColor3 = Theme.Tab,
			BackgroundTransparency = Theme.TabTransparency,
		})
		self.Container.Visible = false
	end
end

-- 分组
function Tab:Section(title)
	return Section.new(self, title)
end

-- 不建分组时的快捷写法（自动用一个无标题分组）
function Tab:_flat()
	if not self._flatSection then
		self._flatSection = Section.new(self, nil)
	end
	return self._flatSection
end

function Tab:Toggle(config)
	return self:_flat():Toggle(config)
end

function Tab:Slider(config)
	return self:_flat():Slider(config)
end

function Tab:Dropdown(config)
	return self:_flat():Dropdown(config)
end

function Tab:Button(config)
	return self:_flat():Button(config)
end

return Tab
end

__M[6] = function() --[[ Components/Window ]]
--!nocheck
--[[
    Window · 窗口主体
    结构：
      ScreenGui
        └ Root (Frame, 透明)
            ├ Backdrop   底板（颜色 + 描边）
            ├ TitleBar   标题栏（可拖动 / 聚焦变蓝 / × 关闭）
            ├ TabBar     Tab 按钮
            └ Content    ScrollingFrame（每个 Tab 一个容器）
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(7)
local Env = __require(8)
local Motion = __require(9)
local Registry = __require(10)
local Theme = __require(15)
local Tokens = __require(16)
local Backdrop = __require(2)
local Tab = __require(5)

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
	self.Library = config.Library
	self.CurrentTab = nil
	self.Focused = false
	self.Minimized = false

	local size = config.Size or UDim2.fromOffset(620, 420)
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)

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

	self.Backdrop = Backdrop({
		Parent = self.Root,
		Size = UDim2.fromScale(1, 1),
	})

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
		Size = UDim2.new(1, -80, 1, 0),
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

	-- 标题栏底部分隔线
	Creator.New("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = self.TitleBar,
	})

	-- ===== Tab 栏 =====
	self.TabBar = Creator.New("Frame", {
		Name = "TabBar",
		Size = UDim2.new(1, 0, 0, Tokens.TabHeight),
		Position = UDim2.fromOffset(0, Tokens.TitleHeight + 1),
		BackgroundTransparency = 1,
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
	Creator.Pad(self.Content, Tokens.Padding)

	-- ===== 浮层（下拉面板等挂在这里，不会被 ScrollingFrame 裁掉）=====
	self.Overlay = Creator.New("Frame", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		ZIndex = 20,
		Parent = self.Root,
	})

	-- 同一时间只开一个下拉
	self._activeDropdown = nil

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
	self:_enableMinimizeKey(config.MinimizeKey or Enum.KeyCode.RightControl)

	return self
end

function Window:SetFocused(focused)
	if self.Focused == focused then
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

	-- 松手在窗口外也要停：只听 TitleBar 的 InputEnded 会漏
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
		local camera = workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
		local width = self.Root.AbsoluteSize.X

		-- 允许拖出边界一点，但不能完全拖丢
		local minX = math.min(-width + 80, viewport.X - width)
		local maxX = math.max(viewport.X - 80, 0)
		local x = math.clamp(startPosition.X.Offset + delta.X, minX, maxX)
		local y = math.clamp(startPosition.Y.Offset + delta.Y, 0, math.max(viewport.Y - Tokens.TitleHeight, 0))

		self.Root.Position = UDim2.fromOffset(x, y)
	end)
end

function Window:_enableMinimizeKey(key)
	if not key then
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

function Window:SelectTab(tab)
	if self.CurrentTab == tab then
		return
	end
	-- 切 Tab 时把开着的下拉关掉，否则它会浮在旧内容上
	if self._activeDropdown then
		self._activeDropdown:Close()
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
	if self.Minimized and not self._hintShown then
		self._hintShown = true
		print("[MyUI] 窗口已隐藏，再按一次最小化键可恢复")
	end
	return self.Minimized
end

function Window:Destroy()
	self._reg:Destroy()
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
end

__M[7] = function() --[[ Core/Creator ]]
--!nocheck
--[[
    Creator · 实例工厂
    和 Fluent 的 Creator.New 同一个思路，但去掉了"主题注册表"：
    颜色在创建时就定好，不做全局重刷（那一套是它卡顿的根源）。
]]

local Tokens = __require(16)

local Creator = {}

-- 逐条 pcall 设置属性：某些执行器/版本可能缺属性，不要让它整个崩掉
local function apply(object, properties)
	for key, value in pairs(properties) do
		pcall(function()
			object[key] = value
		end)
	end
end

function Creator.New(className, properties, children)
	local object = Instance.new(className)
	if properties then
		apply(object, properties)
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = object
		end
	end
	return object
end

-- 字体：优先 Tokens.Font，失败退回 Gotham
function Creator.Font()
	local ok, enum = pcall(function()
		return Enum.Font[Tokens.Font]
	end)
	if not ok or not enum then
		enum = Enum.Font.Gotham
	end
	local ok2, face = pcall(function()
		return Font.fromEnum(enum)
	end)
	if ok2 and face then
		return face
	end
	return Font.fromEnum(Enum.Font.Gotham)
end

-- 圆角：A 风格 Radius = 0 时不创建 UICorner（少一个实例）
function Creator.Corner(object, radius)
	if radius and radius > 0 then
		Creator.New("UICorner", { CornerRadius = UDim.new(0, radius), Parent = object })
	end
	return object
end

function Creator.Stroke(object, color, transparency, thickness)
	return Creator.New("UIStroke", {
		Thickness = thickness or Tokens.Border,
		Color = color,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = object,
	})
end

function Creator.Pad(object, padding)
	return Creator.New("UIPadding", {
		PaddingTop = UDim.new(0, padding),
		PaddingBottom = UDim.new(0, padding),
		PaddingLeft = UDim.new(0, padding),
		PaddingRight = UDim.new(0, padding),
		Parent = object,
	})
end

function Creator.List(object, padding, direction)
	return Creator.New("UIListLayout", {
		Padding = UDim.new(0, padding or 0),
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = object,
	})
end

function Creator.Separator(parent)
	return Creator.New("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = __require(15).Separator,
		BackgroundTransparency = __require(15).SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	})
end

return Creator
end

__M[8] = function() --[[ Core/Env ]]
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
end

__M[9] = function() --[[ Core/Motion ]]
--!nocheck
--[[
    Motion · 动效（v0.1 先用 TweenService，够用且零依赖）
    所有时长都来自 Tokens，保证全库手感一致。
    以后要换 ripple/spr，只改这一个文件。
]]

local TweenService = game:GetService("TweenService")
local Tokens = __require(16)

local Motion = {}

local function info(time)
	return TweenInfo.new(time or Tokens.Anim, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

function Motion.To(object, properties, time)
	local tween = TweenService:Create(object, info(time), properties)
	tween:Play()
	return tween
end

function Motion.Set(object, properties)
	for key, value in pairs(properties) do
		pcall(function()
			object[key] = value
		end)
	end
end

return Motion
end

__M[10] = function() --[[ Core/Registry ]]
--!nocheck
--[[
    Registry · 生命周期登记表
    规则：任何 :Connect 都走 reg:Connect，任何手动创建的东西最后都要能销毁。
    这样 Window:Destroy() 一次就能清干净（Fluent 就是这里没做好，内存只增不减）。
]]

local Registry = {}
Registry.__index = Registry

function Registry.new()
	return setmetatable({ _items = {}, _count = 0 }, Registry)
end

function Registry:Add(item)
	self._count = self._count + 1
	self._items[self._count] = item
	return item
end

function Registry:Connect(signal, callback)
	if not signal then
		return nil
	end
	return self:Add(signal:Connect(callback))
end

function Registry:Destroy()
	for index = self._count, 1, -1 do
		local item = self._items[index]
		self._items[index] = nil

		if typeof(item) == "RBXScriptConnection" then
			if item.Connected then
				item:Disconnect()
			end
		elseif typeof(item) == "Instance" then
			item:Destroy()
		elseif type(item) == "function" then
			pcall(item)
		end
	end
	self._count = 0
end

function Registry:Count()
	return self._count
end

return Registry
end

__M[11] = function() --[[ Elements/Button ]]
--!nocheck
--[[
    Button · 按钮（整行）
    和 Card 不同：它自己就是一行，文字居中。
]]

local Creator = __require(7)
local Motion = __require(9)
local Theme = __require(15)
local Tokens = __require(16)

return function(parent, config, registry)
	local button = { Type = "Button" }

	local frame = Creator.New("TextButton", {
		Name = "Button",
		Size = UDim2.new(1, 0, 0, Tokens.RowHeight),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = config.Text or "Button",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		Parent = parent,
	})
	button.Frame = frame

	Creator.Corner(frame, Tokens.Radius)
	Creator.Stroke(frame, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	if registry then
		registry:Connect(frame.MouseEnter, function()
			Motion.To(frame, {
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = 0.4,
			}, Tokens.AnimFast)
		end)
		registry:Connect(frame.MouseLeave, function()
			Motion.To(frame, {
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
			}, Tokens.AnimFast)
		end)
		registry:Connect(frame.MouseButton1Click, function()
			if type(config.Callback) == "function" then
				config.Callback()
			end
		end)
	end

	function button:Destroy()
		frame:Destroy()
	end

	return button
end
end

__M[12] = function() --[[ Elements/Dropdown ]]
--!nocheck
--[[
    Dropdown · 下拉框（虚拟列表 + 搜索 + 单选/多选）

    为什么它值得单独写：
      1. 面板挂在 Window.Overlay 上，不在 ScrollingFrame 里，所以不会被裁剪；
      2. 1000 个选项只创建 12 个行实例（滚动时复用），手机也不卡；
      3. 搜索用纯文本匹配（string.find 的 plain 模式），输入 % ( [ 不会崩。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(7)
local Motion = __require(9)
local Theme = __require(15)
local Tokens = __require(16)

local ROW_HEIGHT = 26
local MAX_PANEL_HEIGHT = 260
local OVERSCAN = 2
local MIN_PANEL_WIDTH = 180

return function(card, config)
	local window = card.Window
	local registry = card.Registry
	local library = card.Library

	local multi = config.Multi == true
	local searchable = config.Searchable == true

	local displayer = config.Displayer or function(value)
		local kind = typeof(value)
		if kind == "Instance" then
			return value.Name
		end
		if kind == "EnumItem" then
			return value.Name
		end
		if kind == "string" then
			return value
		end
		return tostring(value)
	end

	-- ===== 数据 =====
	local items = {}
	do
		local values = config.Values or {}
		if #values > 0 then
			for index = 1, #values do
				items[index] = { value = values[index], text = displayer(values[index]) }
			end
		else
			for _, value in pairs(values) do
				items[#items + 1] = { value = value, text = displayer(value) }
			end
		end
	end

	local selected
	if multi then
		selected = {}
		local defaults = config.Default
		if type(defaults) == "table" then
			for key, value in pairs(defaults) do
				if type(key) == "number" then
					selected[value] = true -- 数组写法 { "a", "b" }
				elseif value then
					selected[key] = true -- 映射写法 { a = true }
				end
			end
		end
	else
		selected = config.Default
	end

	local function isSelected(value)
		if multi then
			return selected[value] == true
		end
		return selected == value
	end

	-- ===== 触发器（右侧那个显示当前值的小框）=====
	local trigger = Creator.New("TextButton", {
		Name = "Trigger",
		Size = UDim2.fromOffset(160, 22),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1,
		Visible = true,
		Parent = card.Slot,
	})
	Creator.Corner(trigger, Tokens.Radius)
	Creator.Stroke(trigger, Theme.Border, Theme.BorderTransparency)

	local triggerLabel = Creator.New("TextLabel", {
		Name = "Value",
		Text = "--",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -22, 1, 0),
		Parent = trigger,
	})

	local chevron = Creator.New("TextLabel", {
		Text = "v",
		FontFace = Creator.Font(),
		TextSize = 10,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(12, 12),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		ZIndex = 2,
		Parent = trigger,
	})

	-- ===== 面板（第一次打开时才创建）=====
	local panel, panelStroke
	local searchBox, scroll, canvas
	local rows = {}
	local filtered = {}
	local searchText = ""
	local startIndex = 1
	local opened = false
	local visibleRowCount = math.ceil(MAX_PANEL_HEIGHT / ROW_HEIGHT) + OVERSCAN

	local dropdown = {
		Type = "Dropdown",
		Opened = false,
		Multi = multi,
		Rows = rows,
	}

	-- ===== 过滤 =====
	local function refilter()
		filtered = {}
		if searchText == "" then
			for index = 1, #items do
				filtered[index] = items[index]
			end
			return
		end
		local needle = string.lower(searchText)
		for index = 1, #items do
			local item = items[index]
			if string.find(string.lower(item.text), needle, 1, true) then
				filtered[#filtered + 1] = item
			end
		end
	end

	-- ===== 行渲染（只画可见的那十几行）=====
	local function paintRows()
		for index = 1, #rows do
			rows[index].Frame.Visible = false
			rows[index].Item = nil
		end

		local total = #filtered
		if total == 0 then
			return
		end

		local first = math.clamp(startIndex, 1, total)
		for index = 1, #rows do
			local dataIndex = first + index - 1
			local item = filtered[dataIndex]
			if not item then
				break
			end

			local row = rows[index]
			row.Item = item
			row.Frame.Visible = true
			row.Frame.Position = UDim2.fromOffset(0, (dataIndex - 1) * ROW_HEIGHT)
			row.Label.Text = item.text

			local selectedNow = isSelected(item.value)
			row.Bar.Visible = selectedNow
			row.Dot.Visible = multi and selectedNow
			row.Frame.BackgroundTransparency = selectedNow and Theme.RowSelectedTransparency or 1
		end
	end

	local function updateCanvas()
		local height = math.max(#filtered * ROW_HEIGHT, 1)
		canvas.Size = UDim2.fromOffset(0, height)
		scroll.CanvasSize = UDim2.fromOffset(0, height)
	end

	-- ===== 面板几何 =====
	local function updateGeometry()
		if not panel then
			return
		end

		local root = window.Root
		local rootPosition = root.AbsolutePosition
		local rootSize = root.AbsoluteSize
		local triggerPosition = trigger.AbsolutePosition
		local triggerSize = trigger.AbsoluteSize

		local availableWidth = math.max(rootSize.X - 8, MIN_PANEL_WIDTH)
		local width = math.clamp(math.max(triggerSize.X, MIN_PANEL_WIDTH), MIN_PANEL_WIDTH, availableWidth)

		local listHeight = math.min(#filtered * ROW_HEIGHT, MAX_PANEL_HEIGHT)
		local searchHeight = searchable and 30 or 0
		local height = listHeight + searchHeight + 8

		local x = math.clamp(triggerPosition.X - rootPosition.X, 0, math.max(rootSize.X - width, 0))
		local y = (triggerPosition.Y - rootPosition.Y) + triggerSize.Y + 2

		-- 下面放不下就翻到上面
		if y + height > rootSize.Y - 4 then
			y = (triggerPosition.Y - rootPosition.Y) - height - 2
		end
		if y < 0 then
			y = 0
		end

		panel.Size = UDim2.fromOffset(width, height)
		panel.Position = UDim2.fromOffset(x, y)

		local innerHeight = math.max(height - searchHeight - 8, ROW_HEIGHT)
		scroll.Size = UDim2.new(1, -8, 0, innerHeight)
		updateCanvas()
	end

	-- ===== 选中逻辑 =====
	local function syncOption()
		if config.Name and library then
			if multi then
				library.Options[config.Name] = selected
			else
				library.Options[config.Name] = selected
			end
		end
	end

	local function fireChanged()
		if type(config.Callback) == "function" then
			if multi then
				config.Callback(selected)
			else
				config.Callback(selected)
			end
		end
		if dropdown.Changed then
			if multi then
				dropdown.Changed(selected)
			else
				dropdown.Changed(selected)
			end
		end
	end

	local function updateDisplay()
		if multi then
			local names = {}
			local count = 0
			for index = 1, #items do
				if selected[items[index].value] then
					count = count + 1
					if count <= 2 then
						names[#names + 1] = items[index].text
					end
				end
			end
			if count == 0 then
				triggerLabel.Text = "--"
			elseif count <= 2 then
				triggerLabel.Text = table.concat(names, ", ")
			else
				triggerLabel.Text = count .. " selected"
			end
			return
		end

		if selected == nil then
			triggerLabel.Text = "--"
			return
		end
		for index = 1, #items do
			if items[index].value == selected then
				triggerLabel.Text = items[index].text
				return
			end
		end
		triggerLabel.Text = displayer(selected)
	end

	local function selectValue(value)
		if multi then
			selected[value] = (not selected[value]) or nil
		else
			if selected == value and config.AllowNull then
				selected = nil
			else
				selected = value
			end
		end

		updateDisplay()
		paintRows()
		syncOption()
		fireChanged()

		if not multi and not config.KeepOpen then
			dropdown:Close()
		end
	end

	-- ===== 创建面板 =====
	local function buildPanel()
		if panel then
			return
		end

		panel = Creator.New("Frame", {
			Name = "DropdownPanel",
			Size = UDim2.fromOffset(MIN_PANEL_WIDTH, 100),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Visible = false,
			ZIndex = 21,
			Parent = window.Overlay,
		})
		Creator.Corner(panel, Tokens.Radius)
		panelStroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)

		if searchable then
			searchBox = Creator.New("TextBox", {
				Name = "Search",
				Size = UDim2.new(1, -8, 0, 22),
				Position = UDim2.fromOffset(4, 4),
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = 0.5,
				BorderSizePixel = 0,
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				PlaceholderText = "搜索…",
				PlaceholderColor3 = Theme.TextMuted,
				ClearTextOnFocus = false,
				Text = "",
				ZIndex = 22,
				Parent = panel,
			})
			Creator.Stroke(searchBox, Theme.Border, Theme.BorderTransparency)

			registry:Connect(searchBox:GetPropertyChangedSignal("Text"), function()
				searchText = searchBox.Text or ""
				refilter()
				startIndex = 1
				if scroll then
					scroll.CanvasPosition = Vector2.new(0, 0)
				end
				paintRows()
				updateGeometry()
			end)
		end

		scroll = Creator.New("ScrollingFrame", {
			Name = "List",
			Size = UDim2.new(1, -8, 0, 100),
			Position = UDim2.fromOffset(4, searchable and 30 or 4),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(0, 0),
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = Tokens.Scrollbar,
			ScrollBarImageColor3 = Theme.Scrollbar,
			ScrollBarImageTransparency = Theme.ScrollbarTransparency,
			ZIndex = 22,
			Parent = panel,
		})

		canvas = Creator.New("Frame", {
			Name = "Canvas",
			Size = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			ZIndex = 22,
			Parent = scroll,
		})

		rows = {}
		for index = 1, visibleRowCount do
			local rowFrame = Creator.New("TextButton", {
				Name = "Row" .. index,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				Visible = false,
				ZIndex = 23,
				Parent = canvas,
			})

			local bar = Creator.New("Frame", {
				Name = "Bar",
				Size = UDim2.fromOffset(3, ROW_HEIGHT - 8),
				Position = UDim2.fromOffset(0, 4),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = Theme.AccentTransparency,
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = 24,
				Parent = rowFrame,
			})

			local label = Creator.New("TextLabel", {
				Name = "Label",
				Text = "",
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				TextTransparency = Theme.TextTransparency,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(8, 0),
				Size = UDim2.new(1, -26, 1, 0),
				ZIndex = 24,
				Parent = rowFrame,
			})

			local dot = Creator.New("Frame", {
				Name = "Dot",
				Size = UDim2.fromOffset(6, 6),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = Theme.AccentTransparency,
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = 24,
				Parent = rowFrame,
			})

			local row = { Frame = rowFrame, Bar = bar, Label = label, Dot = dot, Item = nil }
			rows[index] = row

			registry:Connect(rowFrame.MouseEnter, function()
				if row.Item then
					Motion.To(rowFrame, { BackgroundTransparency = Theme.RowHoverTransparency }, Tokens.AnimFast)
				end
			end)

			registry:Connect(rowFrame.MouseLeave, function()
				if row.Item then
					local selectedNow = isSelected(row.Item.value)
					Motion.To(rowFrame, {
						BackgroundTransparency = selectedNow and Theme.RowSelectedTransparency or 1,
					}, Tokens.AnimFast)
				end
			end)

			registry:Connect(rowFrame.MouseButton1Click, function()
				if row.Item then
					selectValue(row.Item.value)
				end
			end)
		end

		dropdown.Rows = rows

		registry:Connect(scroll:GetPropertyChangedSignal("CanvasPosition"), function()
			local offset = math.floor(scroll.CanvasPosition.Y / ROW_HEIGHT)
			startIndex = offset + 1
			paintRows()
		end)
	end

	-- ===== 打开 / 关闭 =====
	function dropdown:Open()
		if opened then
			return
		end
		if window._activeDropdown and window._activeDropdown ~= dropdown then
			window._activeDropdown:Close()
		end

		buildPanel()
		opened = true
		dropdown.Opened = true
		window._activeDropdown = dropdown

		if searchable and searchBox then
			searchBox.Text = ""
			searchText = ""
		end
		refilter()
		startIndex = 1
		if scroll then
			scroll.CanvasPosition = Vector2.new(0, 0)
		end
		paintRows()
		updateCanvas()
		panel.Visible = true
		updateGeometry()

		chevron.Text = "^"

		if searchable and searchBox then
			pcall(function()
				searchBox:CaptureFocus()
			end)
		end
	end

	function dropdown:Close()
		if not opened then
			return
		end
		opened = false
		dropdown.Opened = false
		if panel then
			panel.Visible = false
		end
		if searchable and searchBox then
			pcall(function()
				searchBox:ReleaseFocus()
			end)
		end
		if window._activeDropdown == dropdown then
			window._activeDropdown = nil
		end
		chevron.Text = "v"
	end

	function dropdown:SetValue(value)
		if multi then
			local nextSet = {}
			if type(value) == "table" then
				for key, flag in pairs(value) do
					if type(key) == "number" then
						nextSet[flag] = true
					elseif flag then
						nextSet[key] = true
					end
				end
			end
			selected = nextSet
		else
			selected = value
		end
		updateDisplay()
		paintRows()
		syncOption()
	end

	function dropdown:GetValue()
		if multi then
			local copy = {}
			for value in pairs(selected) do
				copy[value] = true
			end
			return copy
		end
		return selected
	end

	function dropdown:SetValues(values)
		items = {}
		if #values > 0 then
			for index = 1, #values do
				items[index] = { value = values[index], text = displayer(values[index]) }
			end
		else
			for _, value in pairs(values) do
				items[#items + 1] = { value = value, text = displayer(value) }
			end
		end
		refilter()
		updateDisplay()
		if opened then
			startIndex = 1
			paintRows()
			updateGeometry()
		end
	end

	function dropdown:OnChanged(callback)
		dropdown.Changed = callback
	end

	function dropdown:Destroy()
		dropdown:Close()
		if panel then
			panel:Destroy()
			panel = nil
		end
		card.Frame:Destroy()
	end

	-- ===== 事件 =====
	registry:Connect(trigger.MouseButton1Click, function()
		if opened then
			dropdown:Close()
		else
			dropdown:Open()
		end
	end)

	registry:Connect(trigger.MouseEnter, function()
		Motion.To(trigger, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.6 }, Tokens.AnimFast)
	end)

	registry:Connect(trigger.MouseLeave, function()
		Motion.To(trigger, {
			BackgroundColor3 = Theme.AccentDim,
			BackgroundTransparency = Theme.AccentDimTransparency,
		}, Tokens.AnimFast)
	end)

	registry:Connect(trigger:GetPropertyChangedSignal("AbsolutePosition"), function()
		if opened then
			updateGeometry()
		end
	end)

	registry:Connect(window.Root:GetPropertyChangedSignal("Position"), function()
		if opened then
			updateGeometry()
		end
	end)

	-- 点面板/触发器外面就关
	registry:Connect(UserInputService.InputBegan, function(input)
		if not opened then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local function inside(object)
			if not object.Visible then
				return false
			end
			local position = object.AbsolutePosition
			local size = object.AbsoluteSize
			return input.Position.X >= position.X
				and input.Position.X <= position.X + size.X
				and input.Position.Y >= position.Y
				and input.Position.Y <= position.Y + size.Y
		end

		if inside(panel) or inside(trigger) then
			return
		end
		dropdown:Close()
	end)

	-- 初始化
	refilter()
	updateDisplay()
	syncOption()

	return dropdown
end
end

__M[13] = function() --[[ Elements/Slider ]]
--!nocheck
--[[
    Slider · 滑块
    右侧 110×4 轨道 + 数值标签；在轨道上按下/拖动改值。
    Rounding = 小数位数（0 = 整数）
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(7)
local Theme = __require(15)
local Tokens = __require(16)

return function(card, config)
	local minValue = tonumber(config.Min) or 0
	local maxValue = tonumber(config.Max) or 100
	local rounding = tonumber(config.Rounding) or 0
	local value = math.clamp(tonumber(config.Default) or minValue, minValue, maxValue)
	local onChange = nil
	local dragging = false
	local slider = { Type = "Slider", Value = value }

	local label = Creator.New("TextLabel", {
		Name = "Value",
		Text = tostring(value),
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		TextXAlignment = Enum.TextXAlignment.Right,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		LayoutOrder = 1,
		Parent = card.Slot,
	})

	local rail = Creator.New("Frame", {
		Name = "Rail",
		Size = UDim2.fromOffset(110, 4),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		Parent = card.Slot,
	})

	local fill = Creator.New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = Theme.AccentTransparency,
		BorderSizePixel = 0,
		Parent = rail,
	})

	local knob = Creator.New("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(8, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = Theme.AccentTransparency,
		BorderSizePixel = 0,
		Parent = rail,
	})
	Creator.Corner(knob, Tokens.Radius)

	local function formatValue(number)
		if rounding <= 0 then
			return tostring(math.floor(number + 0.5))
		end
		local multiplier = 10 ^ rounding
		return tostring(math.floor(number * multiplier + 0.5) / multiplier)
	end

	local function render()
		local ratio = 0
		if maxValue ~= minValue then
			ratio = (value - minValue) / (maxValue - minValue)
		end
		fill.Size = UDim2.fromScale(ratio, 1)
		knob.Position = UDim2.fromScale(ratio, 0.5)
		label.Text = formatValue(value)
	end

	local function setValue(nextValue, silent)
		if rounding > 0 then
			local multiplier = 10 ^ rounding
			nextValue = math.floor(nextValue * multiplier + 0.5) / multiplier
		else
			nextValue = math.floor(nextValue + 0.5)
		end

		value = math.clamp(nextValue, minValue, maxValue)
		slider.Value = value
		render()

		if config.Name and card.Library then
			card.Library.Options[config.Name] = value
		end

		if not silent then
			if type(config.Callback) == "function" then
				config.Callback(value)
			end
			if onChange then
				onChange(value)
			end
		end
	end

	local function updateFromX(x)
		local absolute = rail.AbsolutePosition
		local width = rail.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local ratio = math.clamp((x - absolute.X) / width, 0, 1)
		setValue(minValue + (maxValue - minValue) * ratio, false)
	end

	card.Registry:Connect(rail.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			updateFromX(input.Position.X)
		end
	end)

	card.Registry:Connect(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		updateFromX(input.Position.X)
	end)

	card.Registry:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)

	function slider:SetValue(nextValue)
		setValue(tonumber(nextValue) or value, true)
	end

	function slider:GetValue()
		return value
	end

	function slider:OnChanged(callback)
		onChange = callback
	end

	function slider:Destroy()
		card.Frame:Destroy()
	end

	render()
	if config.Name and card.Library then
		card.Library.Options[config.Name] = value
	end

	return slider
end
end

__M[14] = function() --[[ Elements/Toggle ]]
--!nocheck
--[[
    Toggle · 开关
    30×14 的直角轨道 + 12×12 的方块滑块
    值会写进 Library.Options[Name]，方便别处直接读
]]

local Creator = __require(7)
local Motion = __require(9)
local Theme = __require(15)
local Tokens = __require(16)

return function(card, config)
	local toggle = { Type = "Toggle", Value = config.Default == true }
	local onChange = nil

	local track = Creator.New("Frame", {
		Name = "Track",
		Size = UDim2.fromOffset(30, 14),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		Parent = card.Slot,
	})
	Creator.Corner(track, Tokens.Radius)
	local stroke = Creator.Stroke(track, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	local knob = Creator.New("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(12, 12),
		Position = UDim2.fromOffset(1, 1),
		BackgroundColor3 = Theme.Text,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Parent = track,
	})
	Creator.Corner(knob, Tokens.Radius)

	local function render(animate)
		local trackProps
		if toggle.Value then
			trackProps = {
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = Theme.AccentTransparency,
			}
		else
			trackProps = {
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
			}
		end

		local knobProps = {
			Position = UDim2.fromOffset(toggle.Value and 17 or 1, 1),
			BackgroundTransparency = toggle.Value and 0 or 0.4,
		}

		if animate then
			Motion.To(track, trackProps, Tokens.AnimFast)
			Motion.To(knob, knobProps, Tokens.AnimFast)
		else
			Motion.Set(track, trackProps)
			Motion.Set(knob, knobProps)
		end

		Motion.Set(stroke, { Color = toggle.Value and Theme.Accent or Theme.Border })
	end

	local function setValue(value, silent)
		toggle.Value = value == true
		render(true)

		if config.Name and card.Library then
			card.Library.Options[config.Name] = toggle.Value
		end

		if not silent then
			if type(config.Callback) == "function" then
				config.Callback(toggle.Value)
			end
			if onChange then
				onChange(toggle.Value)
			end
		end
	end

	card.Registry:Connect(card.Frame.MouseButton1Click, function()
		setValue(not toggle.Value, false)
	end)

	function toggle:SetValue(value)
		setValue(value, true)
	end

	function toggle:GetValue()
		return toggle.Value
	end

	function toggle:OnChanged(callback)
		onChange = callback
	end

	function toggle:Destroy()
		card.Frame:Destroy()
	end

	render(false)
	if config.Name and card.Library then
		card.Library.Options[config.Name] = toggle.Value
	end

	return toggle
end
end

__M[15] = function() --[[ Theme ]]
--!nocheck
--[[
    Theme · 全部颜色都在这里（唯一需要改色的地方）

    来自 Iris 的 ImGui 深色配色（MIT，作者 Michael-48 / SirMallard），
    数值含义：
      xxx             颜色
      xxxTransparency 透明度（0 = 不透明，1 = 全透明）

    想换配色只要改下面 6 个关键值就够了：
      Bg       窗口底色
      Accent   强调色（开关打开、滑块、选中项）
      Text     主文字
      TextMuted 次要文字
      Border   边框
      TabActive 选中 Tab 的底色
]]

return {
	-- 窗口
	Bg = Color3.fromRGB(15, 15, 15),
	BgTransparency = 0.06,
	Border = Color3.fromRGB(110, 110, 125),
	BorderTransparency = 0.5,

	-- 标题栏（聚焦时整条变色，这是"专业感"的来源）
	TitleBg = Color3.fromRGB(10, 10, 10),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(41, 74, 122),
	TitleBgActiveTransparency = 0,

	-- 浮层（下拉面板、以后的 tooltip）
	Panel = Color3.fromRGB(26, 26, 26),
	PanelTransparency = 0.02,

	-- 文字
	Text = Color3.fromRGB(255, 255, 255),
	TextTransparency = 0,
	TextMuted = Color3.fromRGB(128, 128, 128),
	TextMutedTransparency = 0,

	-- 强调色
	Accent = Color3.fromRGB(66, 150, 250),
	AccentTransparency = 0,
	AccentDim = Color3.fromRGB(41, 74, 122),
	AccentDimTransparency = 0.46,

	-- 行 hover / 按下
	RowHover = Color3.fromRGB(66, 150, 250),
	RowHoverTransparency = 0.8,
	RowPressTransparency = 0.6,
	RowSelectedTransparency = 0.7,

	-- Tab
	Tab = Color3.fromRGB(46, 89, 148),
	TabTransparency = 0.14,
	TabActive = Color3.fromRGB(51, 105, 173),
	TabActiveTransparency = 0,
	TabHoverTransparency = 0.8,

	-- 分隔线 / 滚动条
	Separator = Color3.fromRGB(110, 110, 128),
	SeparatorTransparency = 0.5,
	Scrollbar = Color3.fromRGB(79, 79, 79),
	ScrollbarTransparency = 0,
}
end

__M[16] = function() --[[ Tokens ]]
--!nocheck
--[[
    Tokens · 尺寸与动效常量（跟颜色无关，改风格改这里）
    A 风格（Iris 工具风）的关键：0 圆角、1px 描边、等宽字体、高密度
]]

return {
	-- 字体：Code = 等宽，这是 A 风格气质的来源
	-- 可选：Code / RobotoMono / Gotham / BuilderSans
	Font = "Code",
	FontSize = 13,
	FontSizeSmall = 11,

	-- 尺寸（ImGui 默认节奏）
	Radius = 0, -- A 风格 = 0；想变圆润改成 4 或 8
	Border = 1,
	TitleHeight = 26,
	TabHeight = 28,
	RowHeight = 30,
	Padding = 8,
	Gap = 4,
	Scrollbar = 3,

	-- 动效（秒）
	Anim = 0.14,
	AnimFast = 0.08,
}
end

__M[17] = function() --[[ Version ]]
--!nocheck
-- 唯一版本号来源：改这里，打包器会自动写进产物头部
return "0.2.0"
end

return __require(1)
