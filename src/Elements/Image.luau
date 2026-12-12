--!nocheck
--[[
    Image · 图片 / 图标块
    Section:Image {
        Text = "预览",
        Image = "rbxassetid://1234567890",
        Height = 90,
        ScaleType = Enum.ScaleType.Fit,
        Rounded = true,
    }
]]

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(parent, config, registry, window)
	local frame = Creator.New("Frame", {
		Name = "Image",
		Size = UDim2.new(1, 0, 0, tonumber(config.Height) or 90),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	})

	if config.Rounded ~= false then
		Creator.Corner(frame, 4)
	end

	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = frame,
	})

	local image = Creator.New("ImageLabel", {
		Name = "Picture",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = config.Image or "",
		ScaleType = config.ScaleType or Enum.ScaleType.Fit,
		ImageTransparency = 0,
		Parent = frame,
	})

	if config.Rounded ~= false then
		Creator.Corner(image, 4)
	end

	local element = { Type = "Image", Frame = frame, Label = image }

	function element:SetImage(imageId)
		image.Image = imageId or ""
	end

	function element:Destroy()
		frame:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			frame.BackgroundColor3 = Theme.Bg
			stroke.Color = Theme.Border
		end))
	end

	return element
end
