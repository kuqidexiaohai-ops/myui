--!nocheck
--[[
    SaveManager · 配置持久化
    依赖执行器的 writefile / readfile / isfile / makefolder / listfiles / delfile
    Potassium 已验证全部可用；没有文件系统时会给出明确提示而不是静默失败。

    用法：
        Library.SaveManager:SetFolder("MyUI/configs")
        Library.SaveManager:Save("pvp")
        Library.SaveManager:Load("pvp")
        Library.SaveManager:BuildSection(tab)      -- 生成一整套配置 UI
        Library.SaveManager:LoadAutoload()
]]

local Env = require("../Core/Env")
local Serializer = require("../Core/Serializer")
local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local SaveManager = {}
SaveManager.__index = SaveManager

function SaveManager.new(library)
	local self = setmetatable({}, SaveManager)

	self.Library = library
	self.Folder = "MyUI/configs"
	self.Extension = ".luau"
	self.ExtensionLength = 5
	self.Ignored = {}

	self.WriteFile = Env.Global("writefile")
	self.ReadFile = Env.Global("readfile")
	self.IsFile = Env.Global("isfile")
	self.IsFolder = Env.Global("isfolder")
	self.MakeFolder = Env.Global("makefolder")
	self.ListFiles = Env.Global("listfiles")
	self.DeleteFile = Env.Global("delfile")

	self.HasFilesystem = type(self.WriteFile) == "function" and type(self.ReadFile) == "function"

	return self
end

function SaveManager:SetFolder(folder)
	if type(folder) == "string" and folder ~= "" then
		self.Folder = folder
	end
	return self
end

function SaveManager:Ignore(name)
	self.Ignored[name] = true
	return self
end

function SaveManager:GetPath(name)
	return self.Folder .. "/" .. name .. self.Extension
end

function SaveManager:EnsureFolder()
	if not self.HasFilesystem or type(self.MakeFolder) ~= "function" then
		return
	end
	local path = ""
	for _, part in ipairs(string.split(self.Folder, "/")) do
		if part ~= "" then
			path = (path == "") and part or (path .. "/" .. part)
			local exists = false
			if type(self.IsFolder) == "function" then
				local ok, result = pcall(self.IsFolder, path)
				exists = ok and result == true
			end
			if not exists then
				pcall(self.MakeFolder, path)
			end
		end
	end
end

function SaveManager:Save(name)
	if not self.HasFilesystem then
		return false, "执行器没有 writefile，无法保存"
	end
	if type(name) ~= "string" or name == "" then
		return false, "配置名不能为空"
	end

	self:EnsureFolder()

	local values = self.Library.State:Snapshot()
	for key in pairs(self.Ignored) do
		values[key] = nil
	end

	local payload = {
		version = self.Library.Version,
		saved = os.time(),
		values = values,
	}

	local encoded, encodeError = Serializer.Encode(payload)
	if not encoded then
		return false, "序列化失败: " .. tostring(encodeError)
	end

	local ok, err = pcall(self.WriteFile, self:GetPath(name), encoded)
	if not ok then
		return false, "写入失败: " .. tostring(err)
	end

	return true
end

function SaveManager:Load(name)
	if not self.HasFilesystem then
		return false, "执行器没有 readfile，无法读取"
	end
	if type(name) ~= "string" or name == "" then
		return false, "配置名不能为空"
	end

	local path = self:GetPath(name)
	if type(self.IsFile) == "function" then
		local existsOk, exists = pcall(self.IsFile, path)
		if existsOk and not exists then
			return false, "配置不存在: " .. name
		end
	end

	local readOk, content = pcall(self.ReadFile, path)
	if not readOk or type(content) ~= "string" then
		return false, "读取失败: " .. tostring(content)
	end

	local data, decodeError = Serializer.Decode(content)
	if not data or type(data) ~= "table" or type(data.values) ~= "table" then
		return false, "文件格式不正确: " .. tostring(decodeError)
	end

	self.Library.State:Restore(data.values)
	return true
