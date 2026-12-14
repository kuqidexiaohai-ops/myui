--!nocheck
--[[
    极简 Roblox 模拟环境（只为在 luau CLI 里跑通「构造流程」）
    不模拟渲染、不模拟真实属性行为，但足以抓出 nil 索引、require 顺序、拼写错误。
    任何未定义的属性会返回 nil（故意），这样错误会暴露出来而不是被掩盖。
]]

-- ===== 基础类型 =====
local V2 = {}
V2.__index = V2
function V2.new(x, y)
	return setmetatable({ X = x or 0, Y = y or 0 }, V2)
end
V2.__add = function(a, b)
	return V2.new(a.X + b.X, a.Y + b.Y)
end
V2.__sub = function(a, b)
	return V2.new(a.X - b.X, a.Y - b.Y)
end
V2.__mul = function(a, b)
	if type(b) == "number" then
		return V2.new(a.X * b, a.Y * b)
	end
	return V2.new(a.X * b.X, a.Y * b.Y)
end

local V3 = {}
V3.__index = V3
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a, b)
	return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end

local UD = {}
UD.__index = UD
function UD.new(scale, offset)
	return setmetatable({ Scale = scale or 0, Offset = offset or 0 }, UD)
end

local UD2 = {}
UD2.__index = UD2
function UD2.new(xs, xo, ys, yo)
	return setmetatable({
		X = { Scale = xs or 0, Offset = xo or 0 },
		Y = { Scale = ys or 0, Offset = yo or 0 },
	}, UD2)
end
function UD2.fromOffset(x, y)
	return UD2.new(0, x, 0, y)
end
function UD2.fromScale(x, y)
	return UD2.new(x, 0, y, 0)
end

Vector2 = { new = V2.new }
Vector3 = { new = V3.new }
UDim = { new = UD.new }
UDim2 = { new = UD2.new, fromOffset = UD2.fromOffset, fromScale = UD2.fromScale }

local C3 = {}
C3.__index = C3
function C3.new(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3)
end

function C3:ToHSV()
	local r, g, b = self.R, self.G, self.B
	local maxValue = math.max(r, g, b)
	local minValue = math.min(r, g, b)
	local delta = maxValue - minValue

	local h, s = 0, 0
	if maxValue > 0 then
		s = delta / maxValue
	end
	if delta > 0 then
		if maxValue == r then
			h = ((g - b) / delta) % 6
		elseif maxValue == g then
			h = ((b - r) / delta) + 2
		else
			h = ((r - g) / delta) + 4
		end
		h = h / 6
	end
	return h, s, maxValue
end

local function fromHSV(h, s, v)
	h = (h % 1) * 6
	local c = v * s
	local x = c * (1 - math.abs((h % 2) - 1))
	local m = v - c
	local r, g, b
	if h < 1 then
		r, g, b = c, x, 0
	elseif h < 2 then
		r, g, b = x, c, 0
	elseif h < 3 then
		r, g, b = 0, c, x
	elseif h < 4 then
		r, g, b = 0, x, c
	elseif h < 5 then
		r, g, b = x, 0, c
	else
		r, g, b = c, 0, x
	end
	return C3.new(r + m, g + m, b + m)
end

Color3 = {
	new = C3.new,
	fromRGB = function(r, g, b)
		return C3.new(r / 255, g / 255, b / 255)
	end,
	fromHex = function(hex)
		return C3.new(0.5, 0.5, 0.5)
	end,
	fromHSV = fromHSV,
}

-- ===== Enum（同样的名字返回同一个对象，保证 == 比较有效）=====
local enumBuckets = {}

Enum = setmetatable({}, {
	__index = function(_, enumName)
		local bucket = enumBuckets[enumName]
		if bucket then
			return bucket
		end

		local items = {}
		bucket = setmetatable({}, {
			__index = function(_, itemName)
				local item = items[itemName]
				if not item then
					item = { Name = itemName, EnumType = enumName }
					items[itemName] = item
				end
				return item
			end,
		})
		enumBuckets[enumName] = bucket
		return bucket
	end,
})

-- ===== 信号 =====
local function newSignal()
	local signal = { _handlers = {} }
	function signal:Connect(fn)
		local connection = { Connected = true }
		-- 包装一层：断开的连接不再触发（否则销毁后的旧 UI 还会响应事件）
		table.insert(self._handlers, function(...)
			if connection.Connected then
				fn(...)
			end
		end)
		function connection:Disconnect()
			self.Connected = false
		end
		return connection
	end
	function signal:Fire(...)
		for _, fn in ipairs(self._handlers) do
			fn(...)
		end
	end
	function signal:Once(fn)
		local connection
		connection = self:Connect(function(...)
			if connection and connection.Connected then
				connection:Disconnect()
			end
			fn(...)
		end)
		return connection
	end
	return signal
end

-- ===== Instance =====
local EVENTS = {
	MouseEnter = true,
	MouseLeave = true,
	MouseButton1Down = true,
	MouseButton1Up = true,
	MouseButton1Click = true,
	MouseButton2Click = true,
	InputBegan = true,
	InputChanged = true,
	InputEnded = true,
	FocusLost = true,
	TouchTap = true,
	Activated = true,
	Changed = true,
}

local instanceMethod = {}

local instanceMeta = {}

