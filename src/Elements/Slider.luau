--!nocheck
--[[
    Slider · 滑块
    右侧 110×4 轨道 + 数值标签；在轨道上按下/拖动改值。
    Rounding = 小数位数（0 = 整数）
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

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
