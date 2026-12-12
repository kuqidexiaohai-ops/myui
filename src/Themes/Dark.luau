--!nocheck
-- 深色主题（全不透明版本）
-- 所有 *Transparency 都是 0；半透明效果改成"预先混好色的实色"。
-- 只放颜色，不放逻辑；改配色改这里，或者用 Library:RegisterTheme 自己加一套。

return {
	-- 窗口（纯黑）
	Bg = Color3.fromRGB(0, 0, 0),
	BgTransparency = 0,
	Border = Color3.fromRGB(56, 56, 64),
	BorderTransparency = 0,

	-- 标题栏（不随聚焦变色，只跟主题）
	TitleBg = Color3.fromRGB(26, 26, 30),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(33, 52, 82),
	TitleBgActiveTransparency = 0,

	-- 浮层（下拉 / 取色器 / 搜索结果）
	Panel = Color3.fromRGB(22, 22, 24),
	PanelTransparency = 0,

	-- 文字
	Text = Color3.fromRGB(255, 255, 255),
	TextTransparency = 0,
	TextMuted = Color3.fromRGB(138, 138, 148),
	TextMutedTransparency = 0,

	-- 强调色
	Accent = Color3.fromRGB(66, 150, 250),
	AccentTransparency = 0,
	AccentDim = Color3.fromRGB(36, 81, 135),
	AccentDimTransparency = 0,

	-- 行
	RowHover = Color3.fromRGB(16, 34, 56),
	RowHoverTransparency = 0,
	RowPress = Color3.fromRGB(22, 44, 72),
	RowPressTransparency = 0,
	RowSelectedTransparency = 0,

	-- 按钮 / 悬停（实色，不用透明度）
	ButtonHover = Color3.fromRGB(46, 100, 170),
	TabHover = Color3.fromRGB(34, 62, 96),

	-- Tab
	Tab = Color3.fromRGB(20, 42, 70),
	TabTransparency = 0,
	TabActive = Color3.fromRGB(51, 105, 173),
	TabActiveTransparency = 0,
	TabHoverTransparency = 0,

	-- 分隔线 / 滚动条
	Separator = Color3.fromRGB(56, 56, 64),
	SeparatorTransparency = 0,
	Scrollbar = Color3.fromRGB(79, 79, 79),
	ScrollbarTransparency = 0,
}
