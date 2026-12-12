--!nocheck
--[[
    Button · 按钮
    默认整行；可选：
      Small      紧凑（小字号、20 高）
      AutoSize   宽度随文字（Row/SameLine 里并排用）
      Width      0..1 的比例宽度
      Height     固定高度

    Section:Button { Text = "执行", Callback = function() end }
    row:Button { Text = "确定", Small = true }        -- 见 Section:Row
]]

local Creator = require("../Core/Creator")
local Device = require("../Core/Device")
local Motion = require("../Core/Motion")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(parent, config, registry, window)
	config = config or {}

	local small = config.Small == true
	local autoSize = config.AutoSize == true
	local height = tonumber(config.Height) or (small and 20 or Device.RowHeight())
	local width = tonumber(config.Width)

	local size
	if autoSize then
		size = UDim2.new(0, 0, 0, height)
	elseif width ~= nil then
		size = UDim2.new(math.clamp(width, 0, 1), 0, 0, height)
	else
		size = UDim2.new(1, 0, 0, height)
	end

	local button = { Type = "Button" }

	local frame = Creator.New("TextButton", {
		Name = "Button",
		Size = size,
		AutomaticSize = autoSize and Enum.AutomaticSize.X or nil,
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = config.Text or "Button",
		FontFace = Creator.Font(),
		TextSize = small and Tokens.FontSizeSmall or Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		LayoutOrder = config.LayoutOrder,
		Parent = parent,
	})
	button.Frame = frame

	if autoSize or small then
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
			Parent = frame,
		})
	end

	Creator.Corner(frame, Tokens.Radius)
	local stroke = Creator.Stroke(frame, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	if registry then
		registry:Connect(frame.MouseEnter, function()
			Motion.To(frame, {
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = Theme.AccentDimTransparency,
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

	function button:SetText(text)
		frame.Text = tostring(text or "")
	end

	function button:GetText()
		return frame.Text
	end

	function button:Destroy()
		frame:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			frame.TextColor3 = Theme.Text
			frame.BackgroundColor3 = Theme.AccentDim
			frame.BackgroundTransparency = Theme.AccentDimTransparency
			stroke.Color = Theme.Border
		end))
	end

	return button
end
