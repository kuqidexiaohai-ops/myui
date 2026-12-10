--!nocheck
--[[
    MyUI 使用示例（v0.2 · 含下拉框）
    ─────────────────────────────────────────────
    直接整段复制进执行器即可，不需要别的文件。

    关闭：点窗口右上角 ×，或执行 Library:Destroy()
]]

local SOURCE = "https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/dist/MyUI.luau?t="

local Library = loadstring(game:HttpGet(SOURCE .. os.time()))()
print("[MyUI] 库已加载 v" .. Library.Version)

local Window = Library:Window {
	Title = "MyUI  v" .. Library.Version,
	Size = UDim2.fromOffset(620, 420),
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

Aimbot:Slider {
	Name = "aimbot.smooth",
	Text = "Smoothing",
	Min = 0,
	Max = 1,
	Default = 0.25,
	Rounding = 2,
}

-- 单选下拉
Aimbot:Dropdown {
	Name = "aimbot.target",
	Text = "Target Part",
	Values = { "Head", "Torso", "Closest", "Random" },
	Default = "Head",
	Callback = function(value)
		print("[MyUI] target =", value)
	end,
}

-- 多选下拉
Aimbot:Dropdown {
	Name = "aimbot.bones",
	Text = "Bones",
	Values = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" },
	Multi = true,
	Default = { "Head", "Torso" },
	Callback = function(value)
		local list = {}
		for bone in pairs(value) do
			list[#list + 1] = bone
		end
		print("[MyUI] bones =", table.concat(list, ", "))
	end,
}

-- ===== Tab 2：Visuals =====
local Visuals = Window:Tab { Name = "Visuals" }
local Esp = Visuals:Section("ESP")

Esp:Toggle { Name = "esp.box", Text = "Box", Default = true }
Esp:Toggle { Name = "esp.name", Text = "Name", Default = true }
Esp:Toggle { Name = "esp.health", Text = "Health Bar", Default = false }

-- 带搜索的大数据下拉（性能演示：1000 项）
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
			Callback = function(value)
				print("[MyUI] big =", value)
			end,
		}
		print("[MyUI] 已生成，点右侧下拉试试搜索/滚动（只创建了 12 个行实例）")
	end,
}

Visuals:Button {
	Text = "Unload UI",
	Callback = function()
		Library:Destroy()
	end,
}

print("[MyUI] 窗口已创建。Options 可这样读： Library.Options['aimbot.enabled']")
