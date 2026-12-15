--!nocheck
--[[
    Colorpicker · 紧凑色块 + 浮层取色器（v2，带透明度）

    触发器：48×22 的色块，透明度直接体现在色块上（半透明时能看到下面的行）
    浮层：  SV 大方块 + 右侧竖条色相 + 再右侧竖条 Alpha
            不显示 HEX / RGB 文本，和系统取色器一致

    值：
      State[key]        = Color3   （存档格式不变，老配置继续能读）
      State[key..".alpha"] = number 0..1（1 = 不透明）

    浮层是 TextButton，会吃掉区域内的所有点击，不会穿透到下面的 Card。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Env = require("../Core/Env")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local PAD = 8
local SV_SIZE = 150
local BAR_WIDTH = 14
local BAR_GAP = 6
local INFO_HEIGHT = 50
local FOOTER_HEIGHT = 128
local PANEL_WIDTH = PAD * 2 + SV_SIZE + BAR_GAP + BAR_WIDTH + BAR_GAP + BAR_WIDTH -- 206
local PANEL_HEIGHT = PAD * 2 + SV_SIZE + INFO_HEIGHT + FOOTER_HEIGHT -- 344

local HUE_X = PAD + SV_SIZE + BAR_GAP
local ALPHA_X = HUE_X + BAR_WIDTH + BAR_GAP

local function clamp01(value)
	value = tonumber(value) or 0
	return math.clamp(value, 0, 1)
end

-- Color3 一定自带 ToHSV；兼容普通 {R,G,B} 表（测试环境 / 外部传入）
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
	local alphaKey = key .. ".alpha"
	local window = card.Window

	local defaultColor = config.Default
	if typeof(defaultColor) ~= "Color3" and not (type(defaultColor) == "table" and defaultColor.R) then
		defaultColor = Theme.Accent
	end
	local defaultAlpha = clamp01(config.DefaultAlpha == nil and 1 or config.DefaultAlpha)
	local onThemeColor = type(card.Library.ApplyBaseColor) == "function"

	local panel
	local shield
	local openedAt = 0
	local closedAt = 0
	local svFrame, svCursor, hueBar, hueHandle, alphaBar, alphaHandle, alphaGradient
	local hexValueLabel, rgbValueLabel, panelTabs, paletteView, modeView
	local paletteButtons, modeButtons = {}, {}
	local panelTabRefs = {}
	local themedObjects = {}
	local selectedPanelView = "palette"
	local opened = false
	local dragging = false
	local dragMode = nil -- "sv" | "hue" | "alpha"

	local hue, saturation, value = 0, 1, 1
	-- 最近一次由本控件写进 State 的颜色（用来区分"外部改色"和"自己拖出来的颜色"）
	local lastEmittedColor = nil

	local picker = { Type = "Colorpicker", Opened = false, Mode = "无" }
	local modeConnection
	local modeClock = os.clock()
	local modeBaseHue, modeBaseSaturation, modeBaseValue = hue, saturation, value

	local function getColor()
		return state:Get(key) or defaultColor
	end

	local function getAlpha()
		return clamp01(state:Get(alphaKey))
	end

	local function setBaseColor(color)
		if onThemeColor then
			card.Library:ApplyBaseColor(color)
		else
			picker:SetValue(color)
		end
	end

	-- ===== 触发器 =====
	local trigger = Creator.New("TextButton", {
		Name = "Trigger",
		Size = UDim2.fromOffset(22, 22),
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

	local function repaint()
		local color = getColor()
		local alpha = getAlpha()

		-- 只有颜色来自外部（SetValue / 读档 / 别的代码）时才从颜色反推 HSV。
		-- 自己拖出来的颜色保留本地 H/S/V：否则拖到 v=0（纯黑）时，
		-- 黑色反推回来 S=0，光标会从右下角突然跳到左下角。
		if lastEmittedColor == nil
			or color.R ~= lastEmittedColor.R
			or color.G ~= lastEmittedColor.G
			or color.B ~= lastEmittedColor.B
		then
			local h, s, v = colorToHSV(color)
			if s > 0.001 then
				hue = h
			end
			saturation, value = s, v
		end
		lastEmittedColor = color

		-- 触发器：透明度直接画出来（能看见底下的行）
		trigger.BackgroundColor3 = color
		trigger.BackgroundTransparency = 1 - alpha
		if hexValueLabel and rgbValueLabel then
			local r = math.floor(color.R * 255 + 0.5)
			local g = math.floor(color.G * 255 + 0.5)
			local b = math.floor(color.B * 255 + 0.5)
			hexValueLabel.Text = string.format("#%02X%02X%02X", r, g, b)
			rgbValueLabel.Text = string.format("%d, %d, %d", r, g, b)
		end

		if not panel then
			return
		end

		triggerStroke.Color = Theme.Border
		svFrame.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		svCursor.Position = UDim2.fromScale(saturation, 1 - value)
		hueHandle.Position = UDim2.fromScale(0.5, hue)
		alphaHandle.Position = UDim2.fromScale(0.5, 1 - alpha)

		alphaGradient.Color = ColorSequence.new(Color3.fromHSV(hue, saturation, value))
		alphaGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		})
	end

	-- ===== 拖动换算 =====
	local function updateSV(position)
		local absolute = svFrame.AbsolutePosition
		local size = svFrame.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local s = clamp01((position.X - absolute.X) / size.X)
		local v = 1 - clamp01((position.Y - absolute.Y) / size.Y)
		-- 本地先记下来，再写 State：Setter 里的 repaint 就不会用 HSV 反推把 S 抹掉
		saturation, value = s, v
		local color = Color3.fromHSV(hue, s, v)
		lastEmittedColor = color
		state:Set(key, color)
	end

	local function updateHue(position)
		local absolute = hueBar.AbsolutePosition
		local size = hueBar.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		local h = clamp01((position.Y - absolute.Y) / size.Y)

		-- 边缘退化：s=0 或 v=0 时颜色恒为白/黑，拖色相"看不出变化"，把退化值抬起来
		local s = saturation
		local v = value
		if s < 0.02 then
			s = 1
		end
		if v < 0.02 then
			v = 0.6
		end
		hue, saturation, value = h, s, v
		local color = Color3.fromHSV(h, s, v)
		lastEmittedColor = color
		state:Set(key, color)
	end

	local function updateAlpha(position)
		local absolute = alphaBar.AbsolutePosition
		local size = alphaBar.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		state:Set(alphaKey, 1 - clamp01((position.Y - absolute.Y) / size.Y))
	end

	local function updateFromInput(position)
		-- 只在浮层范围内（含 10px 容差）响应拖动：
		-- 拖到浮层外面时不再改颜色，也不会继续拖动
		if not panel then
			return
		end
		local absolute = panel.AbsolutePosition
		local size = panel.AbsoluteSize
		local insideX = position.X >= absolute.X - 10 and position.X <= absolute.X + size.X + 10
		local insideY = position.Y >= absolute.Y - 10 and position.Y <= absolute.Y + size.Y + 10
		if not (insideX and insideY) then
			return
		end

		if dragMode == "sv" then
			updateSV(position)
		elseif dragMode == "hue" then
			updateHue(position)
		elseif dragMode == "alpha" then
			updateAlpha(position)
		end
	end

	-- ===== 浮层 =====
	local function buildPanel()
		if panel then
			return
		end

		-- 遮罩：铺满窗口的 TextButton，打开时挡住下面所有控件的点击/悬停。
		-- 面板作为它的**子节点**，天然画在遮罩上面 —— 不依赖 ZIndex 排序，
		-- 这样"点面板"永远命中面板，"点面板以外"才命中遮罩。
		shield = Creator.New("TextButton", {
			Name = "ColorpickerShield",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
			Visible = false,
			ZIndex = 20,
			Parent = window.Overlay,
		})

		-- 必须是 TextButton：Frame 不吞输入，点击会穿透到下面的 Card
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
			Parent = shield,
		})
		Creator.Corner(panel, Tokens.Radius)
		picker.Panel = panel
		picker.Shield = shield
		picker._panelStroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)

		-- 点遮罩（= 面板以外的任何地方）关闭；openedAt 守卫避免"刚打开就被同一次点击关掉"
		card.Registry:Connect(shield.InputBegan, function()
			if not opened then
				return
			end
			if os.clock() - openedAt < 0.18 then
				return
			end
			picker:Close()
		end)

		-- 饱和度 / 明度方块
		svFrame = Creator.New("TextButton", {
			Name = "SV",
			Size = UDim2.fromOffset(SV_SIZE, SV_SIZE),
			Position = UDim2.fromOffset(PAD, PAD),
			BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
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
			Size = UDim2.fromOffset(8, 8),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = false,
			ZIndex = 25,
			Parent = svFrame,
		})
		Creator.Stroke(svCursor, Color3.new(1, 1, 1), 0, 1)
		Creator.Stroke(svCursor, Color3.new(0, 0, 0), 0.5, 3)

		-- 色相条
		hueBar = Creator.New("TextButton", {
			Name = "Hue",
			Size = UDim2.fromOffset(BAR_WIDTH, SV_SIZE),
			Position = UDim2.fromOffset(HUE_X, PAD),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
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
			Size = UDim2.fromOffset(BAR_WIDTH + 4, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Active = false,
			ZIndex = 32,
			Parent = hueBar,
		})
		Creator.Stroke(hueHandle, Color3.new(0, 0, 0), 0.5, 1)

		-- Alpha 条：底色 = 面板色，渐变 = 当前色（下透明 → 上不透明）
		alphaBar = Creator.New("TextButton", {
			Name = "Alpha",
			Size = UDim2.fromOffset(BAR_WIDTH, SV_SIZE),
			Position = UDim2.fromOffset(ALPHA_X, PAD),
			BackgroundColor3 = Theme.Bg,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
			ZIndex = 30,
			Parent = panel,
		})

		local checker = Creator.New("Frame", {
			Name = "AlphaChecker",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.TextMuted,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 31,
			Parent = alphaBar,
		}, {
			Creator.New("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(Theme.Bg, Theme.Panel),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.2, 0),
					NumberSequenceKeypoint.new(0.2, 0.65),
					NumberSequenceKeypoint.new(0.4, 0.65),
					NumberSequenceKeypoint.new(0.4, 0),
					NumberSequenceKeypoint.new(0.6, 0),
					NumberSequenceKeypoint.new(0.6, 0.65),
					NumberSequenceKeypoint.new(0.8, 0.65),
					NumberSequenceKeypoint.new(0.8, 0),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})
		table.insert(themedObjects, { Instance = checker, Role = "checker" })
		alphaGradient = Creator.New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.new(1, 1, 1)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Parent = checker,
		})

		alphaHandle = Creator.New("Frame", {
			Name = "AlphaCursor",
			Size = UDim2.fromOffset(BAR_WIDTH + 4, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Active = false,
			ZIndex = 32,
			Parent = alphaBar,
		})
		Creator.Stroke(alphaHandle, Color3.new(0, 0, 0), 0.5, 1)

		local infoY = PAD + SV_SIZE + 8
		local function makeValueRow(name, valueY, buttonText, copyValue)
			local valueBox = Creator.New("TextLabel", {
				Name = name .. "Value",
				Text = "",
				FontFace = Creator.Font(),
				TextSize = 11,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BackgroundColor3 = Theme.Bg,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
			Position = UDim2.fromOffset(PAD, infoY + valueY),
			Size = UDim2.new(1, -PAD * 2 - 60, 0, 20),
				ZIndex = 23,
				Parent = panel,
			})
			Creator.Stroke(valueBox, Theme.Border, Theme.BorderTransparency)
			table.insert(themedObjects, { Instance = valueBox, Role = "value" })
			local copyButton = Creator.New("TextButton", {
				Name = name .. "Copy",
				Text = buttonText,
				FontFace = Creator.Font(),
				TextSize = 10,
				TextColor3 = Theme.Text,
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -PAD, 0, infoY + valueY),
			Size = UDim2.fromOffset(56, 20),
				ZIndex = 23,
				Parent = panel,
			})
			Creator.Stroke(copyButton, Theme.Border, Theme.BorderTransparency)
			table.insert(themedObjects, { Instance = copyButton, Role = "copy" })
			card.Registry:Connect(copyButton.MouseButton1Click, function()
				local text = copyValue()
				local setter = Env.Global("setclipboard") or Env.Global("toclipboard")
				if type(setter) == "function" then
					pcall(setter, text)
				end
				if type(card.Library.Notify) == "function" then
					card.Library:Notify { Title = "颜色已复制", Content = text, Duration = 2, Type = "success" }
				end
			end)
			return valueBox
		end
		hexValueLabel = makeValueRow("Hex", 0, "复制 HEX", function() return hexValueLabel.Text end)
		rgbValueLabel = makeValueRow("RGB", 24, "复制 RGB", function() return rgbValueLabel.Text end)

		local tabsY = infoY + INFO_HEIGHT
		panelTabs = Creator.New("Frame", {
			Name = "PickerTabs",
			Position = UDim2.fromOffset(PAD, tabsY),
			Size = UDim2.new(1, -PAD * 2, 0, 24),
			BackgroundTransparency = 1,
			ZIndex = 23,
			Parent = panel,
		})
		local function makePanelTab(text, x, viewName)
			local button = Creator.New("TextButton", {
				Name = viewName .. "Tab",
				Text = text,
				FontFace = Creator.Font(),
				TextSize = 11,
				TextColor3 = Theme.TextMuted,
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Position = UDim2.fromOffset(x, 0),
				Size = UDim2.new(0.5, -3, 1, 0),
				ZIndex = 24,
				Parent = panelTabs,
			})
			card.Registry:Connect(button.MouseButton1Click, function()
				selectedPanelView = viewName
				paletteView.Visible = viewName == "palette"
				modeView.Visible = viewName == "mode"
				paletteTab.BackgroundTransparency = viewName == "palette" and 0 or 1
				paletteTab.TextColor3 = viewName == "palette" and Theme.Text or Theme.TextMuted
				modeTab.BackgroundTransparency = viewName == "mode" and 0 or 1
				modeTab.TextColor3 = viewName == "mode" and Theme.Text or Theme.TextMuted
			end)
			return button
		end
		local paletteTab = makePanelTab("调色板", 0, "palette")
		local modeTab = makePanelTab("模式", math.floor(PANEL_WIDTH / 2) - PAD, "mode")
		panelTabRefs = { palette = paletteTab, mode = modeTab }
		paletteButtons = { paletteTab }
		modeButtons = { modeTab }
		table.insert(themedObjects, { Instance = paletteTab, Role = "tab" })
		table.insert(themedObjects, { Instance = modeTab, Role = "tab" })
		paletteTab.BackgroundTransparency = 0
		paletteTab.TextColor3 = Theme.Text
		paletteView = Creator.New("Frame", {
			Name = "PaletteView",
			Position = UDim2.fromOffset(PAD, tabsY + 26),
			Size = UDim2.new(1, -PAD * 2, 0, 24),
			BackgroundTransparency = 1,
			ZIndex = 23,
			Parent = panel,
		})
		modeView = Creator.New("Frame", {
			Name = "ModeView",
			Position = UDim2.fromOffset(PAD, tabsY + 26),
			Size = UDim2.new(1, -PAD * 2, 0, 92),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 23,
			Parent = panel,
		})
		local palette = {
			{ "红", Color3.fromRGB(239, 68, 68) }, { "橙", Color3.fromRGB(249, 115, 22) },
			{ "黄", Color3.fromRGB(234, 179, 8) }, { "绿", Color3.fromRGB(34, 197, 94) },
			{ "青", Color3.fromRGB(20, 184, 166) }, { "蓝", Color3.fromRGB(59, 130, 246) },
			{ "紫", Color3.fromRGB(168, 85, 247) }, { "粉", Color3.fromRGB(236, 72, 153) },
		}
		for index, item in ipairs(palette) do
			local swatch = Creator.New("TextButton", {
				Name = "Swatch" .. index,
				Text = "",
				BackgroundColor3 = item[2],
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Position = UDim2.fromOffset(((index - 1) % 8) * 23, 2),
			Size = UDim2.fromOffset(18, 18),
				ZIndex = 24,
				Parent = paletteView,
			})
			Creator.Stroke(swatch, Theme.Border, Theme.BorderTransparency)
			table.insert(themedObjects, { Instance = swatch, Role = "swatch" })
			card.Registry:Connect(swatch.MouseButton1Click, function()
				setBaseColor(item[2])
			end)
			if index == 1 then
				paletteButtons[2] = swatch
			end
		end
		local modeNames = { "无", "彩虹", "渐变", "振荡", "锯齿", "频闪" }
		local modeDescriptions = { "静态色", "循环色相", "双色往返", "平滑呼吸", "阶梯变化", "快速闪动" }
		modeButtons = {}
		for index, name in ipairs(modeNames) do
			local modeButton = Creator.New("TextButton", {
				Name = "Mode" .. index,
				Text = name .. "  " .. modeDescriptions[index],
				FontFace = Creator.Font(),
				TextSize = 10,
				TextColor3 = Theme.TextMuted,
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Position = UDim2.fromOffset(((index - 1) % 2) * 94, math.floor((index - 1) / 2) * 24),
				Size = UDim2.fromOffset(90, 22),
				ZIndex = 24,
				Parent = modeView,
			})
			table.insert(themedObjects, { Instance = modeButton, Role = "mode" })
			card.Registry:Connect(modeButton.MouseButton1Click, function()
				picker:SetMode(name)
				for _, candidate in ipairs(modeButtons) do
					if candidate:IsA("TextButton") then
						candidate.BackgroundTransparency = candidate == modeButton and 0 or 1
						candidate.TextColor3 = candidate == modeButton and Theme.Text or Theme.TextMuted
					end
				end
			end)
			table.insert(modeButtons, modeButton)
		end

		-- 三个区域的按下事件
		local function bind(target, mode)
			card.Registry:Connect(target.InputBegan, function(input)
				if input.UserInputType ~= Enum.UserInputType.MouseButton1
					and input.UserInputType ~= Enum.UserInputType.Touch
				then
					return
				end
				dragging = true
				dragMode = mode
				if mode == "sv" then
					updateSV(input.Position)
				elseif mode == "hue" then
					updateHue(input.Position)
				else
					updateAlpha(input.Position)
				end
			end)
		end

		bind(svFrame, "sv")
		bind(hueBar, "hue")
		bind(alphaBar, "alpha")

		repaint()
	end

	-- ===== 位置：贴在触发器旁边，横向左对齐、纵向上下翻 =====
	local function updateGeometry()
		if not panel or not window.Root then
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

	local function stopDrag()
		dragging = false
		dragMode = nil
	end

	function picker:Open()
		if opened then
			return
		end
		-- 同一时刻只留一个浮层
		if window._activeColorpicker and window._activeColorpicker ~= picker then
			window._activeColorpicker:Close()
		end
		if window._activeDropdown then
			window._activeDropdown:Close()
		end

		buildPanel()
		opened = true
		openedAt = os.clock()
		picker.Opened = true
		stopDrag()
		window._activeColorpicker = picker
		panel.Visible = true
		paletteView.Visible = selectedPanelView == "palette"
		modeView.Visible = selectedPanelView == "mode"
		if shield then
			shield.Visible = true
		end
		repaint()
		updateGeometry()
	end

	function picker:Close()
		-- 不做 early-return：遮罩/面板任何情况下都必须收起来，
		-- 否则一次异常就会留下"整窗点不动"的透明遮罩。
		opened = false
		picker.Opened = false
		closedAt = os.clock()
		stopDrag()
		if panel then
			panel.Visible = false
		end
		if shield then
			shield.Visible = false
		end
		if window._activeColorpicker == picker then
			window._activeColorpicker = nil
		end
	end

	function picker:Toggle()
		if opened then
			picker:Close()
		else
			picker:Open()
		end
	end

	-- ===== 状态 =====
	state:Define(key, {
		Default = defaultColor,
		Save = config.Name ~= nil,
		Normalize = function(color)
			if typeof(color) == "Color3" then
				return color
			end
			if type(color) == "table" and color.R ~= nil then
				return Color3.new(color.R or 0, color.G or 0, color.B or 0)
			end
			return defaultColor
		end,
		Setter = function()
			repaint()
		end,
		Action = function(color)
			if type(config.Callback) == "function" then
				config.Callback(color, getAlpha())
			end
		end,
	})

	state:Define(alphaKey, {
		Default = defaultAlpha,
		Save = config.Name ~= nil,
		Normalize = clamp01,
		Setter = function()
			repaint()
		end,
	})

	-- ===== 事件 =====
	card.Registry:Connect(trigger.MouseButton1Click, function()
		-- 刚被遮罩关掉时，同一次点击的抬起不要再把它打开（否则会"关了又开"）
		if os.clock() - closedAt < 0.2 then
			return
		end
		picker:Toggle()
	end)

	card.Registry:Connect(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		updateFromInput(input.Position)
	end)

	card.Registry:Connect(UserInputService.InputEnded, stopDrag)
	card.Registry:Connect(UserInputService.WindowFocusReleased, stopDrag)

	-- 点浮层/触发器以外的地方 → 关闭（窗口内由遮罩兜住，这里管窗口外的点击）
	card.Registry:Connect(UserInputService.InputBegan, function(input)
		if not opened then
			return
		end
		if os.clock() - openedAt < 0.18 then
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

	-- 跟着窗口移动 / 缩放 / 滚动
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

	card.Registry:Add(card.Window:OnTheme(function()
		triggerStroke.Color = Theme.Border
		if panel then
			panel.BackgroundColor3 = Theme.Panel
			panel.BackgroundTransparency = Theme.PanelTransparency
			picker._panelStroke.Color = Theme.Border
			alphaBar.BackgroundColor3 = Theme.Bg
			for _, item in ipairs(themedObjects) do
				local object = item.Instance
				if object and object.Parent then
					if item.Role == "value" then
						object.BackgroundColor3 = Theme.Bg
						object.TextColor3 = Theme.Text
					elseif item.Role == "copy" then
						object.BackgroundColor3 = Theme.AccentDim
						object.TextColor3 = Theme.Text
					elseif item.Role == "tab" or item.Role == "mode" then
						object.BackgroundColor3 = Theme.AccentDim
						if item.Role == "tab" then
							local selected = (selectedPanelView == "palette" and object == panelTabRefs.palette)
								or (selectedPanelView == "mode" and object == panelTabRefs.mode)
							object.BackgroundTransparency = selected and 0 or 1
							object.TextColor3 = selected and Theme.Text or Theme.TextMuted
						end
					elseif item.Role == "checker" then
						object.BackgroundColor3 = Theme.TextMuted
					end
				end
			end
		end
		repaint()
	end))

	-- ===== 对外 API =====
	function picker:SetValue(color, alpha)
		state:Set(key, color, true)
		if alpha ~= nil then
			state:Set(alphaKey, alpha, true)
		end
	end

	function picker:GetValue()
		return state:Get(key)
	end

	function picker:SetAlpha(alpha)
		state:Set(alphaKey, alpha, true)
	end

	function picker:GetAlpha()
		return getAlpha()
	end

	function picker:OnChanged(callback)
		local offColor = state:On(key, function(color)
			callback(color, getAlpha())
		end)
		local offAlpha = state:On(alphaKey, function(alpha)
			callback(getColor(), alpha)
		end)
		return function()
			offColor()
			offAlpha()
		end
	end

	function picker:GetKey()
		return key
	end

	function picker:SetMode(name)
		local valid = false
		for _, modeName in ipairs({ "无", "彩虹", "渐变", "振荡", "锯齿", "频闪" }) do
			if modeName == name then
				valid = true
				break
			end
		end
		if not valid then
			return false
		end

		self.Mode = name
		modeClock = os.clock()
		local currentHue, currentSaturation, currentValue = colorToHSV(getColor())
		modeBaseHue, modeBaseSaturation, modeBaseValue = currentHue, currentSaturation, currentValue
		if currentSaturation < 0.001 then
			modeBaseSaturation = 1
		end
		if modeConnection then
			modeConnection:Disconnect()
			modeConnection = nil
		end

		if name ~= "无" then
			modeConnection = game:GetService("RunService").RenderStepped:Connect(function()
				if self.Mode == "无" then
					return
				end
				local elapsed = os.clock() - modeClock
				local animatedHue = modeBaseHue
				local animatedAlpha = getAlpha()
				if self.Mode == "彩虹" then
					animatedHue = (modeBaseHue + elapsed * 0.18) % 1
				elseif self.Mode == "渐变" then
					local blend = (math.sin(elapsed * 2) + 1) / 2
					animatedHue = (modeBaseHue + blend * 0.5) % 1
				elseif self.Mode == "振荡" then
					animatedAlpha = 0.35 + ((math.sin(elapsed * 2.5) + 1) / 2) * 0.65
				elseif self.Mode == "锯齿" then
					local step = math.floor(elapsed * 5) % 12
					animatedHue = (modeBaseHue + step / 12) % 1
				elseif self.Mode == "频闪" then
					animatedAlpha = math.floor(elapsed * 8) % 2 == 0 and 1 or 0.2
				end
				local animatedColor = Color3.fromHSV(animatedHue, modeBaseSaturation, modeBaseValue)
				state:Set(key, animatedColor, true)
				state:Set(alphaKey, animatedAlpha, true)
			end)
		end
		return true
	end

	function picker:Destroy()
		picker:SetMode("无")
		picker:Close()
		if shield then
			shield:Destroy()
			shield = nil
			panel = nil
		elseif panel then
			panel:Destroy()
			panel = nil
		end
		card.Frame:Destroy()
	end

	repaint()
	return picker
end
