--!nocheck
--[[
    ThemeLibrary · 自定义主题的存取

    和 SaveManager 一套思路：一个主题一个文件，另有 _default.txt 记录默认主题。
    依赖执行器的 writefile / readfile / isfile / makefolder / listfiles / delfile；
    没有文件系统时所有操作都会明确返回 false + 原因，不会静默。

    用法：
        Library.ThemeLibrary:SetFolder("MyUI/themes")
        Library.ThemeLibrary:Save("Neon")       -- 用当前调色板创建/覆盖
        Library.ThemeLibrary:Load("Neon")
        Library.ThemeLibrary:List()
        Library.ThemeLibrary:SetDefault("Neon")
        Library.ThemeLibrary:ApplyDefault()
]]

local Env = require("../Core/Env")
local Serializer = require("../Core/Serializer")

local ThemeLibrary = {}
ThemeLibrary.__index = ThemeLibrary

local SHARE_PREFIX = "MYUI-THEME:"

local function toHex(color)
	local r = math.floor((color.R or 0) * 255 + 0.5)
	local g = math.floor((color.G or 0) * 255 + 0.5)
	local b = math.floor((color.B or 0) * 255 + 0.5)
	return string.format("%02X%02X%02X", r, g, b)
end

local function fromHex(hex)
	if type(hex) ~= "string" or #hex ~= 6 then
		return nil
	end
	local r = tonumber(string.sub(hex, 1, 2), 16)
	local g = tonumber(string.sub(hex, 3, 4), 16)
	local b = tonumber(string.sub(hex, 5, 6), 16)
	if not r or not g or not b then
		return nil
	end
	return Color3.fromRGB(r, g, b)
end

-- 执行器的 listfiles 可能返回 "MyUI/themes/x.luau"、也可能返回完整
-- "C:\...\workspace\MyUI\themes\x.luau"，所以两种分隔符都要处理。
local function basename(path)
	local name = tostring(path)
	for index = #name, 1, -1 do
		local char = string.sub(name, index, index)
		if char == "/" or char == "\\" then
			return string.sub(name, index + 1)
		end
	end
	return name
end

