--!nocheck
--[[
    Toggle · 开关
    30×14 的直角轨道 + 12×12 的方块滑块
    值会写进 Library.Options[Name]，方便别处直接读
]]

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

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
