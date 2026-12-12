--!nocheck
--[[
    Selectable · 可选行（Iris 的 Selectable）

    两个用法：

    1) 单选列表（多行共享同一个 Name，Value 是这一行的身份）
        local list = Section("目标")
        list:Selectable { Text = "最近", Name = "aim.target", Value = "nearest", Default = "nearest" }
        list:Selectable { Text = "头部", Name = "aim.target", Value = "head" }

    2) 布尔选中（不传 Value）
        Section:Selectable { Text = "显示坐标", Name = "esp.coords" }

    选中时左侧有一条强调色竖条。
]]

local Creator = require("../Core/Creator")
local Device = require("../Core/Device")
local Motion = require("../Core/Motion")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

-- 同一个 Name 可能被多行共享（单选列表），所以这里的刷新要走一张模块级的观察者表：
-- State 的 Listener 只在非静默 Set 时触发，而读档 / SetSelected 都是静默的，
-- 因此必须把 render 挂进 Setter 里，才能保证静默恢复也刷新界面。
local watchers = {}

local function watch(state, key, config, render)
	if not watchers[key] then
		watchers[key] = {}
		state:Define(key, {
			Default = config.Default,
			Save = config.Name ~= nil,
			Normalize = function(value)
				return value
			end,
			Setter = function()
				local list = watchers[key]
				if not list then
					return
				end
				for index = 1, #list do
					list[index]()
				end
			end,
		})
	end

	local list = watchers[key]
	table.insert(list, render)

	return function()
		local index = table.find(list, render)
		if index then
			table.remove(list, index)
		end
		if #list == 0 then
			watchers[key] = nil
		end
	end
end

return function(parent, config, registry, window)
	config = config or {}

	local state = window.Library.State
	local key = config.Name or state:NextKey()
	local identity = config.Value
	local booleanMode = identity == nil
	if booleanMode then
		identity = true
	end

	local root = Creator.New("TextButton", {
		Name = "Selectable",
		Size = UDim2.new(1, 0, 0, Device.RowHeight()),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = config.LayoutOrder,
		Parent = parent,
	})
	Creator.Corner(root, Tokens.Radius)
	local stroke = Creator.Stroke(root, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	local bar = Creator.New("Frame", {
		Name = "Bar",
		Size = UDim2.new(0, 2, 1, -8),
		Position = UDim2.new(0, 0, 0.5, -0.5),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = false,
		Parent = root,
	})

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = config.Text or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -20, 1, 0),
		Parent = root,
	})

	local element = { Type = "Selectable", Frame = root, Value = nil }

	local function isSelected()
		local current = state:Get(key)
		if booleanMode then
			return current == true
		end
		return current == identity
	end

	local function render()
		local selected = isSelected()
		element.Value = selected
		bar.Visible = selected
		root.BackgroundColor3 = Theme.AccentDim
		root.BackgroundTransparency = selected and 0.7 or 1
		label.TextColor3 = Theme.Text
		label.TextTransparency = selected and 0 or 0.25
	end

	registry:Add(watch(state, key, config, render))

	registry:Connect(root.MouseEnter, function()
		if not isSelected() then
			Motion.To(root, {
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
			}, Tokens.AnimFast)
		end
	end)
	registry:Connect(root.MouseLeave, function()
		render()
	end)

	registry:Connect(root.MouseButton1Click, function()
		local nextValue
		if booleanMode then
			nextValue = not isSelected()
		else
			nextValue = identity
		end
		state:Set(key, nextValue)
		if type(config.Callback) == "function" then
			Safe.Call(config.Callback, state:Get(key))
		end
	end)

	function element:IsSelected()
		return isSelected()
	end

	function element:SetSelected(selected)
		if booleanMode then
			state:Set(key, selected == true, true)
		elseif selected then
			state:Set(key, identity, true)
		end
	end

	function element:GetValue()
		return state:Get(key)
	end

	function element:GetKey()
		return key
	end

	function element:Destroy()
		root:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			stroke.Color = Theme.Border
			bar.BackgroundColor3 = Theme.Accent
			render()
		end))
	end

	render()
	return element
end
