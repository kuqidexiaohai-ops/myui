--!nocheck
--[[
    ThemeManager · 主题注册与切换（热切换的关键）

    做法：所有组件都持有同一个 palette 表的引用（require("./Theme")），
    切换主题时**原地改写这张表**，再通知每个窗口重新应用颜色，
    所以不需要重建 UI，也不会丢状态。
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

function ThemeManager.Apply(name)
	local palette = ThemeManager.palettes[name]
	if not palette then
		return false, "没有这个主题: " .. tostring(name)
	end
	overwrite(ThemeManager.palette, palette)
	ThemeManager.current = name
	return true
end

function ThemeManager.Register(name, palette)
	if type(name) ~= "string" or type(palette) ~= "table" then
		return false, "参数错误"
	end
	ThemeManager.palettes[name] = palette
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

-- 必须先有一份初始调色板，组件 require 时才拿得到颜色
ThemeManager.Apply("Dark")

return ThemeManager
