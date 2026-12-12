--!nocheck
--[[
    Section · 分组（一个标题 + 一串 Card）
    用法：
        local sec = tab:Section("Aimbot")
        sec:Toggle{ Text = "Enabled" }
]]

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local Section = {}
Section.__index = Section

local sectionOrder = 0

function Section.new(tab, title)
	local self = setmetatable({}, Section)
	sectionOrder = sectionOrder + 1
	self.Tab = tab
	self.Title = title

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
		self.Header = Creator.New("TextLabel", {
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

	tab.Window._reg:Add(tab.Window:OnTheme(function()
		if self.Header then
			self.Header.TextColor3 = Theme.TextMuted
			self.Header.TextTransparency = Theme.TextMutedTransparency
		end
	end))

	return self
end

-- 把控件登记进窗口的搜索索引
function Section:_index(config, frame)
	local window = self.Tab.Window
	if not window or not window.RegisterSearchable or not frame then
		return
	end
	window:RegisterSearchable {
		Text = tostring(config.Text or config.Name or ""),
		Frame = frame,
		Tab = self.Tab,
		Section = (type(self.Title) == "string" and self.Title ~= "") and self.Title or nil,
	}
end

function Section:Card(config)
	local Card = require("./Card")
	return Card(self.Body, config, self.Tab.Window._reg, self.Tab.Window.Library, self.Tab.Window)
end

function Section:Toggle(config)
	local card = self:Card(config)
	local element = require("../Elements/Toggle")(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Slider(config)
	local card = self:Card(config)
	local element = require("../Elements/Slider")(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Dropdown(config)
	local card = self:Card(config)
	local element = require("../Elements/Dropdown")(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Input(config)
	local card = self:Card(config)
	local element = require("../Elements/Input")(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Keybind(config)
	local card = self:Card(config)
	local element = require("../Elements/Keybind")(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Colorpicker(config)
	local card = self:Card(config)
	local element = require("../Elements/Colorpicker")(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Button(config)
	local button = require("../Elements/Button")(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, button.Frame)
	return button
end

function Section:Paragraph(config)
	local paragraph = require("../Elements/Paragraph")(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, paragraph.Frame)
	return paragraph
end

function Section:Divider()
	return require("../Elements/Divider")(self.Body, self.Tab.Window, self.Tab.Window._reg)
end

-- 可折叠分组：行内下拉，展开后里面可以继续放控件
function Section:Group(config)
	config = config or {}

	local group = setmetatable({}, Section)
	group.Tab = self.Tab
	group.Title = tostring(config.Text or "分组")
	group.Expanded = config.Expanded == true

	group.Frame = Creator.New("Frame", {
		Name = "Group",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = self.Body,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, Tokens.Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	group.Header = Creator.New("TextButton", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1,
		Parent = group.Frame,
	})
	local headerStroke = Creator.Stroke(group.Header, Theme.Border, Theme.BorderTransparency)

	-- 三角图标：点一下展开，再点收起
	local arrow = Creator.New("TextLabel", {
		Name = "Arrow",
		Text = "▶",
		FontFace = Creator.Font(),
		TextSize = 11,
		TextColor3 = Theme.TextMuted,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.fromOffset(14, 28),
		Parent = group.Header,
	})

	local label = Creator.New("TextLabel", {
		Name = "Label",
		Text = group.Title,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(26, 0),
		Size = UDim2.new(1, -32, 1, 0),
		Parent = group.Header,
	})

	group.Body = Creator.New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = group.Frame,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, Tokens.Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
		}),
	})

	function group:SetExpanded(value)
		group.Expanded = value == true
		group.Body.Visible = group.Expanded
		arrow.Text = group.Expanded and "▼" or "▶"
	end

	-- 注意：不能叫 Toggle，会和"创建一个 Toggle 控件"的 Section:Toggle 撞名
	function group:ToggleExpanded()
		group:SetExpanded(not group.Expanded)
	end

	group.Tab.Window._reg:Connect(group.Header.MouseButton1Click, function()
		group:ToggleExpanded()
	end)

	group.Tab.Window._reg:Add(group.Tab.Window:OnTheme(function()
		group.Header.BackgroundColor3 = Theme.AccentDim
		group.Header.BackgroundTransparency = Theme.AccentDimTransparency
		headerStroke.Color = Theme.Border
		label.TextColor3 = Theme.Text
		arrow.TextColor3 = Theme.TextMuted
	end))

	group:SetExpanded(group.Expanded)
	return group
end

function Section:Image(config)
	local element = require("../Elements/Image")(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

function Section:Table(config)
	local element = require("../Elements/Table")(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

function Section:Tree(config)
	local element = require("../Elements/Tree")(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

function Section:Plot(config)
	local element = require("../Elements/Plot")(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

return Section
