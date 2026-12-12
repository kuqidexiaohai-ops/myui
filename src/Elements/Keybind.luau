--!nocheck
--[[
    Keybind · 按键绑定
    Mode：
      Toggle  按一下切换开关状态（默认）
      Hold    按住时 GetState() 为 true
      Always  永远 true
    键位存成字符串（"RightControl" / "MB1" / "MB2"），存档天然可读。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()
	local mode = config.Mode or "Toggle"

	local toggled = false
	local picking = false

	local button = Creator.New("TextButton", {
		Name = "Keybind",
		Size = UDim2.fromOffset(110, 22),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1,
		Parent = card.Slot,
	})
	Creator.Corner(button, Tokens.Radius)
	local stroke = Creator.Stroke(button, Theme.Border, Theme.BorderTransparency)

	local label = Creator.New("TextLabel", {
		Text = "…",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -10, 1, 0),
		Position = UDim2.fromOffset(5, 0),
		Parent = button,
	})

	local keybind = { Type = "Keybind", Mode = mode, Value = nil }

	local function prettify(value)
		if value == "MB1" then
			return "Mouse1"
		end
		if value == "MB2" then
			return "Mouse2"
		end
		-- RightControl -> Right Control
		return (string.gsub(tostring(value), "(%l)(%u)", "%1 %2"))
	end

	local function render(value)
		keybind.Value = value
		if not picking then
			label.Text = prettify(value)
		end
	end

	state:Define(key, {
		Default = config.Default or "RightControl",
		Save = config.Name ~= nil,
		Normalize = function(value)
			if typeof(value) == "EnumItem" then
				return value.Name
			end
			return tostring(value)
		end,
		Setter = function(value)
			render(value)
		end,
		Action = function(value)
			if type(config.ChangedCallback) == "function" then
				Safe.Call(config.ChangedCallback, value)
			end
		end,
	})

	local function firePressed()
		if mode == "Toggle" then
			toggled = not toggled
		elseif mode == "Hold" then
			toggled = true
		end
		if type(config.Callback) == "function" then
			Safe.Call(config.Callback, toggled)
		end
		if keybind.Clicked then
			Safe.Call(keybind.Clicked, toggled)
		end
	end

	-- 全局按键匹配
	card.Registry:Connect(UserInputService.InputBegan, function(input)
		if picking then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end

		local current = state:Get(key)
		local pressed

		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode then
			pressed = input.KeyCode.Name
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			pressed = "MB1"
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			pressed = "MB2"
		end

		if pressed and pressed == current then
			firePressed()
		end
	end)

	-- 点击开始监听新键位
	card.Registry:Connect(button.MouseButton1Click, function()
		if picking then
			return
		end
		picking = true
		label.Text = "按一个键…"

		task.delay(0.15, function()
			UserInputService.InputBegan:Once(function(input)
				if not picking then
					return
				end

				local captured
				if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode then
					captured = input.KeyCode.Name
				elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
					captured = "MB1"
				elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
					captured = "MB2"
				end

				picking = false
				if captured then
					state:Set(key, captured)
				else
					render(state:Get(key))
				end
			end)
		end)
	end)

	card.Registry:Connect(button.MouseEnter, function()
		Motion.To(button, { BackgroundColor3 = Theme.ButtonHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
	end)

	card.Registry:Connect(button.MouseLeave, function()
		Motion.To(button, {
			BackgroundColor3 = Theme.AccentDim,
			BackgroundTransparency = Theme.AccentDimTransparency,
		}, Tokens.AnimFast)
	end)

	function keybind:GetState()
		if mode == "Always" then
			return true
		end

		local current = state:Get(key)

		if mode == "Hold" then
			if current == "MB1" then
				return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
			end
			if current == "MB2" then
				return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			end
			local ok, isDown = pcall(function()
				return UserInputService:IsKeyDown(Enum.KeyCode[current])
			end)
			return ok and isDown == true
		end

		return toggled
	end

	function keybind:SetValue(value)
		state:Set(key, value, true)
	end

	function keybind:GetValue()
		return state:Get(key)
	end

	function keybind:OnChanged(callback)
		return state:On(key, callback)
	end

	function keybind:OnClick(callback)
		keybind.Clicked = callback
	end

	function keybind:GetKey()
		return key
	end

	function keybind:Destroy()
		card.Frame:Destroy()
	end

	card.Registry:Add(card.Window:OnTheme(function()
		button.BackgroundColor3 = Theme.AccentDim
		button.BackgroundTransparency = Theme.AccentDimTransparency
		label.TextColor3 = Theme.Text
		label.TextTransparency = Theme.TextTransparency
		stroke.Color = Theme.Border
	end))

	return keybind
end
