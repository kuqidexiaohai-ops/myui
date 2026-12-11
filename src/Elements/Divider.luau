--!nocheck
-- 分隔线：一条 1px 的横线，用来在长面板里分段

local Creator = require("../Core/Creator")
local Theme = require("../Theme")

return function(parent, window, registry)
	local line = Creator.New("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	})

	if window and registry then
		registry:Add(window:OnTheme(function()
			line.BackgroundColor3 = Theme.Separator
			line.BackgroundTransparency = Theme.SeparatorTransparency
		end))
	end

	return {
		Frame = line,
		Destroy = function()
			line:Destroy()
		end,
	}
end
