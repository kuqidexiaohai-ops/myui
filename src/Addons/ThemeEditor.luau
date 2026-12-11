--!nocheck
--[[
    ThemeEditor · 一体化调色

    设计思路：不再一屏摆 14 个色块，而是
      ① 选「要改哪一项」  →  ② 用一个调色框改颜色  →  ③ 保存成主题
    拖动调色框时整个界面实时变色（原地改 palette + 通知窗口重刷，不重建 UI）。

    也可以纯代码用：
      Library.ThemeEditor:SetToken("Accent", Color3.fromRGB(255, 120, 90))
]]

local Theme = require("../Theme")

local ThemeEditor = {}
ThemeEditor.__index = ThemeEditor

-- 想加更多可编辑项，往这里加（Key 必须和 Themes/Dark.luau 一致）
local TOKENS = {
	{ Key = "Accent", Text = "强调色" },
	{ Key = "Bg", Text = "窗口底色" },
	{ Key = "Panel", Text = "浮层底色" },
	{ Key = "Border", Text = "边框" },
	{ Key = "TitleBg", Text = "标题栏" },
	{ Key = "TitleBgActive", Text = "标题栏（聚焦）" },
	{ Key = "Text", Text = "主文字" },
	{ Key = "TextMuted", Text = "次要文字" },
	{ Key = "AccentDim", Text = "强调色（暗）" },
	{ Key = "Tab", Text = "Tab 底色" },
	{ Key = "TabActive", Text = "Tab 选中" },
	{ Key = "RowHover", Text = "行悬停" },
	{ Key = "Separator", Text = "分隔线" },
	{ Key = "Scrollbar", Text = "滚动条" },
}

local function isColor(value)
	if typeof(value) == "Color3" then
		return true
	end
	return type(value) == "table" and value.R ~= nil and value.G ~= nil and value.B ~= nil
end

local function toRGB(color)
	return math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5)
end

function ThemeEditor.new(library)
	return setmetatable({
		Library = library,
		Editing = TOKENS[1].Key,
	}, ThemeEditor)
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

function ThemeEditor:Snapshot()
	local copy = {}
	for key, value in pairs(Theme) do
		copy[key] = value
	end
	return copy
end

function ThemeEditor:Build(tab)
	local section = tab:Section("主题设置")

	-- 名称 → token 的映射
	local names = {}
	local byName = {}
	for _, token in ipairs(TOKENS) do
		names[#names + 1] = token.Text
		byName[token.Text] = token
	end

	-- ① 选一项
	local selector = section:Dropdown {
		Text = "编辑项目",
		Values = names,
		Default = names[1],
		Searchable = true,
	}

	-- ② 一个调色框改它
	local picker = section:Colorpicker {
		Text = "颜色",
		Default = Theme[self.Editing],
		Callback = function(color)
			self:SetToken(self.Editing, color)
		end,
	}

	selector:OnChanged(function(name)
		local token = byName[name]
		if not token then
			return
		end
		self.Editing = token.Key
		picker:SetValue(Theme[token.Key])
	end)

	self.Selector = selector
	self.Picker = picker

	-- ③ 存成主题
	local nameInput = section:Input {
		Text = "主题名称",
		Default = "MyTheme",
		MaxLength = 24,
		Finished = true,
	}

	section:Button {
		Text = "保存为自定义主题",
		Callback = function()
			local name = nameInput:GetValue()
			if name == "" then
				name = "MyTheme"
			end
			self.Library:RegisterTheme(name, self:Snapshot())
			self.Library:SetTheme(name)
			if type(self.Library.Notify) == "function" then
				self.Library:Notify {
					Title = "主题已保存",
					Content = name .. " · 可用 Library:SetTheme(\"" .. name .. "\") 切回",
					Duration = 4,
					Type = "success",
				}
			end
		end,
	}

	section:Button {
		Text = "还原为当前预设",
		Callback = function()
			self:Reset()
			picker:SetValue(Theme[self.Editing])
		end,
	}

	section:Button {
		Text = "导出为 Lua 代码（看控制台）",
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
