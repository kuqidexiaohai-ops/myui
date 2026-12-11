--!nocheck
--[[
    MyUI 使用示例（v0.6 · 全部控件 + 通知 + 水印 + 主题热切换 + 存档）
    ─────────────────────────────────────────────
    直接整段复制进执行器即可，不需要别的文件。

    关闭：点窗口右上角 ×，或执行 Library:Destroy()
]]

-- 用 loader 加载：它会先查最新提交，再拉那个提交的固定地址（绕过 CDN 分支缓存）
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/loader.luau"))()
print("[MyUI] 库已加载 v" .. Library.Version)

-- 水印（左上角，可拖动）
local watermark = Library:Watermark {
	Position = UDim2.fromOffset(16, 16),
}

-- ===== 窗口 =====
local Window = Library:Window {
	Title = "MyUI  v" .. Library.Version,
	Size = UDim2.fromOffset(640, 460),
}

-- 加载完成提示（右上角卡片）
Library:Notify {
	Title = "MyUI 已加载",
	Content = "版本 " .. Library.Version .. " · 按 Ctrl+F 搜索设置",
	Duration = 5,
	Type = "success",
}

-- ===== Tab 1：Combat =====
local Combat = Window:Tab { Name = "Combat" }
local Aimbot = Combat:Section("Aimbot")

Aimbot:Paragraph {
	Text = "这里是说明文字，可以换行。\n提示：控件支持 Tooltip，鼠标悬停可看详情。",
}

Aimbot:Divider()

Aimbot:Toggle {
	Name = "aimbot.enabled",
	Text = "Enabled",
	Tooltip = "打开后开始自动瞄准（示例，不会真的做事）",
	Default = false,
	Callback = function(value)
		Library:Notify {
			Title = "Aimbot",
			Content = value and "已开启" or "已关闭",
			Duration = 2,
		}
	end,
}

Aimbot:Keybind {
	Name = "aimbot.key",
	Text = "Toggle Key",
	Tooltip = "点一下，然后按你要绑定的键",
	Default = "RightControl",
	Mode = "Toggle",
}

Aimbot:Slider {
	Name = "aimbot.fov",
	Text = "FOV",
	Tooltip = "瞄准范围（像素）",
	Min = 0,
	Max = 360,
	Default = 90,
}

Aimbot:Dropdown {
	Name = "aimbot.target",
	Text = "Target Part",
	Values = { "Head", "Torso", "Closest", "Random" },
	Default = "Head",
}

Aimbot:Dropdown {
	Name = "aimbot.bones",
	Text = "Bones",
	Tooltip = "可以多选",
	Values = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" },
	Multi = true,
	Default = { "Head", "Torso" },
}

-- ===== Tab 2：Visuals =====
local Visuals = Window:Tab { Name = "Visuals" }
local Esp = Visuals:Section("ESP")

Esp:Toggle { Name = "esp.box", Text = "Box", Default = true }
Esp:Toggle { Name = "esp.name", Text = "Name", Default = true }

Esp:Colorpicker {
	Name = "esp.color",
	Text = "Box Color",
	Tooltip = "拖动方块和色相条",
	Default = Color3.fromRGB(96, 205, 255),
}

Esp:Input {
	Name = "esp.tag",
	Text = "Name Tag",
	Default = "player",
	Placeholder = "输入文字…",
	MaxLength = 16,
	Finished = true,
	Tooltip = "只在回车/失焦时触发",
}

Esp:Button {
	Text = "生成 1000 项搜索下拉",
	Tooltip = "只创建 12 个行实例",
	Callback = function()
		local values = {}
		for index = 1, 1000 do
			values[index] = "item_" .. index
		end
		Esp:Dropdown {
			Name = "esp.big",
			Text = "1000 项",
			Values = values,
			Searchable = true,
		}
		Library:Notify {
			Title = "已生成",
			Content = "点右侧下拉试试搜索和滚动",
			Duration = 3,
		}
	end,
}

-- ===== Tab 3：Settings（主题 + 存档）=====
local Settings = Window:Tab { Name = "Settings" }

local Appearance = Settings:Section("Appearance")

Appearance:Dropdown {
	Name = "ui.theme",
	Text = "Theme",
	Tooltip = "热切换，不重建窗口、不丢设置",
	Values = Library:Themes(),
	Default = Library:GetTheme(),
	Callback = function(name)
		local ok, err = Library:SetTheme(name)
		Library:Notify {
			Title = "主题",
			Content = ok and ("已切换到 " .. name) or tostring(err),
			Duration = 2,
			Type = ok and "success" or "error",
		}
	end,
}

Appearance:Input {
	Name = "ui.title",
	Text = "Window Title",
	Default = Window.Title.Text,
	Finished = true,
	Callback = function(value)
		Window.Title.Text = value
		watermark:SetText("MyUI v" .. Library.Version .. "  |  " .. value)
	end,
}

Appearance:Divider()

Appearance:Button {
	Text = "弹一个错误回调（测试保护）",
	Tooltip = "不会崩，只会弹一条错误通知",
	Callback = function()
		error("这是一次故意触发的回调错误")
	end,
}

Library.SaveManager:SetFolder("MyUI/configs")
Library.SaveManager:BuildSection(Settings)

local loaded, loadError = Library.SaveManager:LoadAutoload()
if loaded then
	Library:Notify { Title = "配置", Content = "已自动加载", Duration = 3, Type = "success" }
elseif loadError then
	print("[MyUI] 未自动加载：", loadError)
end

-- 联动示例：开关打开 → 把 FOV 改成 120（其他控件自动刷新）
Library.State:On("aimbot.enabled", function(value)
	if value then
		Library.Options["aimbot.fov"] = 120
	end
end)

print("[MyUI] 试试点『弹一个错误回调』——界面不会崩，右上角会弹错误通知")
