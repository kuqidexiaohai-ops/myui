--!nocheck
--[[
    SeparatorText · 带标题的分隔线

    Section:SeparatorText("高级")   -- 也可以传 { Text = "高级" }

    做法：一条 1px 细线铺满，标题文字盖在上面并且底色和窗口底一致，
    这样不用测量文字宽度也能做出「线从文字两边断开」的效果。
]]

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(parent, config, registry, window)
	local text = type(config) == "string" and config or ((config or {}).Text or "")

	local root = Creator.New("Frame", {
		Name = "SeparatorText",
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Parent = parent,
	})

	local line = Creator.New("Frame", {
		Name = "Line",
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = root,
	})

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = text,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.fromOffset(2, 0),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.BgTransparency,
		BorderSizePixel = 0,
		Parent = root,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}),
	})

	local element = { Type = "SeparatorText", Frame = root }

	function element:SetText(value)
		label.Text = tostring(value or "")
	end

	function element:Destroy()
		root:Destroy()
	end

	if registry and window then
		registry:Add(window:OnTheme(function()
			line.BackgroundColor3 = Theme.Separator
			line.BackgroundTransparency = Theme.SeparatorTransparency
			label.TextColor3 = Theme.TextMuted
			label.TextTransparency = Theme.TextMutedTransparency
			label.BackgroundColor3 = Theme.Bg
			label.BackgroundTransparency = Theme.BgTransparency
		end))
	end

	return element
end
