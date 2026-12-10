--!nocheck
--[[
    MyUI 使用示例（v0.3 · 状态层 + 存档）
    ─────────────────────────────────────────────
    直接整段复制进执行器即可，不需要别的文件。

    关闭：点窗口右上角 ×，或执行 Library:Destroy()
]]

local SOURCE = "https://cdn.jsdelivr.net/gh/kuqidexiaohai-ops/myui@main/dist/MyUI.luau"

local Library = loadstring(game:HttpGet(SOURCE))()
print("[MyUI] 库已加载 v" .. Library.Version)

local Window = Library:Window {
	Title = "MyUI  v" .. Library.Version,
	Size = UDim2.fromOffset(620, 440),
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

Aimbot:Slider {
	Name = "aimbot.fov",
	Text = "FOV",
	Min = 0,
	Max = 360,
	Default = 90,
	Callback = function(value)
		print("[MyUI] fov =", value)
	end,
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
		print("[MyUI] 已生成：只创建 12 个行实例，试试搜索和滚动")
	end,
}

-- ===== Tab 3：Configs（存档，自动生成整套 UI）=====
local Configs = Window:Tab { Name = "Configs" }
Library.SaveManager:SetFolder("MyUI/configs")
Library.SaveManager:BuildSection(Configs)

-- 启动时自动加载上次标记的配置（没有就算了）
local loaded, loadError = Library.SaveManager:LoadAutoload()
if loaded then
	print("[MyUI] 已自动加载配置")
elseif loadError then
	print("[MyUI] 未自动加载：", loadError)
end

-- 联动示例：开关变化 → 改另一个值（状态层让这变得很简单）
Library.State:On("aimbot.enabled", function(value)
	if value then
		Library.Options["aimbot.fov"] = 120
	end
end)

print("[MyUI] 用法：Library.Options['aimbot.enabled'] / Library.State:Get(...) / Library.SaveManager:Save('name')")
