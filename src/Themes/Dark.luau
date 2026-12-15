--!nocheck
-- 深色主题（由主题色推导出来的蓝底，不再写死"经典 ImGui"配色）
-- 数值 = ThemeFactory.Build(Color3.fromRGB(86, 156, 255), "Dark") 的结果，
-- 也就是「模式 = 经典」时，主题色为默认蓝时推导出来的整套颜色。
-- 只放颜色，不放逻辑；改配色改这里，或者用 Library:RegisterTheme 自己加一套。

return {
	Bg = Color3.fromRGB(31, 38, 48),
	BgTransparency = 0,
	Border = Color3.fromRGB(76, 81, 90),
	BorderTransparency = 0,

	TitleBg = Color3.fromRGB(52, 83, 127),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(57, 95, 148),
	TitleBgActiveTransparency = 0,

	Panel = Color3.fromRGB(36, 50, 69),
	PanelTransparency = 0,

	Text = Color3.fromRGB(242, 244, 248),
	TextTransparency = 0,
	TextMuted = Color3.fromRGB(150, 156, 166),
	TextMutedTransparency = 0,

	Accent = Color3.fromRGB(86, 156, 255),
	AccentTransparency = 0,
	AccentDim = Color3.fromRGB(44, 66, 98),
	AccentDimTransparency = 0,

	RowHover = Color3.fromRGB(39, 55, 77),
	RowHoverTransparency = 0,
	RowPress = Color3.fromRGB(47, 73, 110),
	RowPressTransparency = 0,
	RowSelectedTransparency = 0,

	ButtonHover = Color3.fromRGB(61, 103, 162),
	TabHover = Color3.fromRGB(44, 66, 98),

	Tab = Color3.fromRGB(39, 55, 77),
	TabTransparency = 0,
	TabActive = Color3.fromRGB(54, 88, 135),
	TabActiveTransparency = 0,
	TabHoverTransparency = 0,

	Separator = Color3.fromRGB(71, 77, 86),
	SeparatorTransparency = 0,
	Scrollbar = Color3.fromRGB(94, 99, 106),
	ScrollbarTransparency = 0,
}
