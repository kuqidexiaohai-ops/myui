--!nocheck
--[[
    Search · 设置搜索（标题栏搜索框 + 结果面板）

    三条互相独立的触发通道，任何一条能用就够：
      1. 结果行 InputBegan（按下即触发）
      2. 结果行 MouseButton1Click（兜底）
      3. 全局坐标命中（UIS.InputBegan，最后保障）
    回车同样两条：TextBox.FocusLost 和 UIS.Return（不依赖 GetFocusedTextBox，
    因为部分执行器这个 API 返回 nil，会导致回车完全失效）。

    每次触发都会打印使用的通道，方便排查。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Device = require("../Core/Device")
local Env = require("../Core/Env")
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

local function panelHeight(resultCount)
	local visibleRows = math.max(math.min(resultCount, MAX_RESULTS), 1)
	return visibleRows * ROW_HEIGHT + 8
end

return function(window)
	if Device.IsMobile() then
		return nil
	end

	local panel
	local buildPanel
	local rows = {}
	local results = {}
	local query = ""
	local opened = false

	-- 独立 ScreenGui：面板放在屏幕空间，不受窗口层级/裁剪影响，点击更容易命中
	local gui = Creator.New("ScreenGui", {
		Name = "MyUI_Search",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1001,
		Enabled = true,
	})
	gui.Parent = Env.Container()
	window._reg:Add(gui)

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

	local function updateGeometry()
		if not panel then
			return
		end

		local viewport = Device.Viewport()
		local root = window.Root
		local rootPosition = root.AbsolutePosition
		local rootSize = root.AbsoluteSize
		local boxPosition = box.AbsolutePosition
		local boxSize = box.AbsoluteSize

		local width = PANEL_WIDTH
		local height = math.min(panelHeight(#results), math.max(rootSize.Y - 40, ROW_HEIGHT))

		-- 期望：搜索框正下方
		local x = boxPosition.X
		local y = boxPosition.Y + boxSize.Y + 4

		-- 关键：把面板夹在**窗口内部**，不要跑到窗口外面去（截图里越界就是没夹）
		local minX = rootPosition.X + 4
		local maxX = math.max(rootPosition.X + rootSize.X - width - 4, minX)
		x = math.clamp(x, minX, maxX)

		local minY = rootPosition.Y + 4
		local maxY = math.max(rootPosition.Y + rootSize.Y - height - 4, minY)
		if y > maxY then
			-- 窗口底部放不下就翻到搜索框上方
			y = boxPosition.Y - height - 4
		end
		y = math.clamp(y, minY, maxY)

		-- 兜底：窗口比面板还小时，至少不要超出屏幕
		x = math.clamp(x, 4, math.max(viewport.X - width - 4, 4))

		panel.Size = UDim2.fromOffset(width, height)
		panel.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	end

	local function paint()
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
		print(("[MyUI][search] %q → %d 条"):format(query, #results))
		if opened then
			paint()
			updateGeometry()
		end
		return results
	end

	function buildPanel()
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
			Parent = gui,
		})
		search.Panel = panel
		Creator.Corner(panel, Tokens.Radius)
		search._stroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)

		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = panel,
		})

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

			local row = { Frame = frame, Label = label, Path = path, Entry = nil }
			rows[index] = row

			window._reg:Connect(frame.MouseEnter, function()
				Motion.To(frame, { BackgroundTransparency = 0.82 }, Tokens.AnimFast)
				-- 关键：鼠标移到结果上就主动释放输入焦点。
				-- 否则「点击输入框外部」的第一下会被引擎用来取消聚焦，结果行收不到点击。
				pcall(function()
					box:ReleaseFocus()
				end)
			end)
			window._reg:Connect(frame.MouseLeave, function()
				Motion.To(frame, { BackgroundTransparency = 1 }, Tokens.AnimFast)
			end)

			local function trigger(source)
				if not opened or not row.Entry then
					return
				end
				print(("[MyUI][search] 点击(%s) → %s"):format(source, tostring(row.Entry.Text)))
				search:Reveal(row.Entry)
			end

			-- 主通道：按下即触发
			window._reg:Connect(frame.InputBegan, function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					trigger("按下")
				end
			end)

			-- 兜底通道
			window._reg:Connect(frame.MouseButton1Click, function()
				trigger("点击")
			end)
		end
	end

	search.Box = box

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
	end

	function search:Close()
		close()
	end

	function search:Reveal(entry)
		-- 防御：万一有人用点号调用（search.Reveal(entry)），self 就是那个 entry
		if entry == nil and type(self) == "table" and self.Frame then
			entry = self
		end
		if entry == nil then
			print("[MyUI][search] Reveal 收到了空参数")
			return
		end

		pcall(function()
			box:ReleaseFocus()
		end)
		window:Reveal(entry)

		-- 跳完就清空输入框：否则下次点开还留着旧关键词，得手动删
		if box.Text ~= "" then
			box.Text = ""
		end
		query = ""
		results = {}
		paint()
		close()
	end

	-- ===== 输入 =====
	window._reg:Connect(box:GetPropertyChangedSignal("Text"), function()
		query = box.Text or ""
		if query == "" then
			close()
			return
		end
		search:SetQuery(query)
	end)

	window._reg:Connect(box:GetPropertyChangedSignal("AbsolutePosition"), function()
		if opened then
			updateGeometry()
		end
	end)

	window._reg:Connect(window.Root:GetPropertyChangedSignal("Position"), function()
		if opened then
			updateGeometry()
		end
	end)

	-- ===== 点击外部关闭 =====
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

	-- ===== 坐标命中（第三重保障）=====
	window._reg:Connect(UserInputService.InputBegan, function(input)
		if not opened then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		-- 鼠标坐标与开启 IgnoreGuiInset 的 GUI 坐标可能差一个顶栏高度，
		-- 所以这里用「行自身绝对坐标 ± 顶栏容差」来判断，宁可多判也不漏判
		local position = input.Position
		for _, row in ipairs(rows) do
			if row.Entry and row.Frame.Visible then
				local absolute = row.Frame.AbsolutePosition
				local size = row.Frame.AbsoluteSize
				local insideX = position.X >= absolute.X and position.X <= absolute.X + size.X
				local insideY = position.Y >= absolute.Y - 40 and position.Y <= absolute.Y + size.Y + 40
				if insideX and insideY then
					print(("[MyUI][search] 点击(坐标) → %s"):format(tostring(row.Entry.Text)))
					search:Reveal(row.Entry)
					return
				end
			end
		end
	end)

	-- ===== 回车不再跳转 =====
	-- 以前回车会跳到第一条，输入 "f" 顺手回车就跳到 FOV，属于误触；
	-- 现在只保留「点击跳转」，回车不做任何事。

	-- ===== 快捷键 =====
	window._reg:Connect(UserInputService.InputBegan, function(input)
		if input.KeyCode == Enum.KeyCode.Escape and opened then
			close()
			pcall(function()
				box:ReleaseFocus()
			end)
			return
		end

		if input.KeyCode == Enum.KeyCode.F and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
			search:Focus()
		end
	end)

	-- ===== 主题 =====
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
