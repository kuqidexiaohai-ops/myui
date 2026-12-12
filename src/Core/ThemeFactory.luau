--!nocheck
--[[
    ThemeFactory · 一个颜色 → 一整套配色

    选一个「主题色」，自动推导：
      · 深色底（低饱和、同色相）
      · 浅色底（选的颜色本身很亮时，自动切成白色模式）
      · 强调色、标题栏、Tab、边框、分隔线
    所以不需要逐个调 14 个颜色，也不会出现"选了白色但界面还是黑的"。
]]

local ThemeFactory = {}

local function clamp(value, min, max)
	return math.max(min, math.min(max, value))
end

function ThemeFactory.Build(baseColor)
	local h, s, v = baseColor:ToHSV()

	-- 接近灰白的颜色没有有意义的色相，默认用蓝色，避免变成"红色系白主题"
	local hue = (s < 0.05) and 0.58 or h
	local saturation = clamp(s, 0.12, 1)

	local r, g, b = baseColor.R, baseColor.G, baseColor.B
	local luminance = 0.299 * r + 0.587 * g + 0.114 * b
	local light = luminance > 0.62

	local function shade(value, saturationScale)
		return Color3.fromHSV(hue, clamp(saturation * (saturationScale or 0.3), 0, 1), clamp(value, 0, 1))
	end

	if light then
		-- ===== 浅色模式 =====
		local accent = Color3.fromHSV(hue, clamp(saturation, 0.45, 1), clamp(v * 0.8, 0.45, 0.9))
		return {
			Bg = shade(0.99, 0.05),
			BgTransparency = 0,
			Border = shade(0.62, 0.25),
			BorderTransparency = 0.45,

			TitleBg = shade(0.94, 0.25),
			TitleBgTransparency = 0,
			TitleBgActive = shade(0.90, 0.35),
			TitleBgActiveTransparency = 0,

			Panel = Color3.fromRGB(255, 255, 255),
			PanelTransparency = 0.02,

			Text = Color3.fromRGB(26, 27, 31),
			TextTransparency = 0,
			TextMuted = Color3.fromRGB(108, 110, 118),
			TextMutedTransparency = 0,

			Accent = accent,
			AccentTransparency = 0,
			-- 半透明变体都用同一个 accent，只是透明度不同（保证和不透明版是一体的）
			AccentDim = accent,
			AccentDimTransparency = 0.86,

			RowHover = accent,
			RowHoverTransparency = 0.9,
			RowPressTransparency = 0.82,
			RowSelectedTransparency = 0.84,

			Tab = accent,
			TabTransparency = 0.88,
			TabActive = accent,
			TabActiveTransparency = 0.55,
			TabHoverTransparency = 0.9,

			Separator = shade(0.72, 0.2),
			SeparatorTransparency = 0.4,
			Scrollbar = shade(0.68, 0.2),
			ScrollbarTransparency = 0.4,
		}
	end

	-- ===== 深色模式 =====
	local accent = Color3.fromHSV(hue, clamp(saturation, 0.35, 1), clamp(v, 0.5, 1))
	return {
		Bg = shade(0.06, 0.35),
		BgTransparency = 0.04,
		Border = shade(0.40, 0.22),
		BorderTransparency = 0.5,

		TitleBg = shade(0.17, 0.5),
		TitleBgTransparency = 0,
		TitleBgActive = shade(0.24, 0.6),
		TitleBgActiveTransparency = 0,

		Panel = shade(0.10, 0.35),
		PanelTransparency = 0.02,

		Text = Color3.fromRGB(242, 244, 248),
		TextTransparency = 0,
		TextMuted = Color3.fromRGB(150, 156, 166),
		TextMutedTransparency = 0,

		Accent = accent,
		AccentTransparency = 0,
		-- 半透明变体都用同一个 accent，只是透明度不同（保证和不透明版是一体的）
		AccentDim = accent,
		AccentDimTransparency = 0.82,

		RowHover = accent,
		RowHoverTransparency = 0.86,
		RowPressTransparency = 0.72,
		RowSelectedTransparency = 0.78,

		Tab = accent,
		TabTransparency = 0.88,
		TabActive = accent,
		TabActiveTransparency = 0.5,
		TabHoverTransparency = 0.9,

		Separator = shade(0.40, 0.22),
		SeparatorTransparency = 0.5,
		Scrollbar = shade(0.34, 0.2),
		ScrollbarTransparency = 0.2,
	}
end

return ThemeFactory