end

function SaveManager:Delete(name)
	if not self.HasFilesystem or type(self.DeleteFile) ~= "function" then
		return false, "执行器没有 delfile，无法删除"
	end
	local ok, err = pcall(self.DeleteFile, self:GetPath(name))
	if not ok then
		return false, "删除失败: " .. tostring(err)
	end
	return true
end

function SaveManager:List()
	local out = {}
	if not self.HasFilesystem or type(self.ListFiles) ~= "function" then
		return out
	end

	local ok, files = pcall(self.ListFiles, self.Folder)
	if not ok or type(files) ~= "table" then
		return out
	end

	for _, entry in ipairs(files) do
		local name = tostring(entry)
		local slash = string.find(name, "/", 1, true)
		if slash then
			name = string.sub(name, slash + 1)
		end
		if #name > self.ExtensionLength and string.sub(name, -self.ExtensionLength) == self.Extension then
			out[#out + 1] = string.sub(name, 1, #name - self.ExtensionLength)
		end
	end

	table.sort(out)
	return out
end

function SaveManager:SetAutoload(name)
	if not self.HasFilesystem then
		return false
	end
	self:EnsureFolder()
	pcall(self.WriteFile, self.Folder .. "/_autoload.txt", tostring(name or ""))
	return true
end

function SaveManager:LoadAutoload()
	if not self.HasFilesystem then
		return false, "没有文件系统"
	end
	local path = self.Folder .. "/_autoload.txt"
	if type(self.IsFile) == "function" then
		local existsOk, exists = pcall(self.IsFile, path)
		if not existsOk or not exists then
			return false, "没有设置自动加载"
		end
	end
	local ok, name = pcall(self.ReadFile, path)
	if not ok or type(name) ~= "string" or name == "" then
		return false, "自动加载配置无效"
	end
	return self:Load(name)
end

-- 生成一整套配置管理 UI（放到任意 Tab 里）
function SaveManager:BuildSection(tab)
	local section = tab:Section("Configs")

	local nameCard = section:Card({ Text = "配置名" })
	local box = Creator.New("TextBox", {
		Size = UDim2.fromOffset(160, 22),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		ClearTextOnFocus = false,
		PlaceholderText = "default",
		PlaceholderColor3 = Theme.TextMuted,
		Text = "default",
		Parent = nameCard.Slot,
	})
	Creator.Stroke(box, Theme.Border, Theme.BorderTransparency)

	local list = section:Dropdown { Text = "已有配置", Values = {} }

	local function refresh()
		local names = self:List()
		list:SetValues(names)
		if #names > 0 and list:GetValue() == nil then
			list:SetValue(names[1])
		end
	end

	local function currentName()
		return list:GetValue() or box.Text
	end

	section:Button {
		Text = "保存",
		Callback = function()
			local ok, err = self:Save(box.Text)
			print(ok and ("[MyUI] 已保存: " .. box.Text) or ("[MyUI] 保存失败: " .. tostring(err)))
			refresh()
		end,
	}

	section:Button {
		Text = "读取",
		Callback = function()
			local name = currentName()
			local ok, err = self:Load(name)
			print(ok and ("[MyUI] 已读取: " .. tostring(name)) or ("[MyUI] 读取失败: " .. tostring(err)))
		end,
	}

	section:Button {
		Text = "删除",
		Callback = function()
			local name = currentName()
			local ok, err = self:Delete(name)
			print(ok and ("[MyUI] 已删除: " .. tostring(name)) or ("[MyUI] 删除失败: " .. tostring(err)))
			refresh()
		end,
	}

	section:Button {
		Text = "设为自动加载",
		Callback = function()
			local name = currentName()
			self:SetAutoload(name)
			print("[MyUI] 下次启动自动加载: " .. tostring(name))
		end,
	}

	refresh()
	return section
end

return SaveManager
