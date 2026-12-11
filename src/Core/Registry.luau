--!nocheck
--[[
    Registry · 生命周期登记表
    规则：任何 :Connect 都走 reg:Connect，任何手动创建的东西最后都要能销毁。
    这样 Window:Destroy() 一次就能清干净（Fluent 就是这里没做好，内存只增不减）。
]]

local Registry = {}
Registry.__index = Registry

function Registry.new()
	return setmetatable({ _items = {}, _count = 0 }, Registry)
end

function Registry:Add(item)
	self._count = self._count + 1
	self._items[self._count] = item
	return item
end

function Registry:Connect(signal, callback)
	if not signal then
		return nil
	end
	return self:Add(signal:Connect(callback))
end

function Registry:Destroy()
	for index = self._count, 1, -1 do
		local item = self._items[index]
		self._items[index] = nil

		if typeof(item) == "RBXScriptConnection" then
			if item.Connected then
				item:Disconnect()
			end
		elseif type(item) == "table" and type(item.Disconnect) == "function" then
			-- 兼容测试环境里的假连接（typeof 不返回 RBXScriptConnection）
			pcall(item.Disconnect, item)
		elseif typeof(item) == "Instance" then
			item:Destroy()
		elseif type(item) == "function" then
			pcall(item)
		end
	end
	self._count = 0
end

function Registry:Count()
	return self._count
end

return Registry
