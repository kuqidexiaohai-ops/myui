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
local ThemeManager = require("../Core/ThemeManager")
local Env = require("../Core/Env")

local ThemeEditor = {}
ThemeEditor.__index = ThemeEditor

function ThemeEditor.new(library)
	return setmetatable({
		Library = library,
	}, ThemeEditor)
end

function ThemeEditor:SetBaseColor(color, mode)
	return self.Library:ApplyBaseColor(color, mode)
end

function ThemeEditor:Reset()
	self.Library:SetTheme(self.Library:GetTheme())
	return true
end

function ThemeEditor:Build(tab)
	local library = self.Library
	local themeLibrary = library.ThemeLibrary
	local section = tab:Section("主题")

	-- 模式：蓝色 = ImGui 经典深蓝底，白色 = 纯白底。
	local MODE_LABELS = { Dark = "蓝色", Light = "白色" }
	local LABEL_MODES = { ["蓝色"] = "Dark", ["白色"] = "Light" }

	local picker
	local mode = section:Dropdown {
		Text = "模式",
		Values = { "蓝色", "白色" },
		Default = MODE_LABELS[ThemeManager.Mode()] or "蓝色",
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

	mode:OnChanged(function(label)
		local name = LABEL_MODES[label]
		if not name then
			return
		end
		-- 用当前主题色重新推导底/全配色（换模式 = 换深浅，不换色相）
		library:ApplyBaseColor(picker:GetValue(), name)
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

	local status = themeSection:Paragraph { Text = "" }
	local function refreshStatus()
		if type(themeLibrary.Diagnose) ~= "function" then
			status:SetText("主题文件功能不可用（缺少 ThemeLibrary）")
			return
		end
		local diag = themeLibrary:Diagnose()
		if diag.ready then
			status:SetText("存储位置: " .. tostring(diag.folder))
		else
			status:SetText("⚠ 执行器缺少文件函数: " .. table.concat(diag.missing, ", ") .. " —— 主题无法保存")
		end
	end

	local nameInput = themeSection:Input {
		Text = "主题名",
		Default = "MyTheme",
		Placeholder = "MyTheme",
		MaxLength = 24,
	}

	local themeList = themeSection:Dropdown { Text = "已有主题", Values = {}, Searchable = true }

	-- 选中列表项 = 把名字填进输入框。之后所有按钮只认输入框，
	-- 不会再出现"输入了新名字、按钮却操作了列表里旧的那一项"。
	themeList:OnChanged(function(value)
		if type(value) == "string" and value ~= "" then
			nameInput:SetValue(value)
		end
	end)

	local function refresh()
		local names = themeLibrary:List()
		themeList:SetValues(names)
		if #names > 0 and themeList:GetValue() == nil then
			themeList:SetValue(names[1])
		end
		refreshStatus()
	end

	local function targetName()
		return nameInput:GetValue()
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
		Text = "刷新列表",
		Callback = function()
			refresh()
			feedback(true, "已刷新主题列表")
		end,
	}

	themeSection:Button {
		Text = "创建主题",
		Callback = function()
			local name = targetName()
			if type(name) ~= "string" or name == "" then
				feedback(false, "主题名不能为空")
				return
			end
			if themeLibrary:Exists(name) then
				feedback(false, "「" .. name .. "」已存在，用覆盖主题")
				return
			end
			local ok, err = themeLibrary:Save(name)
			feedback(ok, ok and ("已创建: " .. name) or ("创建失败: " .. tostring(err)))
			if ok then
				themeList:SetValue(name)
			end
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
			mode:SetValue(MODE_LABELS[ThemeManager.Mode()] or "蓝色")
			refreshStatus()
		end,
	}

	themeSection:Button {
		Text = "覆盖主题",
		Callback = function()
			local name = targetName()
			local ok, err = themeLibrary:Save(name)
			feedback(ok, ok and ("已覆盖: " .. tostring(name)) or ("覆盖失败: " .. tostring(err)))
			if ok then
				themeList:SetValue(name)
			end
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
			mode:SetValue("蓝色")
			feedback(true, "已恢复默认（蓝色）")
		end,
	}

	-- ===== 主题分享 =====
	local shareInput = themeSection:Input {
		Text = "分享码",
		Default = "",
		Placeholder = "MYUI-THEME:...",
	}

	themeSection:Button {
		Text = "导出主题（复制到剪贴板）",
		Callback = function()
			local code = themeLibrary:Export()
			local setclipboard = Env.Global("setclipboard") or Env.Global("toclipboard")
			if type(setclipboard) == "function" then
				pcall(setclipboard, code)
			end
			print("[MyUI] 主题分享码：" .. code)
			feedback(true, "分享码已复制，也打印在控制台")
		end,
	}

	themeSection:Button {
		Text = "导入主题",
		Callback = function()
			local code = shareInput:GetValue()
			local name = targetName()
			local ok, err = themeLibrary:Import(code, name)
			feedback(ok, ok and ("已导入: " .. tostring(name)) or ("导入失败: " .. tostring(err)))
			refresh()
		end,
	}

	refresh()
	return self
end

return ThemeEditor
