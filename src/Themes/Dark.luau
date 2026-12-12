--!nocheck
-- 深色主题（Iris / Dear ImGui 默认深色，MIT © Michael-48 / SirMallard）
-- 只放颜色，不放逻辑；改配色改这里，或者用 Library:RegisterTheme 自己加一套。

return {
	-- 窗口
	Bg = Color3.fromRGB(15, 15, 15),
	BgTransparency = 0.06,
	Border = Color3.fromRGB(110, 110, 125),
	BorderTransparency = 0.5,

	-- 标题栏（不随聚焦变色，只跟主题）
	TitleBg = Color3.fromRGB(26, 26, 30),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(41, 74, 122),
	TitleBgActiveTransparency = 0,

	-- 浮层（下拉 / 取色器 / 搜索结果）
	Panel = Color3.fromRGB(26, 26, 26),
	PanelTransparency = 0.02,

	-- 文字
	Text = Color3.fromRGB(255, 255, 255),
	TextTransparency = 0,
	TextMuted = Color3.fromRGB(128, 128, 128),
	TextMutedTransparency = 0,

	-- 强调色
	Accent = Color3.fromRGB(66, 150, 250),
	AccentTransparency = 0,
	AccentDim = Color3.fromRGB(41, 74, 122),
	AccentDimTransparency = 0.46,

	-- 行
	RowHover = Color3.fromRGB(66, 150, 250),
	RowHoverTransparency = 0.8,
	RowPressTransparency = 0.6,
	RowSelectedTransparency = 0.7,

	-- Tab
	Tab = Color3.fromRGB(46, 89, 148),
	TabTransparency = 0.14,
	TabActive = Color3.fromRGB(51, 105, 173),
	TabActiveTransparency = 0,
	TabHoverTransparency = 0.8,

	-- 分隔线 / 滚动条
	Separator = Color3.fromRGB(110, 110, 128),
	SeparatorTransparency = 0.5,
	Scrollbar = Color3.fromRGB(79, 79, 79),
	ScrollbarTransparency = 0,
}