-- 名字清洗：去首尾空白、去路径前缀、去扩展名
local function cleanName(name)
	name = tostring(name or "")
	name = string.match(name, "^%s*(.-)%s*$") or name
	name = basename(name)
	if #name > 5 and string.sub(name, -5) == ".luau" then
		name = string.sub(name, 1, #name - 5)
	end
	return name
end

local FS_NAMES = {
	{ field = "WriteFile", global = "writefile" },
	{ field = "ReadFile", global = "readfile" },
	{ field = "IsFile", global = "isfile" },
	{ field = "IsFolder", global = "isfolder" },
	{ field = "MakeFolder", global = "makefolder" },
	{ field = "ListFiles", global = "listfiles" },
	{ field = "DeleteFile", global = "delfile" },
}

function ThemeLibrary.new(library)
	local self = setmetatable({}, ThemeLibrary)

	self.Library = library
	self.Folder = "MyUI/themes"
	self.Extension = ".luau"
	self.ExtensionLength = 5

	for _, entry in ipairs(FS_NAMES) do
		self[entry.field] = Env.Global(entry.global)
	end

	self:_resolve()

	return self
end

-- 文件函数可能晚一步才注入（或第一次探测时执行器还没准备好），
-- 所以每次操作前都补一次探测，而不是在 new 时永久定格。
function ThemeLibrary:_resolve()
	for _, entry in ipairs(FS_NAMES) do
		if type(self[entry.field]) ~= "function" then
			self[entry.field] = Env.Global(entry.global)
		end
	end
	self.HasFilesystem = type(self.WriteFile) == "function" and type(self.ReadFile) == "function"
end

-- 给 UI 用的体检：缺哪些文件函数、当前存到哪
function ThemeLibrary:Diagnose()
	self:_resolve()
	local missing = {}
	for _, entry in ipairs(FS_NAMES) do
		if type(self[entry.field]) ~= "function" then
			missing[#missing + 1] = entry.global
		end
	end
	return {
		ready = #missing == 0,
		folder = self.Folder,
		missing = missing,
	}
end

function ThemeLibrary:SetFolder(folder)
	if type(folder) == "string" and folder ~= "" then
		self.Folder = folder
	end
	return self
end

function ThemeLibrary:GetPath(name)
	return self.Folder .. "/" .. cleanName(name) .. self.Extension
end

function ThemeLibrary:EnsureFolder()
	self:_resolve()
	if type(self.MakeFolder) ~= "function" then
		return
	end
	-- 只建目标目录本身（很多执行器的 makefolder 支持多级）；逐段建在
	-- 某些执行器上会多套一层目录（themes/MyUI/themes），所以不再循环
	if type(self.IsFolder) == "function" then
		local ok, exists = pcall(self.IsFolder, self.Folder)
		if ok and exists == true then
			return
		end
	end
	pcall(self.MakeFolder, self.Folder)
end

function ThemeLibrary:List()
	self:_resolve()
	local out = {}
	if not self.HasFilesystem or type(self.ListFiles) ~= "function" then
		return out
	end

	local ok, files = pcall(self.ListFiles, self.Folder)
	if not ok or type(files) ~= "table" then
		return out
	end

	local seen = {}
	for _, entry in ipairs(files) do
		local name = basename(entry)

		-- 跳过子目录（例如 themes/MyUI）
		local skip = false
		if type(self.IsFolder) == "function" then
			local folderOk, isFolder = pcall(self.IsFolder, tostring(entry))
			if folderOk and isFolder == true then
				skip = true
			end
		end

		if not skip and #name > self.ExtensionLength and string.sub(name, -self.ExtensionLength) == self.Extension then
			local themeName = string.sub(name, 1, #name - self.ExtensionLength)
			if themeName ~= "" and themeName ~= "_default" and not seen[themeName] then
				seen[themeName] = true
				out[#out + 1] = themeName
			end
		end
	end

	table.sort(out)
	return out
end

function ThemeLibrary:Exists(name)
	self:_resolve()
	name = cleanName(name)
	if name == "" then
		return false
	end

	local path = self:GetPath(name)

	if type(self.IsFile) == "function" then
		local ok, exists = pcall(self.IsFile, path)
		if ok and exists == true then
			return true
		end
	end

	-- 有些执行器的 isfile 对相对路径不可靠，退回"能否读到"判断
	if type(self.ReadFile) == "function" then
		local ok, content = pcall(self.ReadFile, path)
		if ok and type(content) == "string" then
			return true
		end
	end

	return false
end

-- 把当前调色板存成主题文件
function ThemeLibrary:Save(name)
	self:_resolve()
	if not self.HasFilesystem then
		return false, "执行器缺少 writefile / readfile，无法保存主题"
	end
	name = cleanName(name)
	if name == "" then
		return false, "主题名不能为空"
	end

	self:EnsureFolder()

	local palette = {}
	for key, value in pairs(self.Library.Theme) do
		palette[key] = value
	end

	return self:SavePalette(name, palette)
end

-- 把任意一份调色板写成主题文件（不改变当前主题）
function ThemeLibrary:SavePalette(name, palette)
	self:_resolve()
	if not self.HasFilesystem then
		return false, "执行器缺少 writefile / readfile，无法保存主题"
	end
	name = cleanName(name)
	if name == "" then
		return false, "主题名不能为空"
	end
	if type(palette) ~= "table" then
		return false, "调色板为空"
	end

	self:EnsureFolder()

	local encoded, encodeError = Serializer.Encode({
		version = self.Library.Version,
		saved = os.time(),
		palette = palette,
	})
	if not encoded then
		return false, "序列化失败: " .. tostring(encodeError)
	end

	local ok, err = pcall(self.WriteFile, self:GetPath(name), encoded)
	if not ok then
		return false, "写入失败: " .. tostring(err)
	end

	return true
end

-- 分享码：MYUI-THEME:Bg=1F2630;Accent=569CFF;...
function ThemeLibrary:EncodePalette(palette)
	local keys = {}
	for key in pairs(palette) do
		keys[#keys + 1] = key
	end
	table.sort(keys)

	local parts = {}
	for _, key in ipairs(keys) do
		local value = palette[key]
		if type(value) == "table" and value.R ~= nil then
			parts[#parts + 1] = key .. "=" .. toHex(value)
		elseif type(value) == "number" then
			parts[#parts + 1] = key .. "=" .. tostring(value)
		end
	end
	return SHARE_PREFIX .. table.concat(parts, ";")
end

function ThemeLibrary:DecodePalette(text)
	if type(text) ~= "string" then
		return nil
	end
	text = string.match(text, "^%s*(.-)%s*$") or text
	if string.sub(text, 1, #SHARE_PREFIX) ~= SHARE_PREFIX then
		return nil
	end

	local palette = {}
	local count = 0
	for part in string.gmatch(string.sub(text, #SHARE_PREFIX + 1), "[^;]+") do
		local key, value = string.match(part, "^([^=]+)=(.*)$")
		if key and value then
			local color = fromHex(value)
			if color then
				palette[key] = color
				count = count + 1
			else
				local number = tonumber(value)
				if number then
					palette[key] = number
					count = count + 1
				end
			end
		end
	end

	if count == 0 then
		return nil
	end
	return palette
end

-- 导出：不给名字就导当前主题，给名字就导磁盘上的那个
function ThemeLibrary:Export(name)
	local palette = nil
	if type(name) == "string" and name ~= "" and self:Exists(name) then
		local ok, content = pcall(self.ReadFile, self:GetPath(cleanName(name)))
		if ok and type(content) == "string" then
			local data = Serializer.Decode(content)
			if data and type(data.palette) == "table" then
				palette = data.palette
			end
		end
	end
	if not palette then
		palette = {}
		for key, value in pairs(self.Library.Theme) do
			palette[key] = value
		end
	end
	return self:EncodePalette(palette)
end

-- 导入：解析分享码 → 存成主题文件 → 注册并应用
function ThemeLibrary:Import(text, name)
	local palette = self:DecodePalette(text)
	if not palette then
		return false, "分享码格式不正确（应以 MYUI-THEME: 开头）"
	end
	name = cleanName(name)
	if name == "" then
		name = "Shared"
	end

	local ok, err = self:SavePalette(name, palette)
	if not ok then
		return false, err
	end

	self.Library:RegisterTheme(name, palette)
	return self.Library:SetTheme(name)
end

function ThemeLibrary:Load(name)
	self:_resolve()
	if not self.HasFilesystem then
		return false, "执行器缺少 readfile，无法读取主题"
	end
	name = cleanName(name)
	if name == "" then
		return false, "主题名不能为空"
	end

	if not self:Exists(name) then
		return false, "主题不存在: " .. name
	end

	local readOk, content = pcall(self.ReadFile, self:GetPath(name))
	if not readOk or type(content) ~= "string" then
		return false, "读取失败: " .. tostring(content)
	end

	local data, decodeError = Serializer.Decode(content)
	if not data or type(data) ~= "table" or type(data.palette) ~= "table" then
		return false, "文件格式不正确: " .. tostring(decodeError)
	end

	self.Library:RegisterTheme(name, data.palette)
	return self.Library:SetTheme(name)
end

function ThemeLibrary:Delete(name)
	self:_resolve()
	if not self.HasFilesystem or type(self.DeleteFile) ~= "function" then
		return false, "执行器没有 delfile，无法删除主题"
	end
	name = cleanName(name)
	if name == "" then
		return false, "主题名不能为空"
	end
	if not self:Exists(name) then
		return false, "主题不存在: " .. tostring(name)
	end
	local ok, err = pcall(self.DeleteFile, self:GetPath(name))
	if not ok then
		return false, "删除失败: " .. tostring(err)
	end
	return true
end

function ThemeLibrary:SetDefault(name)
	self:_resolve()
	if not self.HasFilesystem then
		return false, "执行器缺少 writefile，无法设默认主题"
	end
	name = cleanName(name)
	self:EnsureFolder()
	local ok = pcall(self.WriteFile, self.Folder .. "/_default.txt", name)
	return ok
end

function ThemeLibrary:GetDefault()
	self:_resolve()
	if not self.HasFilesystem then
		return nil
	end
	local path = self.Folder .. "/_default.txt"
	if type(self.IsFile) == "function" then
		local existsOk, exists = pcall(self.IsFile, path)
		if not existsOk or not exists then
			return nil
		end
	end
	local ok, name = pcall(self.ReadFile, path)
	if ok and type(name) == "string" and name ~= "" then
		return name
	end
	return nil
end

function ThemeLibrary:ClearDefault()
	self:_resolve()
	if not self.HasFilesystem then
		return false
	end
	pcall(self.WriteFile, self.Folder .. "/_default.txt", "")
	return true
end

-- 启动时调用：有默认主题就套上
function ThemeLibrary:ApplyDefault()
	local name = self:GetDefault()
	if not name then
		return false
	end
	if not self:Exists(name) then
		return false
	end
	return self:Load(name)
end

return ThemeLibrary
