--!nocheck
--[[
    NumberField · 数值小方框（Drag / Vector 共用）

    交互借自 Iris：
      单击左右拖动改值，Shift ×10、Alt ×0.1
      双击 或 Ctrl+单击 → 变成输入框，回车/失焦提交

    它只负责「一个数字的显示与编辑」，值真正存在 State 里，
    由调用方通过 Get / OnChange / Normalize 三个回调接起来。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("./Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local DOUBLE_CLICK_TIME = 0.32
local DOUBLE_CLICK_DIST = 6
local DRAG_THRESHOLD = 3

local NumberField = {}

local function keyDown(code)
	local ok, down = pcall(function()
		return UserInputService:IsKeyDown(code)
	end)
	return ok and down
end

local function mouseHeld()
	local ok, held = pcall(function()
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	end)
	return ok and held
end

function NumberField.new(config)
	local registry = config.Registry
	local height = tonumber(config.Height) or 20
	local width = tonumber(config.Width) or 58

	-- 显示小数位：优先 Rounding，否则由 Increment 推（0.1 → 1 位）
	local rounding = tonumber(config.Rounding)
	if rounding == nil then
		rounding = 0
		local step = tonumber(config.Increment) or 1
		while step > 0 and step < 1 and rounding < 4 do
			step = step * 10
			rounding = rounding + 1
		end
	end

	local function format(value)
		local multiplier = 10 ^ rounding
		return tostring(math.floor((tonumber(value) or 0) * multiplier + 0.5) / multiplier)
	end

	local frame = Creator.New("TextButton", {
		Name = "NumberField",
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = config.LayoutOrder or 1,
		Parent = config.Parent,
	})
	Creator.Corner(frame, Tokens.Radius)
	local stroke = Creator.Stroke(frame, Theme.Border, Theme.BorderTransparency)

	local label = Creator.New("TextLabel", {
		Name = "Value",
		Text = "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 1, 0),
		Parent = frame,
	})

	local box = Creator.New("TextBox", {
		Name = "Edit",
		Text = "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		Visible = false,
		ZIndex = 2,
		Size = UDim2.fromScale(1, 1),
		Parent = frame,
	})

	local field = { Frame = frame, Label = label, Box = box }

	local dragging = false
	local moved = false
	local editing = false
	local pressX = 0
	local pressValue = 0
	local lastPressTime = 0
	local lastPressX, lastPressY = 0, 0

	local function normalize(value)
		if config.Normalize then
			return config.Normalize(value)
		end
		value = tonumber(value) or 0
		if config.Increment and config.Increment > 0 then
			value = math.floor(value / config.Increment + 0.5) * config.Increment
		end
		if config.Min then
			value = math.max(value, config.Min)
		end
		if config.Max then
			value = math.min(value, config.Max)
		end
		return value
	end

	local function current()
		if type(config.Get) ~= "function" then
			return 0
		end
		return tonumber(config.Get()) or 0
	end

	function field:SetDisplay(value)
		if box.Visible then
			return
		end
		local text = format(value)
		if config.Prefix then
			text = config.Prefix .. " " .. text
		end
		label.Text = text
	end

	function field:BeginEdit()
		if editing then
			return
		end
		editing = true
		dragging = false
		box.Text = tostring(current())
		box.Visible = true
		label.Visible = false
		box:CaptureFocus()
	end

	function field:EndEdit(commit)
		if not editing then
			return
		end
		editing = false
		local typed = tonumber(box.Text)
		box.Visible = false
		label.Visible = true
		if commit and typed ~= nil then
			config.OnChange(normalize(typed))
		else
			field:SetDisplay(current())
		end
	end

	function field:ApplyTheme()
		frame.BackgroundColor3 = Theme.AccentDim
		stroke.Color = Theme.Border
		label.TextColor3 = Theme.Text
		box.TextColor3 = Theme.Text
		box.BackgroundColor3 = Theme.Panel
		field:SetDisplay(current())
	end

	function field:Destroy()
		frame:Destroy()
	end

	-- ===== 拖动 / 双击 =====
	registry:Connect(frame.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		if editing then
			return
		end

		local now = os.clock()
		local px, py = input.Position.X, input.Position.Y
		local dx = px - lastPressX
		local dy = py - lastPressY
		local isDouble = (now - lastPressTime) <= DOUBLE_CLICK_TIME
			and (dx * dx + dy * dy) <= DOUBLE_CLICK_DIST * DOUBLE_CLICK_DIST

		if isDouble or keyDown(Enum.KeyCode.LeftControl) or keyDown(Enum.KeyCode.RightControl) then
			lastPressTime = 0
			field:BeginEdit()
			return
		end

		lastPressTime = now
		lastPressX, lastPressY = px, py
		dragging = true
		moved = false
		pressX = px
		pressValue = current()
	end)

	registry:Connect(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		-- 自愈：松手了却没收到 InputEnded（切窗口 / 弹系统菜单）
		if input.UserInputType == Enum.UserInputType.MouseMovement and not mouseHeld() then
			dragging = false
			return
		end

		local delta = input.Position.X - pressX
		if not moved then
			if math.abs(delta) < DRAG_THRESHOLD then
				return
			end
			moved = true
		end

		local step = tonumber(config.Increment) or 1
		if keyDown(Enum.KeyCode.LeftShift) or keyDown(Enum.KeyCode.RightShift) then
			step = step * 10
		elseif keyDown(Enum.KeyCode.LeftAlt) or keyDown(Enum.KeyCode.RightAlt) then
			step = step * 0.1
		end

		config.OnChange(normalize(pressValue + delta * step))
	end)

	local function stopDrag()
		dragging = false
	end

	registry:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			stopDrag()
		end
	end)
	registry:Connect(UserInputService.WindowFocusReleased, stopDrag)

	registry:Connect(box.FocusLost, function()
		if not editing then
			return
		end
		field:EndEdit(true)
	end)

	field:SetDisplay(current())
	return field
end

return NumberField
