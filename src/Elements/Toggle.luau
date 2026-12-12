--!nocheck
--[[
    Toggle · 开关
    值存在 Library.State 里，控件本身只负责画。
]]

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()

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
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		Parent = track,
	})
	Creator.Corner(knob, Tokens.Radius)

	local toggle = { Type = "Toggle", Value = false }

	local function render(value, animate)
		toggle.Value = value

		local trackProps
		if value then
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
			Position = UDim2.fromOffset(value and 17 or 1, 1),
			BackgroundTransparency = value and 0 or 0.4,
		}

		if animate then
			Motion.To(track, trackProps, Tokens.AnimFast)
			Motion.To(knob, knobProps, Tokens.AnimFast)
		else
			Motion.Set(track, trackProps)
			Motion.Set(knob, knobProps)
		end

		Motion.Set(stroke, { Color = value and Theme.Accent or Theme.Border })
	end

	state:Define(key, {
		Default = config.Default == true,
		Save = config.Name ~= nil,
		Normalize = function(value)
			return value == true
		end,
		Setter = function(value)
			render(value, true)
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	-- 只有点在开关本身才切换（不再整行点击）
	local hit = Creator.New("TextButton", {
		Name = "Hit",
		Text = "",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(46, 24),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = 3,
		Parent = track,
	})

	card.Registry:Connect(hit.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			state:Set(key, not state:Get(key))
		end
	end)

	card.Registry:Add(card.Window:OnTheme(function()
		render(state:Get(key), false)
	end))

	function toggle:SetValue(value)
		state:Set(key, value, true)
	end

	function toggle:GetValue()
		return state:Get(key)
	end

	function toggle:OnChanged(callback)
		return state:On(key, callback)
	end

	function toggle:GetKey()
		return key
	end

	function toggle:Destroy()
		card.Frame:Destroy()
	end

	return toggle
end
