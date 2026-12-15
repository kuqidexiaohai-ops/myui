--!nocheck
--[[
    Search · 窗口内搜索视图

    显示方案：点击标题栏的放大镜 → 在窗口内部铺一层结果视图
    （覆盖侧栏和内容区，不悬浮、不越界），输入框在视图顶部。
    点结果 → 切 Tab + 滚动 + 高亮，然后自动关闭。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Device = require("../Core/Device")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local ROW_HEIGHT = 26
local MAX_ROWS = 10

return function(window)
	if Device.IsMobile() then
		return nil
	end

	-- ===== 放大镜按钮（标题栏右侧）=====
	local magnifier = Creator.New("TextButton", {
		Name = "SearchButton",
		Text = "",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(24, Tokens.TitleHeight),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -32, 0, 0),
		ZIndex = 6,
		Parent = window.TitleBar,
	})

	-- 用两个基本图形拼放大镜，避免依赖图标资源
	local glass = Creator.New("Frame", {
		Name = "Glass",
		Size = UDim2.fromOffset(8, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, -1, 0.5, -1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
	glass.Parent = magnifier
	local glassStroke = Creator.New("UIStroke", {
		Thickness = 1.4,
		Color = Theme.TextMuted,
		Transparency = Theme.TextMutedTransparency,
		Parent = glass,
	})

	local handle = Creator.New("Frame", {
		Name = "Handle",
		Size = UDim2.fromOffset(1.6, 4),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 3, 0.5, 3),
		Rotation = -45,
		BackgroundColor3 = Theme.TextMuted,
		BackgroundTransparency = Theme.TextMutedTransparency,
		BorderSizePixel = 0,
		Parent = magnifier,
	})

	-- ===== 窗口内的结果视图 =====
	local view = Creator.New("Frame", {
		Name = "SearchView",
		Size = UDim2.new(1, 0, 1, -(Tokens.TitleHeight + 1)),
		Position = UDim2.fromOffset(0, Tokens.TitleHeight + 1),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 30,
		Parent = window.Root,
	})

	local inputBar = Creator.New("Frame", {
		Name = "InputBar",
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundTransparency = 1,
		ZIndex = 31,
		Parent = view,
	})

	-- 搜索栏做成一体：输入框 + 竖分割线 + 关闭，共用同一个底
	local searchField = Creator.New("Frame", {
		Name = "SearchField",
		Size = UDim2.new(1, -16, 0, 28),
		Position = UDim2.fromOffset(8, 5),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		ZIndex = 31,
		Parent = inputBar,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
	})
	local boxStroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = searchField,
	})

	local box = Creator.New("TextBox", {
		Name = "SearchBox",
		Size = UDim2.new(1, -58, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "搜索设置…（Esc 关闭）",
		PlaceholderColor3 = Theme.TextMuted,
		ClearTextOnFocus = false,
		Text = "",
		ZIndex = 32,
		Parent = searchField,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 2),
			PaddingRight = UDim.new(0, 2),
		}),
	})

	-- 竖分割线：把关闭按钮和输入区隔开
	local divider = Creator.New("Frame", {
		Name = "Divider",
		Size = UDim2.new(0, 1, 0, 16),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -48, 0.5, 0),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		ZIndex = 32,
		Parent = searchField,
	})

	local closeButton = Creator.New("TextButton", {
		Name = "CloseSearch",
		Text = "关闭",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 45, 1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		ZIndex = 32,
		Parent = searchField,
	})

	local list = Creator.New("ScrollingFrame", {
		Name = "Results",
		Size = UDim2.new(1, -12, 1, -46),
		Position = UDim2.fromOffset(6, 42),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = Tokens.Scrollbar,
		ScrollBarImageColor3 = Theme.Scrollbar,
		ScrollBarImageTransparency = Theme.ScrollbarTransparency,
		ZIndex = 31,
		Parent = view,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local rows = {}
	local results = {}
	local opened = false

	for index = 1, MAX_ROWS do
		local rowFrame = Creator.New("TextButton", {
			Name = "Result" .. index,
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
			BackgroundColor3 = Theme.Accent,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = index,
			Visible = false,
			ZIndex = 32,
			Parent = list,
		})

		local label = Creator.New("TextLabel", {
			Text = "",
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.new(1, -110, 1, 0),
			ZIndex = 33,
			Parent = rowFrame,
		})

		local path = Creator.New("TextLabel", {
			Text = "",
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(96, 14),
			ZIndex = 33,
			Parent = rowFrame,
		})

		local row = { Frame = rowFrame, Label = label, Path = path, Entry = nil }
		rows[index] = row

		window._reg:Connect(rowFrame.MouseEnter, function()
			Motion.To(rowFrame, { BackgroundColor3 = Theme.RowHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
			pcall(function()
				box:ReleaseFocus()
			end)
		end)
		window._reg:Connect(rowFrame.MouseLeave, function()
			Motion.To(rowFrame, { BackgroundTransparency = 1 }, Tokens.AnimFast)
		end)
		window._reg:Connect(rowFrame.MouseButton1Click, function()
			if opened and row.Entry then
				window.SearchUI:Reveal(row.Entry)
			end
		end)
	end

	local search = { Box = box, Panel = view, Rows = rows, Opened = false }

	local function paint()
		if #results == 0 then
			for index = 1, MAX_ROWS do
				local row = rows[index]
				if row then
					if index == 1 then
						row.Frame.Visible = true
						row.Frame.BackgroundTransparency = 1
						row.Label.Text = box.Text == "" and "输入关键词开始搜索" or "没有匹配项"
						row.Path.Text = ""
						row.Entry = nil
					else
						row.Frame.Visible = false
					end
				end
			end
			return
		end

		for index = 1, MAX_ROWS do
			local row = rows[index]
			local entry = results[index]
			if row then
				if entry then
					row.Frame.Visible = true
					row.Entry = entry
					row.Label.Text = entry.Text ~= "" and entry.Text or (entry.Section or "设置")
					row.Path.Text = entry.Path
				else
					row.Frame.Visible = false
					row.Entry = nil
				end
			end
		end
	end

	local function refresh()
		results = window:Search(box.Text or "")
		paint()
	end

	function search:Open()
		if window.Collapsed then
			window:SetCollapsed(false)
		end
		opened = true
		search.Opened = true
		view.Visible = true
		results = {}
		paint()
		pcall(function()
			box:CaptureFocus()
		end)
	end

	function search:Close()
		opened = false
		search.Opened = false
		view.Visible = false
		pcall(function()
			box:ReleaseFocus()
		end)
	end

	function search:Toggle()
		if opened then
			search:Close()
		else
			search:Open()
		end
	end

	function search:SetQuery(text)
		box.Text = tostring(text or "")
		if not opened then
			search:Open()
		end
		refresh()
	end

	function search:Reveal(entry)
		if entry == nil and type(self) == "table" and self.Frame then
			entry = self
		end
		if entry == nil then
			return
		end
		window:Reveal(entry)
		box.Text = ""
		search:Close()
	end

	-- ===== 事件 =====
	window._reg:Connect(magnifier.MouseButton1Click, function()
		search:Toggle()
	end)

	window._reg:Connect(closeButton.MouseButton1Click, function()
		search:Close()
	end)

	window._reg:Connect(closeButton.MouseEnter, function()
		closeButton.TextColor3 = Theme.Text
	end)

	window._reg:Connect(closeButton.MouseLeave, function()
		closeButton.TextColor3 = Theme.TextMuted
	end)

	window._reg:Connect(box:GetPropertyChangedSignal("Text"), function()
		if not opened then
			return
		end
		refresh()
	end)

	window._reg:Connect(UserInputService.InputBegan, function(input)
		if input.KeyCode == Enum.KeyCode.Escape and opened then
			search:Close()
			return
		end

		-- Ctrl+F 也能唤起（保留老习惯）
		if input.KeyCode == Enum.KeyCode.F and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
			search:Toggle()
		end
	end)

	-- ===== 主题 =====
	window._reg:Add(window:OnTheme(function()
		view.BackgroundColor3 = Theme.Bg
		searchField.BackgroundColor3 = Theme.AccentDim
		searchField.BackgroundTransparency = Theme.AccentDimTransparency
		box.TextColor3 = Theme.Text
		box.PlaceholderColor3 = Theme.TextMuted
		boxStroke.Color = Theme.Border
		divider.BackgroundColor3 = Theme.Separator
		divider.BackgroundTransparency = Theme.SeparatorTransparency
		closeButton.TextColor3 = Theme.TextMuted
		glassStroke.Color = Theme.TextMuted
		handle.BackgroundColor3 = Theme.TextMuted
		list.ScrollBarImageColor3 = Theme.Scrollbar
		for _, row in ipairs(rows) do
			row.Frame.BackgroundColor3 = Theme.Accent
			row.Label.TextColor3 = Theme.Text
			row.Path.TextColor3 = Theme.TextMuted
		end
	end))

	-- 标题栏收起时变成白色半透明，图标颜色要跟着变深
	function search:SetIconColor(color)
		glassStroke.Color = color
		handle.BackgroundColor3 = color
	end

	window.SearchUI = search
	window._searchBox = box

	return search
end
