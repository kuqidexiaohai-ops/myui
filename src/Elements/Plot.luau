--!nocheck
--[[
    Plot · 折线图 / 柱状图
    Section:Plot { Values = { 1, 3, 2, 5, 4 }, Height = 80 }
    Section:Histogram { Values = { 1, 3, 2, 5, 4 }, Height = 80, Bars = true }
    用一段段细长 Frame 拼折线；尺寸变化时自动重算。
]]

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(parent, config, registry, window)
	local root = Creator.New("Frame", {
		Name = "Plot",
		Size = UDim2.new(1, 0, 0, tonumber(config.Height) or 80),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.BgTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = parent,
	})
	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = root,
	})

	local segments = {}
	local element = { Type = "Plot", Frame = root, Values = {} }

	local function clearSegments()
		for _, segment in ipairs(segments) do
			if segment.Parent then
				segment:Destroy()
			end
		end
		segments = {}
	end

	local function render()
		clearSegments()

		local values = element.Values
		if #values < 2 then
			return
		end

		local size = root.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end

		local minValue, maxValue = config.Min, config.Max
		if minValue == nil or maxValue == nil then
			minValue, maxValue = math.huge, -math.huge
			for _, value in ipairs(values) do
				if value < minValue then
					minValue = value
				end
				if value > maxValue then
					maxValue = value
				end
			end
		end
		if maxValue == minValue then
			maxValue = minValue + 1
		end

		local padding = 4
		local width = size.X - padding * 2
		local height = size.Y - padding * 2

		-- 柱状图：一根柱子一个 Frame（Histogram 用这个模式）
		if config.Bars then
			local count = #values
			local gap = 1
			local barWidth = (width - gap * (count - 1)) / count
			if barWidth <= 0 then
				return
			end
			for index = 1, count do
				local ratio = math.clamp((values[index] - minValue) / (maxValue - minValue), 0, 1)
				local barHeight = math.max(ratio * height, 1)
				local bar = Creator.New("Frame", {
					Name = "Bar" .. index,
					Size = UDim2.fromOffset(math.max(barWidth, 1), barHeight),
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromOffset(padding + (index - 1) * (barWidth + gap), padding + height),
					BackgroundColor3 = Theme.Accent,
					BackgroundTransparency = 0.15,
					BorderSizePixel = 0,
					Parent = root,
				})
				segments[#segments + 1] = bar
			end
			return
		end

		local function point(index)
			local x = padding + (index - 1) / (#values - 1) * width
			local ratio = (values[index] - minValue) / (maxValue - minValue)
			local y = padding + (1 - ratio) * height
			return x, y
		end

		for index = 1, #values - 1 do
			local x1, y1 = point(index)
			local x2, y2 = point(index + 1)
			local dx, dy = x2 - x1, y2 - y1
			local length = math.sqrt(dx * dx + dy * dy)
			if length > 0 then
				local segment = Creator.New("Frame", {
					Name = "Segment",
					Size = UDim2.fromOffset(length, 1.5),
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(x1, y1),
					Rotation = math.deg(math.atan2(dy, dx)),
					BackgroundColor3 = Theme.Accent,
					BackgroundTransparency = 0,
					BorderSizePixel = 0,
					Parent = root,
				})
				segments[#segments + 1] = segment
			end
		end
	end

	element.Values = config.Values or {}

	function element:SetValues(values)
		element.Values = values or {}
		render()
	end

	function element:Destroy()
		root:Destroy()
	end

	window._reg:Connect(root:GetPropertyChangedSignal("AbsoluteSize"), render)

	if window and registry then
		registry:Add(window:OnTheme(function()
			root.BackgroundColor3 = Theme.Bg
			stroke.Color = Theme.Border
			render()
		end))
	end

	render()

	return element
end
