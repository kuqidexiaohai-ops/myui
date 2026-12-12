--!nocheck
--[[
    Slider · 滑块
    钳制/取整放在 State 的 Normalize 里，所以外部 SetValue 也一定是合法值。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()

	local minValue = tonumber(config.Min) or 0
	local maxValue = tonumber(config.Max) or 100
	local rounding = tonumber(config.Rounding) or 0
	local dragging = false

	-- 数值框：可以直接点进去输入精确值
	local valueBox = Creator.New("TextBox", {
		Name = "Value",
		Text = tostring(minValue),
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		TextXAlignment = Enum.TextXAlignment.Right,
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		LayoutOrder = 1,
		Parent = card.Slot,
	})

	local rail = Creator.New("Frame", {
		Name = "Rail",
		Size = UDim2.fromOffset(110, 4),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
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

	local slider = { Type = "Slider", Value = minValue, ValueBox = valueBox }

	local function formatValue(number)
		if rounding <= 0 then
			return tostring(math.floor(number + 0.5))
		end
		local multiplier = 10 ^ rounding
		return tostring(math.floor(number * multiplier + 0.5) / multiplier)
	end

	local function isFocused()
		local ok, focused = pcall(function()
			return valueBox:IsFocused()
		end)
		return ok and focused == true
	end

	local function render(value)
		slider.Value = value

		local ratio = 0
		if maxValue ~= minValue then
			ratio = math.clamp((value - minValue) / (maxValue - minValue), 0, 1)
		end

		fill.Size = UDim2.fromScale(ratio, 1)
		knob.Position = UDim2.fromScale(ratio, 0.5)

		-- 正在输入时不要覆盖用户打的字
		if not isFocused() then
			valueBox.Text = formatValue(value)
		end
	end

	state:Define(key, {
		Default = tonumber(config.Default) or minValue,		Save = config.Name ~= nil,
		Normalize = function(value)
			value = tonumber(value) or minValue
			if rounding > 0 then
				local multiplier = 10 ^ rounding
				value = math.floor(value * multiplier + 0.5) / multiplier
			else
				value = math.floor(value + 0.5)
			end
			return math.clamp(value, minValue, maxValue)
		end,
		Setter = function(value)
			render(value)
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	local function updateFromX(x)
		local absolute = rail.AbsolutePosition
		local width = rail.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local ratio = math.clamp((x - absolute.X) / width, 0, 1)
		state:Set(key, minValue + (maxValue - minValue) * ratio)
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

	-- 点数值框 → 输入精确值（回车或失焦生效）
	card.Registry:Connect(valueBox.FocusLost, function()
		local typed = tonumber(valueBox.Text)
		if typed then
			state:Set(key, typed)
		else
			render(state:Get(key))
		end
	end)

	function slider:GetValueBox()
		return valueBox
	end

	function slider:SetValue(value)
		state:Set(key, value, true)
	end

	function slider:GetValue()
		return state:Get(key)
	end

	function slider:OnChanged(callback)
		return state:On(key, callback)
	end

	function slider:GetKey()
		return key
	end

	function slider:Destroy()
		card.Frame:Destroy()
	end

	card.Registry:Add(card.Window:OnTheme(function()
		rail.BackgroundColor3 = Theme.AccentDim
		fill.BackgroundColor3 = Theme.Accent
		knob.BackgroundColor3 = Theme.Accent
		valueBox.TextColor3 = Theme.TextMuted
		valueBox.TextTransparency = Theme.TextMutedTransparency
		render(state:Get(key))
	end))

	return slider
end
