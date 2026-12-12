--!nocheck
--[[
    Colorpicker · 紧凑方块取色器

    外观：一个色块（48×22）→ 点开是「大正方形 + 右侧竖条色相」，
    不显示 HEX / RGB 文本，和系统自带取色器布局一致。
    值以 Color3 存进 State（存档时序列化成 Color3.fromRGB(...)）。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local PANEL_WIDTH = 186
local PANEL_HEIGHT = 166
local SV_SIZE = 150
local HUE_WIDTH = 14

local function clamp01(value)
	return math.clamp(value, 0, 1)
end

-- Color3 一定自带 ToHSV；这里兼容普通 {R,G,B} 表（测试环境/外部传入）
local function colorToHSV(color)
	local ok, h, s, v = pcall(function()
		return color:ToHSV()
	end)
	if ok and type(h) == "number" then
		return h, s, v
	end

	local r, g, b = color.R or 0, color.G or 0, color.B or 0
	local maxValue = math.max(r, g, b)
	local minValue = math.min(r, g, b)
	local delta = maxValue - minValue
	local hue, saturation = 0, 0
	if maxValue > 0 then
		saturation = delta / maxValue
	end
	if delta > 0 then
		if maxValue == r then
			hue = ((g - b) / delta) % 6
		elseif maxValue == g then
			hue = ((b - r) / delta) + 2
		else
			hue = ((r - g) / delta) + 4
		end
		hue = hue / 6
	end
	return hue, saturation, maxValue
end

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()
	local window = card.Window

	local defaultColor = config.Default
	if typeof(defaultColor) ~= "Color3" and not (type(defaultColor) == "table" and defaultColor.R) then
		defaultColor = Theme.Accent
	end

	if state:Get(key) == nil then
		state:Set(key, defaultColor, true)
	end

	-- ===== 触发器：一个纯色块 =====
	local trigger = Creator.New("TextButton", {
		Name = "Trigger",
		Size = UDim2.fromOffset(48, 22),
		BackgroundColor3 = defaultColor,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1,
		Parent = card.Slot,
	})
	Creator.Corner(trigger, Tokens.Radius)
	local triggerStroke = Creator.Stroke(trigger, Theme.Border, Theme.BorderTransparency)

	-- ===== 面板 =====
	local panel
	local svFrame, svCursor, hueBar, hueHandle
	local opened = false
	local draggingSV = false
	local draggingHue = false

	local hue, saturation, value = 0, 1, 1

	local picker = { Type = "Colorpicker", Opened = false }

	local function repaint(color)
		if color == nil then
			color = defaultColor
		end
		local h, s, v = colorToHSV(color)
		if s > 0.001 then
			hue = h
		end
		saturation, value = s, v

		trigger.BackgroundColor3 = color

		if panel then
			svFrame.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
			svCursor.Position = UDim2.fromScale(saturation, 1 - value)
			hueHandle.Position = UDim2.fromScale(0.5, hue)
		end
	end

	local function updateSV(position)
		local absolute = svFrame.AbsolutePosition
		local size = svFrame.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end

		local s = clamp01((position.X - absolute.X) / size.X)
		local v = 1 - clamp01((position.Y - absolute.Y) / size.Y)
		state:Set(key, Color3.fromHSV(hue, s, v))
	end

	local function updateHue(position)
		local absolute = hueBar.AbsolutePosition
		local size = hueBar.AbsoluteSize
		if size.Y <= 0 then
			return
		end

		local h = clamp01((position.Y - absolute.Y) / size.Y)

		-- 光标拖到最边缘时 saturation=0 或 value=0，颜色恒为白/黑，
		-- 这时拖色相"看起来没反应"，把退化值抬起来，保证一定能看到变化。
		local s = saturation
		local v = value
		if s < 0.02 then
			s = 1
		end
		if v < 0.02 then
			v = 0.6
		end

		state:Set(key, Color3.fromHSV(h, s, v))
	end

	local function buildPanel()
		if panel then
			return
		end

		-- 面板本身必须是"吃输入"的：用 TextButton 而不是 Frame。
		-- 否则面板只是一张透明贴在内容上的图片，点击会穿透到下面的 Card（Card 就是 TextButton），
		-- 表现为「点调色板没反应 / 反而触发了下面的控件 / 光标卡在调色板里」。
		panel = Creator.New("TextButton", {
			Name = "ColorpickerPanel",
			Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
			Visible = false,
			ZIndex = 21,
			Parent = window.Overlay,
		})
		Creator.Corner(panel, Tokens.Radius)
		picker._panelStroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)

		-- 饱和度 / 明度大方块
		svFrame = Creator.New("Frame", {
			Name = "SV",
			Size = UDim2.fromOffset(SV_SIZE, SV_SIZE),
			Position = UDim2.fromOffset(8, 8),
			BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Active = true,
			ZIndex = 22,
			Parent = panel,
		})

		Creator.New("Frame", {
			Name = "White",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 23,
			Parent = svFrame,
		}, {
			Creator.New("UIGradient", {
				Rotation = 0,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})

		Creator.New("Frame", {
			Name = "Black",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 24,
			Parent = svFrame,
		}, {
			Creator.New("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})

		svCursor = Creator.New("Frame", {
			Name = "Cursor",
			Size = UDim2.fromOffset(6, 6),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = false,
			ZIndex = 25,
			Parent = svFrame,
		})
		Creator.Stroke(svCursor, Color3.new(1, 1, 1), 0, 1)

		-- 右侧竖条色相
		hueBar = Creator.New("Frame", {
			Name = "Hue",
			Size = UDim2.fromOffset(HUE_WIDTH, SV_SIZE),
			Position = UDim2.fromOffset(8 + SV_SIZE + 6, 8),
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 30,
			Parent = panel,
		}, {
			Creator.New("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
					ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
					ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
					ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
					ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
					ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
				}),
			}),
		})

		hueHandle = Creator.New("Frame", {
			Name = "HueCursor",
			Size = UDim2.fromOffset(HUE_WIDTH + 4, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			Active = false,
			BorderSizePixel = 0,
			ZIndex = 32,
			Parent = hueBar,
		})

		card.Registry:Connect(svFrame.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				draggingSV = true
				draggingHue = false
				updateSV(input.Position)
			end
		end)

		card.Registry:Connect(hueBar.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				draggingHue = true
				draggingSV = false
				updateHue(input.Position)
			end
		end)

		repaint(state:Get(key))
	end

	local function updateGeometry()
		if not panel then
			return
		end

		local rootPosition = window.Root.AbsolutePosition
		local rootSize = window.Root.AbsoluteSize
		local triggerPosition = trigger.AbsolutePosition
		local triggerSize = trigger.AbsoluteSize

		local x = math.clamp(
			triggerPosition.X - rootPosition.X - (PANEL_WIDTH - triggerSize.X),
			0,
			math.max(rootSize.X - PANEL_WIDTH, 0)
		)

		local y = (triggerPosition.Y - rootPosition.Y) + triggerSize.Y + 4
		if y + PANEL_HEIGHT > rootSize.Y - 4 then
			y = (triggerPosition.Y - rootPosition.Y) - PANEL_HEIGHT - 4
		end
		y = math.clamp(y, 0, math.max(rootSize.Y - PANEL_HEIGHT, 0))

		panel.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	end

	function picker:Open()
		if opened then
			return
		end
		-- 同一时刻只允许一个浮层：先把别的关掉，避免两个面板叠在一起谁也点不动
		if window._activeColorpicker and window._activeColorpicker ~= picker then
			window._activeColorpicker:Close()
		end
		if window._activeDropdown then
			window._activeDropdown:Close()
		end
		buildPanel()
		opened = true
		picker.Opened = true
		draggingSV, draggingHue = false, false
		window._activeColorpicker = picker
		repaint(state:Get(key))
		panel.Visible = true
		updateGeometry()
	end

	function picker:Close()
		if not opened then
			return
		end
		opened = false
		picker.Opened = false
		draggingSV, draggingHue = false, false
		if panel then
			panel.Visible = false
		end
		if window._activeColorpicker == picker then
			window._activeColorpicker = nil
		end
	end

	function picker:SetValue(color)
		state:Set(key, color, true)
	end

	function picker:GetValue()
		return state:Get(key)
	end

	function picker:OnChanged(callback)
		return state:On(key, callback)
	end

	function picker:GetKey()
		return key
	end

	function picker:Destroy()
		picker:Close()
		if panel then
			panel:Destroy()
			panel = nil
		end
		card.Frame:Destroy()
	end

	-- ===== 事件 =====
	card.Registry:Connect(trigger.MouseButton1Click, function()
		if opened then
			picker:Close()
		else
			picker:Open()
		end
	end)

	card.Registry:Connect(trigger:GetPropertyChangedSignal("AbsolutePosition"), function()
		if opened then
			updateGeometry()
		end
	end)

	card.Registry:Connect(window.Root:GetPropertyChangedSignal("Position"), function()
		if opened then
			updateGeometry()
		end
	end)

	card.Registry:Connect(window.Root:GetPropertyChangedSignal("AbsoluteSize"), function()
		if opened then
			updateGeometry()
		end
	end)

	card.Registry:Connect(UserInputService.InputBegan, function(input)
		if not opened then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local function inside(object)
			if not object or not object.Visible then
				return false
			end
			local position = object.AbsolutePosition
			local size = object.AbsoluteSize
			return input.Position.X >= position.X
				and input.Position.X <= position.X + size.X
				and input.Position.Y >= position.Y
				and input.Position.Y <= position.Y + size.Y
		end

		if inside(panel) or inside(trigger) then
			return
		end
		picker:Close()
	end)

	local function mouseHeld()
		local ok, held = pcall(function()
			return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		end)
		return ok and held
	end

	card.Registry:Connect(UserInputService.InputChanged, function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		then
			-- 自愈：已经松手却没收到 InputEnded（切窗口 / 弹系统菜单 / 别处抢焦点）时，
			-- 立刻结束拖动，避免"光标黏在调色板里、鼠标一动颜色就乱跳"
			if (draggingSV or draggingHue)
				and input.UserInputType == Enum.UserInputType.MouseMovement
				and not mouseHeld()
			then
				draggingSV, draggingHue = false, false
				return
			end

			if draggingSV then
				updateSV(input.Position)
			elseif draggingHue then
				updateHue(input.Position)
			end
		end
	end)

	local function stopDragging()
		draggingSV, draggingHue = false, false
	end

	card.Registry:Connect(UserInputService.InputEnded, stopDragging)
	-- 切出游戏再切回来时，InputEnded 可能收不到；这里兜底
	card.Registry:Connect(UserInputService.WindowFocusReleased, stopDragging)

	card.Registry:Add(card.Window:OnTheme(function()
		triggerStroke.Color = Theme.Border
		if panel then
			panel.BackgroundColor3 = Theme.Panel
			panel.BackgroundTransparency = Theme.PanelTransparency
			picker._panelStroke.Color = Theme.Border
		end
		repaint(state:Get(key))
	end))

	picker.Value = repaint
	return picker
end
