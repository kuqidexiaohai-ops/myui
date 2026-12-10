--!nocheck
--[[
    Tooltip · 悬停提示
    每个窗口一个共享面板（懒创建），挂在 Overlay 上。
    鼠标/手指停在控件上 TooltipDelay 秒后出现，跟随光标、自动避开屏幕边缘。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Device = require("../Core/Device")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local Tooltip = {}

local function ensurePanel(window)
	if window._tooltipPanel then
		return window._tooltipPanel
	end

	local panel = Creator.New("Frame", {
		Name = "Tooltip",
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 40,
		Parent = window.Overlay,
	}, {
		Creator.New("UIPadding", {
			PaddingTop = UDim.new(0, 5),
			PaddingBottom = UDim.new(0, 5),
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}),
	})

	Creator.Corner(panel, Tokens.Radius)
	local stroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Parent = panel,
	})

	local constraint = Creator.New("UISizeConstraint", {
		MaxSize = Vector2.new(Tokens.TooltipMaxWidth, 200),
		Parent = panel,
	})

	window._tooltipPanel = panel
	window._tooltipStroke = stroke
	window._tooltipLabel = label
	window._tooltipConstraint = constraint

	window:OnTheme(function()
		panel.BackgroundColor3 = Theme.Panel
		label.TextColor3 = Theme.Text
		stroke.Color = Theme.Border
	end)

	return panel
end

local function place(window)
	local panel = window._tooltipPanel
	if not panel then
		return
	end

	local viewport = Device.Viewport()
	local mouse = UserInputService:GetMouseLocation()
	local size = panel.AbsoluteSize

	local x = mouse.X + 14
	local y = mouse.Y + 18

	if x + size.X > viewport.X - 8 then
		x = mouse.X - size.X - 14
	end
	if y + size.Y > viewport.Y - 8 then
		y = mouse.Y - size.Y - 18
	end

	panel.Position = UDim2.fromOffset(math.max(6, x), math.max(6, y))
end

-- 挂到一个控件上；返回取消函数
function Tooltip.Attach(window, object, text, options)
	if type(text) ~= "string" or text == "" then
		return nil
	end
	options = options or {}

	local delayed = nil
	local token = 0

	local function hide()
		token = token + 1
		if delayed then
			delayed = nil
		end
		if window._tooltipPanel then
			window._tooltipPanel.Visible = false
		end
	end

	local function show()
		local panel = ensurePanel(window)
		window._tooltipLabel.Text = text
		window._tooltipLabel.TextWrapped = true
		panel.Visible = true
		place(window)
	end

	local connections = {}

	table.insert(connections, object.MouseEnter:Connect(function()
		token = token + 1
		local current = token
		task.delay(options.Delay or Tokens.TooltipDelay, function()
			if current == token then
				show()
			end
		end)
	end))

	table.insert(connections, object.MouseLeave:Connect(hide))
	table.insert(connections, object.MouseButton1Down:Connect(hide))

	return function()
		for _, connection in ipairs(connections) do
			if connection.Connected then
				connection:Disconnect()
			end
		end
		hide()
	end
end

return Tooltip