instanceMeta.__index = function(self, key)
	local props = rawget(self, "_props")
	if props[key] ~= nil then
		return props[key]
	end

	local signals = rawget(self, "_signals")
	if EVENTS[key] then
		if signals[key] == nil then
			signals[key] = newSignal()
		end
		return signals[key]
	end

	if key == "AbsoluteSize" then
		return rawget(self, "_absSize") or V2.new(620, 420)
	end
	if key == "AbsolutePosition" then
		return rawget(self, "_absPos") or V2.new(0, 0)
	end
	if key == "TextBounds" then
		return V2.new(120, 14)
	end
	if key == "CanvasPosition" then
		return rawget(self, "_canvasPosition") or V2.new(0, 0)
	end
	if key == "Parent" then
		return rawget(self, "_parent")
	end
	if key == "ClassName" then
		return rawget(self, "_class")
	end

	return instanceMethod[key]
end

instanceMeta.__newindex = function(self, key, value)
	rawget(self, "_props")[key] = value
	if key == "Parent" then
		-- 维护父子树（GetChildren / 按 Text 找按钮这类测试需要）
		local old = rawget(self, "_parent")
		if old and rawget(old, "_children") then
			local list = rawget(old, "_children")
			for index = #list, 1, -1 do
				if list[index] == self then
					table.remove(list, index)
				end
			end
		end
		rawset(self, "_parent", value)
		if value and rawget(value, "_children") then
			table.insert(rawget(value, "_children"), self)
		end
	end
end

instanceMeta.__tostring = function(self)
	return "Instance(" .. tostring(rawget(self, "_class")) .. ")"
end

function instanceMethod:Destroy()
	local parent = rawget(self, "_parent")
	rawset(self, "_destroyed", true)
	rawset(self, "_parent", nil)
	if parent then
		local children = rawget(parent, "_children")
		if children then
			for index, child in ipairs(children) do
				if child == self then
					table.remove(children, index)
					break
				end
			end
		end
	end
end

function instanceMethod:IsA()
	return false
end

function instanceMethod:GetPropertyChangedSignal(name)
	local signals = rawget(self, "_signals")
	local key = "property:" .. tostring(name)
	if signals[key] == nil then
		signals[key] = newSignal()
	end
	return signals[key]
end

function instanceMethod:CaptureFocus() end

function instanceMethod:ReleaseFocus() end

function instanceMethod:GetChildren()
	return rawget(self, "_children") or {}
end

function instanceMethod:FindFirstChild()
	return nil
end

local function newInstance(className)
	local object = setmetatable({
		_props = {},
		_signals = {},
		_children = {},
		_class = className,
	}, instanceMeta)
	return object
end

Instance = { new = newInstance }

-- ===== 假文件系统（给 SaveManager 用）=====
local mockFiles, mockFolders = {}, {}

function writefile(path, content)
	mockFiles[path] = tostring(content)
end

function readfile(path)
	return mockFiles[path]
end

function isfile(path)
	return mockFiles[path] ~= nil
end

function isfolder(path)
	return mockFolders[path] == true
end

function makefolder(path)
	mockFolders[path] = true
end

function delfile(path)
	mockFiles[path] = nil
end

function listfiles(path)
	local out = {}
	local prefix = path .. "/"
	for filePath in pairs(mockFiles) do
		if string.sub(filePath, 1, #prefix) == prefix then
			local rest = string.sub(filePath, #prefix + 1)
			if not string.find(rest, "/", 1, true) then
				out[#out + 1] = rest
			end
		end
	end
	return out
end

-- ===== 服务 =====
local TweenService = {
	Create = function(_, instance, _info, properties)
		return {
			Play = function()
				for key, value in pairs(properties) do
					pcall(function()
						instance[key] = value
					end)
				end
			end,
		}
	end,
}

UserInputService = {
	InputBegan = newSignal(),
	InputChanged = newSignal(),
	InputEnded = newSignal(),
	GetFocusedTextBox = function()
		return nil
	end,
	IsKeyDown = function()
		return false
	end,
	IsMouseButtonPressed = function()
		return false
	end,
	GetMouseLocation = function()
		return V2.new(400, 300)
	end,
	TouchEnabled = false,
	MouseEnabled = true,
	KeyboardEnabled = true,
}

local playerGui = newInstance("PlayerGui")
local localPlayer = {
	WaitForChild = function(_, _name)
		return playerGui
	end,
}

local services = {
	Players = { LocalPlayer = localPlayer },
	TweenService = TweenService,
	UserInputService = UserInputService,
	CoreGui = newInstance("CoreGui"),
	RunService = {
		Heartbeat = newSignal(),
		RenderStepped = newSignal(),
	},
	Stats = newInstance("Stats"),
}

game = {
	GetService = function(_, name)
		return services[name] or newInstance(name)
	end,
	Loaded = { Wait = function() end },
	IsLoaded = function()
		return true
	end,
	PlaceId = 0,
}

workspace = {
	CurrentCamera = {
		ViewportSize = V2.new(1920, 1080),
	},
}

Font = {
	fromEnum = function(enumItem)
		return { EnumType = enumItem }
	end,
}

function warn(...)
	local parts = {}
	for index = 1, select("#", ...) do
		parts[index] = tostring(select(index, ...))
	end
	print("[warn] " .. table.concat(parts, " "))
end

TweenInfo = { new = function(...) return { ... } end }
NumberSequence = { new = function(...) return { ... } end }
NumberSequenceKeypoint = { new = function(...) return { ... } end }
ColorSequence = { new = function(...) return { ... } end }
ColorSequenceKeypoint = { new = function(...) return { ... } end }
Rect = { new = function(...) return { ... } end }
