--!nocheck
--[[
    ThemeFactory · 一个颜色 → 一整套配色（全不透明）

    模式（mode）：
      "Dark"   深色底（黑色系 + 主题色）
      "Light"  浅色底（白色系 + 主题色）
      nil      按颜色亮度自动判断（兼容旧调用）

    选一个「主题色」，自动推导：
      · 深色底、浅色底
      · 强调色、标题栏、Tab、边框、分隔线
    所有颜色都是实色（*Transparency = 0），半透明效果用"预先混色"实现，
    这样拖动/移动窗口时不会透出后面的内容。
]]

local ThemeFactory = {}

local function clamp(value, min, max)
	return math.max(min, math.min(max, value))
end

local function mix(a, b, t)
	return Color3.new(
		a.R + (b.R - a.R) * t,
		a.G + (b.G - a.G) * t,
		a.B + (b.B - a.B) * t
	)
end

function ThemeFactory.Build(baseColor, mode)
	local h, s, v = baseColor:ToHSV()

	-- 接近灰白的颜色没有有意义的色相，默认用蓝色，避免变成"红色系白主题"
	local hue = (s < 0.05) and 0.58 or h
	local saturation = clamp(s, 0.12, 1)

	local r, g, b = baseColor.R, baseColor.G, baseColor.B
	local luminance = 0.299 * r + 0.587 * g + 0.114 * b

	-- 关键：传了 mode 就以 mode 为准。
	-- 玩家选的是"浅色模式"，那主题色再怎么暗，也应该是"白底 + 这个颜色"，
	-- 而不是被亮度判断翻成黑底。
	local light
	if mode == "Light" then
		light = true
	elseif mode == "Dark" then
		light = false
	else
		light = luminance > 0.62
	end

	local function shade(value, saturationScale)
		return Color3.fromHSV(hue, clamp(saturation * (saturationScale or 0.3), 0, 1), clamp(value, 0, 1))
	end

	local white = Color3.fromRGB(255, 255, 255)
	local black = Color3.fromRGB(0, 0, 0)

	if light then
		-- ===== 浅色模式 =====
		local bg = mix(white, shade(0.9, 0.4), 0.03)
		local accent = Color3.fromHSV(hue, clamp(saturation, 0.45, 1), clamp(v * 0.8, 0.45, 0.9))
		local text = Color3.fromRGB(22, 23, 26)
		local muted = Color3.fromRGB(112, 114, 122)

		return {
			Bg = bg,
			BgTransparency = 0,
			Border = mix(bg, black, 0.24),
			BorderTransparency = 0,

			TitleBg = mix(bg, accent, 0.06),
			TitleBgTransparency = 0,
			TitleBgActive = mix(bg, accent, 0.14),
			TitleBgActiveTransparency = 0,

			Panel = bg,
			PanelTransparency = 0,

			Text = text,
			TextTransparency = 0,
			TextMuted = muted,
			TextMutedTransparency = 0,

			Accent = accent,
			AccentTransparency = 0,
			AccentDim = mix(bg, accent, 0.20),
			AccentDimTransparency = 0,

			RowHover = mix(bg, accent, 0.10),
			RowHoverTransparency = 0,
			RowPress = mix(bg, accent, 0.22),
			RowPressTransparency = 0,
			RowSelectedTransparency = 0,

			ButtonHover = mix(bg, accent, 0.45),
			TabHover = mix(bg, accent, 0.20),
			Tab = mix(bg, accent, 0.10),
			TabTransparency = 0,
			TabActive = mix(bg, accent, 0.34),
			TabActiveTransparency = 0,
			TabHoverTransparency = 0,

			Separator = mix(bg, black, 0.14),
			SeparatorTransparency = 0,
			Scrollbar = mix(bg, black, 0.22),
			ScrollbarTransparency = 0,
		}
	end

	-- ===== 深色模式 =====
	-- 底色直接取自主题色（降低明度/饱和度），所以选蓝色就是蓝底、选紫色就是紫底
	local bg = shade(0.19, 0.55)
	local accent = Color3.fromHSV(hue, clamp(saturation, 0.35, 1), clamp(v, 0.5, 1))

	return {
		Bg = bg,
		BgTransparency = 0,
		Border = mix(bg, white, 0.20),
		BorderTransparency = 0,

		TitleBg = mix(bg, accent, 0.38),
		TitleBgTransparency = 0,
		TitleBgActive = mix(bg, accent, 0.48),
		TitleBgActiveTransparency = 0,

		Panel = mix(bg, accent, 0.10),
		PanelTransparency = 0,

		Text = Color3.fromRGB(242, 244, 248),
		TextTransparency = 0,
		TextMuted = Color3.fromRGB(150, 156, 166),
		TextMutedTransparency = 0,

		Accent = accent,
		AccentTransparency = 0,
		AccentDim = mix(bg, accent, 0.24),
		AccentDimTransparency = 0,

		RowHover = mix(bg, accent, 0.14),
		RowHoverTransparency = 0,
		RowPress = mix(bg, accent, 0.30),
		RowPressTransparency = 0,
		RowSelectedTransparency = 0,

		ButtonHover = mix(bg, accent, 0.55),
		TabHover = mix(bg, accent, 0.24),
		Tab = mix(bg, accent, 0.14),
		TabTransparency = 0,
		TabActive = mix(bg, accent, 0.42),
		TabActiveTransparency = 0,
		TabHoverTransparency = 0,

		Separator = mix(bg, white, 0.18),
		SeparatorTransparency = 0,
		Scrollbar = mix(bg, white, 0.28),
		ScrollbarTransparency = 0,
	}
end

return ThemeFactory
