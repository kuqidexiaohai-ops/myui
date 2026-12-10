--!nocheck
--[[
    State · 状态层（框架的最后一根梁）

    解决的问题：
      以前每个控件自己往 Library.Options 写值，控件之间没有统一入口，
      存档 / 联动 / 反向驱动 都得遍历控件。现在所有值都在这里。

    三条通道：
      控件 → State ：用户点击时 state:Set(key, value)        （会触发 Callback）
      程序 → State ：element:SetValue(v) = state:Set(key, v, true)（静默，只刷界面）
      存档 → State ：state:Restore(table)                    （静默恢复）

    每个键可以带：
      Default    初值
      Normalize  存进 State 之前先做归一化（钳制/取整/复制表）
      Setter     数值变化时刷新界面（由控件注册）
      Action     用户交互时触发（= 用户写的 Callback）
      Save       是否参与存档（匿名控件设 false）
]]

local Safe = require("./Safe")

local State = {}
State.__index = State

local anonymousCounter = 0

local function copy(value, seen)
	if type(value) ~= "table" then
		return value
	end
	seen = seen or {}
	if seen[value] then
		return seen[value]
	end
	local out = {}
	seen[value] = out
	for key, item in pairs(value) do
		out[copy(key, seen)] = copy(item, seen)
	end
	return out
end

State.Copy = copy

function State.new()
	return setmetatable({
		_defs = {},
		_values = {},
		_listeners = {},
		_anyListeners = {},
		_defined = {},
		_order = {},
		_orderCount = 0,
	}, State)
end

-- 给没有 Name 的控件一个内部键（不参与存档）
function State:NextKey()
	anonymousCounter = anonymousCounter + 1
	return "__anon_" .. anonymousCounter
end

function State:Define(name, config)
	config = config or {}

	local def = {
		Default = config.Default,
		Normalize = config.Normalize,
		Setter = config.Setter,
		Action = config.Action,
		Save = config.Save ~= false,
	}
	self._defs[name] = def

	if not self._defined[name] then
		self._defined[name] = true
		self._orderCount = self._orderCount + 1
		self._order[self._orderCount] = name
	end

	-- 如果存档先于控件恢复，这里保留恢复的值
	if self._values[name] == nil and def.Default ~= nil then
		local value = def.Default
		if def.Normalize then
			value = def.Normalize(value)
		end
		self._values[name] = value
	end

	if def.Setter then
		Safe.Call(def.Setter, self._values[name], self._values[name])
	end

	return self._values[name]
end

function State:Exists(name)
	return self._defined[name] == true
end

function State:Get(name)
	return self._values[name]
end

function State:Set(name, value, silent)
	local def = self._defs[name]
	if def and def.Normalize then
		value = def.Normalize(value)
	end

	local old = self._values[name]
	self._values[name] = value

	if def and def.Setter then
		Safe.Call(def.Setter, value, old)
	end

	if silent then
		return value
	end

	if def and def.Action then
		Safe.Call(def.Action, value, old)
	end

	local listeners = self._listeners[name]
	if listeners then
		for index = #listeners, 1, -1 do
			local listener = listeners[index]
			if listener then
				Safe.Call(listener, value, old)
			end
		end
	end

	for _, listener in ipairs(self._anyListeners) do
		Safe.Call(listener, name, value, old)
	end

	return value
end

-- 返回一个取消订阅的函数
function State:On(name, callback)
	local listeners = self._listeners[name]
	if not listeners then
		listeners = {}
		self._listeners[name] = listeners
	end
	table.insert(listeners, callback)

	return function()
		local index = table.find(listeners, callback)
		if index then
			table.remove(listeners, index)
		end
	end
end

function State:OnAny(callback)
	table.insert(self._anyListeners, callback)
	return function()
		local index = table.find(self._anyListeners, callback)
		if index then
			table.remove(self._anyListeners, index)
		end
	end
end

-- 存档用：只导出 Save ~= false 的键，且做深拷贝（多选表不会被外部改动）
function State:Snapshot()
	local out = {}
	for name, def in pairs(self._defs) do
		if def.Save ~= false and self._values[name] ~= nil then
			out[name] = copy(self._values[name])
		end
	end
	return out
end

-- 读档用：静默恢复，控件自动刷新，不触发 Callback
function State:Restore(values)
	if type(values) ~= "table" then
		return
	end
	for name, value in pairs(values) do
		self:Set(name, value, true)
	end
end

function State:Names()
	local out = {}
	for _, name in ipairs(self._order) do
		local def = self._defs[name]
		if def and def.Save ~= false then
			out[#out + 1] = name
		end
	end
	return out
end

function State:Clear()
	table.clear(self._defs)
	table.clear(self._values)
	table.clear(self._listeners)
	table.clear(self._anyListeners)
	table.clear(self._defined)
	table.clear(self._order)
	self._orderCount = 0
end

return State
