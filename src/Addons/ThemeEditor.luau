--!nocheck
--[[
    ThemeEditor · 可视化改色
    把常用色 token 变成 Colorpicker，拖动即可实时看到整个界面变色；
    可以保存成自定义主题，或导出成 Lua 代码贴到 Themes/ 里。
]]

local Theme = require("../Theme")

local ThemeEditor = {}
ThemeEditor.__index = ThemeEditor

-- 想加更多可编辑项，往这里加就行（键名必须和 Themes/Dark.luau 一致）
local TOKENS = {
	{ Key = "Bg", Text = "窗口底色" },
	{ Key = "Border", Text = "边框" },
	{ Key = "TitleBg", Text = "标题栏" },
	{ Key = "TitleBgActive", Text = "标题栏（聚焦）" },
	{ Key = "Panel", Text = "浮层底色" },
	{ Key = "Text", Text = "主文字" },
	{ Key = "TextMuted", Text = "次要文字" },
	{ Key = "Accent", Text = "强调色" },
	{ Key = "AccentDim", Text = "强调色（暗）" },
	{ Key = "Tab", Text = "Tab 底色" },
	{ Key = "TabActive", Text = "Tab 选中" },
	{ Key = "RowHover", Text = "行悬停" },
	{ Key = "Separator", Text = "分隔线" },
	{ Key = "Scrollbar", Text = "滚动条" },
}

local function toRGB(color)
	return math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5)
end

function ThemeEditor.new(library)
	return setmetatable({
		Library = library,
		Pickers = {},
	}, ThemeEditor)
end

local function isColor(value)
	if typeof(value) == "Color3" then
		return true
	end
	return type(value) == "table" and value.R ~= nil and value.G ~= nil and value.B ~= nil
end

function ThemeEditor:SetToken(key, color)
	if type(key) ~= "string" or not isColor(color) then
		return false
	end

	Theme[key] = color

	if type(self.Library.RefreshTheme) == "function" then
		self.Library:RefreshTheme()
	end

	return true
end

function ThemeEditor:GetToken(key)
	return Theme[key]
end

function ThemeEditor:Reset()
	self.Library:SetTheme(self.Library:GetTheme())
	return true
end

function ThemeEditor:Build(tab)
	local section = tab:Section("主题颜色")

	for _, token in ipairs(TOKENS) do
		local picker = section:Colorpicker {
			Text = token.Text,
			Default = Theme[token.Key],
			Callback = function(color)
				self:SetToken(token.Key, color)
			end,
		}
		self.Pickers[token.Key] = picker
	end

	section:Button {
		Text = "保存为自定义主题",
		Callback = function()
			local copy = {}
			for key, value in pairs(Theme) do
				copy[key] = value
			end
			self.Library:RegisterTheme("Custom", copy)
			self.Library:SetTheme("Custom")
			print("[MyUI] 已保存为自定义主题 Custom")
		end,
	}

	section:Button {
		Text = "还原为当前预设",
		Callback = function()
			self:Reset()
			print("[MyUI] 已还原")
		end,
	}

	section:Button {
		Text = "导出为 Lua 代码",
		Callback = function()
			local lines = { "return {" }
			for _, token in ipairs(TOKENS) do
				local color = Theme[token.Key]
				local r, g, b = toRGB(color)
				table.insert(lines, string.format("\t%s = Color3.fromRGB(%d, %d, %d),", token.Key, r, g, b))
			end
			table.insert(lines, "}")
			print("----- 把下面这段贴到 src/Themes/ 里 -----")
			print(table.concat(lines, "\n"))
			print("---------------------------------------")
		end,
	}

	return self
end

return ThemeEditor
