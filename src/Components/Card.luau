--!nocheck
--[[
    Card · 一行设置的壳
    ┌──────────────────────────────────────────────┐
    │ Enabled                              [开关]  │   ← 左边文字，右边 Slot
    └──────────────────────────────────────────────┘
    支持 Tooltip（悬停显示说明）。
]]

local Creator = require("../Core/Creator")
local Device = require("../Core/Device")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")
local Tooltip = require("./Tooltip")

return function(parent, config, registry, library, window)
	local padding = Device.Padding()

	local card = Creator.New("TextButton", {
		Size = UDim2.new(1, 0, 0, Device.RowHeight()),
		BackgroundColor3 = Theme.RowHover,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = parent,
	})

	local label = Creator.New("TextLabel", {
		Text = config.Text or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(padding, 0),
		Size = UDim2.new(1, -170, 1, 0),
		Parent = card,
	})

	local slot = Creator.New("Frame", {
		Name = "Slot",
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(1, -padding, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		Creator.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	if registry then
		registry:Connect(card.MouseEnter, function()
			Motion.To(card, { BackgroundTransparency = Theme.RowHoverTransparency }, Tokens.AnimFast)
		end)
		registry:Connect(card.MouseLeave, function()
			Motion.To(card, { BackgroundTransparency = 1 }, Tokens.AnimFast)
		end)
		registry:Connect(card.MouseButton1Down, function()
			Motion.To(card, { BackgroundTransparency = Theme.RowPressTransparency }, Tokens.AnimFast)
		end)
		registry:Connect(card.MouseButton1Up, function()
			Motion.To(card, { BackgroundTransparency = Theme.RowHoverTransparency }, Tokens.AnimFast)
		end)
	end

	if window then
		registry:Add(window:OnTheme(function()
			label.TextColor3 = Theme.Text
			label.TextTransparency = Theme.TextTransparency
			card.BackgroundColor3 = Theme.RowHover
		end))
	end

	if config.Tooltip and window then
		local detach = Tooltip.Attach(window, card, config.Tooltip)
		if detach then
			registry:Add(detach)
		end
	end

	return {
		Frame = card,
		Label = label,
		Slot = slot,
		Registry = registry,
		Library = library,
		Window = window,
		Config = config,
	}
end
