--!nocheck
-- 浅色主题（Iris / Dear ImGui 默认浅色）
-- 键名必须和 Dark 完全一致，否则切换时会有属性残留。

return {
	Bg = Color3.fromRGB(255, 255, 255),
	BgTransparency = 0,
	Border = Color3.fromRGB(64, 64, 64),
	BorderTransparency = 0.5,

	TitleBg = Color3.fromRGB(245, 245, 245),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(209, 209, 209),
	TitleBgActiveTransparency = 0,

	Panel = Color3.fromRGB(255, 255, 255),
	PanelTransparency = 0.02,

	Text = Color3.fromRGB(17, 17, 17),
	TextTransparency = 0,
	TextMuted = Color3.fromRGB(110, 110, 110),
	TextMutedTransparency = 0,

	Accent = Color3.fromRGB(61, 133, 224),
	AccentTransparency = 0,
	AccentDim = Color3.fromRGB(190, 210, 240),
	AccentDimTransparency = 0.2,

	RowHover = Color3.fromRGB(66, 150, 250),
	RowHoverTransparency = 0.78,
	RowPressTransparency = 0.62,
	RowSelectedTransparency = 0.7,

	Tab = Color3.fromRGB(195, 203, 213),
	TabTransparency = 0.07,
	TabActive = Color3.fromRGB(152, 186, 255),
	TabActiveTransparency = 0,
	TabHoverTransparency = 0.7,

	Separator = Color3.fromRGB(99, 99, 99),
	SeparatorTransparency = 0.38,
	Scrollbar = Color3.fromRGB(176, 176, 176),
	ScrollbarTransparency = 0.2,
}
