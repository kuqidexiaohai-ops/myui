--!nocheck
--[[
    Serializer · 把存档表变成 Lua 字面量，再还原

    为什么不用 JSON：
      多选下拉的键可能是任意值，JSON 只能字符串键；Lua 字面量能原样往返。

    支持：boolean / number / string / table（含混合键）
    不支持：Instance / EnumItem / Color3（这些交给控件自己序列化成字符串再存）
]]

local Serializer = {}

local function encodeValue(value, depth)
	local kind = typeof(value)

	if kind == "string" then
		return string.format("%q", value)
	end

	if kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return nil, "无效数字"
		end
		return tostring(value)
	end

	if kind == "boolean" then
		return tostring(value)
	end

	if kind == "Color3" then
		local r = math.floor(value.R * 255 + 0.5)
		local g = math.floor(value.G * 255 + 0.5)
		local b = math.floor(value.B * 255 + 0.5)
		return string.format("Color3.fromRGB(%d,%d,%d)", r, g, b)
	end

	if kind == "Vector2" then
		return string.format("Vector2.new(%s,%s)", tostring(value.X), tostring(value.Y))
	end

	if kind == "Vector3" then
		return string.format("Vector3.new(%s,%s,%s)", tostring(value.X), tostring(value.Y), tostring(value.Z))
	end

	if kind == "table" then
		depth = depth or 0
		if depth > 8 then
			return nil, "嵌套过深"
		end
		local parts = {}
		for key, item in pairs(value) do
			local encodedKey, keyError = encodeValue(key, depth + 1)
			if not encodedKey then
				return nil, "键: " .. tostring(keyError)
			end
			local encodedItem, itemError = encodeValue(item, depth + 1)
			if not encodedItem then
				return nil, "值: " .. tostring(itemError)
			end
			parts[#parts + 1] = "[" .. encodedKey .. "]=" .. encodedItem
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end

	return nil, "不支持的类型: " .. tostring(kind)
end

function Serializer.Encode(value)
	local encoded, err = encodeValue(value, 0)
	if not encoded then
		return nil, err
	end
	return "return " .. encoded
end

function Serializer.Decode(text)
	if type(text) ~= "string" or text == "" then
		return nil, "内容为空"
	end

	local chunk, compileError = loadstring(text)
	if not chunk then
		return nil, "解析失败: " .. tostring(compileError)
	end

	local ok, result = pcall(chunk)
	if not ok then
		return nil, "执行失败: " .. tostring(result)
	end

	return result
end

return Serializer
