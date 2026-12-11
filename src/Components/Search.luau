--!nocheck
--[[
    Search · 设置搜索（标题栏搜索框 + 结果面板）
    - Ctrl+F 聚焦搜索框
    - 输入即筛选：匹配「控件文字 / 分组名 / Tab 名」
    - 点击结果或按回车 → 切 Tab、滚到该控件、闪一下高亮
    - Esc 关闭
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Device = require("../Core/Device")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local PANEL_WIDTH = 260
local ROW_HEIGHT = 26
local MAX_RESULTS = 12

local function schedule(seconds, callback)
	if type(task) == "table" and type(task.delay) == "function" then
		task.delay(seconds, callback)
	else
		callback()
	end
end

-- 等一帧：切 Tab 后布局要到下一帧才更新，不然量到的坐标全是 0
local function nextFrame(callback)
	if type(task) == "table" and type(task.wait) == "function" then
		task.spawn(function()
			task.wait()
			callback()
		end)
	else
		callback()
	end
end

-- 面板高度只能按"实际渲染的行数"算，否则会撑出一大块空白
local function panelHeight(resultCount)
	local visibleRows = math.max(math.min(resultCount, MAX_RESULTS), 1)
	return visibleRows * ROW_HEIGHT + 8
end

return function(window)
	-- 手机上没有键盘，不做搜索 UI
	if Device.IsMobile() then
		return nil
	end

	local panel
	local rows = {}
	local results = {}
	local query = ""
	local opened = false

	local box = Creator.New("TextBox", {
		Name = "SearchBox",
		Size = UDim2.fromOffset(150, 18),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -32, 0.5, 0),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "搜索设置…",
		PlaceholderColor3 = Theme.TextMuted,
		ClearTextOnFocus = false,
		Text = "",
		ZIndex = 5,
		Parent = window.TitleBar,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}),
	})
	local boxStroke = Creator.Stroke(box, Theme.Border, Theme.BorderTransparency)

	local search = {}

	local function updateGeometry()
		if not panel then
			return
		end
		local rootPosition = window.Root.AbsolutePosition
		local rootSize = window.Root.AbsoluteSize
		local boxPosition = box.AbsolutePosition

		local height = panelHeight(#results)
		-- 不允许超出窗口（避免盖住整个屏幕）
		local maxHeight = math.max(rootSize.Y - Tokens.TitleHeight - 8, ROW_HEIGHT)
		height = math.min(height, maxHeight)

		local x = math.clamp(boxPosition.X - rootPosition.X, 0, math.max(rootSize.X - PANEL_WIDTH, 0))
		local y = Tokens.TitleHeight + 4

		panel.Size = UDim2.fromOffset(PANEL_WIDTH, height)
		panel.Position = UDim2.fromOffset(x, y)
	end

	local function paint()
		-- 没有结果时给一行提示，避免出现一块空白面板
		if #results == 0 then
			for index = 1, MAX_RESULTS do
				local row = rows[index]
				if row then
					if index == 1 then
						row.Frame.Visible = true
						row.Frame.BackgroundTransparency = 1
						row.Label.Text = "没有匹配项"
						row.Path.Text = ""
						row.Entry = nil
					else
						row.Frame.Visible = false
					end
				end
			end
			return
		end

		for index = 1, MAX_RESULTS do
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

	local function buildPanel()
		if panel then
			return
		end

		panel = Creator.New("Frame", {
			Name = "SearchPanel",
			Size = UDim2.fromOffset(PANEL_WIDTH, ROW_HEIGHT + 8),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Visible = false,
			ZIndex = 45,
			Parent = window.Overlay,
		})
		search.Panel = panel
		Creator.Corner(panel, Tokens.Radius)
		search._stroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)

		local layout = Creator.New("UIListLayout", {
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = panel,
		})
		search._layout = layout

		for index = 1, MAX_RESULTS do
			local frame = Creator.New("TextButton", {
				Name = "Result" .. index,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				LayoutOrder = index,
				Visible = false,
				ZIndex = 46,
				Parent = panel,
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
				Size = UDim2.new(1, -90, 1, 0),
				ZIndex = 47,
				Parent = frame,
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
				Size = UDim2.fromOffset(78, 14),
				ZIndex = 47,
				Parent = frame,
			})

			local row = { Frame = frame, Label = label, Path = path }
			rows[index] = row

			window._reg:Connect(frame.MouseEnter, function()
				Motion.To(frame, { BackgroundTransparency = 0.82 }, Tokens.AnimFast)
			end)
			window._reg:Connect(frame.MouseLeave, function()
				Motion.To(frame, { BackgroundTransparency = 1 }, Tokens.AnimFast)
			end)
			-- 用 InputBegan（按下即触发）而不是 MouseButton1Click：
			-- 输入框聚焦时，第一次点击会被"取消聚焦"吃掉，按钮收不到 Click
			window._reg:Connect(frame.InputBegan, function(input)
				if input.UserInputType ~= Enum.UserInputType.MouseButton1
					and input.UserInputType ~= Enum.UserInputType.Touch
				then
					return
				end
				if not opened or not row.Entry then
					return
				end
				print(("[MyUI][search] 点击 → %s"):format(tostring(row.Entry.Text)))
				search.Reveal(row.Entry)
			end)
		end
	end

	local function close()
		opened = false
		if panel then
			panel.Visible = false
		end
	end

	local function open()
		buildPanel()
		opened = true
		panel.Visible = true
		panel.Size = UDim2.fromOffset(PANEL_WIDTH, panelHeight(#results))
		updateGeometry()
	end

	local function refresh()
		results = window:Search(query)
		if #results == 0 then
			print(("[MyUI][search] %q → 0 条（索引 %d 项）"):format(query, #window._searchIndex))
		else
			print(("[MyUI][search] %q → %d 条"):format(query, #results))
		end
		if opened then
			paint()
			panel.Size = UDim2.fromOffset(PANEL_WIDTH, panelHeight(#results))
			updateGeometry()
		end
		return results
	end

	search.Box = box
	search.Panel = panel

	function search:SetQuery(text)
		text = tostring(text or "")
		if box.Text ~= text then
			box.Text = text
		end
		query = text
		if query == "" then
			close()
			return
		end
		buildPanel()
		open()
		refresh()
	end

	function search:Focus()
		pcall(function()
			box:CaptureFocus()
		end)
		if box.Text ~= "" then
			self:SetQuery(box.Text)
		end
	end

	function search:Close()
		close()
	end

	function search:Reveal(entry)
		pcall(function()
			box:ReleaseFocus()
		end)
		window:Reveal(entry)
		close()
	end

	-- ===== 事件 =====
	window._reg:Connect(box:GetPropertyChangedSignal("Text"), function()
		query = box.Text or ""
		if query == "" then
			close()
			return
		end
		search:SetQuery(query)
	end)

	-- ===== 点击：点面板/输入框以外就关 =====
	local function inside(object, position)
		if not object or not object.Visible then
			return false
		end
		local absolute = object.AbsolutePosition
		local size = object.AbsoluteSize
		return position.X >= absolute.X
			and position.X <= absolute.X + size.X
			and position.Y >= absolute.Y
			and position.Y <= absolute.Y + size.Y
	end

	window._reg:Connect(UserInputService.InputBegan, function(input)
		if not opened then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		if inside(box, input.Position) or inside(panel, input.Position) then
			return
		end
		close()
	end)

	-- ===== 回车：跳到第一条 =====
	window._reg:Connect(UserInputService.InputBegan, function(input)
		if input.KeyCode ~= Enum.KeyCode.Return and input.KeyCode ~= Enum.KeyCode.KeypadEnter then
			return
		end
		if UserInputService:GetFocusedTextBox() ~= box then
			return
		end
		if not opened then
			return
		end
		local first = results[1]
		if first then
			print(("[MyUI][search] 回车 → %s"):format(tostring(first.Text)))
			window:Reveal(first)
		else
			print("[MyUI][search] 没有可跳转的结果")
		end
		close()
	end)

	window._reg:Connect(box.MouseEnter, function()
		Motion.To(box, { BackgroundTransparency = 0.2 }, Tokens.AnimFast)
	end)
	window._reg:Connect(box.MouseLeave, function()
		Motion.To(box, { BackgroundTransparency = 0.5 }, Tokens.AnimFast)
	end)

	window._reg:Connect(UserInputService.InputBegan, function(input)
		-- Esc 关闭
		if opened and input.KeyCode == Enum.KeyCode.Escape then
			close()
			pcall(function()
				box:ReleaseFocus()
			end)
			return
		end

		-- Ctrl+F 聚焦
		if input.KeyCode == Enum.KeyCode.F and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
			search:Focus()
		end
	end)

	window._reg:Add(window:OnTheme(function()
		box.BackgroundColor3 = Theme.AccentDim
		box.TextColor3 = Theme.Text
		box.PlaceholderColor3 = Theme.TextMuted
		boxStroke.Color = Theme.Border
		if panel then
			panel.BackgroundColor3 = Theme.Panel
			panel.BackgroundTransparency = Theme.PanelTransparency
			search._stroke.Color = Theme.Border
			for _, row in ipairs(rows) do
				row.Frame.BackgroundColor3 = Theme.Accent
				row.Label.TextColor3 = Theme.Text
				row.Path.TextColor3 = Theme.TextMuted
			end
		end
	end))

	window._searchBox = box
	window._search = search

	return search
end
