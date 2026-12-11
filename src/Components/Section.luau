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
