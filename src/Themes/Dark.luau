--!nocheck
-- 深色主题（ImGui 经典蓝，全不透明）
-- 背景是深蓝而不是纯黑；标题栏/按钮/选区都用 ImGui 经典的蓝色系。
-- 只放颜色，不放逻辑；改配色改这里，或者用 Library:RegisterTheme 自己加一套。

return {
	-- 窗口（ImGui 经典深蓝）
	Bg = Color3.fromRGB(22, 33, 48),
	BgTransparency = 0,
	Border = Color3.fromRGB(78, 108, 146),
	BorderTransparency = 0,

	-- 标题栏（不随聚焦变色，只跟主题）
	TitleBg = Color3.fromRGB(41, 74, 122),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(49, 88, 143),
	TitleBgActiveTransparency = 0,

	-- 浮层（下拉 / 取色器 / 搜索结果）
	Panel = Color3.fromRGB(28, 42, 60),
	PanelTransparency = 0,

	-- 文字
	Text = Color3.fromRGB(236, 240, 246),
	TextTransparency = 0,
	TextMuted = Color3.fromRGB(150, 166, 186),
	TextMutedTransparency = 0,

	-- 强调色
	Accent = Color3.fromRGB(86, 156, 255),
	AccentTransparency = 0,
	AccentDim = Color3.fromRGB(38, 62, 96),
	AccentDimTransparency = 0,

	-- 行
	RowHover = Color3.fromRGB(30, 48, 72),
	RowHoverTransparency = 0,
	RowPress = Color3.fromRGB(26, 42, 64),
	RowPressTransparency = 0,
	RowSelectedTransparency = 0,

	-- 按钮 / 悬停（实色）
	ButtonHover = Color3.fromRGB(52, 84, 128),
	TabHover = Color3.fromRGB(38, 60, 90),

	-- Tab
	Tab = Color3.fromRGB(30, 48, 74),
	TabTransparency = 0,
	TabActive = Color3.fromRGB(58, 104, 163),
	TabActiveTransparency = 0,
	TabHoverTransparency = 0,

	-- 分隔线 / 滚动条
	Separator = Color3.fromRGB(56, 80, 110),
	SeparatorTransparency = 0,
	Scrollbar = Color3.fromRGB(84, 114, 150),
	ScrollbarTransparency = 0,
}
