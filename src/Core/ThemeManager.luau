--!nocheck
--[[
    ThemeManager · 主题注册与切换（热切换的关键）

    做法：所有组件都持有同一个 palette 表的引用（require("./Theme")），
    切换主题时**原地改写这张表**，再通知每个窗口重新应用颜色，
    所以不需要重建 UI，也不会丢状态。

    两个硬约束（v0.23）：
      1. 调色板必须是**完整**的：自定义主题/老主题文件缺键时，用 Dark 的默认值补齐，
         否则组件读到 nil 会直接报错。
      2. 调色板必须是**全不透明**的：所有 *Transparency 一律归零，
         避免"换主题后窗口又变半透明"。
]]

local Dark = require("../Themes/Dark")
local Light = require("../Themes/Light")

local ThemeManager = {
	palette = {},
	palettes = {
		Dark = Dark,
		Light = Light,
	},
	current = nil,
}

local function overwrite(target, source)
	for key in pairs(target) do
		target[key] = nil
	end
	for key, value in pairs(source) do
		target[key] = value
	end
end

-- 补全 + 归零透明度，返回一张可以直接用的调色板
function ThemeManager.Normalize(palette)
	local resolved = {}
	for key, value in pairs(Dark) do
		resolved[key] = value
	end
	if type(palette) == "table" then
		for key, value in pairs(palette) do
			resolved[key] = value
		end
	end
	for key in pairs(resolved) do
		if type(key) == "string" and string.sub(key, -12) == "Transparency" then
			resolved[key] = 0
		end
	end
	return resolved
end

function ThemeManager.Apply(name)
	local palette = ThemeManager.palettes[name]
	if not palette then
		return false, "没有这个主题: " .. tostring(name)
	end
	overwrite(ThemeManager.palette, ThemeManager.Normalize(palette))
	ThemeManager.current = name
	return true
end

function ThemeManager.Register(name, palette)
	if type(name) ~= "string" or type(palette) ~= "table" then
		return false, "参数错误"
	end
	ThemeManager.palettes[name] = ThemeManager.Normalize(palette)
	return true
end

function ThemeManager.Names()
	local names = {}
	for name in pairs(ThemeManager.palettes) do
		names[#names + 1] = name
	end
	table.sort(names)
	return names
end

function ThemeManager.Current()
	return ThemeManager.current
end

-- 当前是浅色还是深色模式。
-- 内置主题直接按名字；自定义主题按 Bg 的亮度判断（浅底 = Light）。
function ThemeManager.Mode()
	local current = ThemeManager.current
	if current == "Light" then
		return "Light"
	elseif current == "Dark" then
		return "Dark"
	end
	local bg = ThemeManager.palette.Bg
	if bg ~= nil then
		local luminance = 0.299 * bg.R + 0.587 * bg.G + 0.114 * bg.B
		return luminance > 0.62 and "Light" or "Dark"
	end
	return "Dark"
end

-- 必须先有一份初始调色板，组件 require 时才拿得到颜色
ThemeManager.Apply("Dark")

return ThemeManager
