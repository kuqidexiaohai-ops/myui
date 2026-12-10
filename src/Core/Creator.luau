--!nocheck
--[[
    Creator · 实例工厂
    和 Fluent 的 Creator.New 同一个思路，但去掉了"主题注册表"：
    颜色在创建时就定好，不做全局重刷（那一套是它卡顿的根源）。
]]

local Tokens = require("../Tokens")

local Creator = {}

-- 逐条 pcall 设置属性：某些执行器/版本可能缺属性，不要让它整个崩掉
local function apply(object, properties)
	for key, value in pairs(properties) do
		pcall(function()
			object[key] = value
		end)
	end
end

function Creator.New(className, properties, children)
	local object = Instance.new(className)
	if properties then
		apply(object, properties)
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = object
		end
	end
	return object
end

-- 字体：优先 Tokens.Font，失败退回 Gotham
function Creator.Font()
	local ok, enum = pcall(function()
		return Enum.Font[Tokens.Font]
	end)
	if not ok or not enum then
		enum = Enum.Font.Gotham
	end
	local ok2, face = pcall(function()
		return Font.fromEnum(enum)
	end)
	if ok2 and face then
		return face
	end
	return Font.fromEnum(Enum.Font.Gotham)
end

-- 圆角：A 风格 Radius = 0 时不创建 UICorner（少一个实例）
function Creator.Corner(object, radius)
	if radius and radius > 0 then
		Creator.New("UICorner", { CornerRadius = UDim.new(0, radius), Parent = object })
	end
	return object
end

function Creator.Stroke(object, color, transparency, thickness)
	return Creator.New("UIStroke", {
		Thickness = thickness or Tokens.Border,
		Color = color,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = object,
	})
end

function Creator.Pad(object, padding)
	return Creator.New("UIPadding", {
		PaddingTop = UDim.new(0, padding),
		PaddingBottom = UDim.new(0, padding),
		PaddingLeft = UDim.new(0, padding),
		PaddingRight = UDim.new(0, padding),
		Parent = object,
	})
end

function Creator.List(object, padding, direction)
	return Creator.New("UIListLayout", {
		Padding = UDim.new(0, padding or 0),
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = object,
	})
end

function Creator.Separator(parent)
	return Creator.New("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = require("../Theme").Separator,
		BackgroundTransparency = require("../Theme").SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	})
end

return Creator
