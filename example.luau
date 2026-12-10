--!nocheck
--[[
    MyUI 使用示例（v0.4 · 全部控件 + 状态层 + 存档）
    ─────────────────────────────────────────────
    直接整段复制进执行器即可，不需要别的文件。

    关闭：点窗口右上角 ×，或执行 Library:Destroy()
]]

-- 用 loader 加载：它会自动查最新提交，永远拿到最新版（绕过 CDN 分支缓存）
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/loader.luau"))()
print("[MyUI] 库已加载 v" .. Library.Version)

local Window = Library:Window {
	Title = "MyUI  v" .. Library.Version,
	Size = UDim2.fromOffset(640, 460),
}

-- ===== Tab 1：Combat =====
local Combat = Window:Tab { Name = "Combat" }
local Aimbot = Combat:Section("Aimbot")

Aimbot:Toggle {
	Name = "aimbot.enabled",
	Text = "Enabled",
	Default = false,
	Callback = function(value)
		print("[MyUI] aimbot.enabled =", value)
	end,
}

Aimbot:Keybind {
	Name = "aimbot.key",
	Text = "Toggle Key",
	Default = "RightControl",
	Mode = "Toggle",
	Callback = function(state)
		print("[MyUI] 按键触发，状态 =", state)
	end,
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

-- ===== Tab 2：Visuals =====
local Visuals = Window:Tab { Name = "Visuals" }
local Esp = Visuals:Section("ESP")

Esp:Toggle { Name = "esp.box", Text = "Box", Default = true }
Esp:Toggle { Name = "esp.name", Text = "Name", Default = true }

Esp:Colorpicker {
	Name = "esp.color",
	Text = "Box Color",
	Default = Color3.fromRGB(96, 205, 255),
	Callback = function(color)
		print("[MyUI] 颜色 =", color)
	end,
}

Esp:Input {
	Name = "esp.tag",
	Text = "Name Tag",
	Default = "player",
	Placeholder = "输入文字…",
	MaxLength = 16,
	Finished = true, -- 只在回车/失焦时触发
	Callback = function(value)
		print("[MyUI] 名称 =", value)
	end,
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
		print("[MyUI] 已生成：只创建 12 个行实例")
	end,
}

-- ===== Tab 3：Configs（存档）=====
local Configs = Window:Tab { Name = "Configs" }
Library.SaveManager:SetFolder("MyUI/configs")
Library.SaveManager:BuildSection(Configs)

local loaded, loadError = Library.SaveManager:LoadAutoload()
if loaded then
	print("[MyUI] 已自动加载配置")
elseif loadError then
	print("[MyUI] 未自动加载：", loadError)
end

-- 联动示例：开关打开 → 把 FOV 改成 120（其他控件自动刷新）
Library.State:On("aimbot.enabled", function(value)
	if value then
		Library.Options["aimbot.fov"] = 120
	end
end)

print("[MyUI] 用法：Library.Options['aimbot.enabled'] / Library.State:Get(...) / Library.SaveManager:Save('name')")
