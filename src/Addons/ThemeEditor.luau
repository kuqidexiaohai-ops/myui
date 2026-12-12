--!nocheck
--[[
    ThemeEditor · 便捷式配色

    只要一个调色框：选什么颜色，整个 UI 立刻跟着它走。
    内部用 ThemeFactory 由这一个颜色推导出深色底、标题栏、Tab、边框等一整套配色，
    所以不需要用户逐项去调。

    也可以代码调用：
      Library:ApplyBaseColor(Color3.fromRGB(120, 180, 255))
]]

local Theme = require("../Theme")

local ThemeEditor = {}
ThemeEditor.__index = ThemeEditor

local function toRGB(color)
	return math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5)
end

function ThemeEditor.new(library)
	return setmetatable({
		Library = library,
	}, ThemeEditor)
end

function ThemeEditor:SetBaseColor(color)
	return self.Library:ApplyBaseColor(color)
end

function ThemeEditor:Reset()
	self.Library:SetTheme(self.Library:GetTheme())
	return true
end

function ThemeEditor:Build(tab)
	local section = tab:Section("主题")

	-- 模式：Dark = 纯黑底，Light = 纯白底
	local picker
	local mode = section:Dropdown {
		Text = "模式",
		Values = { "Dark", "Light" },
		Default = (self.Library:GetTheme() == "Light") and "Light" or "Dark",
	}

	picker = section:Colorpicker {
		Text = "主题色",
		Default = Theme.Accent,
		Callback = function(color)
			self:SetBaseColor(color)
		end,
	}
	self.Picker = picker
	self.Mode = mode

	mode:OnChanged(function(name)
		self.Library:SetTheme(name)
		picker:SetValue(Theme.Accent)
	end)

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

			local copy = {}
			for key, value in pairs(Theme) do
				copy[key] = value
			end
			self.Library:RegisterTheme(name, copy)
			self.Library:SetTheme(name)

			if type(self.Library.Notify) == "function" then
				self.Library:Notify {
					Title = "主题已保存",
					Content = name .. " · 用 Library:SetTheme(\"" .. name .. "\") 切回",
					Duration = 4,
					Type = "success",
				}
			end
		end,
	}

	section:Button {
		Text = "还原默认",
		Callback = function()
			self:Reset()
			picker:SetValue(Theme.Accent)
		end,
	}

	section:Button {
		Text = "导出为 Lua 代码（看控制台）",
		Callback = function()
			local lines = { "return {" }
			for _, key in ipairs({ "Accent", "Bg", "Panel", "Border", "TitleBg", "TitleBgActive", "Text", "TextMuted", "AccentDim", "Tab", "TabActive", "RowHover", "Separator", "Scrollbar" }) do
				local r, g, b = toRGB(Theme[key])
				table.insert(lines, string.format("\t%s = Color3.fromRGB(%d, %d, %d),", key, r, g, b))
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
