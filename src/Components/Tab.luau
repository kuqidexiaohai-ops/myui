--!nocheck
--[[
    Tab · 侧边栏标签页（竖排）
    按钮：占满侧栏宽度、左对齐、选中时左侧有一根强调色竖条
    容器：右侧内容区里的一个 Frame，只在选中时可见
]]

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")
local Section = require("./Section")

local UserInputService = game:GetService("UserInputService")

local Tab = {}
Tab.__index = Tab

function Tab.new(window, config)
	local self = setmetatable({}, Tab)
	self.Window = window
	self.Name = config.Name or "Tab"
	self.Selected = false

	self.TabButton = Creator.New("TextButton", {
		Name = self.Name,
		Text = self.Name,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundColor3 = Theme.TabActive,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 30),
		Parent = window.TabBar,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 14),
			PaddingRight = UDim.new(0, 6),
		}),
	})

	-- 选中时靠背景色区分，不再画额外的竖条
	self.Container = Creator.New("Frame", {
		Name = self.Name .. "Content",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
		Parent = window.Content,
	})
	Creator.List(self.Container, Tokens.Gap)

	self._lazy = {}
	self._lazyBuilt = false

	-- 点击选择 + 拖拽排序（拖动超过 6px 才触发，避免误排序）
	local dragging = false
	local moved = false
	local startY = 0

	window._reg:Connect(self.TabButton.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			moved = false
			startY = input.Position.Y
		end
	end)

	window._reg:Connect(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		if math.abs(input.Position.Y - startY) > 6 then
			moved = true
		end
		if not moved then
			return
		end

		local count = 0
		for _, other in ipairs(window._tabs) do
			if other ~= self then
				local position = other.TabButton.AbsolutePosition
				local size = other.TabButton.AbsoluteSize
				if input.Position.Y > position.Y + size.Y / 2 then
					count = count + 1
				end
			end
		end

		window:MoveTab(self, count + 1)
	end)

	window._reg:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)

	window._reg:Connect(self.TabButton.MouseButton1Click, function()
		if moved then
			moved = false
			return
		end
		window:SelectTab(self)
	end)

	window._reg:Connect(self.TabButton.MouseEnter, function()
		if window.CurrentTab ~= self then
			Motion.To(self.TabButton, { BackgroundColor3 = Theme.TabHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
		end
	end)

	window._reg:Connect(self.TabButton.MouseLeave, function()
		if window.CurrentTab ~= self then
			Motion.To(self.TabButton, { BackgroundTransparency = 1 }, Tokens.AnimFast)
		end
	end)

	window._reg:Add(window:OnTheme(function()
		self:SetSelected(self.Selected, true)
	end))

	self:SetSelected(false)
	return self
end

function Tab:SetSelected(selected, force)
	if self.Selected == selected and not force then
		return
	end
	self.Selected = selected

	if selected then
		self:_buildLazy()
		self.TabButton.TextColor3 = Theme.Text
		self.TabButton.BackgroundColor3 = Theme.TabActive
		self.TabButton.BackgroundTransparency = Theme.TabActiveTransparency
		self.Container.Visible = true
	else
		self.TabButton.TextColor3 = Theme.TextMuted
		self.TabButton.BackgroundColor3 = Theme.TabActive
		self.TabButton.BackgroundTransparency = 1
		self.Container.Visible = false
	end
end

function Tab:Section(title)
	return Section.new(self, title)
end

-- 懒加载分组：第一次切到这个 Tab 时才创建里面的控件
-- 用法：tab:LazySection("Aimbot", function(sec) sec:Toggle{...} end)
function Tab:LazySection(title, builder)
	local record = {
		Title = title,
		Builder = builder,
		Built = false,
	}
	table.insert(self._lazy, record)
	return record
end

function Tab:_buildLazy()
	if self._lazyBuilt then
		return
	end
	self._lazyBuilt = true

	for _, record in ipairs(self._lazy) do
		if not record.Built then
			record.Built = true
			local section = Section.new(self, record.Title)
			if type(record.Builder) == "function" then
				require("../Core/Safe").Call(record.Builder, section)
			end
		end
	end
end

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

function Tab:Input(config)
	return self:_flat():Input(config)
end

function Tab:Keybind(config)
	return self:_flat():Keybind(config)
end

function Tab:Colorpicker(config)
	return self:_flat():Colorpicker(config)
end

function Tab:Button(config)
	return self:_flat():Button(config)
end

function Tab:Paragraph(config)
	return self:_flat():Paragraph(config)
end

function Tab:Divider()
	return self:_flat():Divider()
end

function Tab:Image(config)
	return self:_flat():Image(config)
end

function Tab:Table(config)
	return self:_flat():Table(config)
end

function Tab:Tree(config)
	return self:_flat():Tree(config)
end

function Tab:Plot(config)
	return self:_flat():Plot(config)
end

function Tab:Drag(config)
	return self:_flat():Drag(config)
end

function Tab:Vector2(config)
	return self:_flat():Vector2(config)
end

function Tab:Vector3(config)
	return self:_flat():Vector3(config)
end

function Tab:Radio(config)
	return self:_flat():Radio(config)
end

function Tab:ProgressBar(config)
	return self:_flat():ProgressBar(config)
end

function Tab:SeparatorText(config)
	return self:_flat():SeparatorText(config)
end

function Tab:SmallButton(config)
	return self:_flat():SmallButton(config)
end

function Tab:ImageButton(config)
	return self:_flat():ImageButton(config)
end

function Tab:Selectable(config)
	return self:_flat():Selectable(config)
end

function Tab:Histogram(config)
	return self:_flat():Histogram(config)
end

function Tab:Indent(amount)
	return self:_flat():Indent(amount)
end

function Tab:Row(config)
	return self:_flat():Row(config)
end

--[[
    设置菜单这种「一个下拉切几页」的布局：
        local pages = Tab:Pages { Text = "设置页面", Values = { "主题", "配置" } }
        pages["主题"]:Section("主题")      -- 每个页面就像一个 Tab，可以建 Section
        pages["配置"]:Section("配置")
]]
function Tab:Pages(config)
	config = config or {}
	local values = config.Values or {}

	local switcher = self:Dropdown {
		Text = config.Text or "页面",
		Values = values,
		Default = config.Default or values[1],
	}

	local pages = {}
	for _, name in ipairs(values) do
		local page = { Tab = self, Name = name, Window = self.Window }
		page.Frame = Creator.New("Frame", {
			Name = "Page_" .. tostring(name),
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Visible = false,
			Parent = self.Container,
		})
		Creator.List(page.Frame, Tokens.Gap)

		function page:Section(title)
			return Section.new(self.Tab, title, page.Frame)
		end

		pages[name] = page
	end

	local function show(selected)
		for name, page in pairs(pages) do
			page.Frame.Visible = (name == selected)
		end
	end

	switcher:OnChanged(show)
	show(switcher:GetValue() or config.Default or values[1])

	return pages, switcher
end

return Tab
