--!nocheck
--[[
    Backdrop · 窗口底板（A 风格：纯色 + 1px 描边 + 直角）
    只有 3 个实例：Frame + UIStroke（Radius=0 时不建 UICorner）
    想加渐变/阴影：在这个函数里加子节点即可，其它代码不用改。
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
	Creator.Stroke(frame, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	return frame
end
