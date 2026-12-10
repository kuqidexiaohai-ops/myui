--!nocheck
--[[
    Button · 按钮（整行）
    和 Card 不同：它自己就是一行，文字居中。
]]

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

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
				Safe.Call(config.Callback)
			end
		end)
	end

	function button:Destroy()
		frame:Destroy()
	end

	return button
end
