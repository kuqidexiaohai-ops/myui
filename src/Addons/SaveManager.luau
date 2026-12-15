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

local SaveManager = {}
SaveManager.__index = SaveManager

-- listfiles 可能返回相对路径或完整路径（Windows 反斜杠），统一取文件名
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

function SaveManager.new(library)
	local self = setmetatable({}, SaveManager)

	self.Library = library
	self.Folder = "MyUI/configs"
	self.Extension = ".luau"
	self.ExtensionLength = 5
	self.Ignored = {}

	self:_resolve()

	return self
end

-- 文件函数可能晚一步才注入，每次操作前都补探测一次
function SaveManager:_resolve()
	for _, entry in ipairs(FS_NAMES) do
		if type(self[entry.field]) ~= "function" then
			self[entry.field] = Env.Global(entry.global)
		end
	end
	self.HasFilesystem = type(self.WriteFile) == "function" and type(self.ReadFile) == "function"
end

-- 给 UI 用的体检：缺哪些文件函数
function SaveManager:Diagnose()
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
	return self.Folder .. "/" .. cleanName(name) .. self.Extension
end

-- 反馈：优先弹 Toast，失败或没有 UI 时退回 print
function SaveManager:Feedback(ok, message)
	local library = self.Library
	if library and type(library.Notify) == "function" then
		pcall(function()
			library:Notify {
				Title = ok and "配置" or "配置失败",
				Content = message,
				Duration = ok and 3 or 5,
				Type = ok and "success" or "error",
			}
		end)
	end
	print("[MyUI] " .. message)
end

function SaveManager:EnsureFolder()
	self:_resolve()
	if type(self.MakeFolder) ~= "function" then
		return
	end
	-- 只建目标目录本身，避免某些执行器上多套一层目录
	if type(self.IsFolder) == "function" then
		local ok, exists = pcall(self.IsFolder, self.Folder)
		if ok and exists == true then
			return
		end
	end
	pcall(self.MakeFolder, self.Folder)
end

function SaveManager:_captureTheme()
	local library = self.Library
	if not library or type(library.GetTheme) ~= "function" or type(library.Theme) ~= "table" then
		return nil
	end

	local palette = {}
	for key, value in pairs(library.Theme) do
		palette[key] = value
	end

	return {
		name = library:GetTheme(),
		palette = palette,
	}
end

function SaveManager:_applyTheme(data)
	if type(data) ~= "table" then
		return false
	end
	local library = self.Library
	if not library then
		return false
	end

	-- 优先用配置里保存的完整配色（自定义改色也能还原）。
	-- 直接写进当前调色板再刷新，**不注册新主题名**，避免主题列表被污染。
	if type(data.palette) == "table" and type(library.Theme) == "table" then
		local target = library.Theme
		for key, value in pairs(data.palette) do
			target[key] = value
		end
		if type(library.RefreshTheme) == "function" then
			library:RefreshTheme()
		end
		return true
	end

	if type(data.name) == "string" then
		if library.Themes and table.find(library:Themes(), data.name) then
			library:SetTheme(data.name)
			return true
		end
		if library.ThemeLibrary and library.ThemeLibrary.Exists and library.ThemeLibrary:Exists(data.name) then
			library.ThemeLibrary:Load(data.name)
			return true
		end
	end

	return false
end

function SaveManager:_captureUI()
	local window = self.Library.Windows and self.Library.Windows[1]
	if not window or type(window.GetGeometry) ~= "function" then
		return nil
	end
	return { window = window:GetGeometry() }
end

function SaveManager:_applyUI(data)
	if type(data) ~= "table" or type(data.window) ~= "table" then
		return false
	end
	local window = self.Library.Windows and self.Library.Windows[1]
	if not window or type(window.SetGeometry) ~= "function" then
		return false
	end
	return window:SetGeometry(data.window)
end

function SaveManager:Save(name)
	self:_resolve()
	if not self.HasFilesystem then
		return false, "执行器没有 writefile，无法保存"
	end
	name = cleanName(name)
	if name == "" then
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
		ui = self:_captureUI(),
		theme = self:_captureTheme(),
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
	self:_resolve()
	if not self.HasFilesystem then
		return false, "执行器没有 readfile，无法读取"
	end
	name = cleanName(name)
	if name == "" then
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

	-- 窗口位置/尺寸（旧存档没有这个字段就跳过）
	self:_applyUI(data.ui)

	-- 配置里记住的主题（旧存档没有就跳过）
	self:_applyTheme(data.theme)

	return true
end

