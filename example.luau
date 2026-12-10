--!nocheck
--[[
    MyUI 使用示例
    ─────────────────────────────────────────────
    执行方式（二选一）：
      A) 本地热重载（推荐，改完重跑就是最新版）
         1. 在 MyUI 目录里跑： python -m http.server 8088
         2. 执行：
            loadstring(game:HttpGet("http://127.0.0.1:8088/dist/MyUI.luau?t=" .. os.time()))()

      B) 读本地文件（执行器 workspace 目录）
         loadstring(readfile("MyUI/dist/MyUI.luau"))()

    关闭：点窗口右上角 ×，或执行 Library:Destroy()
]]

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/dist/MyUI.luau?t=" .. os.time()))()

local Window = Library:Window {
	Title = "MyUI  v" .. Library.Version,
	Size = UDim2.fromOffset(620, 420),
	-- Size = UDim2.fromOffset(760, 500),  -- 想要大一点就改这里
}

-- ===== Tab 1 =====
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
	Rounding = 0,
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
	Callback = function(value)
		print("[MyUI] smooth =", value)
	end,
}

Aimbot:Toggle {
	Name = "aimbot.wallcheck",
	Text = "Wall Check",
	Default = true,
}

-- ===== Tab 2 =====
local Visuals = Window:Tab { Name = "Visuals" }
local Esp = Visuals:Section("ESP")

Esp:Toggle { Name = "esp.box", Text = "Box", Default = true }
Esp:Toggle { Name = "esp.name", Text = "Name", Default = true }
Esp:Toggle { Name = "esp.health", Text = "Health Bar", Default = false }

Visuals:Button {
	Text = "Apply Changes",
	Callback = function()
		print("[MyUI] applied")
	end,
}

Visuals:Button {
	Text = "Unload UI",
	Callback = function()
		Library:Destroy()
	end,
}

print("[MyUI] 已加载，Options 可这样读： Library.Options['aimbot.enabled']")
