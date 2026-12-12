--!nocheck
--[[
    Vector · 多分量数值（Vector2 / Vector3）

    Section:Vector2 { Text = "位置", Default = Vector2.new(0, 0) }
    Section:Vector3 { Text = "速度", Increment = 0.1 }

    每个分量都是 NumberField：可拖动、可双击输入。
]]

local NumberField = require("../Core/NumberField")
local Safe = require("../Core/Safe")

local PREFIXES = { "X", "Y", "Z" }

return function(card, config, components)
	components = components == 3 and 3 or 2
	local state = card.Library.State
	local key = config.Name or state:NextKey()

	local increment = tonumber(config.Increment) or 1
	local rounding = tonumber(config.Rounding)
	local minValue = tonumber(config.Min)
	local maxValue = tonumber(config.Max)

	local function normalizeComponent(value)
		value = tonumber(value) or 0
		if increment > 0 then
			value = math.floor(value / increment + 0.5) * increment
		end
		if minValue ~= nil then
			value = math.max(value, minValue)
		end
		if maxValue ~= nil then
			value = math.min(value, maxValue)
		end
		if rounding and rounding > 0 then
			local multiplier = 10 ^ rounding
			value = math.floor(value * multiplier + 0.5) / multiplier
		end
		return value
	end

	local function zero()
		if components == 3 then
			return Vector3.new(0, 0, 0)
		end
		return Vector2.new(0, 0)
	end

	local function getComponent(value, index)
		if value == nil then
			return 0
		end
		if index == 1 then
			return tonumber(value.X) or 0
		elseif index == 2 then
			return tonumber(value.Y) or 0
		end
		return tonumber(value.Z) or 0
	end

	local function withComponent(value, index, newValue)
		local x = getComponent(value, 1)
		local y = getComponent(value, 2)
		local z = getComponent(value, 3)
		if index == 1 then
			x = newValue
		elseif index == 2 then
			y = newValue
		else
			z = newValue
		end
		if components == 3 then
			return Vector3.new(x, y, z)
		end
		return Vector2.new(x, y)
	end

	local fields = {}
	local element = { Type = "Vector", Value = zero() }

	for index = 1, components do
		fields[index] = NumberField.new {
			Parent = card.Slot,
			Registry = card.Registry,
			Width = tonumber(config.FieldWidth) or 54,
			Height = 20,
			Prefix = PREFIXES[index],
			LayoutOrder = index,
			Increment = increment,
			Rounding = rounding,
			Normalize = normalizeComponent,
			Get = function()
				return getComponent(state:Get(key), index)
			end,
			OnChange = function(componentValue)
				state:Set(key, withComponent(state:Get(key), index, componentValue))
			end,
		}
	end

	state:Define(key, {
		Default = config.Default or zero(),
		Save = config.Name ~= nil,
		Normalize = function(value)
			if value == nil then
				return zero()
			end
			local x = normalizeComponent(getComponent(value, 1))
			local y = normalizeComponent(getComponent(value, 2))
			if components == 3 then
				return Vector3.new(x, y, normalizeComponent(getComponent(value, 3)))
			end
			return Vector2.new(x, y)
		end,
		Setter = function(value)
			element.Value = value
			for index = 1, components do
				fields[index]:SetDisplay(getComponent(value, index))
			end
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	card.Registry:Add(card.Window:OnTheme(function()
		for index = 1, components do
			fields[index]:ApplyTheme()
		end
	end))

	function element:SetValue(value)
		state:Set(key, value, true)
	end

	function element:GetValue()
		return state:Get(key)
	end

	function element:OnChanged(callback)
		return state:On(key, callback)
	end

	function element:GetKey()
		return key
	end

	function element:GetComponent(index)
		return getComponent(state:Get(key), index)
	end

	function element:Destroy()
		card.Frame:Destroy()
	end

	return element
end
