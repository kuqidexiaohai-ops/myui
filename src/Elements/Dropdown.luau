--!nocheck
--[[
    Dropdown · 下拉框（虚拟列表 + 搜索 + 单选/多选）

    值统一存在 Library.State：
      用户点选 → state:Set(key, value)        → 触发 Callback
      程序设定 → dropdown:SetValue(v)          → 静默刷新
      读档     → state:Restore(...)            → 静默刷新

    面板挂在 Window.Overlay 上（不在 ScrollingFrame 里），所以不会被裁剪；
    1000 项只创建十几个行实例，滚动时复用。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local ROW_HEIGHT = 26
local MAX_PANEL_HEIGHT = 260
local OVERSCAN = 2
local MIN_PANEL_WIDTH = 180

return function(card, config)
	local window = card.Window
	local registry = card.Registry
	local library = card.Library
	local state = library.State
	local key = config.Name or state:NextKey()

	local multi = config.Multi == true
	local searchable = config.Searchable == true

	local displayer = config.Displayer or function(value)
		local kind = typeof(value)
		if kind == "Instance" then
			return value.Name
		end
		if kind == "EnumItem" then
			return value.Name
		end
		if kind == "string" then
			return value
		end
		return tostring(value)
	end

	-- ===== 数据 =====
	local items = {}
	local function rebuildItems(values)
		items = {}
		local list = values or {}
		if #list > 0 then
			for index = 1, #list do
				items[index] = { value = list[index], text = displayer(list[index]) }
			end
		else
			for _, value in pairs(list) do
				items[#items + 1] = { value = value, text = displayer(value) }
			end
		end
	end
	rebuildItems(config.Values)

	-- ===== 触发器 =====
	local trigger = Creator.New("TextButton", {
		Name = "Trigger",
		Size = UDim2.fromOffset(160, 22),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1,
		Visible = true,
		Parent = card.Slot,
	})
	Creator.Corner(trigger, Tokens.Radius)
	local triggerStroke = Creator.Stroke(trigger, Theme.Border, Theme.BorderTransparency)

	local triggerLabel = Creator.New("TextLabel", {
		Name = "Value",
		Text = "--",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -22, 1, 0),
		Parent = trigger,
	})

	local chevron = Creator.New("TextLabel", {
		Text = "v",
		FontFace = Creator.Font(),
		TextSize = 10,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(12, 12),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		ZIndex = 2,
		Parent = trigger,
	})

	-- ===== 面板 =====
	local panel
	local searchBox, scroll, canvas
	local rows = {}
	local filtered = {}
	local searchText = ""
	local startIndex = 1
	local opened = false
	local visibleRowCount = math.ceil(MAX_PANEL_HEIGHT / ROW_HEIGHT) + OVERSCAN

	local dropdown = {
		Type = "Dropdown",
		Opened = false,
		Multi = multi,
		Rows = rows,
	}

	local function currentValue()
		return state:Get(key)
	end

	local function isSelected(value)
		local current = currentValue()
		if multi then
			return type(current) == "table" and current[value] == true
		end
		return current == value
	end

	-- ===== 过滤 =====
	local function refilter()
		filtered = {}
		if searchText == "" then
			for index = 1, #items do
				filtered[index] = items[index]
			end
			return
		end
		local needle = string.lower(searchText)
		for index = 1, #items do
			local item = items[index]
			if string.find(string.lower(item.text), needle, 1, true) then
				filtered[#filtered + 1] = item
			end
		end
	end

	-- ===== 显示 =====
	local function updateDisplay(value)
		if multi then
			local names = {}
			local count = 0
			for index = 1, #items do
				if type(value) == "table" and value[items[index].value] then
					count = count + 1
					if count <= 2 then
						names[#names + 1] = items[index].text
					end
				end
			end
			if count == 0 then
				triggerLabel.Text = "--"
			elseif count <= 2 then
				triggerLabel.Text = table.concat(names, ", ")
			else
				triggerLabel.Text = count .. " selected"
			end
			return
		end

		if value == nil then
			triggerLabel.Text = "--"
			return
		end
		for index = 1, #items do
			if items[index].value == value then
				triggerLabel.Text = items[index].text
				return
			end
		end
		triggerLabel.Text = displayer(value)
	end

	-- ===== 行渲染 =====
	local function paintRows()
		if not rows then
			return
		end

		for index = 1, #rows do
			rows[index].Frame.Visible = false
			rows[index].Item = nil
		end

		local total = #filtered
		if total == 0 then
			return
		end

		local first = math.clamp(startIndex, 1, total)
		for index = 1, #rows do
			local dataIndex = first + index - 1
			local item = filtered[dataIndex]
			if not item then
				break
			end

			local row = rows[index]
			row.Item = item
			row.Frame.Visible = true
			row.Frame.Position = UDim2.fromOffset(0, (dataIndex - 1) * ROW_HEIGHT)
			row.Label.Text = item.text

			local selectedNow = isSelected(item.value)
			row.Bar.Visible = selectedNow
			row.Dot.Visible = multi and selectedNow
			row.Frame.BackgroundTransparency = selectedNow and Theme.RowSelectedTransparency or 1
		end
	end

	local function updateCanvas()
		local height = math.max(#filtered * ROW_HEIGHT, 1)
		-- 关键：宽度必须跟着滚动区走，否则行宽是 0，文字会被压成一条线
		canvas.Size = UDim2.new(1, 0, 0, height)
		scroll.CanvasSize = UDim2.fromOffset(0, height)
	end

	local function updateGeometry()
		if not panel then
			return
		end

		local root = window.Root
		local rootPosition = root.AbsolutePosition
		local rootSize = root.AbsoluteSize
		local triggerPosition = trigger.AbsolutePosition
		local triggerSize = trigger.AbsoluteSize

		local availableWidth = math.max(rootSize.X - 8, MIN_PANEL_WIDTH)
		local width = math.clamp(math.max(triggerSize.X, MIN_PANEL_WIDTH), MIN_PANEL_WIDTH, availableWidth)

		local listHeight = math.min(#filtered * ROW_HEIGHT, MAX_PANEL_HEIGHT)
		local searchHeight = searchable and 30 or 0
		local height = listHeight + searchHeight + 8

		local x = math.clamp(triggerPosition.X - rootPosition.X, 0, math.max(rootSize.X - width, 0))
		local y = (triggerPosition.Y - rootPosition.Y) + triggerSize.Y + 2

		if y + height > rootSize.Y - 4 then
			y = (triggerPosition.Y - rootPosition.Y) - height - 2
		end
		if y < 0 then
			y = 0
		end

		panel.Size = UDim2.fromOffset(width, height)
		panel.Position = UDim2.fromOffset(x, y)

		local innerHeight = math.max(height - searchHeight - 8, ROW_HEIGHT)
		scroll.Size = UDim2.new(1, -8, 0, innerHeight)
		updateCanvas()
	end

	local function selectValue(value)
		if multi then
			local current = currentValue()
			local nextSet = {}
			if type(current) == "table" then
				for item, flag in pairs(current) do
					if flag then
						nextSet[item] = true
					end
				end
			end
			nextSet[value] = (not nextSet[value]) or nil
			state:Set(key, nextSet)
			return
		end

		if currentValue() == value and config.AllowNull then
			state:Set(key, nil)
		else
			state:Set(key, value)
		end

		if not config.KeepOpen then
			dropdown:Close()
		end
	end

	-- ===== 创建面板 =====
	local function buildPanel()
		if panel then
			return
		end

		panel = Creator.New("Frame", {
			Name = "DropdownPanel",
			Size = UDim2.fromOffset(MIN_PANEL_WIDTH, 100),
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
		dropdown._panelStroke = panelStroke

		if searchable then
			searchBox = Creator.New("TextBox", {
				Name = "Search",
				Size = UDim2.new(1, -8, 0, 22),
				Position = UDim2.fromOffset(4, 4),
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = 0.5,
				BorderSizePixel = 0,
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				PlaceholderText = "搜索…",
				PlaceholderColor3 = Theme.TextMuted,
				ClearTextOnFocus = false,
				Text = "",
				ZIndex = 22,
				Parent = panel,
			})
			Creator.Stroke(searchBox, Theme.Border, Theme.BorderTransparency)

			registry:Connect(searchBox:GetPropertyChangedSignal("Text"), function()
				searchText = searchBox.Text or ""
				refilter()
				startIndex = 1
				if scroll then
					scroll.CanvasPosition = Vector2.new(0, 0)
				end
				paintRows()
				updateGeometry()
			end)
		end

		scroll = Creator.New("ScrollingFrame", {
			Name = "List",
			Size = UDim2.new(1, -8, 0, 100),
			Position = UDim2.fromOffset(4, searchable and 30 or 4),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(0, 0),
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = Tokens.Scrollbar,
			ScrollBarImageColor3 = Theme.Scrollbar,
			ScrollBarImageTransparency = Theme.ScrollbarTransparency,
			ZIndex = 22,
			Parent = panel,
		})

		canvas = Creator.New("Frame", {
			Name = "Canvas",
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			ZIndex = 22,
			Parent = scroll,
		})

		rows = {}
		for index = 1, visibleRowCount do
			local rowFrame = Creator.New("TextButton", {
				Name = "Row" .. index,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				Visible = false,
				ZIndex = 23,
				Parent = canvas,
			})

			local bar = Creator.New("Frame", {
				Name = "Bar",
				Size = UDim2.fromOffset(3, ROW_HEIGHT - 8),
				Position = UDim2.fromOffset(0, 4),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = Theme.AccentTransparency,
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = 24,
				Parent = rowFrame,
			})

			local label = Creator.New("TextLabel", {
				Name = "Label",
				Text = "",
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				TextTransparency = Theme.TextTransparency,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(8, 0),
				Size = UDim2.new(1, -26, 1, 0),
				ZIndex = 24,
				Parent = rowFrame,
			})

			local dot = Creator.New("Frame", {
				Name = "Dot",
				Size = UDim2.fromOffset(6, 6),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = Theme.AccentTransparency,
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = 24,
				Parent = rowFrame,
			})

			local row = { Frame = rowFrame, Bar = bar, Label = label, Dot = dot, Item = nil }
			rows[index] = row

			registry:Connect(rowFrame.MouseEnter, function()
				if row.Item then
					Motion.To(rowFrame, { BackgroundTransparency = Theme.RowHoverTransparency }, Tokens.AnimFast)
				end
			end)

			registry:Connect(rowFrame.MouseLeave, function()
				if row.Item then
					local selectedNow = isSelected(row.Item.value)
					Motion.To(rowFrame, {
						BackgroundTransparency = selectedNow and Theme.RowSelectedTransparency or 1,
					}, Tokens.AnimFast)
				end
			end)

			registry:Connect(rowFrame.MouseButton1Click, function()
				if row.Item then
					selectValue(row.Item.value)
				end
			end)
		end

		dropdown.Rows = rows
		dropdown.Panel = panel
		dropdown.Canvas = canvas

		registry:Connect(scroll:GetPropertyChangedSignal("CanvasPosition"), function()
			local offset = math.floor(scroll.CanvasPosition.Y / ROW_HEIGHT)
			startIndex = offset + 1
			paintRows()
		end)
	end

	-- ===== 打开 / 关闭 =====
	function dropdown:Open()
		if opened then
			return
		end
		if window._activeDropdown and window._activeDropdown ~= dropdown then
			window._activeDropdown:Close()
		end
		if window._activeColorpicker then
			window._activeColorpicker:Close()
		end

		buildPanel()
		opened = true
		dropdown.Opened = true
		window._activeDropdown = dropdown

		if searchable and searchBox then
			searchBox.Text = ""
			searchText = ""
		end
		refilter()
		startIndex = 1
		if scroll then
			scroll.CanvasPosition = Vector2.new(0, 0)
		end
		paintRows()
		updateCanvas()
		panel.Visible = true
		updateGeometry()
		chevron.Text = "^"

		if searchable and searchBox then
			pcall(function()
				searchBox:CaptureFocus()
			end)
		end
	end

	function dropdown:Close()
		if not opened then
			return
		end
		opened = false
		dropdown.Opened = false
		if panel then
			panel.Visible = false
		end
		if searchable and searchBox then
			pcall(function()
				searchBox:ReleaseFocus()
			end)
		end
		if window._activeDropdown == dropdown then
			window._activeDropdown = nil
		end
		chevron.Text = "v"
	end

	function dropdown:SetValue(value)
		state:Set(key, value, true)
	end

	function dropdown:GetValue()
		local value = currentValue()
		if multi then
			local copy = {}
			if type(value) == "table" then
				for item, flag in pairs(value) do
					if flag then
						copy[item] = true
					end
				end
			end
			return copy
		end
		return value
	end

	function dropdown:SetValues(values)
		rebuildItems(values)
		refilter()
		updateDisplay(currentValue())
		if opened then
			startIndex = 1
			paintRows()
			updateGeometry()
		end
	end

	function dropdown:OnChanged(callback)
		return state:On(key, callback)
	end

	function dropdown:GetKey()
		return key
	end

	function dropdown:Destroy()
		dropdown:Close()
		if panel then
			panel:Destroy()
			panel = nil
		end
		card.Frame:Destroy()
	end

	-- ===== State 注册 =====
	state:Define(key, {
		Default = config.Default,
		Save = config.Name ~= nil,
		Normalize = function(value)
			if not multi then
				return value
			end
			local set = {}
			if type(value) == "table" then
				for item, flag in pairs(value) do
					if type(item) == "number" then
						set[flag] = true
					elseif flag then
						set[item] = true
					end
				end
			end
			return set
		end,
		Setter = function(value)
			updateDisplay(value)
			paintRows()
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	-- ===== 事件 =====
	registry:Connect(trigger.MouseButton1Click, function()
		if opened then
			dropdown:Close()
		else
			dropdown:Open()
		end
	end)

	registry:Connect(trigger.MouseEnter, function()
		Motion.To(trigger, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.6 }, Tokens.AnimFast)
	end)

	registry:Connect(trigger.MouseLeave, function()
		Motion.To(trigger, {
			BackgroundColor3 = Theme.AccentDim,
			BackgroundTransparency = Theme.AccentDimTransparency,
		}, Tokens.AnimFast)
	end)

	registry:Connect(trigger:GetPropertyChangedSignal("AbsolutePosition"), function()
		if opened then
			updateGeometry()
		end
	end)

	registry:Connect(window.Root:GetPropertyChangedSignal("Position"), function()
		if opened then
			updateGeometry()
		end
	end)

	registry:Connect(UserInputService.InputBegan, function(input)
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
		dropdown:Close()
	end)

	-- 初始化
	refilter()

	card.Registry:Add(card.Window:OnTheme(function()
		trigger.BackgroundColor3 = Theme.AccentDim
		trigger.BackgroundTransparency = Theme.AccentDimTransparency
		triggerStroke.Color = Theme.Border
		triggerLabel.TextColor3 = Theme.Text
		chevron.TextColor3 = Theme.TextMuted

		if panel then
			panel.BackgroundColor3 = Theme.Panel
			panel.BackgroundTransparency = Theme.PanelTransparency
			dropdown._panelStroke.Color = Theme.Border
			scroll.ScrollBarImageColor3 = Theme.Scrollbar
			if searchBox then
				searchBox.BackgroundColor3 = Theme.AccentDim
				searchBox.BackgroundTransparency = 0.5
				searchBox.TextColor3 = Theme.Text
				searchBox.PlaceholderColor3 = Theme.TextMuted
			end
			for _, row in ipairs(rows) do
				row.Frame.BackgroundColor3 = Theme.Accent
				row.Label.TextColor3 = Theme.Text
				row.Bar.BackgroundColor3 = Theme.Accent
				row.Dot.BackgroundColor3 = Theme.Accent
			end
			paintRows()
		end
		updateDisplay(currentValue())
	end))

	return dropdown
end
