--!nocheck
--[[
    Backdrop · 窗口底板（A 风格：纯色 + 1px 描边 + 直角）
    返回 { Frame, Stroke }，方便主题热切换时改颜色。
]]

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(config)
	local frame = Creator.New("Frame", {
		Name = "Backdrop",
		Size = config.Size or UDim2.fromScale(1, 1),
		Position = config.Position,
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.BgTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = config.Parent,
	})

	Creator.Corner(frame, Tokens.Radius)
	local stroke = Creator.Stroke(frame, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	return { Frame = frame, Stroke = stroke }
end
