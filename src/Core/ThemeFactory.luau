--!nocheck
--[[
    ThemeFactory · 一个颜色 → 一整套配色

    用户只需要选一个「主题色」，这里用它的色相推导出：
      - 深色底（低饱和、同色相）
      - 强调色（原色）
      - 标题栏 / Tab / 边框 / 分隔线（同色相不同明度）
    这样任何时候界面都是协调的，不需要逐个调 14 个颜色。
]]

local ThemeFactory = {}

local function clamp(value, min, max)
	return math.max(min, math.min(max, value))
end

function ThemeFactory.Build(baseColor)
	local h, s, v = baseColor:ToHSV()

	-- 保证基础色有一定饱和度，避免选到灰色时整个界面变黑白
	local saturation = clamp(s, 0.12, 1)

	local function shade(value, saturationScale)
		return Color3.fromHSV(h, clamp(saturation * (saturationScale or 0.3), 0, 1), clamp(value, 0, 1))
	end

	local accent = Color3.fromHSV(h, clamp(saturation, 0.35, 1), clamp(v, 0.5, 1))

	return {
		-- 窗口
		Bg = shade(0.06, 0.35),
		BgTransparency = 0.04,
		Border = shade(0.40, 0.22),
		BorderTransparency = 0.5,

		-- 标题栏：明显带上主题色，而不是接近纯黑
		TitleBg = shade(0.17, 0.5),
		TitleBgTransparency = 0,
		TitleBgActive = shade(0.24, 0.6),
		TitleBgActiveTransparency = 0,

		-- 浮层
		Panel = shade(0.10, 0.35),
		PanelTransparency = 0.02,

		-- 文字（保持中性，避免染色影响可读性）
		Text = Color3.fromRGB(242, 244, 248),
		TextTransparency = 0,
		TextMuted = Color3.fromRGB(150, 156, 166),
		TextMutedTransparency = 0,

		-- 强调
		Accent = accent,
		AccentTransparency = 0,
		AccentDim = shade(0.30, 0.7),
		AccentDimTransparency = 0.45,

		-- 行
		RowHover = accent,
		RowHoverTransparency = 0.8,
		RowPressTransparency = 0.6,
		RowSelectedTransparency = 0.7,

		-- Tab
		Tab = shade(0.30, 0.55),
		TabTransparency = 0.2,
		TabActive = shade(0.46, 0.7),
		TabActiveTransparency = 0,
		TabHoverTransparency = 0.82,

		-- 分隔线 / 滚动条
		Separator = shade(0.40, 0.22),
		SeparatorTransparency = 0.5,
		Scrollbar = shade(0.34, 0.2),
		ScrollbarTransparency = 0.2,
	}
end

return ThemeFactory
