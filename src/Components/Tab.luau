--!nocheck
--[[
    Tab · 一个标签页
    由「上方按钮」+「下方容器」两部分组成，容器里放 Section。
]]

local Creator = require("../Core/Creator")
local Device = require("../Core/Device")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")
local Section = require("./Section")

local Tab = {}
Tab.__index = Tab

function Tab.new(window, config)
	local self = setmetatable({}, Tab)
	self.Window = window
	self.Name = config.Name or "Tab"
	self.Selected = false
	self.Tooltip = config.Tooltip

	self.TabButton = Creator.New("TextButton", {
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

	window._reg:Connect(self.TabButton.MouseButton1Click, function()
		window:SelectTab(self)
	end)

	window._reg:Connect(self.TabButton.MouseEnter, function()
		if window.CurrentTab ~= self then
			Motion.To(self.TabButton, { BackgroundTransparency = Theme.TabHoverTransparency }, Tokens.AnimFast)
		end
	end)

	window._reg:Connect(self.TabButton.MouseLeave, function()
		if window.CurrentTab ~= self then
			Motion.To(self.TabButton, { BackgroundTransparency = Theme.TabTransparency }, Tokens.AnimFast)
		end
	end)

	if config.Tooltip then
		local Tooltip = require("./Tooltip")
		local detach = Tooltip.Attach(window, self.TabButton, config.Tooltip)
		if detach then
			window._reg:Add(detach)
		end
	end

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
		self.TabButton.TextColor3 = Theme.Text
		self.TabButton.BackgroundColor3 = Theme.TabActive
		self.TabButton.BackgroundTransparency = Theme.TabActiveTransparency
		self.Container.Visible = true
	else
		self.TabButton.TextColor3 = Theme.TextMuted
		self.TabButton.BackgroundColor3 = Theme.Tab
		self.TabButton.BackgroundTransparency = Theme.TabTransparency
		self.Container.Visible = false
	end
end

function Tab:Section(title)
	return Section.new(self, title)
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

return Tab