function SaveManager:Delete(name)
	self:_resolve()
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

		local skip = false
		if type(self.IsFolder) == "function" then
			local folderOk, isFolder = pcall(self.IsFolder, tostring(entry))
			if folderOk and isFolder == true then
				skip = true
			end
		end

		if not skip and #name > self.ExtensionLength and string.sub(name, -self.ExtensionLength) == self.Extension then
			local configName = string.sub(name, 1, #name - self.ExtensionLength)
			if configName ~= "" and configName ~= "_autoload" and not seen[configName] then
				seen[configName] = true
				out[#out + 1] = configName
			end
		end
	end

	table.sort(out)
	return out
end

function SaveManager:Exists(name)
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

	-- 有些执行器 isfile 对相对路径不可靠，退回"能否读到"
	if type(self.ReadFile) == "function" then
		local ok, content = pcall(self.ReadFile, path)
		if ok and type(content) == "string" then
			return true
		end
	end

	return false
end

function SaveManager:ClearAutoload()
	self:_resolve()
	if not self.HasFilesystem then
		return false
	end
	pcall(self.WriteFile, self.Folder .. "/_autoload.txt", "")
	return true
end

function SaveManager:GetAutoload()
	self:_resolve()
	if not self.HasFilesystem then
		return nil
	end
	local path = self.Folder .. "/_autoload.txt"
	local ok, name = pcall(self.ReadFile, path)
	if ok and type(name) == "string" and name ~= "" then
		return name
	end
	return nil
end

function SaveManager:SetAutoload(name)
	self:_resolve()
	if not self.HasFilesystem then
		return false
	end
	self:EnsureFolder()
	pcall(self.WriteFile, self.Folder .. "/_autoload.txt", tostring(name or ""))
	return true
end

function SaveManager:LoadAutoload()
	self:_resolve()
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
	local section = tab:Section("配置")

	local status = section:Paragraph { Text = "" }
	local function refreshStatus()
		if type(self.Diagnose) ~= "function" then
			return
		end
		local diag = self:Diagnose()
		if diag.ready then
			local count = #self:List()
			local autoload = self:GetAutoload()
			status:SetText(
				"存储位置: " .. tostring(diag.folder)
				.. "   配置数: " .. tostring(count)
				.. "   自动加载: " .. (autoload and tostring(autoload) or "未设置")
			)
		else
			status:SetText("⚠ 执行器缺少文件函数: " .. table.concat(diag.missing, ", ") .. " —— 配置无法保存")
		end
	end

	local nameInput = section:Input {
		Text = "配置名",
		Default = "default",
		Placeholder = "default",
	}

	local list = section:Dropdown { Text = "已有配置", Values = {}, Searchable = true }

	-- 选中列表项 = 把名字填进输入框；按钮只认输入框，
	-- 避免"输入了新名字、按钮却操作了列表里旧的那一项"。
	list:OnChanged(function(value)
		if type(value) == "string" and value ~= "" then
			nameInput:SetValue(value)
		end
	end)

	local function refresh()
		local names = self:List()
		list:SetValues(names)
		if #names > 0 and list:GetValue() == nil then
			list:SetValue(names[1])
		end
		refreshStatus()
	end

	local function currentName()
		return nameInput:GetValue()
	end

	section:Button {
		Text = "刷新列表",
		Callback = function()
			refresh()
			self:Feedback(true, "已刷新配置列表")
		end,
	}

	section:Button {
		Text = "创建配置",
		Callback = function()
			local name = nameInput:GetValue()
			if name == "" then
				self:Feedback(false, "配置名不能为空")
				return
			end
			if self:Exists(name) then
				self:Feedback(false, "「" .. name .. "」已存在，用覆盖配置")
				return
			end
			local ok, err = self:Save(name)
			self:Feedback(ok, ok and ("已创建: " .. name) or ("创建失败: " .. tostring(err)))
			if ok then
				list:SetValue(name)
			end
			refresh()
		end,
	}

	section:Button {
		Text = "加载配置",
		Callback = function()
			local name = currentName()
			local ok, err = self:Load(name)
			self:Feedback(ok, ok and ("已加载: " .. tostring(name)) or ("加载失败: " .. tostring(err)))
			refresh()
		end,
	}

	section:Button {
		Text = "覆盖配置",
		Callback = function()
			local name = currentName()
			local ok, err = self:Save(name)
			self:Feedback(ok, ok and ("已覆盖: " .. tostring(name)) or ("覆盖失败: " .. tostring(err)))
			if ok then
				list:SetValue(name)
			end
			refresh()
		end,
	}

	section:Button {
		Text = "删除配置",
		Callback = function()
			local name = currentName()
			local window = self.Library.Windows and self.Library.Windows[1]

			local function doDelete()
				local ok, err = self:Delete(name)
				self:Feedback(ok, ok and ("已删除: " .. tostring(name)) or ("删除失败: " .. tostring(err)))
				refresh()
			end

			-- 有窗口就弹确认框，避免误删
			if window and type(window.Dialog) == "function" then
				window:Dialog {
					Title = "删除配置",
					Content = "确定要删除配置「" .. tostring(name) .. "」吗？此操作不可恢复。",
					Buttons = {
						{ Title = "删除", Callback = doDelete },
						{ Title = "取消" },
					},
				}
			else
				doDelete()
			end
		end,
	}

	section:Button {
		Text = "设为自动加载",
		Callback = function()
			local name = currentName()
			if not self:Exists(name) then
				self:Feedback(false, "配置不存在: " .. tostring(name))
				return
			end
			self:SetAutoload(name)
			self:Feedback(true, "下次启动自动加载: " .. tostring(name))
			refreshStatus()
		end,
	}

	section:Button {
		Text = "重置自动加载",
		Callback = function()
			self:ClearAutoload()
			self:Feedback(true, "已取消自动加载")
			refreshStatus()
		end,
	}

	refresh()
	return section
end

return SaveManager
