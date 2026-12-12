--!nocheck
-- 浅色主题（全不透明版本）
-- 键名必须和 Dark 完全一致，否则切换时会有属性残留。
-- 所有 *Transparency 都是 0；半透明效果改成"预先混好色的实色"。

return {
	-- 窗口（纯白）
	Bg = Color3.fromRGB(255, 255, 255),
	BgTransparency = 0,
	Border = Color3.fromRGB(196, 198, 204),
	BorderTransparency = 0,

	TitleBg = Color3.fromRGB(244, 245, 247),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(226, 231, 240),
	TitleBgActiveTransparency = 0,

	Panel = Color3.fromRGB(252, 252, 253),
	PanelTransparency = 0,

	Text = Color3.fromRGB(22, 23, 26),
	TextTransparency = 0,
	TextMuted = Color3.fromRGB(112, 114, 122),
	TextMutedTransparency = 0,

	Accent = Color3.fromRGB(61, 133, 224),
	AccentTransparency = 0,
	AccentDim = Color3.fromRGB(218, 231, 248),
	AccentDimTransparency = 0,

	-- 行
	RowHover = Color3.fromRGB(232, 240, 251),
	RowHoverTransparency = 0,
	RowPress = Color3.fromRGB(204, 222, 245),
	RowPressTransparency = 0,
	RowSelectedTransparency = 0,

	-- 按钮 / 悬停（实色，不用透明度）
	ButtonHover = Color3.fromRGB(190, 214, 244),
	TabHover = Color3.fromRGB(218, 228, 242),

	-- Tab
	Tab = Color3.fromRGB(234, 239, 246),
	TabTransparency = 0,
	TabActive = Color3.fromRGB(198, 218, 246),
	TabActiveTransparency = 0,
	TabHoverTransparency = 0,

	Separator = Color3.fromRGB(223, 225, 230),
	SeparatorTransparency = 0,
	Scrollbar = Color3.fromRGB(196, 198, 204),
	ScrollbarTransparency = 0,
}
