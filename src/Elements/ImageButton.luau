--!nocheck
--[[
    ImageButton · 图标按钮

    Section:ImageButton { Image = "rbxassetid://123", Text = "打开", Callback = function() end, Height = 30 }
    Row 里用 Inline：row:ImageButton { Image = "…", Inline = true }

    整行模式：图标在左，文字在右，整行可点。
]]

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(parent, config, registry, window)
	config = config or {}

	local height = tonumber(config.Height) or 30
	local iconSize = tonumber(config.IconSize) or math.min(height, 24)
	local inline = config.Inline == true

	local size
	if inline then
		size = UDim2.fromOffset(tonumber(config.Width) or (iconSize + 10), height)
	else
		size = UDim2.new(1, 0, 0, height)
	end

	local root = Creator.New("TextButton", {
		Name = "ImageButton",
		Size = size,
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = config.LayoutOrder,
		Parent = parent,
	})
	Creator.Corner(root, Tokens.Radius)
	local stroke = Creator.Stroke(root, Theme.Border, Theme.BorderTransparency)

	local icon = Creator.New("ImageLabel", {
		Name = "Icon",
		Size = UDim2.fromOffset(iconSize, iconSize),
		Position = UDim2.fromOffset(6, math.floor((height - iconSize) / 2)),
		BackgroundTransparency = 1,
		Image = config.Image or "",
		ScaleType = config.ScaleType or Enum.ScaleType.Fit,
		ImageColor3 = Theme.Text,
		Parent = root,
	})

	local label
	if not inline and config.Text then
		label = Creator.New("TextLabel", {
			Name = "Text",
			Text = config.Text,
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSize,
			TextColor3 = Theme.Text,
			TextTransparency = Theme.TextTransparency,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(iconSize + 12, 0),
			Size = UDim2.new(1, -(iconSize + 18), 1, 0),
			Parent = root,
		})
	end

	local element = { Type = "ImageButton", Frame = root, Icon = icon, Label = label }

	if registry then
		registry:Connect(root.MouseEnter, function()
			Motion.To(root, {
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = Theme.AccentDimTransparency,
			}, Tokens.AnimFast)
		end)
		registry:Connect(root.MouseLeave, function()
			Motion.To(root, {
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
			}, Tokens.AnimFast)
		end)
		registry:Connect(root.MouseButton1Click, function()
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback)
			end
		end)
	end

	function element:SetImage(imageId)
		icon.Image = imageId or ""
	end

	function element:SetText(text)
		if label then
			label.Text = tostring(text or "")
		end
	end

	function element:Destroy()
		root:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			root.BackgroundColor3 = Theme.AccentDim
			root.BackgroundTransparency = Theme.AccentDimTransparency
			stroke.Color = Theme.Border
			icon.ImageColor3 = Theme.Text
			if label then
				label.TextColor3 = Theme.Text
				label.TextTransparency = Theme.TextTransparency
			end
		end))
	end

	return element
end
