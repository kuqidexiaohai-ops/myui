--!nocheck
--[[
    Toast · 右上角的通知卡片
    - 独立 ScreenGui（窗口最小化/关闭也能用）
    - 淡入淡出、点击关闭、自动消失
    - 主题热切换时颜色跟着变

    不用 CanvasGroup：AutomaticSize 在 CanvasGroup 上不可靠，
    之前会导致卡片被撑成整屏高。这里用普通 Frame + 逐属性淡入。
]]

local Env = require("../Core/Env")
local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local Toast = {}

local gui = nil
local holder = nil
local live = {}
local order = 0
local MAX_LIVE = 4
local CARD_WIDTH = 300

local function accentColor(kind)
	if kind == "error" then
		return Color3.fromRGB(255, 96, 96)
	end
	if kind == "success" then
		return Color3.fromRGB(90, 220, 140)
	end
	return Theme.Accent
end

-- 测试环境没有 task 库，就直接执行
local function schedule(seconds, callback)
	if type(task) == "table" and type(task.delay) == "function" then
		task.delay(seconds, callback)
	else
		callback()
	end
end

local function ensure()
	if gui and gui.Parent then
		return
	end

	gui = Creator.New("ScreenGui", {
		Name = "MyUI_Toasts",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1000,
	})
	gui.Parent = Env.Container()

	holder = Creator.New("Frame", {
		Name = "Holder",
		Size = UDim2.new(0, CARD_WIDTH, 1, -32),
		Position = UDim2.new(1, -16, 0, 16),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}),
	})
end

function Toast.Push(config)
	ensure()

	config = config or {}
	order = order + 1

	local card = Creator.New("Frame", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = holder,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Creator.New("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 10),
		}),
	})

	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = card,
	})

	-- 顶部 2px 指示条：固定高度，不参与 AutomaticSize 的循环
	-- （之前用「靠左、高度 1,-16」既会让父子互相依赖，又会参与 UIListLayout）
	local accent = Creator.New("Frame", {
		Name = "Accent",
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = accentColor(config.Type),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = -1,
		Parent = card,
	})

	local title = Creator.New("TextLabel", {
		Text = config.Title or "Notice",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 1,
		Parent = card,
	})

	local content = Creator.New("TextLabel", {
		Text = config.Content or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 2,
		Parent = card,
	})

	if content.Text == "" then
		content.Visible = false
	end

	local entry = {
		Card = card,
		Accent = accent,
		Title = title,
		Content = content,
		Stroke = stroke,
		Kind = config.Type,
		Closed = false,
	}

	table.insert(live, entry)

	local function close()
		if entry.Closed then
			return
		end
		entry.Closed = true

		-- 关键：立刻从 live 移除，不能等 0.2 秒后的销毁回调
		-- 否则「超过上限就关最旧的」那个 while 循环永远推进不了，会卡死整个游戏
		local index = table.find(live, entry)
		if index then
			table.remove(live, index)
		end

		Motion.To(card, { BackgroundTransparency = 1 }, 0.16)
		Motion.To(stroke, { Transparency = 1 }, 0.16)
		Motion.To(accent, { BackgroundTransparency = 1 }, 0.16)
		Motion.To(title, { TextTransparency = 1 }, 0.16)
		Motion.To(content, { TextTransparency = 1 }, 0.16)

		schedule(0.2, function()
			if card and card.Parent then
				card:Destroy()
			end
		end)
	end

	entry.Close = close

	-- 超出上限就关掉最旧的（用 table.remove 保证每次循环一定有进展）
	while #live > MAX_LIVE do
		local oldest = table.remove(live, 1)
		if oldest and oldest.Close then
			oldest.Close()
		end
	end

	card.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			close()
		end
	end)

	-- 淡入
	Motion.To(card, { BackgroundTransparency = Theme.PanelTransparency }, 0.18)
	Motion.To(stroke, { Transparency = Theme.BorderTransparency }, 0.18)
	Motion.To(accent, { BackgroundTransparency = 0 }, 0.18)
	Motion.To(title, { TextTransparency = 0 }, 0.18)
	Motion.To(content, { TextTransparency = Theme.TextMutedTransparency }, 0.18)

	-- 卡片高度由内容决定（强调条是固定 2px，不会再撑爆）
	schedule(0.06, function()
		if not (card and card.Parent) then
			return
		end
		if card.AbsoluteSize.Y > 260 then
			print(("[MyUI] 通知高度仍然异常（%d）"):format(math.floor(card.AbsoluteSize.Y)))
		end
	end)

	local duration = config.Duration
	if duration == nil then
		duration = 4
	end

	-- 兜底：万一还有别的循环把高度撑爆，夹到 200px 并截断
	schedule(0.2, function()
		if not card or not card.Parent then
			return
		end
		local height = card.AbsoluteSize.Y
		if height > 260 then
			card.AutomaticSize = Enum.AutomaticSize.None
			card.Size = UDim2.new(1, 0, 0, 200)
			content.TextTruncate = Enum.TextTruncate.AtEnd
			print(("[MyUI] 通知高度异常（%d），已夹到 200px"):format(math.floor(height)))
		end
	end)

	if duration and duration > 0 then
		schedule(duration, close)
	end

	return entry
end

function Toast.RefreshTheme()
	for _, entry in ipairs(live) do
		if entry.Card and entry.Card.Parent then
			entry.Card.BackgroundColor3 = Theme.Panel
			entry.Title.TextColor3 = Theme.Text
			entry.Content.TextColor3 = Theme.TextMuted
			entry.Stroke.Color = Theme.Border
			entry.Accent.BackgroundColor3 = accentColor(entry.Kind)
		end
	end
end

function Toast.Count()
	return #live
end

function Toast.Destroy()
	for _, entry in ipairs(live) do
		if entry.Card and entry.Card.Parent then
			entry.Card:Destroy()
		end
	end
	table.clear(live)
	if gui then
		gui:Destroy()
		gui = nil
		holder = nil
	end
end

return Toast
