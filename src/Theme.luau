--!nocheck
--[[
    Theme · 全部颜色都在这里（唯一需要改色的地方）

    来自 Iris 的 ImGui 深色配色（MIT，作者 Michael-48 / SirMallard），
    数值含义：
      xxx             颜色
      xxxTransparency 透明度（0 = 不透明，1 = 全透明）

    想换配色只要改下面 6 个关键值就够了：
      Bg       窗口底色
      Accent   强调色（开关打开、滑块、选中项）
      Text     主文字
      TextMuted 次要文字
      Border   边框
      TabActive 选中 Tab 的底色
]]

return {
	-- 窗口
	Bg = Color3.fromRGB(15, 15, 15),
	BgTransparency = 0.06,
	Border = Color3.fromRGB(110, 110, 125),
	BorderTransparency = 0.5,

	-- 标题栏（聚焦时整条变色，这是"专业感"的来源）
	TitleBg = Color3.fromRGB(10, 10, 10),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(41, 74, 122),
	TitleBgActiveTransparency = 0,

	-- 浮层（下拉面板、以后的 tooltip）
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

	-- 行 hover / 按下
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
