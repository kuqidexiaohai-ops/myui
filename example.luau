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

-- ===== 窗口 =====
local Window = Library:Window {
	Title = "MyUI  v" .. Library.Version,
	Size = UDim2.fromOffset(640, 460),
	MinimizeKey = Enum.KeyCode.P, -- 和全局显示/隐藏键（RightControl）分开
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
	Text = "这里是说明文字，可以换行。\n这是说明文字，用来写使用须知。",
}

Aimbot:Divider()

Aimbot:Toggle {
	Name = "aimbot.enabled",
	Text = "Enabled",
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
	Default = "RightControl",
	Mode = "Toggle",
}

Aimbot:Slider {
	Name = "aimbot.fov",
	Text = "FOV",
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
	Values = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" },
	Multi = true,
	Default = { "Head", "Torso" },
}

-- 可折叠分组：展开后里面的控件才可见
local Advanced = Aimbot:Group { Text = "高级选项", Expanded = false }

Advanced:Slider {
	Name = "aimbot.smooth",
	Text = "平滑度",
	Min = 0,
	Max = 20,
	Default = 5,
}

Advanced:Toggle {
	Name = "aimbot.wallcheck",
	Text = "墙体检测",
	Default = true,
}

Advanced:Keybind {
	Name = "aimbot.hidekey",
	Text = "隐藏键",
	Default = "H",
	Mode = "Always",
}

-- ===== Tab 2：Visuals =====
local Visuals = Window:Tab { Name = "Visuals" }
local Esp = Visuals:Section("ESP")

Esp:Toggle { Name = "esp.box", Text = "Box", Default = true }
Esp:Toggle { Name = "esp.name", Text = "Name", Default = true }

Esp:Colorpicker {
	Name = "esp.color",
	Text = "Box Color",
	Default = Color3.fromRGB(96, 205, 255),
}

Esp:Input {
	Name = "esp.tag",
	Text = "Name Tag",
	Default = "player",
	Placeholder = "输入文字…",
	MaxLength = 16,
	Finished = true,
}

Esp:Button {
	Text = "生成 1000 项搜索下拉",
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

-- ===== Tab 3：Heavy（懒加载演示：第一次切过去才创建 50 个开关）=====
local Heavy = Window:Tab { Name = "Heavy" }

Heavy:Paragraph {
	Text = "这个页面用 LazySection 懒加载：切过来之前一个控件都不会创建。",
}

Heavy:LazySection("50 个开关", function(section)
	for index = 1, 50 do
		section:Toggle {
			Name = "heavy.option." .. index,
			Text = "Option " .. index,
			Default = false,
		}
	end
end)

-- ===== Tab 4：Theme（可视化改色）=====
local ThemeTab = Window:Tab { Name = "Theme" }

ThemeTab:Paragraph {
	Text = "选一个颜色，整个界面会跟着它变（深色底、标题栏、Tab、边框都会自动推导）。满意后填名字保存。",
}

Library.ThemeEditor:Build(ThemeTab)

-- ===== Tab 5：Widgets（图片 / 表格 / 树 / 折线图 / 弹窗）=====
local Widgets = Window:Tab { Name = "Widgets" }
local Showcase = Widgets:Section("展示")

Showcase:Paragraph {
	Text = "图片、表格、树、折线图；输入框支持右键（复制 / 粘贴 / 清空）。",
}

Showcase:Image {
	Image = "rbxasset://textures/ui/common/robux.png",
	Height = 84,
}

Showcase:Table {
	Columns = { "项目", "数值" },
	Rows = {
		{ "FPS", "60" },
		{ "Ping", "42ms" },
		{ "版本", Library.Version },
	},
	Height = 110,
}

Showcase:Tree {
	Nodes = {
		{
			Text = "Aimbot",
			Children = {
				{ Text = "FOV" },
				{ Text = "Smoothing" },
				{ Text = "Wall Check" },
			},
		},
		{ Text = "ESP" },
	},
}

Showcase:Plot {
	Values = { 12, 28, 20, 44, 36, 58, 42, 66, 50 },
	Height = 90,
}

Showcase:Button {
	Text = "打开确认弹窗",
	Callback = function()
		Window:Dialog {
			Title = "确认操作",
			Content = "这是一个二次确认弹窗，Esc 也能关闭。",
			Buttons = {
				{
					Title = "确定",
					Callback = function()
						Library:Notify { Title = "已确认", Content = "你点了确定", Duration = 2, Type = "success" }
					end,
				},
				{ Title = "取消" },
			},
		}
	end,
}

-- ===== Tab 6：Settings（存档）=====
local Settings = Window:Tab { Name = "Settings" }

local Appearance = Settings:Section("Appearance")

Appearance:Dropdown {
	Name = "ui.theme",
	Text = "Theme",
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
	end,
}

Appearance:Divider()

Appearance:Button {
	Text = "弹一个错误回调（测试保护）",
	Callback = function()
		error("这是一次故意触发的回调错误")
	end,
}

local Interface = Settings:Section("界面")

Interface:Keybind {
	Name = "ui.togglekey",
	Text = "显示 / 隐藏界面",
	Default = "RightControl",
	Mode = "Toggle",
	ChangedCallback = function(newKey)
		if Enum.KeyCode[newKey] then
			Library:SetToggleKey(Enum.KeyCode[newKey])
		end
	end,
}

Interface:Button {
	Text = "收起 / 展开窗口",
	Callback = function()
		Window:ToggleCollapsed()
	end,
}

Interface:Button {
	Text = "隐藏界面（按 RightControl 恢复）",
	Callback = function()
		Library:SetUIVisible(false)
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
