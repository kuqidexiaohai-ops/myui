--!nocheck
--[[
    Radio · 单选（分段控件）

    Section:Radio {
        Text = "模式",
        Name = "aim.mode",
        Options = { "最近", "头部", "随机" },   -- 或者 { { Text = "最近", Value = 1 }, ... }
        Default = "最近",
    }

    行风格：左边标题，右边一排小按钮，选中的那个用强调色。
]]

local Creator = require("../Core/Creator")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local function normalizeOptions(options)
	local list = {}
	for index, option in ipairs(options or {}) do
		if type(option) == "table" then
			list[index] = {
				Text = tostring(option.Text or option[1] or index),
				Value = option.Value,
			}
			if list[index].Value == nil then
				list[index].Value = option.Text or option[1] or index
			end
		else
			list[index] = { Text = tostring(option), Value = option }
		end
	end
	return list
end

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()
	local options = normalizeOptions(config.Options)

	local holder = Creator.New("Frame", {
		Name = "Radio",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = card.Slot,
	}, {
		Creator.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local buttons = {}
	local element = { Type = "Radio", Value = nil }

	local function render()
		local current = state:Get(key)
		for index, option in ipairs(options) do
			local button = buttons[index]
			if button then
				local selected = current == option.Value
				button.BackgroundColor3 = selected and Theme.Accent or Theme.AccentDim
				button.BackgroundTransparency = selected and Theme.AccentTransparency or 0.55
				button.TextColor3 = Theme.Text
				button.TextTransparency = selected and 0 or 0.25
			end
		end
		element.Value = current
	end

	for index, option in ipairs(options) do
		local button = Creator.New("TextButton", {
			Name = "Option" .. index,
			Size = UDim2.new(0, 0, 0, 20),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Theme.AccentDim,
			BackgroundTransparency = Theme.AccentDimTransparency,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = option.Text,
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.Text,
			TextTransparency = 0.25,
			LayoutOrder = index,
			Parent = holder,
		}, {
			Creator.New("UIPadding", {
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
			}),
		})
		Creator.Corner(button, Tokens.Radius)
		buttons[index] = button

		card.Registry:Connect(button.MouseButton1Click, function()
			state:Set(key, option.Value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, option.Value)
			end
		end)
	end

	state:Define(key, {
		Default = config.Default or (options[1] and options[1].Value),
		Save = config.Name ~= nil,
		Normalize = function(value)
			return value
		end,
		Setter = function()
			render()
		end,
	})

	card.Registry:Add(card.Window:OnTheme(function()
		render()
	end))

	function element:SetValue(value)
		state:Set(key, value, true)
	end

	function element:GetValue()
		return state:Get(key)
	end

	function element:OnChanged(callback)
		return state:On(key, callback)
	end

	function element:GetKey()
		return key
	end

	function element:Destroy()
		card.Frame:Destroy()
	end

	return element
end
