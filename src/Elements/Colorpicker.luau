--!nocheck
--[[
    Colorpicker · 取色器
    面板：饱和度/明度方块 + 色相条 + 预览
    拖动即实时改色；面板挂在 Window.Overlay 上，不会被裁剪。
    值以 Color3 存进 State（存档时序列化成 Color3.fromRGB(...)）。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local PANEL_WIDTH = 176
local PANEL_HEIGHT = 148

local function clamp01(value)
	return math.clamp(value, 0, 1)
end

local function toHex(color)
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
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

	-- ===== 触发器（一行色块 + hex）=====
	local trigger = Creator.New("TextButton", {
		Name = "Trigger",
		Size = UDim2.fromOffset(160, 22),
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

	local hexLabel = Creator.New("TextLabel", {
		Text = "#000000",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = 0,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Parent = trigger,
	})

	-- ===== 面板 =====
	local panel
	local svFrame, svCursor, hueBar, hueHit, hueHandle, preview
	local opened = false
	local draggingSV = false
	local draggingHue = false

	local hue, saturation, value = 0, 1, 1

	local picker = { Type = "Colorpicker", Opened = false }

	local function repaint(color)
		local h, s, v = colorToHSV(color)
		if s > 0.001 then
			hue = h
		end
		saturation, value = s, v

		trigger.BackgroundColor3 = color
		local luminance = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
		hexLabel.Text = toHex(color)
		hexLabel.TextColor3 = luminance > 0.55 and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)

		if panel then
			svFrame.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
			svCursor.Position = UDim2.fromScale(saturation, 1 - value)
			hueHandle.Position = UDim2.fromScale(hue, 0.5)
			preview.BackgroundColor3 = color
		end
	end

	state:Define(key, {
		Default = defaultColor,
		Save = config.Name ~= nil,
		Normalize = function(color)
			if typeof(color) == "Color3" then
				return color
			end
			-- 兼容测试环境/自定义 Color3 实现
			if type(color) == "table" and color.R and color.G and color.B then
				return color
			end
			return defaultColor
		end,
		Setter = function(color)
			repaint(color)
		end,
		Action = function(color)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, color)
			end
		end,
	})

	-- ===== 面板几何 =====
	local function updateGeometry()
		if not panel then
			return
		end
		local rootPosition = window.Root.AbsolutePosition
		local rootSize = window.Root.AbsoluteSize
		local triggerPosition = trigger.AbsolutePosition
		local triggerSize = trigger.AbsoluteSize

		local x = math.clamp(triggerPosition.X - rootPosition.X, 0, math.max(rootSize.X - PANEL_WIDTH, 0))
		local y = (triggerPosition.Y - rootPosition.Y) + triggerSize.Y + 2

		if y + PANEL_HEIGHT > rootSize.Y - 4 then
			y = (triggerPosition.Y - rootPosition.Y) - PANEL_HEIGHT - 2
		end
		if y < 0 then
			y = 0
		end

		panel.Position = UDim2.fromOffset(x, y)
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
		local absolute = hueHit.AbsolutePosition
		local size = hueHit.AbsoluteSize
		if size.X <= 0 then
			return
		end
		local h = clamp01((position.X - absolute.X) / size.X)
		state:Set(key, Color3.fromHSV(h, saturation, value))
	end

	local function buildPanel()
		if panel then
			return
		end

		panel = Creator.New("Frame", {
			Name = "ColorpickerPanel",
			Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Visible = false,
			ZIndex = 21,
			Parent = window.Overlay,
		})
		Creator.Corner(panel, Tokens.Radius)
		local panelStroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)
		picker._panelStroke = panelStroke

		-- 饱和度/明度方块
		svFrame = Creator.New("Frame", {
			Name = "SV",
			Size = UDim2.fromOffset(160, 90),
			Position = UDim2.fromOffset(8, 8),
			BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
			BorderSizePixel = 0,
			ClipsDescendants = true,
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

		-- 色相条：外面套一个更高的透明命中区，避免被上面的方块/光标挡住
		hueHit = Creator.New("Frame", {
			Name = "HueHit",
			Size = UDim2.fromOffset(160, 18),
			Position = UDim2.fromOffset(8, 102),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 30,
			Parent = panel,
		})

		hueBar = Creator.New("Frame", {
			Name = "Hue",
			Size = UDim2.fromOffset(160, 12),
			Position = UDim2.fromOffset(0, 3),
			BorderSizePixel = 0,
			ZIndex = 31,
			Parent = hueHit,
		}, {
			Creator.New("UIGradient", {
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
			Size = UDim2.fromOffset(4, 16),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 32,
			Parent = hueBar,
		})

		-- 预览
		preview = Creator.New("Frame", {
			Name = "Preview",
			Size = UDim2.fromOffset(160, 16),
			Position = UDim2.fromOffset(8, 124),
			BorderSizePixel = 0,
			ZIndex = 22,
			Parent = panel,
		})
		Creator.Stroke(preview, Theme.Border, Theme.BorderTransparency)

		card.Registry:Connect(svFrame.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				draggingSV = true
				draggingHue = false
				updateSV(input.Position)
			end
		end)

		card.Registry:Connect(hueHit.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				draggingHue = true
				draggingSV = false
				updateHue(input.Position)
			end
		end)

		card.Registry:Connect(UserInputService.InputChanged, function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseMovement
				and input.UserInputType ~= Enum.UserInputType.Touch
			then
				return
			end
			if draggingSV then
				updateSV(input.Position)
			end
			if draggingHue then
				updateHue(input.Position)
			end
		end)

		card.Registry:Connect(UserInputService.InputEnded, function()
			draggingSV = false
			draggingHue = false
		end)
	end

	-- ===== 打开 / 关闭 =====
	function picker:Open()
		if opened then
			return
		end
		if window._activeDropdown then
			window._activeDropdown:Close()
		end
		buildPanel()
		opened = true
		picker.Opened = true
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

	card.Registry:Add(card.Window:OnTheme(function()
		triggerStroke.Color = Theme.Border
		if panel then
			panel.BackgroundColor3 = Theme.Panel
			panel.BackgroundTransparency = Theme.PanelTransparency
			picker._panelStroke.Color = Theme.Border
			preview.BorderColor3 = Theme.Border
		end
		repaint(state:Get(key))
	end))

	return picker
end
