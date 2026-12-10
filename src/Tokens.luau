--!nocheck
--[[
    Tokens · 尺寸与动效常量（跟颜色无关，改风格改这里）
    A 风格（Iris 工具风）的关键：0 圆角、1px 描边、等宽字体、高密度
]]

return {
	-- 字体：Code = 等宽，这是 A 风格气质的来源
	-- 可选：Code / RobotoMono / Gotham / BuilderSans
	Font = "Code",
	FontSize = 13,
	FontSizeSmall = 11,

	-- 尺寸（ImGui 默认节奏；手机端见 RowHeightMobile）
	Radius = 0, -- A 风格 = 0；想变圆润改成 4 或 8
	Border = 1,
	TitleHeight = 26,
	TabHeight = 28,
	RowHeight = 30,
	RowHeightMobile = 38,
	Padding = 8,
	PaddingMobile = 10,
	Gap = 4,
	Scrollbar = 3,

	-- Tooltip
	TooltipDelay = 0.35,
	TooltipMaxWidth = 260,

	-- 动效（秒）
	Anim = 0.14,
	AnimFast = 0.08,
}
