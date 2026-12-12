--!nocheck
--[[
    Drag · 数值拖动框（Iris 的 Drag*）

    单击左右拖动改值；双击或 Ctrl+单击 变成输入框打字。
    Shift ×10、Alt ×0.1（拖的时候按住）。

    Section:Drag { Name = "aim.smooth", Text = "平滑", Min = 0, Max = 20, Increment = 0.1, Default = 5 }
]]

local NumberField = require("../Core/NumberField")
local Safe = require("../Core/Safe")

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()

	local minValue = tonumber(config.Min)
	local maxValue = tonumber(config.Max)
	local increment = tonumber(config.Increment) or 1
	local rounding = tonumber(config.Rounding)

	local function normalize(value)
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

	local field = NumberField.new {
		Parent = card.Slot,
		Registry = card.Registry,
		Width = tonumber(config.Width) or 74,
		Height = 20,
		Increment = increment,
		Rounding = rounding,
		Normalize = normalize,
		Get = function()
			return state:Get(key)
		end,
		OnChange = function(value)
			state:Set(key, value)
		end,
	}

	local element = { Type = "Drag", Value = 0, Field = field }

	state:Define(key, {
		Default = tonumber(config.Default) or 0,
		Save = config.Name ~= nil,
		Normalize = normalize,
		Setter = function(value)
			element.Value = value
			field:SetDisplay(value)
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	card.Registry:Add(card.Window:OnTheme(function()
		field:ApplyTheme()
	end))

	function element:BeginEdit()
		field:BeginEdit()
	end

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

	function element:Destroy()
		card.Frame:Destroy()
	end

	return element
end
