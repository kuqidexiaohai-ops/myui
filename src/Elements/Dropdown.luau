--!nocheck
--[[
    Dropdown · 下拉框（虚拟列表 + 搜索 + 单选/多选）

    为什么它值得单独写：
      1. 面板挂在 Window.Overlay 上，不在 ScrollingFrame 里，所以不会被裁剪；
      2. 1000 个选项只创建 12 个行实例（滚动时复用），手机也不卡；
      3. 搜索用纯文本匹配（string.find 的 plain 模式），输入 % ( [ 不会崩。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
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
	do
		local values = config.Values or {}
		if #values > 0 then
			for index = 1, #values do
				items[index] = { value = values[index], text = displayer(values[index]) }
			end
		else
			for _, value in pairs(values) do
				items[#items + 1] = { value = value, text = displayer(value) }
			end
		end
	end

	local selected
	if multi then
		selected = {}
		local defaults = config.Default
		if type(defaults) == "table" then
			for key, value in pairs(defaults) do
				if type(key) == "number" then
					selected[value] = true -- 数组写法 { "a", "b" }
				elseif value then
					selected[key] = true -- 映射写法 { a = true }
				end
			end
		end
	else
		selected = config.Default
	end

	local function isSelected(value)
		if multi then
			return selected[value] == true
		end
		return selected == value
	end

	-- ===== 触发器（右侧那个显示当前值的小框）=====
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
	Creator.Stroke(trigger, Theme.Border, Theme.BorderTransparency)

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

	-- ===== 面板（第一次打开时才创建）=====
	local panel, panelStroke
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

	-- ===== 行渲染（只画可见的那十几行）=====
	local function paintRows()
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
		canvas.Size = UDim2.fromOffset(0, height)
		scroll.CanvasSize = UDim2.fromOffset(0, height)
	end

	-- ===== 面板几何 =====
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

		-- 下面放不下就翻到上面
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

	-- ===== 选中逻辑 =====
	local function syncOption()
		if config.Name and library then
			if multi then
				library.Options[config.Name] = selected
			else
				library.Options[config.Name] = selected
			end
		end
	end

	local function fireChanged()
		if type(config.Callback) == "function" then
			if multi then
				config.Callback(selected)
			else
				config.Callback(selected)
			end
		end
		if dropdown.Changed then
			if multi then
				dropdown.Changed(selected)
			else
				dropdown.Changed(selected)
			end
		end
	end

	local function updateDisplay()
		if multi then
			local names = {}
			local count = 0
			for index = 1, #items do
				if selected[items[index].value] then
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

		if selected == nil then
			triggerLabel.Text = "--"
			return
		end
		for index = 1, #items do
			if items[index].value == selected then
				triggerLabel.Text = items[index].text
				return
			end
		end
		triggerLabel.Text = displayer(selected)
	end

	local function selectValue(value)
		if multi then
			selected[value] = (not selected[value]) or nil
		else
			if selected == value and config.AllowNull then
				selected = nil
			else
				selected = value
			end
		end

		updateDisplay()
		paintRows()
		syncOption()
		fireChanged()

		if not multi and not config.KeepOpen then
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
		panelStroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)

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
			Size = UDim2.fromOffset(0, 0),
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
		if multi then
			local nextSet = {}
			if type(value) == "table" then
				for key, flag in pairs(value) do
					if type(key) == "number" then
						nextSet[flag] = true
					elseif flag then
						nextSet[key] = true
					end
				end
			end
			selected = nextSet
		else
			selected = value
		end
		updateDisplay()
		paintRows()
		syncOption()
	end

	function dropdown:GetValue()
		if multi then
			local copy = {}
			for value in pairs(selected) do
				copy[value] = true
			end
			return copy
		end
		return selected
	end

	function dropdown:SetValues(values)
		items = {}
		if #values > 0 then
			for index = 1, #values do
				items[index] = { value = values[index], text = displayer(values[index]) }
			end
		else
			for _, value in pairs(values) do
				items[#items + 1] = { value = value, text = displayer(value) }
			end
		end
		refilter()
		updateDisplay()
		if opened then
			startIndex = 1
			paintRows()
			updateGeometry()
		end
	end

	function dropdown:OnChanged(callback)
		dropdown.Changed = callback
	end

	function dropdown:Destroy()
		dropdown:Close()
		if panel then
			panel:Destroy()
			panel = nil
		end
		card.Frame:Destroy()
	end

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

	-- 点面板/触发器外面就关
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
			if not object.Visible then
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
	updateDisplay()
	syncOption()

	return dropdown
end
