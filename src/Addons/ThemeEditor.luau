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
	local library = self.Library
	local themeLibrary = library.ThemeLibrary
	local section = tab:Section("主题")

	-- 模式：Dark = 纯黑底，Light = 纯白底
	local picker
	local mode = section:Dropdown {
		Text = "模式",
		Values = { "Dark", "Light" },
		Default = (library:GetTheme() == "Light") and "Light" or "Dark",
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
		library:SetTheme(name)
		picker:SetValue(Theme.Accent)
	end)

	section:Button {
		Text = "还原当前模式",
		Callback = function()
			self:Reset()
			picker:SetValue(Theme.Accent)
		end,
	}

	-- ===== 主题文件操作 =====
	local themeSection = tab:Section("主题文件")

	local nameInput = themeSection:Input {
		Text = "主题名",
		Default = "MyTheme",
		MaxLength = 24,
		Finished = true,
	}

	local themeList = themeSection:Dropdown { Text = "已有主题", Values = {}, Searchable = true }

	local function refresh()
		local names = themeLibrary:List()
		themeList:SetValues(names)
		if #names > 0 and themeList:GetValue() == nil then
			themeList:SetValue(names[1])
		end
	end

	local function targetName()
		return themeList:GetValue() or nameInput:GetValue()
	end

	local function feedback(ok, message)
		if type(library.Notify) == "function" then
			pcall(function()
				library:Notify {
					Title = ok and "主题" or "主题失败",
					Content = message,
					Duration = ok and 3 or 5,
					Type = ok and "success" or "error",
				}
			end)
		end
		print("[MyUI] " .. message)
	end

	themeSection:Button {
		Text = "创建主题",
		Callback = function()
			local name = nameInput:GetValue()
			if name == "" then
				feedback(false, "主题名不能为空")
				return
			end
			if themeLibrary:Exists(name) then
				feedback(false, "「" .. name .. "」已存在，用覆盖主题")
				return
			end
			local ok, err = themeLibrary:Save(name)
			feedback(ok, ok and ("已创建: " .. name) or ("创建失败: " .. tostring(err)))
			refresh()
		end,
	}

	themeSection:Button {
		Text = "加载主题",
		Callback = function()
			local name = targetName()
			local ok, err = themeLibrary:Load(name)
			feedback(ok, ok and ("已加载: " .. tostring(name)) or ("加载失败: " .. tostring(err)))
			picker:SetValue(Theme.Accent)
		end,
	}

	themeSection:Button {
		Text = "覆盖主题",
		Callback = function()
			local name = targetName()
			local ok, err = themeLibrary:Save(name)
			feedback(ok, ok and ("已覆盖: " .. tostring(name)) or ("覆盖失败: " .. tostring(err)))
			refresh()
		end,
	}

	themeSection:Button {
		Text = "删除主题",
		Callback = function()
			local name = targetName()
			local ok, err = themeLibrary:Delete(name)
			feedback(ok, ok and ("已删除: " .. tostring(name)) or ("删除失败: " .. tostring(err)))
			refresh()
		end,
	}

	themeSection:Button {
		Text = "设为默认主题",
		Callback = function()
			local name = targetName()
			if not themeLibrary:Exists(name) then
				feedback(false, "主题不存在: " .. tostring(name))
				return
			end
			local ok = themeLibrary:SetDefault(name)
			feedback(ok, ok and ("下次启动使用: " .. name) or "设置失败")
		end,
	}

	themeSection:Button {
		Text = "重置默认主题",
		Callback = function()
			themeLibrary:ClearDefault()
			library:SetTheme("Dark")
			picker:SetValue(Theme.Accent)
			feedback(true, "已恢复默认（Dark）")
		end,
	}

	refresh()
	return self
end

return ThemeEditor
