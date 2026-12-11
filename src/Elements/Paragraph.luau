--!nocheck
--[[
    Paragraph · 多行说明文字（不是一行设置，所以没有右侧控件槽）
]]

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(parent, config, registry, window)
	local frame = Creator.New("Frame", {
		Name = "Paragraph",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = parent,
	}, {
		Creator.New("UIPadding", {
			PaddingTop = UDim.new(0, 2),
			PaddingBottom = UDim.new(0, 2),
		}),
	})

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = config.Text or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = frame,
	})

	local paragraph = { Type = "Paragraph", Frame = frame, Label = label }

	if window and registry then
		registry:Add(window:OnTheme(function()
			label.TextColor3 = Theme.TextMuted
			label.TextTransparency = Theme.TextMutedTransparency
			label.TextSize = Tokens.FontSizeSmall
		end))
	end

	function paragraph:SetText(text)
		label.Text = tostring(text or "")
	end

	function paragraph:GetText()
		return label.Text
	end

	function paragraph:Destroy()
		frame:Destroy()
	end

	return paragraph
end
