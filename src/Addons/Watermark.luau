--!nocheck
--[[
    Watermark · 角落信息条（FPS / Ping / 版本 / 用户名），可拖动
    用 Heartbeat 更新，不依赖 task，低开销。
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Env = require("../Core/Env")
local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local Watermark = {}

local function readPing()
	local ok, stats = pcall(function()
		return game:GetService("Stats")
	end)
	if not ok or not stats then
		return nil
	end
	local ok2, item = pcall(function()
		return stats.Network.ServerStatsItem["Data Ping"]
	end)
	if not ok2 or not item then
		return nil
	end
	local ok3, value = pcall(function()
		return item:GetValue()
	end)
	if ok3 and type(value) == "number" then
		return math.floor(value)
	end
	return nil
end

function Watermark.new(library, config)
	config = config or {}

	local gui = Creator.New("ScreenGui", {
		Name = "MyUI_Watermark",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999,
	})
	gui.Parent = Env.Container()

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = config.Text or ("MyUI v" .. tostring(library.Version)),
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		Position = config.Position or UDim2.fromOffset(16, 16),
		Parent = gui,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}),
	})
	Creator.Corner(label, Tokens.Radius)
	local stroke = Creator.Stroke(label, Theme.Border, Theme.BorderTransparency)

	-- 拖动
	local dragging = false
	local dragStart, startPos

	local function bindInput(signal, handler)
		local connection = signal:Connect(handler)
		return connection
	end

	local conn1 = bindInput(label.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			dragStart = input.Position
			startPos = label.Position
		end
	end)

	local UserInputService = game:GetService("UserInputService")

	local conn2 = bindInput(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local delta = input.Position - dragStart
		label.Position = UDim2.fromOffset(startPos.X.Offset + delta.X, startPos.Y.Offset + delta.Y)
	end)

	local conn3 = bindInput(game:GetService("UserInputService").InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)

	-- 每秒统计（文字也只在这时重建，避免每帧查 Ping）
	local frames = 0
	local lastClock = os.clock()
	local lastTextUpdate = 0
	local fps = 60
	local lastTheme = nil

	local function format()
		local player = Players.LocalPlayer
		local name = player and player.Name or "?"
		local ping = readPing()
		local pingText = ping and (tostring(ping) .. "ms") or "—"

		if type(config.Format) == "function" then
			local ok, text = pcall(config.Format, {
				Version = library.Version,
				FPS = math.floor(fps),
				Ping = ping,
				Player = name,
				Theme = lastTheme,
			})
			if ok and type(text) == "string" then
				return text
			end
		end

		return string.format("MyUI v%s  |  %d FPS  |  %s  |  %s", tostring(library.Version), math.floor(fps), pingText, name)
	end

	local heartbeat = RunService.Heartbeat:Connect(function()
		frames = frames + 1

		local now = os.clock()
		if now - lastClock >= 1 then
			fps = frames / (now - lastClock)
			frames = 0
			lastClock = now
		end

		-- 主题变了就重新上色
		if lastTheme ~= library:GetTheme() then
			lastTheme = library:GetTheme()
			label.BackgroundColor3 = Theme.Panel
			label.BackgroundTransparency = Theme.PanelTransparency
			label.TextColor3 = Theme.Text
			stroke.Color = Theme.Border
		end

		-- 文字每 0.5 秒重建一次（里面要查 Ping，不能每帧都查）
		if now - lastTextUpdate >= 0.5 then
			lastTextUpdate = now
			label.Text = format()
		end
	end)

	local widget = {
		Gui = gui,
		Label = label,
		Alive = true,
	}

	function widget:SetText(text)
		config.Format = nil
		label.Text = tostring(text)
		config.Text = tostring(text)
	end

	function widget:Destroy()
		if not widget.Alive then
			return
		end
		widget.Alive = false
		heartbeat:Disconnect()
		conn1:Disconnect()
		conn2:Disconnect()
		conn3:Disconnect()
		gui:Destroy()
	end

	return widget
end

return Watermark
