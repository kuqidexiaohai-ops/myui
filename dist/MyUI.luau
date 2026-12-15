--!nocheck
--[[
    MyUI v0.30.0  |  A 风格（Iris 工具风）
    构建时间: 2026-12-15 10:09 UTC
    模块数量: 50
    由 build/bundle.py 生成，请勿手工修改（改 src/）
]]

local __M = {}
local __C = {}

local function __require(id)
	local cached = __C[id]
	if cached ~= nil then
		return cached
	end
	local factory = __M[id]
	if not factory then
		error("MyUI: 模块 " .. tostring(id) .. " 不存在", 2)
	end
	local value = factory()
	__C[id] = value
	return value
end

__M[1] = function() --[[ init ]]
--!nocheck
--[[
    MyUI · 入口
    A 风格（Iris 工具风）UI 库

    组成：
      State        所有控件的值都在这儿（存档 / 联动 / 反向驱动的基础）
      Options      兼容层：Library.Options[name] 读写等同于 State 读写
      Theme        当前调色板（原地改写，所以能热切换）
      SaveManager  配置存档（writefile）
      Safe         用户回调统一保护（出错不会炸 UI）
]]

local Theme = __require(46)
local ThemeManager = __require(25)
local ThemeFactory = __require(24)
local Tokens = __require(49)
local Creator = __require(15)
local Env = __require(17)
local State = __require(23)
local Safe = __require(21)
local Device = __require(16)
local Window = __require(14)
local Toast = __require(13)
local SaveManager = __require(2)
local ThemeEditor = __require(3)
local ThemeLibrary = __require(4)
local Watermark = __require(5)
local Version = __require(50)

local UserInputService = game:GetService("UserInputService")

local state = State.new()

local Library = {
	Version = Version,
	Theme = Theme,
	ThemeManager = ThemeManager,
	Tokens = Tokens,
	State = state,
	Safe = Safe,
	Device = Device,
	Windows = {},
	Watermarks = {},
}

-- 兼容层：老的 Library.Options[name] 写法继续能用
Library.Options = setmetatable({}, {
	__index = function(_, key)
		return state:Get(key)
	end,
	__newindex = function(_, key, value)
		state:Set(key, value)
	end,
	__iter = function()
		local snapshot = state:Snapshot()
		return next, snapshot, nil
	end,
})

function Library:SafeCallback(callback, ...)
	return Safe.Call(callback, ...)
end

-- ===== 主题 =====
-- 热切换：原地改写 palette → 通知每个窗口重新应用颜色（不重建 UI、不丢状态）
function Library:RefreshTheme()
	for _, window in ipairs(self.Windows) do
		window:RefreshTheme()
	end
	Toast.RefreshTheme()
end

function Library:SetTheme(name)
	local ok, err = ThemeManager.Apply(name)
	if not ok then
		return false, err
	end
	self:RefreshTheme()
	return true
end

-- 一个颜色 → 整套配色（主题编辑器用的就是它）
-- mode: "Dark" | "Light" | nil（不传 = 跟随当前模式）
-- 浅色模式下选任何主题色，得到的都是"白底 + 该颜色"，不会被翻成黑底。
function Library:ApplyBaseColor(color, mode)
	local isColor = typeof(color) == "Color3"
		or (type(color) == "table" and color.R ~= nil and color.G ~= nil and color.B ~= nil)
	if not isColor then
		return false
	end

	local palette = ThemeFactory.Build(color, mode or ThemeManager.Mode())
	for key, value in pairs(palette) do
		Theme[key] = value
	end

	self:RefreshTheme()
	return true
end

function Library:RegisterTheme(name, palette)
	return ThemeManager.Register(name, palette)
end

function Library:Themes()
	return ThemeManager.Names()
end

function Library:GetTheme()
	return ThemeManager.Current()
end

-- ===== 通知 =====
-- Library:Notify{ Title = "已保存", Content = "配置 pvp", Duration = 3, Type = "success" }
-- Type: nil(普通) / "success" / "error"
function Library:Notify(config)
	return Toast.Push(config)
end

Library.Toast = Library.Notify

-- 回调报错时自动弹一条通知（不只是打到控制台）
Safe.OnError = function(message)
	pcall(function()
		local firstLine = string.match(tostring(message), "([^\n]+)") or tostring(message)
		Library:Notify {
			Title = "回调报错",
			Content = firstLine,
			Duration = 6,
			Type = "error",
		}
	end)
end

-- ===== 水印 =====
function Library:Watermark(config)
	local widget = Watermark.new(self, config)
	table.insert(self.Watermarks, widget)
	return widget
end

-- ===== 显示 / 隐藏 =====
-- 收起/展开是窗口标题栏左上角的箭头（Window:SetCollapsed）；
-- 这里的 SetUIVisible 是把整个界面从屏幕上拿掉，用快捷键恢复。
Library.UIVisible = true
Library.ToggleKey = Enum.KeyCode.RightControl

local toggleKeyConnection

function Library:SetUIVisible(visible)
	visible = visible ~= false
	self.UIVisible = visible

	for _, window in ipairs(self.Windows) do
		if window.Root then
			window.Root.Visible = visible
		end
	end

	return visible
end

function Library:ToggleUI()
	return self:SetUIVisible(not self.UIVisible)
end

function Library:SetToggleKey(key)
	if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode then
		self.ToggleKey = key
		return true
	end
	return false
end

-- ===== 多窗口层级 =====
-- 点哪个窗口，哪个窗口就到最上层
Library._windowCounter = 0

function Library:RaiseWindow(window)
	if not window or not window.Gui then
		return
	end
	self._windowCounter = self._windowCounter + 1
	window.Gui.DisplayOrder = math.min(100 + self._windowCounter, 999)
end

toggleKeyConnection = UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode ~= Library.ToggleKey then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	if #Library.Windows == 0 then
		return
	end
	Library:ToggleUI()
end)

-- 热重载：如果上一次注入还在，先销毁（这样改完代码重跑不会叠出两个窗口）
-- 注意：某些环境（如 luau CLI / 部分执行器）的 _G 是只读表，必须 pcall + getgenv 兜底
local function globalEnv()
	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and type(env) == "table" then
			return env
		end
	end
	return _G
end

local env = globalEnv()
local previous = rawget(env, "__MyUI")
if previous and type(previous.Destroy) == "function" then
	pcall(previous.Destroy, previous)
end
pcall(rawset, env, "__MyUI", Library)

function Library:Window(config)
	config = config or {}
	config.Library = self
	local window = Window.new(config)
	table.insert(self.Windows, window)
	return window
end

Library.CreateWindow = Library.Window
Library.AddWindow = Library.Window

function Library:Destroy()
	for index = #self.Windows, 1, -1 do
		local window = self.Windows[index]
		if window and not window.Destroyed then
			window:Destroy()
		end
	end
	table.clear(self.Windows)

	for index = #self.Watermarks, 1, -1 do
		local widget = self.Watermarks[index]
		if widget and widget.Destroy then
			pcall(widget.Destroy, widget)
		end
	end
	table.clear(self.Watermarks)

	if toggleKeyConnection then
		toggleKeyConnection:Disconnect()
		toggleKeyConnection = nil
	end

	Toast.Destroy()
	state:Clear()
end

Library.SaveManager = SaveManager.new(Library)
Library.ThemeLibrary = ThemeLibrary.new(Library)
Library.ThemeEditor = ThemeEditor.new(Library)

-- 有默认主题就套上（下次启动自动生效）
Library.ThemeLibrary:ApplyDefault()

return Library
end

__M[2] = function() --[[ Addons/SaveManager ]]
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

local Env = __require(17)
local Serializer = __require(22)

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
end

__M[3] = function() --[[ Addons/ThemeEditor ]]
--!nocheck
--[[
    ThemeEditor · 便捷式配色

    只要一个调色框：选什么颜色，整个 UI 立刻跟着它走。
    内部用 ThemeFactory 由这一个颜色推导出深色底、标题栏、Tab、边框等一整套配色，
    所以不需要用户逐项去调。

    也可以代码调用：
      Library:ApplyBaseColor(Color3.fromRGB(120, 180, 255))
]]

local Theme = __require(46)
local ThemeManager = __require(25)
local Env = __require(17)

local ThemeEditor = {}
ThemeEditor.__index = ThemeEditor

function ThemeEditor.new(library)
	return setmetatable({
		Library = library,
	}, ThemeEditor)
end

function ThemeEditor:SetBaseColor(color, mode)
	return self.Library:ApplyBaseColor(color, mode)
end

function ThemeEditor:Reset()
	self.Library:SetTheme(self.Library:GetTheme())
	return true
end

function ThemeEditor:Build(tab)
	local library = self.Library
	local themeLibrary = library.ThemeLibrary
	local section = tab:Section("主题")

	-- 模式：经典 = ImGui 经典深蓝底，白色 = 纯白底。
	local MODE_LABELS = { Dark = "经典", Light = "白色" }
	local LABEL_MODES = { ["经典"] = "Dark", ["白色"] = "Light" }

	local picker
	local mode = section:Dropdown {
		Text = "模式",
		Values = { "经典", "白色" },
		Default = MODE_LABELS[ThemeManager.Mode()] or "经典",
	}

	picker = section:Colorpicker {
		Text = "主题色",
		Default = Theme.Accent,
		Callback = function(color)
			self:SetBaseColor(color)
		end,
	}
	self.Picker = picker
	self.Mode = mode

	mode:OnChanged(function(label)
		local name = LABEL_MODES[label]
		if not name then
			return
		end
		-- 用当前主题色重新推导底/全配色（换模式 = 换深浅，不换色相）
		library:ApplyBaseColor(picker:GetValue(), name)
		picker:SetValue(Theme.Accent)
	end)

	section:Button {
		Text = "还原当前模式",
		Callback = function()
			self:Reset()
			picker:SetValue(Theme.Accent)
		end,
	}

	-- ===== 主题文件操作 =====
	local themeSection = tab:Section("主题文件")

	local status = themeSection:Paragraph { Text = "" }
	local function refreshStatus()
		if type(themeLibrary.Diagnose) ~= "function" then
			status:SetText("主题文件功能不可用（缺少 ThemeLibrary）")
			return
		end
		local diag = themeLibrary:Diagnose()
		if diag.ready then
			status:SetText("存储位置: " .. tostring(diag.folder))
		else
			status:SetText("⚠ 执行器缺少文件函数: " .. table.concat(diag.missing, ", ") .. " —— 主题无法保存")
		end
	end

	local nameInput = themeSection:Input {
		Text = "主题名",
		Default = "MyTheme",
		Placeholder = "MyTheme",
		MaxLength = 24,
	}

	local themeList = themeSection:Dropdown { Text = "已有主题", Values = {}, Searchable = true }

	-- 选中列表项 = 把名字填进输入框。之后所有按钮只认输入框，
	-- 不会再出现"输入了新名字、按钮却操作了列表里旧的那一项"。
	themeList:OnChanged(function(value)
		if type(value) == "string" and value ~= "" then
			nameInput:SetValue(value)
		end
	end)

	local function refresh()
		local names = themeLibrary:List()
		themeList:SetValues(names)
		if #names > 0 and themeList:GetValue() == nil then
			themeList:SetValue(names[1])
		end
		refreshStatus()
	end

	local function targetName()
		return nameInput:GetValue()
	end

	local function feedback(ok, message)
		if type(library.Notify) == "function" then
			pcall(function()
				library:Notify {
					Title = ok and "主题" or "主题失败",
					Content = message,
					Duration = ok and 3 or 5,
					Type = ok and "success" or "error",
				}
			end)
		end
		print("[MyUI] " .. message)
	end

	themeSection:Button {
		Text = "刷新列表",
		Callback = function()
			refresh()
			feedback(true, "已刷新主题列表")
		end,
	}

	themeSection:Button {
		Text = "创建主题",
		Callback = function()
			local name = targetName()
			if type(name) ~= "string" or name == "" then
				feedback(false, "主题名不能为空")
				return
			end
			if themeLibrary:Exists(name) then
				feedback(false, "「" .. name .. "」已存在，用覆盖主题")
				return
			end
			local ok, err = themeLibrary:Save(name)
			feedback(ok, ok and ("已创建: " .. name) or ("创建失败: " .. tostring(err)))
			if ok then
				themeList:SetValue(name)
			end
			refresh()
		end,
	}

	themeSection:Button {
		Text = "加载主题",
		Callback = function()
			local name = targetName()
			local ok, err = themeLibrary:Load(name)
			feedback(ok, ok and ("已加载: " .. tostring(name)) or ("加载失败: " .. tostring(err)))
			picker:SetValue(Theme.Accent)
			mode:SetValue(MODE_LABELS[ThemeManager.Mode()] or "经典")
			refreshStatus()
		end,
	}

	themeSection:Button {
		Text = "覆盖主题",
		Callback = function()
			local name = targetName()
			local ok, err = themeLibrary:Save(name)
			feedback(ok, ok and ("已覆盖: " .. tostring(name)) or ("覆盖失败: " .. tostring(err)))
			if ok then
				themeList:SetValue(name)
			end
			refresh()
		end,
	}

	themeSection:Button {
		Text = "删除主题",
		Callback = function()
			local name = targetName()
			local ok, err = themeLibrary:Delete(name)
			feedback(ok, ok and ("已删除: " .. tostring(name)) or ("删除失败: " .. tostring(err)))
			refresh()
		end,
	}

	themeSection:Button {
		Text = "设为默认主题",
		Callback = function()
			local name = targetName()
			if not themeLibrary:Exists(name) then
				feedback(false, "主题不存在: " .. tostring(name))
				return
			end
			local ok = themeLibrary:SetDefault(name)
			feedback(ok, ok and ("下次启动使用: " .. name) or "设置失败")
		end,
	}

	themeSection:Button {
		Text = "重置默认主题",
		Callback = function()
			themeLibrary:ClearDefault()
			library:SetTheme("Dark")
			picker:SetValue(Theme.Accent)
			mode:SetValue("经典")
			feedback(true, "已恢复默认（经典）")
		end,
	}

	-- ===== 主题分享 =====
	local shareInput = themeSection:Input {
		Text = "分享码",
		Default = "",
		Placeholder = "MYUI-THEME:...",
	}

	themeSection:Button {
		Text = "导出主题（复制到剪贴板）",
		Callback = function()
			local code = themeLibrary:Export()
			local setclipboard = Env.Global("setclipboard") or Env.Global("toclipboard")
			if type(setclipboard) == "function" then
				pcall(setclipboard, code)
			end
			print("[MyUI] 主题分享码：" .. code)
			feedback(true, "分享码已复制，也打印在控制台")
		end,
	}

	themeSection:Button {
		Text = "导入主题",
		Callback = function()
			local code = shareInput:GetValue()
			local name = targetName()
			local ok, err = themeLibrary:Import(code, name)
			feedback(ok, ok and ("已导入: " .. tostring(name)) or ("导入失败: " .. tostring(err)))
			refresh()
		end,
	}

	refresh()
	return self
end

return ThemeEditor
end

__M[4] = function() --[[ Addons/ThemeLibrary ]]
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

local Env = __require(17)
local Serializer = __require(22)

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
end

__M[5] = function() --[[ Addons/Watermark ]]
--!nocheck
--[[
    Watermark · 角落信息条（FPS / Ping / 版本 / 用户名），可拖动
    用 Heartbeat 更新，不依赖 task，低开销。
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Env = __require(17)
local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

local Watermark = {}

local function readPing()
	local ok, stats = pcall(function()
		return game:GetService("Stats")
	end)
	if not ok or not stats then
		return nil
	end
	local ok2, item = pcall(function()
		return stats.Network.ServerStatsItem["Data Ping"]
	end)
	if not ok2 or not item then
		return nil
	end
	local ok3, value = pcall(function()
		return item:GetValue()
	end)
	if ok3 and type(value) == "number" then
		return math.floor(value)
	end
	return nil
end

function Watermark.new(library, config)
	config = config or {}

	local gui = Creator.New("ScreenGui", {
		Name = "MyUI_Watermark",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999,
	})
	gui.Parent = Env.Container()

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = config.Text or ("MyUI v" .. tostring(library.Version)),
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		Position = config.Position or UDim2.fromOffset(16, 16),
		Parent = gui,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}),
	})
	Creator.Corner(label, Tokens.Radius)
	local stroke = Creator.Stroke(label, Theme.Border, Theme.BorderTransparency)

	-- 拖动
	local dragging = false
	local dragStart, startPos

	local function bindInput(signal, handler)
		local connection = signal:Connect(handler)
		return connection
	end

	local conn1 = bindInput(label.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			dragStart = input.Position
			startPos = label.Position
		end
	end)

	local UserInputService = game:GetService("UserInputService")

	local conn2 = bindInput(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local delta = input.Position - dragStart
		label.Position = UDim2.fromOffset(startPos.X.Offset + delta.X, startPos.Y.Offset + delta.Y)
	end)

	local conn3 = bindInput(game:GetService("UserInputService").InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)

	-- 每秒统计（文字也只在这时重建，避免每帧查 Ping）
	local frames = 0
	local lastClock = os.clock()
	local lastTextUpdate = 0
	local fps = 60
	local lastTheme = nil

	local function format()
		local player = Players.LocalPlayer
		local name = player and player.Name or "?"
		local ping = readPing()
		local pingText = ping and (tostring(ping) .. "ms") or "—"

		if type(config.Format) == "function" then
			local ok, text = pcall(config.Format, {
				Version = library.Version,
				FPS = math.floor(fps),
				Ping = ping,
				Player = name,
				Theme = lastTheme,
			})
			if ok and type(text) == "string" then
				return text
			end
		end

		return string.format("MyUI v%s  |  %d FPS  |  %s  |  %s", tostring(library.Version), math.floor(fps), pingText, name)
	end

	local heartbeat = RunService.Heartbeat:Connect(function()
		frames = frames + 1

		local now = os.clock()
		if now - lastClock >= 1 then
			fps = frames / (now - lastClock)
			frames = 0
			lastClock = now
		end

		-- 主题变了就重新上色
		if lastTheme ~= library:GetTheme() then
			lastTheme = library:GetTheme()
			label.BackgroundColor3 = Theme.Panel
			label.BackgroundTransparency = Theme.PanelTransparency
			label.TextColor3 = Theme.Text
			stroke.Color = Theme.Border
		end

		-- 文字每 0.5 秒重建一次（里面要查 Ping，不能每帧都查）
		if now - lastTextUpdate >= 0.5 then
			lastTextUpdate = now
			label.Text = format()
		end
	end)

	local widget = {
		Gui = gui,
		Label = label,
		Alive = true,
	}

	function widget:SetText(text)
		config.Format = nil
		label.Text = tostring(text)
		config.Text = tostring(text)
	end

	function widget:Destroy()
		if not widget.Alive then
			return
		end
		widget.Alive = false
		heartbeat:Disconnect()
		conn1:Disconnect()
		conn2:Disconnect()
		conn3:Disconnect()
		gui:Destroy()
	end

	return widget
end

return Watermark
end

__M[6] = function() --[[ Components/Backdrop ]]
--!nocheck
--[[
    Backdrop · 窗口底板（A 风格：纯色 + 1px 描边 + 直角）
    返回 { Frame, Stroke }，方便主题热切换时改颜色。
]]

local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

return function(config)
	local frame = Creator.New("Frame", {
		Name = "Backdrop",
		Size = config.Size or UDim2.fromScale(1, 1),
		Position = config.Position,
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.BgTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = config.Parent,
	})

	Creator.Corner(frame, Tokens.Radius)
	local stroke = Creator.Stroke(frame, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	return { Frame = frame, Stroke = stroke }
end
end

__M[7] = function() --[[ Components/Card ]]
--!nocheck
--[[
    Card · 一行设置的壳
    ┌──────────────────────────────────────────────┐
    │ Enabled                              [开关]  │   ← 左边文字，右边 Slot
    └──────────────────────────────────────────────┘
]]

local Creator = __require(15)
local Device = __require(16)
local Motion = __require(18)
local Theme = __require(46)
local Tokens = __require(49)

return function(parent, config, registry, library, window)
	local padding = Device.Padding()

	local card = Creator.New("TextButton", {
		Size = UDim2.new(1, 0, 0, Device.RowHeight()),
		BackgroundColor3 = Theme.RowHover,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = parent,
	})

	local label = Creator.New("TextLabel", {
		Text = config.Text or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(padding, 0),
		Size = UDim2.new(1, -170, 1, 0),
		Parent = card,
	})

	local slot = Creator.New("Frame", {
		Name = "Slot",
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(1, -padding, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		Creator.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	if window then
		registry:Add(window:OnTheme(function()
			label.TextColor3 = Theme.Text
			label.TextTransparency = Theme.TextTransparency
			card.BackgroundColor3 = Theme.RowHover
		end))
	end

	return {
		Frame = card,
		Label = label,
		Slot = slot,
		Registry = registry,
		Library = library,
		Window = window,
		Config = config,
	}
end
end

__M[8] = function() --[[ Components/ContextMenu ]]
--!nocheck
--[[
    ContextMenu · 右键菜单（窗口内）
    目前用于输入框：复制 / 粘贴 / 清空
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(15)
local Env = __require(17)
local Motion = __require(18)
local Theme = __require(46)
local Tokens = __require(49)

local ROW_HEIGHT = 24
local WIDTH = 110

return function(window)
	local menu = Creator.New("Frame", {
		Name = "ContextMenu",
		Size = UDim2.fromOffset(WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		BorderSizePixel = 0,
		-- 挡住底下的 Card，避免右键菜单上点空处误触内容
		Active = true,
		Visible = false,
		ZIndex = 55,
		Parent = window.Root,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Creator.New("UIPadding", {
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
		}),
	})
	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = menu,
	})

	local context = { Menu = menu }

	local function close()
		menu.Visible = false
		for _, child in ipairs(menu:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
	end

	function context:Close()
		close()
	end

	function context:Open(screenPosition, items)
		close()

		local rootPosition = window.Root.AbsolutePosition
		local rootSize = window.Root.AbsoluteSize

		local x = math.clamp(screenPosition.X - rootPosition.X, 4, math.max(rootSize.X - WIDTH - 4, 4))
		local height = (#items) * ROW_HEIGHT + 8
		local y = screenPosition.Y - rootPosition.Y
		if y + height > rootSize.Y then
			y = rootSize.Y - height - 4
		end

		for index, item in ipairs(items) do
			local row = Creator.New("TextButton", {
				Text = item.Text or "…",
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				LayoutOrder = index,
				ZIndex = 56,
				Parent = menu,
			}, {
				Creator.New("UIPadding", { PaddingLeft = UDim.new(0, 8) }),
			})

			window._reg:Connect(row.MouseEnter, function()
				Motion.To(row, { BackgroundColor3 = Theme.RowHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
			end)
			window._reg:Connect(row.MouseLeave, function()
				Motion.To(row, { BackgroundTransparency = 1 }, Tokens.AnimFast)
			end)
			window._reg:Connect(row.MouseButton1Click, function()
				close()
				if type(item.Callback) == "function" then
					__require(21).Call(item.Callback)
				end
			end)
		end

		menu.Position = UDim2.fromOffset(math.floor(x), math.floor(math.max(4, y)))
		menu.Visible = true
	end

	menu.InputBegan:Connect(function()
		-- 点菜单本身不关闭（交给行的点击）
	end)

	window._reg:Connect(UserInputService.InputBegan, function(input)
		if not menu.Visible then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local position = input.Position
		local absolute = menu.AbsolutePosition
		local size = menu.AbsoluteSize
		local inside = position.X >= absolute.X
			and position.X <= absolute.X + size.X
			and position.Y >= absolute.Y
			and position.Y <= absolute.Y + size.Y
		if not inside then
			close()
		end
	end)

	window._reg:Add(window:OnTheme(function()
		menu.BackgroundColor3 = Theme.Panel
		stroke.Color = Theme.Border
		for _, child in ipairs(menu:GetChildren()) do
			if child:IsA("TextButton") then
				child.TextColor3 = Theme.Text
			end
		end
	end))

	-- 给输入框挂上右键菜单
	function context:AttachToTextBox(textBox)
		local internalClipboard = ""

		window._reg:Connect(textBox.InputBegan, function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton2 then
				return
			end

			context:Open(input.Position, {
				{
					Text = "复制",
					Callback = function()
						local setclipboard = Env.Global("setclipboard") or Env.Global("toclipboard")
						internalClipboard = textBox.Text or ""
						if type(setclipboard) == "function" then
							pcall(setclipboard, internalClipboard)
						end
					end,
				},
				{
					Text = "粘贴",
					Callback = function()
						local getclipboard = Env.Global("getclipboard")
						local text = internalClipboard
						if type(getclipboard) == "function" then
							local ok, value = pcall(getclipboard)
							if ok and type(value) == "string" and value ~= "" then
								text = value
							end
						end
						if text ~= "" then
							textBox.Text = text
						end
					end,
				},
				{
					Text = "清空",
					Callback = function()
						textBox.Text = ""
					end,
				},
			})
		end)
	end

	window.ContextMenu = context
	return context
end
end

__M[9] = function() --[[ Components/Dialog ]]
--!nocheck
--[[
    Dialog · 确认弹窗
    用法：
        Window:Dialog {
            Title = "卸载界面",
            Content = "确定要关闭吗？",
            Buttons = {
                { Title = "确定", Callback = fn },
                { Title = "取消" },
            },
        }
    带半透明遮罩（挡住后面的点击），Esc 关闭。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(15)
local Motion = __require(18)
local Theme = __require(46)
local Tokens = __require(49)

local Dialog = {}
Dialog.__index = Dialog

return function(window)
	local DialogHost = setmetatable({}, Dialog)

	local layer = Creator.New("Frame", {
		Name = "DialogLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
		ZIndex = 60,
		-- 挂在 ScreenGui 上而不是窗口 Root：
		-- 窗口收起时 Root 只剩标题栏高度，弹窗会被挤到标题栏那一小块区域里
		Parent = window.Gui,
	})

	local active = nil

	DialogHost.Layer = layer

	local function closeCurrent()
		if active then
			active:Close()
		end
	end

	function DialogHost:New(config)
		config = config or {}

		local dialog = {
			Closed = false,
			OnClosed = {},
		}

		local panel = Creator.New("Frame", {
			Name = "Dialog",
			Size = UDim2.fromOffset(320, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			ZIndex = 61,
			Parent = layer,
		}, {
			Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
			Creator.New("UIPadding", {
				PaddingTop = UDim.new(0, 12),
				PaddingBottom = UDim.new(0, 12),
				PaddingLeft = UDim.new(0, 14),
				PaddingRight = UDim.new(0, 14),
			}),
			Creator.New("UIListLayout", {
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Creator.New("UISizeConstraint", {
				MaxSize = Vector2.new(360, 600),
			}),
		})
		local stroke = Creator.New("UIStroke", {
			Thickness = Tokens.Border,
			Color = Theme.Border,
			Transparency = Theme.BorderTransparency,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = panel,
		})

		Creator.New("TextLabel", {
			Text = config.Title or "提示",
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSize,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 1,
			Parent = panel,
		})

		Creator.New("TextLabel", {
			Text = config.Content or "",
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = 2,
			Parent = panel,
		})

		local buttonRow = Creator.New("Frame", {
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundTransparency = 1,
			LayoutOrder = 3,
			Parent = panel,
		}, {
			Creator.New("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})

		function dialog:Open()
			layer.Visible = true
			active = dialog
			Motion.To(panel, { BackgroundTransparency = Theme.PanelTransparency }, 0.12)
		end

		function dialog:Close()
			if dialog.Closed then
				return
			end
			dialog.Closed = true
			layer.Visible = false
			if active == dialog then
				active = nil
			end
			panel:Destroy()
			for _, callback in ipairs(dialog.OnClosed) do
				pcall(callback)
			end
		end

		local buttons = config.Buttons or {
			{ Title = "确定" },
		}

		for index, buttonConfig in ipairs(buttons) do
			local button = Creator.New("TextButton", {
				Text = buttonConfig.Title or "按钮",
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Size = UDim2.fromOffset(96, 28),
				LayoutOrder = index,
				Parent = buttonRow,
			})
			Creator.Corner(button, Tokens.Radius)
			local buttonStroke = Creator.Stroke(button, Theme.Border, Theme.BorderTransparency)

			window._reg:Connect(button.MouseEnter, function()
				Motion.To(button, { BackgroundColor3 = Theme.ButtonHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
			end)
			window._reg:Connect(button.MouseLeave, function()
				Motion.To(button, {
					BackgroundColor3 = Theme.AccentDim,
					BackgroundTransparency = Theme.AccentDimTransparency,
				}, Tokens.AnimFast)
			end)
			window._reg:Connect(button.MouseButton1Click, function()
				local callback = buttonConfig.Callback
				dialog:Close()
				if type(callback) == "function" then
					__require(21).Call(callback)
				end
			end)

			window._reg:Add(window:OnTheme(function()
				button.TextColor3 = Theme.Text
				button.BackgroundColor3 = Theme.AccentDim
				button.BackgroundTransparency = Theme.AccentDimTransparency
				buttonStroke.Color = Theme.Border
			end))
		end

		window._reg:Add(window:OnTheme(function()
			panel.BackgroundColor3 = Theme.Panel
			panel.BackgroundTransparency = Theme.PanelTransparency
			stroke.Color = Theme.Border
		end))

		dialog:Open()

		if config.Yield then
			while not dialog.Closed do
				task.wait()
			end
		end

		return dialog
	end

	window._reg:Connect(UserInputService.InputBegan, function(input)
		if input.KeyCode == Enum.KeyCode.Escape and active then
			closeCurrent()
		end
	end)

	return DialogHost
end
end

__M[10] = function() --[[ Components/Search ]]
--!nocheck
--[[
    Search · 窗口内搜索视图

    显示方案：点击标题栏的放大镜 → 在窗口内部铺一层结果视图
    （覆盖侧栏和内容区，不悬浮、不越界），输入框在视图顶部。
    点结果 → 切 Tab + 滚动 + 高亮，然后自动关闭。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(15)
local Device = __require(16)
local Motion = __require(18)
local Theme = __require(46)
local Tokens = __require(49)

local ROW_HEIGHT = 26
local MAX_ROWS = 10

return function(window)
	if Device.IsMobile() then
		return nil
	end

	-- ===== 放大镜按钮（标题栏右侧）=====
	local magnifier = Creator.New("TextButton", {
		Name = "SearchButton",
		Text = "",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(30, Tokens.TitleHeight),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -38, 0, 0),
		ZIndex = 6,
		Parent = window.TitleBar,
	})

	-- 用两个基本图形拼放大镜，避免依赖图标资源
	local glass = Creator.New("Frame", {
		Name = "Glass",
		Size = UDim2.fromOffset(8, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, -1, 0.5, -1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
	glass.Parent = magnifier
	local glassStroke = Creator.New("UIStroke", {
		Thickness = 1.4,
		Color = Theme.TextMuted,
		Transparency = Theme.TextMutedTransparency,
		Parent = glass,
	})

	local handle = Creator.New("Frame", {
		Name = "Handle",
		Size = UDim2.fromOffset(1.6, 4),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 3, 0.5, 3),
		Rotation = -45,
		BackgroundColor3 = Theme.TextMuted,
		BackgroundTransparency = Theme.TextMutedTransparency,
		BorderSizePixel = 0,
		Parent = magnifier,
	})

	-- ===== 窗口内的结果视图 =====
	local view = Creator.New("Frame", {
		Name = "SearchView",
		Size = UDim2.new(1, 0, 1, -(Tokens.TitleHeight + 1)),
		Position = UDim2.fromOffset(0, Tokens.TitleHeight + 1),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 30,
		Parent = window.Root,
	})

	local inputBar = Creator.New("Frame", {
		Name = "InputBar",
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundTransparency = 1,
		ZIndex = 31,
		Parent = view,
	})

	-- 搜索栏做成一体：输入框 + 竖分割线 + 关闭，共用同一个底
	local searchField = Creator.New("Frame", {
		Name = "SearchField",
		Size = UDim2.new(1, -16, 0, 28),
		Position = UDim2.fromOffset(8, 5),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		ZIndex = 31,
		Parent = inputBar,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
	})
	local boxStroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = searchField,
	})

	local box = Creator.New("TextBox", {
		Name = "SearchBox",
		Size = UDim2.new(1, -58, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "搜索设置…（Esc 关闭）",
		PlaceholderColor3 = Theme.TextMuted,
		ClearTextOnFocus = false,
		Text = "",
		ZIndex = 32,
		Parent = searchField,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 2),
			PaddingRight = UDim.new(0, 2),
		}),
	})

	-- 竖分割线：把关闭按钮和输入区隔开
	local divider = Creator.New("Frame", {
		Name = "Divider",
		Size = UDim2.new(0, 1, 0, 16),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -48, 0.5, 0),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		ZIndex = 32,
		Parent = searchField,
	})

	local closeButton = Creator.New("TextButton", {
		Name = "CloseSearch",
		Text = "关闭",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 45, 1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		ZIndex = 32,
		Parent = searchField,
	})

	local list = Creator.New("ScrollingFrame", {
		Name = "Results",
		Size = UDim2.new(1, -12, 1, -46),
		Position = UDim2.fromOffset(6, 42),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = Tokens.Scrollbar,
		ScrollBarImageColor3 = Theme.Scrollbar,
		ScrollBarImageTransparency = Theme.ScrollbarTransparency,
		ZIndex = 31,
		Parent = view,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local rows = {}
	local results = {}
	local opened = false

	for index = 1, MAX_ROWS do
		local rowFrame = Creator.New("TextButton", {
			Name = "Result" .. index,
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
			BackgroundColor3 = Theme.Accent,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = index,
			Visible = false,
			ZIndex = 32,
			Parent = list,
		})

		local label = Creator.New("TextLabel", {
			Text = "",
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.new(1, -110, 1, 0),
			ZIndex = 33,
			Parent = rowFrame,
		})

		local path = Creator.New("TextLabel", {
			Text = "",
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(96, 14),
			ZIndex = 33,
			Parent = rowFrame,
		})

		local row = { Frame = rowFrame, Label = label, Path = path, Entry = nil }
		rows[index] = row

		window._reg:Connect(rowFrame.MouseEnter, function()
			Motion.To(rowFrame, { BackgroundColor3 = Theme.RowHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
			pcall(function()
				box:ReleaseFocus()
			end)
		end)
		window._reg:Connect(rowFrame.MouseLeave, function()
			Motion.To(rowFrame, { BackgroundTransparency = 1 }, Tokens.AnimFast)
		end)
		window._reg:Connect(rowFrame.MouseButton1Click, function()
			if opened and row.Entry then
				window.SearchUI:Reveal(row.Entry)
			end
		end)
	end

	local search = { Box = box, Panel = view, Rows = rows, Opened = false }

	local function paint()
		if #results == 0 then
			for index = 1, MAX_ROWS do
				local row = rows[index]
				if row then
					if index == 1 then
						row.Frame.Visible = true
						row.Frame.BackgroundTransparency = 1
						row.Label.Text = box.Text == "" and "输入关键词开始搜索" or "没有匹配项"
						row.Path.Text = ""
						row.Entry = nil
					else
						row.Frame.Visible = false
					end
				end
			end
			return
		end

		for index = 1, MAX_ROWS do
			local row = rows[index]
			local entry = results[index]
			if row then
				if entry then
					row.Frame.Visible = true
					row.Entry = entry
					row.Label.Text = entry.Text ~= "" and entry.Text or (entry.Section or "设置")
					row.Path.Text = entry.Path
				else
					row.Frame.Visible = false
					row.Entry = nil
				end
			end
		end
	end

	local function refresh()
		results = window:Search(box.Text or "")
		paint()
	end

	function search:Open()
		if window.Collapsed then
			window:SetCollapsed(false)
		end
		opened = true
		search.Opened = true
		view.Visible = true
		results = {}
		paint()
		pcall(function()
			box:CaptureFocus()
		end)
	end

	function search:Close()
		opened = false
		search.Opened = false
		view.Visible = false
		pcall(function()
			box:ReleaseFocus()
		end)
	end

	function search:Toggle()
		if opened then
			search:Close()
		else
			search:Open()
		end
	end

	function search:SetQuery(text)
		box.Text = tostring(text or "")
		if not opened then
			search:Open()
		end
		refresh()
	end

	function search:Reveal(entry)
		if entry == nil and type(self) == "table" and self.Frame then
			entry = self
		end
		if entry == nil then
			return
		end
		window:Reveal(entry)
		box.Text = ""
		search:Close()
	end

	-- ===== 事件 =====
	window._reg:Connect(magnifier.MouseButton1Click, function()
		search:Toggle()
	end)

	window._reg:Connect(closeButton.MouseButton1Click, function()
		search:Close()
	end)

	window._reg:Connect(closeButton.MouseEnter, function()
		closeButton.TextColor3 = Theme.Text
	end)

	window._reg:Connect(closeButton.MouseLeave, function()
		closeButton.TextColor3 = Theme.TextMuted
	end)

	window._reg:Connect(box:GetPropertyChangedSignal("Text"), function()
		if not opened then
			return
		end
		refresh()
	end)

	window._reg:Connect(UserInputService.InputBegan, function(input)
		if input.KeyCode == Enum.KeyCode.Escape and opened then
			search:Close()
			return
		end

		-- Ctrl+F 也能唤起（保留老习惯）
		if input.KeyCode == Enum.KeyCode.F and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
			search:Toggle()
		end
	end)

	-- ===== 主题 =====
	window._reg:Add(window:OnTheme(function()
		view.BackgroundColor3 = Theme.Bg
		searchField.BackgroundColor3 = Theme.AccentDim
		searchField.BackgroundTransparency = Theme.AccentDimTransparency
		box.TextColor3 = Theme.Text
		box.PlaceholderColor3 = Theme.TextMuted
		boxStroke.Color = Theme.Border
		divider.BackgroundColor3 = Theme.Separator
		divider.BackgroundTransparency = Theme.SeparatorTransparency
		closeButton.TextColor3 = Theme.TextMuted
		glassStroke.Color = Theme.TextMuted
		handle.BackgroundColor3 = Theme.TextMuted
		list.ScrollBarImageColor3 = Theme.Scrollbar
		for _, row in ipairs(rows) do
			row.Frame.BackgroundColor3 = Theme.Accent
			row.Label.TextColor3 = Theme.Text
			row.Path.TextColor3 = Theme.TextMuted
		end
	end))

	-- 标题栏收起时变成白色半透明，图标颜色要跟着变深
	function search:SetIconColor(color)
		glassStroke.Color = color
		handle.BackgroundColor3 = color
	end

	window.SearchUI = search
	window._searchBox = box

	return search
end
end

__M[11] = function() --[[ Components/Section ]]
--!nocheck
--[[
    Section · 分组（一个标题 + 一串 Card）
    用法：
        local sec = tab:Section("Aimbot")
        sec:Toggle{ Text = "Enabled" }
]]

local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

local Section = {}
Section.__index = Section

local sectionOrder = 0

function Section.new(tab, title, parent)
	local self = setmetatable({}, Section)
	sectionOrder = sectionOrder + 1
	self.Tab = tab
	self.Title = title

	self.Frame = Creator.New("Frame", {
		Name = "Section",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = sectionOrder,
		Parent = parent or tab.Container,
	})
	Creator.List(self.Frame, Tokens.Gap)

	if type(title) == "string" and #title > 0 then
		self.Header = Creator.New("TextLabel", {
			Text = title,
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.TextMuted,
			TextTransparency = Theme.TextMutedTransparency,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 1,
			Parent = self.Frame,
		})
	end

	self.Body = Creator.New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = self.Frame,
	})
	Creator.List(self.Body, Tokens.Gap)

	tab.Window._reg:Add(tab.Window:OnTheme(function()
		if self.Header then
			self.Header.TextColor3 = Theme.TextMuted
			self.Header.TextTransparency = Theme.TextMutedTransparency
		end
	end))

	return self
end

-- 把控件登记进窗口的搜索索引
function Section:_index(config, frame)
	local window = self.Tab.Window
	if not window or not window.RegisterSearchable or not frame then
		return
	end
	window:RegisterSearchable {
		Text = tostring(config.Text or config.Name or ""),
		Frame = frame,
		Tab = self.Tab,
		Section = (type(self.Title) == "string" and self.Title ~= "") and self.Title or nil,
	}
end

function Section:Card(config)
	local Card = __require(7)
	return Card(self.Body, config, self.Tab.Window._reg, self.Tab.Window.Library, self.Tab.Window)
end

function Section:Toggle(config)
	local card = self:Card(config)
	local element = __require(43)(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Slider(config)
	local card = self:Card(config)
	local element = __require(41)(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Dropdown(config)
	local card = self:Card(config)
	local element = __require(30)(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Input(config)
	local card = self:Card(config)
	local element = __require(33)(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Keybind(config)
	local card = self:Card(config)
	local element = __require(34)(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Colorpicker(config)
	local card = self:Card(config)
	local element = __require(27)(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Button(config)
	local button = __require(26)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, button.Frame)
	return button
end

function Section:Paragraph(config)
	local paragraph = __require(35)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, paragraph.Frame)
	return paragraph
end

function Section:Divider()
	return __require(28)(self.Body, self.Tab.Window, self.Tab.Window._reg)
end

-- 可折叠分组：行内下拉，展开后里面可以继续放控件
function Section:Group(config)
	config = config or {}

	local group = setmetatable({}, Section)
	group.Tab = self.Tab
	group.Title = tostring(config.Text or "分组")
	group.Expanded = config.Expanded == true

	group.Frame = Creator.New("Frame", {
		Name = "Group",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = self.Body,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, Tokens.Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	group.Header = Creator.New("TextButton", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1,
		Parent = group.Frame,
	})
	local headerStroke = Creator.Stroke(group.Header, Theme.Border, Theme.BorderTransparency)

	-- 三角图标：点一下展开，再点收起
	local arrow = Creator.New("TextLabel", {
		Name = "Arrow",
		Text = "▶",
		FontFace = Creator.Font(),
		TextSize = 11,
		TextColor3 = Theme.TextMuted,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.fromOffset(14, 28),
		Parent = group.Header,
	})

	local label = Creator.New("TextLabel", {
		Name = "Label",
		Text = group.Title,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(26, 0),
		Size = UDim2.new(1, -32, 1, 0),
		Parent = group.Header,
	})

	group.Body = Creator.New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = group.Frame,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, Tokens.Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
		}),
	})

	function group:SetExpanded(value)
		group.Expanded = value == true
		group.Body.Visible = group.Expanded
		arrow.Text = group.Expanded and "▼" or "▶"
	end

	-- 注意：不能叫 Toggle，会和"创建一个 Toggle 控件"的 Section:Toggle 撞名
	function group:ToggleExpanded()
		group:SetExpanded(not group.Expanded)
	end

	group.Tab.Window._reg:Connect(group.Header.MouseButton1Click, function()
		group:ToggleExpanded()
	end)

	group.Tab.Window._reg:Add(group.Tab.Window:OnTheme(function()
		group.Header.BackgroundColor3 = Theme.AccentDim
		group.Header.BackgroundTransparency = Theme.AccentDimTransparency
		headerStroke.Color = Theme.Border
		label.TextColor3 = Theme.Text
		arrow.TextColor3 = Theme.TextMuted
	end))

	group:SetExpanded(group.Expanded)
	return group
end

function Section:Image(config)
	local element = __require(31)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

function Section:Table(config)
	local element = __require(42)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

function Section:Tree(config)
	local element = __require(44)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

function Section:Plot(config)
	local element = __require(36)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

-- ===== v0.21 新增：Iris 移植进来的控件 =====

-- 数值拖动框：单击拖动 / 双击输入
function Section:Drag(config)
	local card = self:Card(config)
	local element = __require(29)(card, config)
	self:_index(config, card.Frame)
	return element
end

function Section:Vector2(config)
	local card = self:Card(config)
	local element = __require(45)(card, config, 2)
	self:_index(config, card.Frame)
	return element
end

function Section:Vector3(config)
	local card = self:Card(config)
	local element = __require(45)(card, config, 3)
	self:_index(config, card.Frame)
	return element
end

-- 单选（分段控件）
function Section:Radio(config)
	local card = self:Card(config)
	local element = __require(38)(card, config)
	self:_index(config, card.Frame)
	return element
end

-- 进度条（只读展示；传 Name 才进存档）
function Section:ProgressBar(config)
	config = config or {}
	local element = __require(37)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

-- 带标题的分隔线
function Section:SeparatorText(config)
	return __require(40)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
end

-- 紧凑按钮（小字号、20 高）
function Section:SmallButton(config)
	config = config or {}
	config.Small = true
	config.Height = tonumber(config.Height) or 20
	return __require(26)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
end

-- 图标按钮（图标在左，可选文字）
function Section:ImageButton(config)
	local element = __require(32)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

-- 可选行：单选列表 / 布尔选中
function Section:Selectable(config)
	config = config or {}
	local element = __require(39)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

-- 柱状图（Plot 的 Bars 模式）
function Section:Histogram(config)
	config = config or {}
	config.Bars = true
	local element = __require(36)(self.Body, config, self.Tab.Window._reg, self.Tab.Window)
	self:_index(config, element.Frame)
	return element
end

-- 缩进块：里面的控件整体右移（Iris 的 Indent）
function Section:Indent(amount)
	amount = tonumber(amount) or 10

	local group = setmetatable({}, Section)
	group.Tab = self.Tab
	group.Frame = Creator.New("Frame", {
		Name = "Indent",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = self.Body,
	})
	Creator.List(group.Frame, Tokens.Gap)

	group.Body = Creator.New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = group.Frame,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, amount),
		}),
	})
	Creator.List(group.Body, Tokens.Gap)

	return group
end

-- 同一行：把几个紧凑控件横着排（Iris 的 SameLine）
function Section:Row(config)
	config = config or {}

	local justify = tostring(config.Justify or "Left")
	local alignment = Enum.HorizontalAlignment[justify] or Enum.HorizontalAlignment.Left

	local row = setmetatable({}, Section)
	row.Tab = self.Tab
	row.Order = 0
	row.Frame = Creator.New("Frame", {
		Name = "Row",
		Size = UDim2.new(1, 0, 0, 26),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = self.Body,
	}, {
		Creator.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = alignment,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local function nextOrder()
		row.Order = row.Order + 1
		return row.Order
	end

	function row:Button(buttonConfig)
		buttonConfig = buttonConfig or {}
		buttonConfig.AutoSize = buttonConfig.AutoSize ~= false
		buttonConfig.Height = tonumber(buttonConfig.Height) or 26
		buttonConfig.LayoutOrder = nextOrder()
		return __require(26)(row.Frame, buttonConfig, row.Tab.Window._reg, row.Tab.Window)
	end

	function row:SmallButton(buttonConfig)
		buttonConfig = buttonConfig or {}
		buttonConfig.Small = true
		buttonConfig.AutoSize = buttonConfig.AutoSize ~= false
		buttonConfig.Height = tonumber(buttonConfig.Height) or 20
		buttonConfig.LayoutOrder = nextOrder()
		return __require(26)(row.Frame, buttonConfig, row.Tab.Window._reg, row.Tab.Window)
	end

	function row:ImageButton(buttonConfig)
		buttonConfig = buttonConfig or {}
		buttonConfig.Inline = buttonConfig.Inline ~= false
		buttonConfig.LayoutOrder = nextOrder()
		return __require(32)(row.Frame, buttonConfig, row.Tab.Window._reg, row.Tab.Window)
	end

	return row
end

return Section
end

__M[12] = function() --[[ Components/Tab ]]
--!nocheck
--[[
    Tab · 侧边栏标签页（竖排）
    按钮：占满侧栏宽度、左对齐、选中时左侧有一根强调色竖条
    容器：右侧内容区里的一个 Frame，只在选中时可见
]]

local Creator = __require(15)
local Motion = __require(18)
local Theme = __require(46)
local Tokens = __require(49)
local Section = __require(11)

local UserInputService = game:GetService("UserInputService")

local Tab = {}
Tab.__index = Tab

function Tab.new(window, config)
	local self = setmetatable({}, Tab)
	self.Window = window
	self.Name = config.Name or "Tab"
	self.Selected = false

	self.TabButton = Creator.New("TextButton", {
		Name = self.Name,
		Text = self.Name,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundColor3 = Theme.TabActive,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 30),
		Parent = window.TabBar,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 14),
			PaddingRight = UDim.new(0, 6),
		}),
	})

	-- 选中时靠背景色区分，不再画额外的竖条
	self.Container = Creator.New("Frame", {
		Name = self.Name .. "Content",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
		Parent = window.Content,
	})
	Creator.List(self.Container, Tokens.Gap)

	self._lazy = {}
	self._lazyBuilt = false

	-- 点击选择 + 拖拽排序（拖动超过 6px 才触发，避免误排序）
	local dragging = false
	local moved = false
	local startY = 0

	window._reg:Connect(self.TabButton.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			moved = false
			startY = input.Position.Y
		end
	end)

	window._reg:Connect(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		if math.abs(input.Position.Y - startY) > 6 then
			moved = true
		end
		if not moved then
			return
		end

		local count = 0
		for _, other in ipairs(window._tabs) do
			if other ~= self then
				local position = other.TabButton.AbsolutePosition
				local size = other.TabButton.AbsoluteSize
				if input.Position.Y > position.Y + size.Y / 2 then
					count = count + 1
				end
			end
		end

		window:MoveTab(self, count + 1)
	end)

	window._reg:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)

	window._reg:Connect(self.TabButton.MouseButton1Click, function()
		if moved then
			moved = false
			return
		end
		window:SelectTab(self)
	end)

	window._reg:Connect(self.TabButton.MouseEnter, function()
		if window.CurrentTab ~= self then
			Motion.To(self.TabButton, { BackgroundColor3 = Theme.TabHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
		end
	end)

	window._reg:Connect(self.TabButton.MouseLeave, function()
		if window.CurrentTab ~= self then
			Motion.To(self.TabButton, { BackgroundTransparency = 1 }, Tokens.AnimFast)
		end
	end)

	window._reg:Add(window:OnTheme(function()
		self:SetSelected(self.Selected, true)
	end))

	self:SetSelected(false)
	return self
end

function Tab:SetSelected(selected, force)
	if self.Selected == selected and not force then
		return
	end
	self.Selected = selected

	if selected then
		self:_buildLazy()
		self.TabButton.TextColor3 = Theme.Text
		self.TabButton.BackgroundColor3 = Theme.TabActive
		self.TabButton.BackgroundTransparency = Theme.TabActiveTransparency
		self.Container.Visible = true
	else
		self.TabButton.TextColor3 = Theme.TextMuted
		self.TabButton.BackgroundColor3 = Theme.TabActive
		self.TabButton.BackgroundTransparency = 1
		self.Container.Visible = false
	end
end

function Tab:Section(title)
	return Section.new(self, title)
end

-- 懒加载分组：第一次切到这个 Tab 时才创建里面的控件
-- 用法：tab:LazySection("Aimbot", function(sec) sec:Toggle{...} end)
function Tab:LazySection(title, builder)
	local record = {
		Title = title,
		Builder = builder,
		Built = false,
	}
	table.insert(self._lazy, record)
	return record
end

function Tab:_buildLazy()
	if self._lazyBuilt then
		return
	end
	self._lazyBuilt = true

	for _, record in ipairs(self._lazy) do
		if not record.Built then
			record.Built = true
			local section = Section.new(self, record.Title)
			if type(record.Builder) == "function" then
				__require(21).Call(record.Builder, section)
			end
		end
	end
end

function Tab:_flat()
	if not self._flatSection then
		self._flatSection = Section.new(self, nil)
	end
	return self._flatSection
end

function Tab:Toggle(config)
	return self:_flat():Toggle(config)
end

function Tab:Slider(config)
	return self:_flat():Slider(config)
end

function Tab:Dropdown(config)
	return self:_flat():Dropdown(config)
end

function Tab:Input(config)
	return self:_flat():Input(config)
end

function Tab:Keybind(config)
	return self:_flat():Keybind(config)
end

function Tab:Colorpicker(config)
	return self:_flat():Colorpicker(config)
end

function Tab:Button(config)
	return self:_flat():Button(config)
end

function Tab:Paragraph(config)
	return self:_flat():Paragraph(config)
end

function Tab:Divider()
	return self:_flat():Divider()
end

function Tab:Image(config)
	return self:_flat():Image(config)
end

function Tab:Table(config)
	return self:_flat():Table(config)
end

function Tab:Tree(config)
	return self:_flat():Tree(config)
end

function Tab:Plot(config)
	return self:_flat():Plot(config)
end

function Tab:Drag(config)
	return self:_flat():Drag(config)
end

function Tab:Vector2(config)
	return self:_flat():Vector2(config)
end

function Tab:Vector3(config)
	return self:_flat():Vector3(config)
end

function Tab:Radio(config)
	return self:_flat():Radio(config)
end

function Tab:ProgressBar(config)
	return self:_flat():ProgressBar(config)
end

function Tab:SeparatorText(config)
	return self:_flat():SeparatorText(config)
end

function Tab:SmallButton(config)
	return self:_flat():SmallButton(config)
end

function Tab:ImageButton(config)
	return self:_flat():ImageButton(config)
end

function Tab:Selectable(config)
	return self:_flat():Selectable(config)
end

function Tab:Histogram(config)
	return self:_flat():Histogram(config)
end

function Tab:Indent(amount)
	return self:_flat():Indent(amount)
end

function Tab:Row(config)
	return self:_flat():Row(config)
end

--[[
    设置菜单这种「一个下拉切几页」的布局：
        local pages = Tab:Pages { Text = "设置页面", Values = { "主题", "配置" } }
        pages["主题"]:Section("主题")      -- 每个页面就像一个 Tab，可以建 Section
        pages["配置"]:Section("配置")
]]
function Tab:Pages(config)
	config = config or {}
	local values = config.Values or {}

	local switcher = self:Dropdown {
		Text = config.Text or "页面",
		Values = values,
		Default = config.Default or values[1],
	}

	local pages = {}
	for _, name in ipairs(values) do
		local page = { Tab = self, Name = name, Window = self.Window }
		page.Frame = Creator.New("Frame", {
			Name = "Page_" .. tostring(name),
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Visible = false,
			Parent = self.Container,
		})
		Creator.List(page.Frame, Tokens.Gap)

		function page:Section(title)
			return Section.new(self.Tab, title, page.Frame)
		end

		pages[name] = page
	end

	local function show(selected)
		for name, page in pairs(pages) do
			page.Frame.Visible = (name == selected)
		end
	end

	switcher:OnChanged(show)
	show(switcher:GetValue() or config.Default or values[1])

	return pages, switcher
end

return Tab
end

__M[13] = function() --[[ Components/Toast ]]
--!nocheck
--[[
    Toast · 右上角的通知卡片
    - 独立 ScreenGui（窗口最小化/关闭也能用）
    - 淡入淡出、点击关闭、自动消失
    - 主题热切换时颜色跟着变

    不用 CanvasGroup：AutomaticSize 在 CanvasGroup 上不可靠，
    之前会导致卡片被撑成整屏高。这里用普通 Frame + 逐属性淡入。
]]

local Env = __require(17)
local Creator = __require(15)
local Motion = __require(18)
local Theme = __require(46)
local Tokens = __require(49)

local Toast = {}

local gui = nil
local holder = nil
local live = {}
local order = 0
local MAX_LIVE = 4
local CARD_WIDTH = 300

local function accentColor(kind)
	if kind == "error" then
		return Color3.fromRGB(255, 96, 96)
	end
	-- 正常 / 成功都用主题色，这样换主题时通知也跟着变
	return Theme.Accent
end

-- 测试环境没有 task 库，就直接执行
local function schedule(seconds, callback)
	if type(task) == "table" and type(task.delay) == "function" then
		task.delay(seconds, callback)
	else
		callback()
	end
end

local function ensure()
	if gui and gui.Parent then
		return
	end

	gui = Creator.New("ScreenGui", {
		Name = "MyUI_Toasts",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1000,
	})
	gui.Parent = Env.Container()

	holder = Creator.New("Frame", {
		Name = "Holder",
		Size = UDim2.new(0, CARD_WIDTH, 1, -32),
		Position = UDim2.new(1, -16, 0, 16),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}),
	})
end

function Toast.Push(config)
	ensure()

	config = config or {}
	order = order + 1

	local card = Creator.New("Frame", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = holder,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Creator.New("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 10),
		}),
	})

	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = card,
	})

	-- 顶部细线作为倒计时轨道：填充会逐渐耗尽。
	local progressTrack = Creator.New("Frame", {
		Name = "CountdownTrack",
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = Theme.Border,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = -1,
		Parent = card,
	})
	local accent = progressTrack
	local progressFill = Creator.New("Frame", {
		Name = "CountdownFill",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = accentColor(config.Type),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = progressTrack,
	})

	local header = Creator.New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = card,
	})
	local title = Creator.New("TextLabel", {
		Text = config.Title or "Notice",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -42, 1, 0),
		Parent = header,
	})

	local countdown = Creator.New("TextLabel", {
		Name = "Countdown",
		Text = "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Right,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -4),
		Size = UDim2.fromOffset(44, 14),
		Parent = card,
	})

	local content = Creator.New("TextLabel", {
		Text = config.Content or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -50, 0, 0),
		LayoutOrder = 2,
		Parent = card,
	})

	if content.Text == "" then
		content.Visible = false
	end

	local entry = {
		Card = card,
		Accent = progressTrack,
		Title = title,
		Content = content,
		Countdown = countdown,
		ProgressTrack = progressTrack,
		ProgressFill = progressFill,
		CountdownActive = false,
		Stroke = stroke,
		Kind = config.Type,
		Closed = false,
	}

	table.insert(live, entry)

	local function close()
		if entry.Closed then
			return
		end
		entry.Closed = true
		entry.CountdownActive = false

		-- 关键：立刻从 live 移除，不能等 0.2 秒后的销毁回调
		-- 否则「超过上限就关最旧的」那个 while 循环永远推进不了，会卡死整个游戏
		local index = table.find(live, entry)
		if index then
			table.remove(live, index)
		end

		Motion.To(card, { BackgroundTransparency = 1 }, 0.16)
		Motion.To(stroke, { Transparency = 1 }, 0.16)
		Motion.To(title, { TextTransparency = 1 }, 0.16)
		Motion.To(content, { TextTransparency = 1 }, 0.16)
		Motion.To(countdown, { TextTransparency = 1 }, 0.16)
		Motion.To(progressTrack, { BackgroundTransparency = 1 }, 0.16)
		Motion.To(progressFill, { BackgroundTransparency = 1 }, 0.16)

		schedule(0.2, function()
			if card and card.Parent then
				card:Destroy()
			end
		end)
	end

	entry.Close = close

	-- 超出上限就关掉最旧的（用 table.remove 保证每次循环一定有进展）
	while #live > MAX_LIVE do
		local oldest = table.remove(live, 1)
		if oldest and oldest.Close then
			oldest.Close()
		end
	end

	card.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			close()
		end
	end)

	local duration = config.Duration
	if duration == nil then
		duration = 4
	end

	-- 淡入
	Motion.To(card, { BackgroundTransparency = Theme.PanelTransparency }, 0.18)
	Motion.To(stroke, { Transparency = Theme.BorderTransparency }, 0.18)
	Motion.To(progressTrack, { BackgroundColor3 = accentColor(config.Type), BackgroundTransparency = Theme.BorderTransparency }, 0.18)
	Motion.To(title, { TextTransparency = 0 }, 0.18)
	Motion.To(content, { TextTransparency = Theme.TextMutedTransparency }, 0.18)
	if duration ~= 0 then
		Motion.To(countdown, { TextTransparency = Theme.TextMutedTransparency }, 0.18)
		Motion.To(progressFill, { BackgroundTransparency = 0 }, 0.18)
	else
		progressTrack.Visible = false
		countdown.Visible = false
	end

	-- 卡片高度由内容决定（强调条是固定 2px，不会再撑爆）
	schedule(0.06, function()
		if not (card and card.Parent) then
			return
		end
		if card.AbsoluteSize.Y > 260 then
			print(("[MyUI] 通知高度仍然异常（%d）"):format(math.floor(card.AbsoluteSize.Y)))
		end
	end)

	-- 兜底：万一还有别的循环把高度撑爆，夹到 200px 并截断
	schedule(0.2, function()
		if not card or not card.Parent then
			return
		end
		local height = card.AbsoluteSize.Y
		if height > 260 then
			card.AutomaticSize = Enum.AutomaticSize.None
			card.Size = UDim2.new(1, 0, 0, 200)
			content.TextTruncate = Enum.TextTruncate.AtEnd
			print(("[MyUI] 通知高度异常（%d），已夹到 200px"):format(math.floor(height)))
		end
	end)

	if duration and duration > 0 then
		entry.CountdownActive = true
		local startedAt = os.clock()
		local deadline = startedAt + duration
		countdown.Text = string.format("%.1fs", duration)
		progressFill.Size = UDim2.new(1, 0, 1, 0)
		Motion.To(progressFill, { Size = UDim2.new(0, 0, 1, 0) }, duration)
		local function updateCountdown()
			if entry.Closed or not entry.CountdownActive then
				return
			end
			local remaining = math.max(0, deadline - os.clock())
			countdown.Text = string.format("%.1fs", remaining)
			if remaining <= 0 then
				close()
				return
			end
			schedule(math.min(0.1, remaining), updateCountdown)
		end
		schedule(math.min(0.1, duration), updateCountdown)
	end

	return entry
end

function Toast.RefreshTheme()
	for _, entry in ipairs(live) do
		if entry.Card and entry.Card.Parent then
			entry.Card.BackgroundColor3 = Theme.Panel
			entry.Title.TextColor3 = Theme.Text
			entry.Content.TextColor3 = Theme.TextMuted
			entry.Countdown.TextColor3 = Theme.TextMuted
			entry.ProgressTrack.BackgroundColor3 = accentColor(entry.Kind)
			entry.ProgressFill.BackgroundColor3 = accentColor(entry.Kind)
			entry.Stroke.Color = Theme.Border
			entry.Accent.BackgroundColor3 = accentColor(entry.Kind)
		end
	end
end

function Toast.Count()
	return #live
end

function Toast.Destroy()
	for _, entry in ipairs(live) do
		if entry.Card and entry.Card.Parent then
			entry.Card:Destroy()
		end
	end
	table.clear(live)
	if gui then
		gui:Destroy()
		gui = nil
		holder = nil
	end
end

return Toast
end

__M[14] = function() --[[ Components/Window ]]
--!nocheck
--[[
    Window · 窗口主体
    结构：
      ScreenGui
        └ Root (Frame, 透明)
            ├ Backdrop   底板（颜色 + 描边）
            ├ TitleBar   标题栏（可拖动 / 聚焦变蓝 / × 关闭 / 手机端 − 隐藏）
            ├ TabBar     横向可滚动 Tab 栏
            ├ Content    ScrollingFrame（每个 Tab 一个容器）
            └ Overlay    浮层（下拉 / 取色器 / 搜索结果）
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(15)
local Device = __require(16)
local Env = __require(17)
local Motion = __require(18)
local Registry = __require(20)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)
local Backdrop = __require(6)
local Tab = __require(12)

local Window = {}
Window.__index = Window

local function centeredPosition(size, viewport)
	local x = math.max(0, math.floor((viewport.X - size.X.Offset) / 2))
	local y = math.max(0, math.floor((viewport.Y - size.Y.Offset) / 2))
	return UDim2.fromOffset(x, y)
end

function Window.new(config)
	local self = setmetatable({}, Window)
	self._reg = Registry.new()
	self._tabs = {}
	self._themeAppliers = {}
	self._searchIndex = {}
	self.Library = config.Library
	self.CurrentTab = nil
	self.Focused = false
	self.Minimized = false

	local size = config.Size or Device.DefaultWindowSize()
	local viewport = Device.Viewport()

	self.Gui = Creator.New("ScreenGui", {
		Name = config.Name or "MyUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = config.DisplayOrder or 100,
	})
	self.Gui.Parent = Env.Container()

	if config.Library and type(config.Library.RaiseWindow) == "function" then
		config.Library:RaiseWindow(self)
	end

	self.Root = Creator.New("Frame", {
		Name = "Root",
		Size = size,
		Position = config.Position or centeredPosition(size, viewport),
		BackgroundTransparency = 1,
		Visible = true,
		Parent = self.Gui,
	})

	local backdrop = Backdrop({
		Parent = self.Root,
		Size = UDim2.fromScale(1, 1),
	})
	self.Backdrop = backdrop.Frame
	self.BackdropStroke = backdrop.Stroke

	-- ===== 标题栏 =====
	self.TitleBar = Creator.New("Frame", {
		Name = "TitleBar",
		Size = UDim2.new(1, 0, 0, Tokens.TitleHeight),
		BackgroundColor3 = Theme.TitleBg,
		BackgroundTransparency = Theme.TitleBgTransparency,
		BorderSizePixel = 0,
		Parent = self.Root,
	})
	Creator.Corner(self.TitleBar, Tokens.Radius)

	self.Title = Creator.New("TextLabel", {
		Name = "Title",
		Text = config.Title or "MyUI",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(24, 0),
		Size = UDim2.new(1, -220, 1, 0),
		Parent = self.TitleBar,
	})

	-- 左上角收起/展开：收起后只留标题+搜索这一行
	self.Collapsed = false
	self.CollapseButton = Creator.New("TextButton", {
		Name = "Collapse",
		Text = "▼",
		FontFace = Creator.Font(),
		TextSize = 9,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(18, Tokens.TitleHeight),
		Position = UDim2.fromOffset(3, 0),
		Parent = self.TitleBar,
	})
	self._reg:Connect(self.CollapseButton.MouseButton1Click, function()
		self:ToggleCollapsed()
	end)

	self.CloseButton = Creator.New("TextButton", {
		Name = "Close",
		Text = "×",
		FontFace = Creator.Font(),
		TextSize = 20,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(30, Tokens.TitleHeight),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Parent = self.TitleBar,
	})

	self._reg:Connect(self.CloseButton.MouseEnter, function()
		Motion.Set(self.CloseButton, { TextColor3 = Theme.Text })
	end)
	self._reg:Connect(self.CloseButton.MouseLeave, function()
		Motion.Set(self.CloseButton, { TextColor3 = Theme.TextMuted })
	end)
	self._reg:Connect(self.CloseButton.MouseButton1Click, function()
		local window = self
		window:Dialog {
			Title = "关闭界面",
			Content = "确定要关闭这个界面吗？关闭后需要重新注入才能打开。",
			Buttons = {
				{
					Title = "确定",
					Callback = function()
						window:Destroy()
					end,
				},
				{ Title = "取消" },
			},
		}
	end)

	-- 标题栏文字描边：收起（透明）时白字配深色描边，保证在任何背景上都看得清
	self.TitleStroke = Creator.New("UIStroke", {
		Thickness = 1,
		Color = Color3.fromRGB(0, 0, 0),
		Transparency = 1,
		Parent = self.Title,
	})
	self.CollapseStroke = Creator.New("UIStroke", {
		Thickness = 1,
		Color = Color3.fromRGB(0, 0, 0),
		Transparency = 1,
		Parent = self.CollapseButton,
	})
	self.CloseStroke = Creator.New("UIStroke", {
		Thickness = 1,
		Color = Color3.fromRGB(0, 0, 0),
		Transparency = 1,
		Parent = self.CloseButton,
	})

	-- 手机端：没有键盘，给一个"−"用来隐藏
	if Device.IsMobile() then
		self.HideButton = Creator.New("TextButton", {
			Name = "Hide",
			Text = "−",
			FontFace = Creator.Font(),
			TextSize = 15,
			TextColor3 = Theme.TextMuted,
			TextTransparency = Theme.TextMutedTransparency,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(24, Tokens.TitleHeight),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -24, 0, 0),
			Parent = self.TitleBar,
		})
		self._reg:Connect(self.HideButton.MouseButton1Click, function()
			self:Minimize()
		end)
	end

	-- 标题栏底部分隔线
	self.Separator = Creator.New("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = self.TitleBar,
	})

	-- ===== 左侧竖排 Tab 栏 =====
	local tabWidth = tonumber(config.TabWidth) or 150
	self.TabWidth = tabWidth

	self.TabBar = Creator.New("ScrollingFrame", {
		Name = "TabBar",
		Size = UDim2.new(0, tabWidth, 1, -(Tokens.TitleHeight + 1)),
		Position = UDim2.fromOffset(0, Tokens.TitleHeight + 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 0,
		ScrollingEnabled = true,
		Parent = self.Root,
	}, {
		Creator.New("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}),
	})
	Creator.List(self.TabBar, 4)

	-- 侧栏与内容之间的分隔线
	self.TabBarLine = Creator.New("Frame", {
		Name = "TabBarLine",
		Size = UDim2.new(0, 1, 1, -(Tokens.TitleHeight + 1)),
		Position = UDim2.fromOffset(tabWidth, Tokens.TitleHeight + 1),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = self.Root,
	})

	-- ===== 内容区（在侧栏右侧）=====
	local contentLeft = tabWidth + 1
	local contentTop = Tokens.TitleHeight + 1
	self.Content = Creator.New("ScrollingFrame", {
		Name = "Content",
		Size = UDim2.new(1, -contentLeft, 1, -contentTop),
		Position = UDim2.fromOffset(contentLeft, contentTop),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = Tokens.Scrollbar,
		ScrollBarImageColor3 = Theme.Scrollbar,
		ScrollBarImageTransparency = Theme.ScrollbarTransparency,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = self.Root,
	})
	Creator.List(self.Content, Tokens.Gap)
	-- 内容滚到底时也避开右下角 L 形缩放把手，留出完整的操作间距。
	local contentPadding = Device.Padding()
	Creator.New("UIPadding", {
		PaddingTop = UDim.new(0, contentPadding),
		PaddingBottom = UDim.new(0, contentPadding + 22),
		PaddingLeft = UDim.new(0, contentPadding),
		PaddingRight = UDim.new(0, contentPadding + 18),
		Parent = self.Content,
	})

	-- ===== 浮层 =====
	self.Overlay = Creator.New("Frame", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		ZIndex = 20,
		Parent = self.Root,
	})

	self._activeDropdown = nil
	self._activeColorpicker = nil

	-- 弹窗与右键菜单（各自每窗口一份）
	self.DialogHost = __require(9)(self)
	self.ContextMenu = __require(8)(self)

	-- ===== 右下角缩放（一条 L 形细线，不挡内容）=====
	self.MinSize = Vector2.new(480, 320)

	self.ResizeHandle = Creator.New("TextButton", {
		Name = "ResizeHandle",
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(1, -14, 1, -14),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		ZIndex = 5,
		Parent = self.Root,
	})

	self.ResizeCornerH = Creator.New("Frame", {
		Size = UDim2.new(0, 8, 0, 1),
		Position = UDim2.new(1, -9, 1, -2),
		BackgroundColor3 = Theme.TextMuted,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = self.Root,
	})

	self.ResizeCornerV = Creator.New("Frame", {
		Size = UDim2.new(0, 1, 0, 8),
		Position = UDim2.new(1, -2, 1, -9),
		BackgroundColor3 = Theme.TextMuted,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = self.Root,
	})

	-- ===== 搜索（标题栏输入框 + 结果面板）=====
	self.SearchUI = __require(10)(self)

	-- ===== 手机端恢复按钮 =====
	if Device.IsMobile() then
		self.RestoreButton = Creator.New("TextButton", {
			Name = "Restore",
			Text = "UI",
			FontFace = Creator.Font(),
			TextSize = 12,
			TextColor3 = Theme.Text,
			BackgroundColor3 = Theme.TitleBg,
			BackgroundTransparency = Theme.TitleBgTransparency,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(44, 44),
			Position = UDim2.new(1, -60, 0.5, -22),
			Visible = false,
			Parent = self.Gui,
		})
		Creator.Corner(self.RestoreButton, Tokens.Radius)
		Creator.Stroke(self.RestoreButton, Theme.Border, Theme.BorderTransparency)
		self._reg:Connect(self.RestoreButton.MouseButton1Click, function()
			self:Minimize()
		end)
	end

	-- ===== 聚焦 =====
	self._reg:Connect(UserInputService.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local position = input.Position
		local absolute = self.Root.AbsolutePosition
		local absoluteSize = self.Root.AbsoluteSize
		local inside = position.X >= absolute.X
			and position.X <= absolute.X + absoluteSize.X
			and position.Y >= absolute.Y
			and position.Y <= absolute.Y + absoluteSize.Y
		self:SetFocused(inside)
	end)

	self:_enableDrag()
	self:_enableResize()
	self:_enableMinimizeKey(config.MinimizeKey or Enum.KeyCode.RightControl)

	-- ===== 主题重新应用 =====
	self:OnTheme(function()
		self.Backdrop.BackgroundColor3 = Theme.Bg
		self.Backdrop.BackgroundTransparency = Theme.BgTransparency
		self.BackdropStroke.Color = Theme.Border
		self.BackdropStroke.Transparency = Theme.BorderTransparency

		self.Title.TextColor3 = Theme.Text
		self.Title.TextTransparency = Theme.TextTransparency
		self.CloseButton.TextColor3 = Theme.TextMuted
		self.CollapseButton.TextColor3 = Theme.TextMuted
		self.Separator.BackgroundColor3 = Theme.Separator
		self.Separator.BackgroundTransparency = Theme.SeparatorTransparency

		self.Content.ScrollBarImageColor3 = Theme.Scrollbar
		self.Content.ScrollBarImageTransparency = Theme.ScrollbarTransparency

		if self.RestoreButton then
			self.RestoreButton.BackgroundColor3 = Theme.TitleBg
			self.RestoreButton.TextColor3 = Theme.Text
		end

		if self.ResizeCornerH then
			self.ResizeCornerH.BackgroundColor3 = Theme.TextMuted
			self.ResizeCornerV.BackgroundColor3 = Theme.TextMuted
		end

		if self.TabBarLine then
			self.TabBarLine.BackgroundColor3 = Theme.Separator
			self.TabBarLine.BackgroundTransparency = Theme.SeparatorTransparency
		end

		-- 标题栏：展开时用主题色；收起时是透明白体
		self:_applyTitleBarStyle()
	end)

	return self
end

function Window:OnTheme(applier)	table.insert(self._themeAppliers, applier)
	return function()
		local index = table.find(self._themeAppliers, applier)
		if index then
			table.remove(self._themeAppliers, index)
		end
	end
end

function Window:RefreshTheme()	if self.Destroyed then
		return
	end
	for _, applier in ipairs(self._themeAppliers) do
		Safe.Call(applier)
	end
end

-- 标题栏样式：展开 = 主题标题色；收起 = 透明白体
function Window:_applyTitleBarStyle()
	if self.Collapsed then
		-- 收起：标题栏完全透明（窗口底已隐藏），白字 + 深色描边保证可读
		self.TitleBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		self.TitleBar.BackgroundTransparency = 1
		self.Title.TextColor3 = Color3.fromRGB(255, 255, 255)
		self.Title.TextTransparency = 0
		self.CloseButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		self.CollapseButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		self.TitleStroke.Transparency = 0.35
		self.CloseStroke.Transparency = 0.35
		self.CollapseStroke.Transparency = 0.35
		if self.SearchUI and type(self.SearchUI.SetIconColor) == "function" then
			self.SearchUI:SetIconColor(Color3.fromRGB(255, 255, 255))
		end
	else
		self.TitleBar.BackgroundColor3 = Theme.TitleBg
		self.TitleBar.BackgroundTransparency = Theme.TitleBgTransparency
		self.Title.TextColor3 = Theme.Text
		self.Title.TextTransparency = Theme.TextTransparency
		self.CloseButton.TextColor3 = Theme.TextMuted
		self.CollapseButton.TextColor3 = Theme.TextMuted
		self.TitleStroke.Transparency = 1
		self.CloseStroke.Transparency = 1
		self.CollapseStroke.Transparency = 1
		if self.SearchUI and type(self.SearchUI.SetIconColor) == "function" then
			self.SearchUI:SetIconColor(Theme.TextMuted)
		end
	end
end

-- 收起 / 展开：只保留标题栏（搜索框那一行）
function Window:SetCollapsed(value, force)
	if self.Collapsed == value and not force then
		return
	end
	self.Collapsed = value

	if value then
		if self.SearchUI then
			self.SearchUI:Close()
		end
		self._expandedSize = self.Root.Size
		self.Root.Size = UDim2.fromOffset(self.Root.Size.X.Offset, Tokens.TitleHeight + 1)
		self.TabBar.Visible = false
		self.TabBarLine.Visible = false
		self.Content.Visible = false
		self.ResizeHandle.Visible = false
		self.ResizeCornerH.Visible = false
		self.ResizeCornerV.Visible = false
		self.CollapseButton.Text = "▶"
		-- 收起时把窗口底整体藏掉，只留透明标题栏 → 直接看到游戏画面
		self.Backdrop.Visible = false
	else
		self.Backdrop.Visible = true
		if self._expandedSize then
			self.Root.Size = self._expandedSize
		end
		self.TabBar.Visible = true
		self.TabBarLine.Visible = true
		self.Content.Visible = true
		self.ResizeHandle.Visible = true
		self.ResizeCornerH.Visible = true
		self.ResizeCornerV.Visible = true
		self.CollapseButton.Text = "▼"
	end

	-- 收起 = 透明白体，展开 = 主题标题色
	self:_applyTitleBarStyle()
end

function Window:ToggleCollapsed()
	self:SetCollapsed(not self.Collapsed)
end

function Window:SetFocused(focused, force)
	if self.Focused == focused and not force then
		return
	end
	self.Focused = focused
	if focused and self.Library and type(self.Library.RaiseWindow) == "function" then
		self.Library:RaiseWindow(self)
	end

	-- 标题栏始终跟随状态：展开用主题色，收起用透明白体
	self:_applyTitleBarStyle()
end

function Window:_enableDrag()
	local dragging = false
	local dragStart = nil
	local startPosition = nil

	self._reg:Connect(self.TitleBar.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			dragStart = input.Position
			startPosition = self.Root.Position
		end
	end)

	self._reg:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)

	self._reg:Connect(UserInputService.InputChanged, function(input)
		if not dragging or not dragStart or not startPosition then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local delta = input.Position - dragStart
		local viewport = Device.Viewport()
		local width = self.Root.AbsoluteSize.X

		local minX = math.min(-width + 80, viewport.X - width)
		local maxX = math.max(viewport.X - 80, 0)
		local x = math.clamp(startPosition.X.Offset + delta.X, minX, maxX)
		local y = math.clamp(startPosition.Y.Offset + delta.Y, 0, math.max(viewport.Y - Tokens.TitleHeight, 0))

		self.Root.Position = UDim2.fromOffset(x, y)
	end)
end

function Window:_enableResize()
	local resizing = false
	local startSize = nil
	local startPosition = nil

	self._reg:Connect(self.ResizeHandle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			resizing = true
			startSize = self.Root.Size
			startPosition = input.Position
		end
	end)

	self._reg:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			resizing = false
		end
	end)

	self._reg:Connect(UserInputService.InputChanged, function(input)
		if not resizing or not startSize or not startPosition then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local delta = input.Position - startPosition
		local viewport = Device.Viewport()

		local width = math.clamp(
			startSize.X.Offset + delta.X,
			self.MinSize.X,
			math.max(viewport.X - 20, self.MinSize.X)
		)
		local height = math.clamp(
			startSize.Y.Offset + delta.Y,
			self.MinSize.Y,
			math.max(viewport.Y - 20, self.MinSize.Y)
		)

		self.Root.Size = UDim2.fromOffset(math.floor(width), math.floor(height))
	end)
end

-- 位置/尺寸（存档用）
function Window:GetGeometry()
	return {
		X = math.floor(self.Root.Position.X.Offset),
		Y = math.floor(self.Root.Position.Y.Offset),
		Width = math.floor(self.Root.Size.X.Offset),
		Height = math.floor(self.Root.Size.Y.Offset),
	}
end

function Window:SetGeometry(geometry)
	if type(geometry) ~= "table" then
		return false
	end
	local viewport = Device.Viewport()

	local width = math.clamp(tonumber(geometry.Width) or 640, self.MinSize.X, math.max(viewport.X - 20, self.MinSize.X))
	local height = math.clamp(tonumber(geometry.Height) or 460, self.MinSize.Y, math.max(viewport.Y - 20, self.MinSize.Y))
	local x = tonumber(geometry.X) or 0
	local y = tonumber(geometry.Y) or 0

	self.Root.Size = UDim2.fromOffset(math.floor(width), math.floor(height))
	self.Root.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	return true
end

function Window:_enableMinimizeKey(key)
	if not key or Device.IsMobile() then
		return
	end
	self._reg:Connect(UserInputService.InputBegan, function(input)
		if input.KeyCode ~= key then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end
		self:Minimize()
	end)
end

function Window:Dialog(config)
	return self.DialogHost:New(config)
end

-- 拖拽排序：把某个 Tab 移到指定位置
function Window:MoveTab(tab, targetIndex)
	local index = table.find(self._tabs, tab)
	if not index then
		return false
	end

	targetIndex = math.clamp(targetIndex, 1, #self._tabs)
	if index == targetIndex then
		return false
	end

	table.remove(self._tabs, index)
	table.insert(self._tabs, targetIndex, tab)

	for order, item in ipairs(self._tabs) do
		item.TabButton.LayoutOrder = order
	end
	return true
end

function Window:Tab(config)
	local tab = Tab.new(self, config or {})
	self._tabs[#self._tabs + 1] = tab
	if not self.CurrentTab then
		self:SelectTab(tab)
	end
	return tab
end

-- ===== 搜索索引 =====
-- 每个控件创建时登记一次：文字 + 所在 Tab/Section + 用于跳转的 Frame
function Window:RegisterSearchable(entry)
	if not entry or not entry.Frame then
		return nil
	end

	local tabName = entry.Tab and entry.Tab.Name or ""
	local section = entry.Section or ""

	entry.Path = section ~= "" and (tabName .. " › " .. section) or tabName
	entry.Query = string.lower(table.concat({ tostring(entry.Text or ""), section, tabName }, " "))

	table.insert(self._searchIndex, entry)
	return entry
end

function Window:Search(query)
	local text = string.lower(tostring(query or ""))
	local out = {}
	if text == "" then
		return out
	end

	for _, entry in ipairs(self._searchIndex) do
		if entry.Frame and entry.Frame.Parent and string.find(entry.Query, text, 1, true) then
			out[#out + 1] = entry
		end
	end

	-- 前缀匹配优先，然后按文字排序
	table.sort(out, function(left, right)
		local leftPrefix = string.sub(left.Query, 1, #text) == text
		local rightPrefix = string.sub(right.Query, 1, #text) == text
		if leftPrefix ~= rightPrefix then
			return leftPrefix
		end
		return tostring(left.Text) < tostring(right.Text)
	end)

	local limited = {}
	for index = 1, math.min(#out, 24) do
		limited[index] = out[index]
	end
	return limited
end

-- 跳到某个控件：切 Tab → 反复校正滚动直到它真的可见 → 高亮
-- 不再用「绝对滚动量」，因为画布尺寸/布局都可能是晚一帧才更新，算出来会偏
function Window:Reveal(entry)
	if not entry or not entry.Frame then
		print("[MyUI][search] 跳转失败：没有目标控件")
		return false
	end
	if not entry.Frame.Parent then
		print("[MyUI][search] 跳转失败：目标控件已被销毁")
		return false
	end

	self:SelectTab(entry.Tab)

	local function ensureVisible()
		local content = self.Content
		if content.AbsoluteSize.Y <= 0 then
			return false
		end

		local moved = false
		for _ = 1, 6 do
			local frame = entry.Frame
			if not frame or not frame.Parent then
				return false
			end

			local viewTop = content.AbsolutePosition.Y
			local viewBottom = viewTop + content.AbsoluteSize.Y
			local frameTop = frame.AbsolutePosition.Y
			local frameBottom = frameTop + frame.AbsoluteSize.Y

			if frameTop < viewTop + 8 then
				content.CanvasPosition = content.CanvasPosition - Vector2.new(0, (viewTop + 8) - frameTop)
				moved = true
			elseif frameBottom > viewBottom - 8 then
				content.CanvasPosition = content.CanvasPosition + Vector2.new(0, frameBottom - (viewBottom - 8))
				moved = true
			else
				return true
			end
		end

		return moved
	end

	local function highlight()
		local frame = entry.Frame
		if not frame or not frame.Parent then
			return
		end

		local stroke = Creator.New("UIStroke", {
			Name = "SearchHighlight",
			Thickness = 2,
			Color = Theme.Accent,
			Transparency = 0,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = frame,
		})

		Motion.To(stroke, { Transparency = 1 }, 1.2)

		if type(task) == "table" and type(task.delay) == "function" then
			task.delay(1.3, function()
				if stroke and stroke.Parent then
					stroke:Destroy()
				end
			end)
		else
			stroke:Destroy()
		end
	end

	local function run()
		ensureVisible()
		print(("[MyUI][search] 跳转 → %s  (%s)"):format(tostring(entry.Text), tostring(entry.Path)))
		highlight()

		if self.Library and type(self.Library.Notify) == "function" then
			pcall(function()
				self.Library:Notify {
					Title = "已跳转",
					Content = tostring(entry.Text) .. (entry.Path ~= "" and ("  ·  " .. entry.Path) or ""),
					Duration = 2,
				}
			end)
		end
	end

	-- 切 Tab 后要等一帧布局，然后每帧再校正几次（画布尺寸可能延迟）
	if type(task) == "table" and type(task.spawn) == "function" then
		task.spawn(function()
			task.wait()
			run()

			for _ = 1, 3 do
				task.wait()
				ensureVisible()
			end
		end)
	else
		run()
	end

	return true
end

function Window:SelectTab(tab)
	if self.CurrentTab == tab then
		return
	end
	if self._activeDropdown then
		self._activeDropdown:Close()
	end
	if self._activeColorpicker then
		self._activeColorpicker:Close()
	end
	if self.CurrentTab then
		self.CurrentTab:SetSelected(false)
	end
	self.CurrentTab = tab
	tab:SetSelected(true)
end

function Window:Minimize()
	self.Minimized = not self.Minimized
	self.Root.Visible = not self.Minimized
	if self.RestoreButton then
		self.RestoreButton.Visible = self.Minimized
	end
	if self.Minimized and not self._hintShown and not Device.IsMobile() then
		self._hintShown = true
		print("[MyUI] 窗口已隐藏，再按一次最小化键可恢复")
	end
	return self.Minimized
end

function Window:Destroy()
	self._reg:Destroy()
	table.clear(self._themeAppliers)
	if self.Gui then
		self.Gui:Destroy()
	end
	if self.Library and self.Library.Windows then
		local index = table.find(self.Library.Windows, self)
		if index then
			table.remove(self.Library.Windows, index)
		end
	end
	self.Destroyed = true
end

return Window
end

__M[15] = function() --[[ Core/Creator ]]
--!nocheck
--[[
    Creator · 实例工厂
    和 Fluent 的 Creator.New 同一个思路，但去掉了"主题注册表"：
    颜色在创建时就定好，不做全局重刷（那一套是它卡顿的根源）。
]]

local Tokens = __require(49)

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
		BackgroundColor3 = __require(46).Separator,
		BackgroundTransparency = __require(46).SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	})
end

return Creator
end

__M[16] = function() --[[ Core/Device ]]
--!nocheck
--[[
    Device · 设备与尺寸适配
    手机上没有键盘：行更高、内边距更大、Tab 栏可横向滚动，
    并且提供一个悬浮按钮用于最小化/恢复。
]]

local UserInputService = game:GetService("UserInputService")
local Tokens = __require(49)

local Device = {}

function Device.IsMobile()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Device.IsTouch()
	return UserInputService.TouchEnabled
end

function Device.Viewport()
	local camera = workspace.CurrentCamera
	if camera then
		return camera.ViewportSize
	end
	return Vector2.new(1280, 720)
end

-- 行高：手机上加到 38，保证手指点得到（>= 44 的触控惯例，整行更宽容）
function Device.RowHeight()
	if Device.IsMobile() then
		return Tokens.RowHeightMobile
	end
	return Tokens.RowHeight
end

function Device.Padding()
	if Device.IsMobile() then
		return Tokens.PaddingMobile
	end
	return Tokens.Padding
end

-- 默认窗口尺寸：桌面上用固定值，手机上按屏幕比例收缩
function Device.DefaultWindowSize(baseSize)
	local viewport = Device.Viewport()
	if not Device.IsMobile() then
		return baseSize or UDim2.fromOffset(640, 460)
	end
	local width = math.clamp(math.floor(viewport.X * 0.86), 280, 900)
	local height = math.clamp(math.floor(viewport.Y * 0.7), 260, 900)
	return UDim2.fromOffset(width, height)
end

return Device
end

__M[17] = function() --[[ Core/Env ]]
--!nocheck
--[[
    Env · 执行器能力探测（整个库里唯一允许出现 gethui 的地方）
    体检结果已知：Potassium 有 gethui / cloneref / writefile / getcustomasset
    但别的执行器可能没有，所以这里全部做降级。
]]

local Players = game:GetService("Players")

local Env = {}

-- 按名字从执行器全局环境取函数
-- 顺序：getgenv()（执行器标准）→ _G → getfenv(0)/getfenv(1)
-- 很多执行器的 writefile/readfile/listfiles 只在 getgenv() 里，_G 是 Roblox 的共享表，取不到。
local ALIASES = {
	writefile = { "writefile", "write_file" },
	readfile = { "readfile", "read_file" },
	isfile = { "isfile", "file_exists", "is_file" },
	isfolder = { "isfolder", "folder_exists", "is_folder" },
	makefolder = { "makefolder", "make_folder", "create_folder" },
	listfiles = { "listfiles", "list_files" },
	delfile = { "delfile", "deletefile", "delete_file" },
}

local function lookupIn(env, name)
	if env == nil or (type(env) ~= "table" and type(env) ~= "userdata") then
		return nil
	end
	local ok, value = pcall(function()
		return env[name]
	end)
	if ok then
		return value
	end
	return nil
end

function Env.Global(name)
	local names = ALIASES[name] or { name }
	local value

	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok then
			for _, candidate in ipairs(names) do
				value = lookupIn(env, candidate)
				if value ~= nil then
					break
				end
			end
		end
	end

	if value == nil then
		for _, candidate in ipairs(names) do
			local ok, v = pcall(function()
				return _G[candidate]
			end)
			if ok and v ~= nil then
				value = v
				break
			end
		end
	end

	if value == nil and type(getfenv) == "function" then
		for level = 0, 1 do
			local ok, env = pcall(getfenv, level)
			if ok and env ~= nil then
				for _, candidate in ipairs(names) do
					local v = lookupIn(env, candidate)
					if v ~= nil then
						value = v
						break
					end
				end
				if value ~= nil then
					break
				end
			end
		end
	end

	return value
end

-- UI 容器：gethui 优先，否则 PlayerGui
function Env.Container()
	local gethui = Env.Global("gethui")
	if type(gethui) == "function" then
		local ok, ui = pcall(gethui)
		if ok and ui then
			return ui
		end
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- 服务引用去混淆（没有就原样返回）
function Env.Service(name)
	local service = game:GetService(name)
	local cloneref = Env.Global("cloneref") or Env.Global("clonereference")
	if type(cloneref) == "function" then
		local ok, ref = pcall(cloneref, service)
		if ok and ref then
			return ref
		end
	end
	return service
end

return Env
end

__M[18] = function() --[[ Core/Motion ]]
--!nocheck
--[[
    Motion · 动效（v0.1 先用 TweenService，够用且零依赖）
    所有时长都来自 Tokens，保证全库手感一致。
    以后要换 ripple/spr，只改这一个文件。
]]

local TweenService = game:GetService("TweenService")
local Tokens = __require(49)

local Motion = {}

local function info(time)
	return TweenInfo.new(time or Tokens.Anim, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

function Motion.To(object, properties, time)
	local tween = TweenService:Create(object, info(time), properties)
	tween:Play()
	return tween
end

function Motion.Set(object, properties)
	for key, value in pairs(properties) do
		pcall(function()
			object[key] = value
		end)
	end
end

return Motion
end

__M[19] = function() --[[ Core/NumberField ]]
--!nocheck
--[[
    NumberField · 数值小方框（Drag / Vector 共用）

    交互借自 Iris：
      单击左右拖动改值，Shift ×10、Alt ×0.1
      双击 或 Ctrl+单击 → 变成输入框，回车/失焦提交

    它只负责「一个数字的显示与编辑」，值真正存在 State 里，
    由调用方通过 Get / OnChange / Normalize 三个回调接起来。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

local DOUBLE_CLICK_TIME = 0.32
local DOUBLE_CLICK_DIST = 6
local DRAG_THRESHOLD = 3

local NumberField = {}

local function keyDown(code)
	local ok, down = pcall(function()
		return UserInputService:IsKeyDown(code)
	end)
	return ok and down
end

local function mouseHeld()
	local ok, held = pcall(function()
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	end)
	return ok and held
end

function NumberField.new(config)
	local registry = config.Registry
	local height = tonumber(config.Height) or 20
	local width = tonumber(config.Width) or 58

	-- 显示小数位：优先 Rounding，否则由 Increment 推（0.1 → 1 位）
	local rounding = tonumber(config.Rounding)
	if rounding == nil then
		rounding = 0
		local step = tonumber(config.Increment) or 1
		while step > 0 and step < 1 and rounding < 4 do
			step = step * 10
			rounding = rounding + 1
		end
	end

	local function format(value)
		local multiplier = 10 ^ rounding
		return tostring(math.floor((tonumber(value) or 0) * multiplier + 0.5) / multiplier)
	end

	local frame = Creator.New("TextButton", {
		Name = "NumberField",
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = config.LayoutOrder or 1,
		Parent = config.Parent,
	})
	Creator.Corner(frame, Tokens.Radius)
	local stroke = Creator.Stroke(frame, Theme.Border, Theme.BorderTransparency)

	local label = Creator.New("TextLabel", {
		Name = "Value",
		Text = "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 1, 0),
		Parent = frame,
	})

	local box = Creator.New("TextBox", {
		Name = "Edit",
		Text = "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		Visible = false,
		ZIndex = 2,
		Size = UDim2.fromScale(1, 1),
		Parent = frame,
	})

	local field = { Frame = frame, Label = label, Box = box }

	local dragging = false
	local moved = false
	local editing = false
	local pressX = 0
	local pressValue = 0
	local lastPressTime = 0
	local lastPressX, lastPressY = 0, 0

	local function normalize(value)
		if config.Normalize then
			return config.Normalize(value)
		end
		value = tonumber(value) or 0
		if config.Increment and config.Increment > 0 then
			value = math.floor(value / config.Increment + 0.5) * config.Increment
		end
		if config.Min then
			value = math.max(value, config.Min)
		end
		if config.Max then
			value = math.min(value, config.Max)
		end
		return value
	end

	local function current()
		if type(config.Get) ~= "function" then
			return 0
		end
		return tonumber(config.Get()) or 0
	end

	function field:SetDisplay(value)
		if box.Visible then
			return
		end
		local text = format(value)
		if config.Prefix then
			text = config.Prefix .. " " .. text
		end
		label.Text = text
	end

	function field:BeginEdit()
		if editing then
			return
		end
		editing = true
		dragging = false
		box.Text = tostring(current())
		box.Visible = true
		label.Visible = false
		box:CaptureFocus()
	end

	function field:EndEdit(commit)
		if not editing then
			return
		end
		editing = false
		local typed = tonumber(box.Text)
		box.Visible = false
		label.Visible = true
		if commit and typed ~= nil then
			config.OnChange(normalize(typed))
		else
			field:SetDisplay(current())
		end
	end

	function field:ApplyTheme()
		frame.BackgroundColor3 = Theme.AccentDim
		stroke.Color = Theme.Border
		label.TextColor3 = Theme.Text
		box.TextColor3 = Theme.Text
		box.BackgroundColor3 = Theme.Panel
		field:SetDisplay(current())
	end

	function field:Destroy()
		frame:Destroy()
	end

	-- ===== 拖动 / 双击 =====
	registry:Connect(frame.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		if editing then
			return
		end

		local now = os.clock()
		local px, py = input.Position.X, input.Position.Y
		local dx = px - lastPressX
		local dy = py - lastPressY
		local isDouble = (now - lastPressTime) <= DOUBLE_CLICK_TIME
			and (dx * dx + dy * dy) <= DOUBLE_CLICK_DIST * DOUBLE_CLICK_DIST

		if isDouble or keyDown(Enum.KeyCode.LeftControl) or keyDown(Enum.KeyCode.RightControl) then
			lastPressTime = 0
			field:BeginEdit()
			return
		end

		lastPressTime = now
		lastPressX, lastPressY = px, py
		dragging = true
		moved = false
		pressX = px
		pressValue = current()
	end)

	registry:Connect(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		-- 自愈：松手了却没收到 InputEnded（切窗口 / 弹系统菜单）
		if input.UserInputType == Enum.UserInputType.MouseMovement and not mouseHeld() then
			dragging = false
			return
		end

		local delta = input.Position.X - pressX
		if not moved then
			if math.abs(delta) < DRAG_THRESHOLD then
				return
			end
			moved = true
		end

		local step = tonumber(config.Increment) or 1
		if keyDown(Enum.KeyCode.LeftShift) or keyDown(Enum.KeyCode.RightShift) then
			step = step * 10
		elseif keyDown(Enum.KeyCode.LeftAlt) or keyDown(Enum.KeyCode.RightAlt) then
			step = step * 0.1
		end

		config.OnChange(normalize(pressValue + delta * step))
	end)

	local function stopDrag()
		dragging = false
	end

	registry:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			stopDrag()
		end
	end)
	registry:Connect(UserInputService.WindowFocusReleased, stopDrag)

	registry:Connect(box.FocusLost, function()
		if not editing then
			return
		end
		field:EndEdit(true)
	end)

	field:SetDisplay(current())
	return field
end

return NumberField
end

__M[20] = function() --[[ Core/Registry ]]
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
end

__M[21] = function() --[[ Core/Safe ]]
--!nocheck
--[[
    Safe · 回调保护
    用户 Callback 报错时：不崩 UI、弹一条通知、控制台打一行干净的错误。
    完整 traceback 只在 Safe.Debug = true 时打印（默认关闭，避免刷屏）。
]]

local Safe = {}

Safe.LastError = nil
Safe.Debug = false

local function report(message)
	if type(warn) == "function" then
		warn(message)
	else
		print(message)
	end
end

-- "路径:175: 错误信息" → "错误信息"
local function cleanMessage(message)
	local text = tostring(message or "")
	local firstLine = string.match(text, "([^\n]+)") or text
	local stripped = string.match(firstLine, "^.-:%d+:%s*(.+)$")
	return stripped or firstLine
end

function Safe.Call(callback, ...)
	if type(callback) ~= "function" then
		return false
	end

	local ok, result = xpcall(callback, function(err)
		return debug.traceback(tostring(err), 2)
	end, ...)

	if not ok then
		Safe.LastError = tostring(result)

		-- 控制台只打一行，去掉内部包装帧，避免看起来像"库自己崩了"
		report("[MyUI] 回调报错: " .. cleanMessage(result))

		if Safe.Debug then
			report(tostring(result))
		end

		if Safe.OnError then
			pcall(Safe.OnError, cleanMessage(result))
		end
	end

	return ok, result
end

return Safe
end

__M[22] = function() --[[ Core/Serializer ]]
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
end

__M[23] = function() --[[ Core/State ]]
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

local Safe = __require(21)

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
end

__M[24] = function() --[[ Core/ThemeFactory ]]
--!nocheck
--[[
    ThemeFactory · 一个颜色 → 一整套配色（全不透明）

    模式（mode）：
      "Dark"   深色底（黑色系 + 主题色）
      "Light"  浅色底（白色系 + 主题色）
      nil      按颜色亮度自动判断（兼容旧调用）

    选一个「主题色」，自动推导：
      · 深色底、浅色底
      · 强调色、标题栏、Tab、边框、分隔线
    所有颜色都是实色（*Transparency = 0），半透明效果用"预先混色"实现，
    这样拖动/移动窗口时不会透出后面的内容。
]]

local ThemeFactory = {}

local function clamp(value, min, max)
	return math.max(min, math.min(max, value))
end

local function mix(a, b, t)
	return Color3.new(
		a.R + (b.R - a.R) * t,
		a.G + (b.G - a.G) * t,
		a.B + (b.B - a.B) * t
	)
end

function ThemeFactory.Build(baseColor, mode)
	local h, s, v = baseColor:ToHSV()

	-- 接近灰白的颜色没有有意义的色相，默认用蓝色，避免变成"红色系白主题"
	local hue = (s < 0.05) and 0.58 or h
	local saturation = clamp(s, 0.12, 1)

	local r, g, b = baseColor.R, baseColor.G, baseColor.B
	local luminance = 0.299 * r + 0.587 * g + 0.114 * b

	-- 关键：传了 mode 就以 mode 为准。
	-- 玩家选的是"浅色模式"，那主题色再怎么暗，也应该是"白底 + 这个颜色"，
	-- 而不是被亮度判断翻成黑底。
	local light
	if mode == "Light" then
		light = true
	elseif mode == "Dark" then
		light = false
	else
		light = luminance > 0.62
	end

	local function shade(value, saturationScale)
		return Color3.fromHSV(hue, clamp(saturation * (saturationScale or 0.3), 0, 1), clamp(value, 0, 1))
	end

	local white = Color3.fromRGB(255, 255, 255)
	local black = Color3.fromRGB(0, 0, 0)

	if light then
		-- ===== 浅色模式 =====
		local bg = mix(white, shade(0.9, 0.4), 0.03)
		local accent = Color3.fromHSV(hue, clamp(saturation, 0.45, 1), clamp(v * 0.8, 0.45, 0.9))
		local text = Color3.fromRGB(22, 23, 26)
		local muted = Color3.fromRGB(112, 114, 122)

		return {
			Bg = bg,
			BgTransparency = 0,
			Border = mix(bg, black, 0.24),
			BorderTransparency = 0,

			TitleBg = mix(bg, accent, 0.06),
			TitleBgTransparency = 0,
			TitleBgActive = mix(bg, accent, 0.14),
			TitleBgActiveTransparency = 0,

			Panel = bg,
			PanelTransparency = 0,

			Text = text,
			TextTransparency = 0,
			TextMuted = muted,
			TextMutedTransparency = 0,

			Accent = accent,
			AccentTransparency = 0,
			AccentDim = mix(bg, accent, 0.20),
			AccentDimTransparency = 0,

			RowHover = mix(bg, accent, 0.10),
			RowHoverTransparency = 0,
			RowPress = mix(bg, accent, 0.22),
			RowPressTransparency = 0,
			RowSelectedTransparency = 0,

			ButtonHover = mix(bg, accent, 0.45),
			TabHover = mix(bg, accent, 0.20),
			Tab = mix(bg, accent, 0.10),
			TabTransparency = 0,
			TabActive = mix(bg, accent, 0.34),
			TabActiveTransparency = 0,
			TabHoverTransparency = 0,

			Separator = mix(bg, black, 0.14),
			SeparatorTransparency = 0,
			Scrollbar = mix(bg, black, 0.22),
			ScrollbarTransparency = 0,
		}
	end

	-- ===== 深色模式 =====
	-- 底色直接取自主题色（降低明度/饱和度），所以选蓝色就是蓝底、选紫色就是紫底
	local bg = shade(0.19, 0.55)
	local accent = Color3.fromHSV(hue, clamp(saturation, 0.35, 1), clamp(v, 0.5, 1))

	return {
		Bg = bg,
		BgTransparency = 0,
		Border = mix(bg, white, 0.20),
		BorderTransparency = 0,

		TitleBg = mix(bg, accent, 0.38),
		TitleBgTransparency = 0,
		TitleBgActive = mix(bg, accent, 0.48),
		TitleBgActiveTransparency = 0,

		Panel = mix(bg, accent, 0.10),
		PanelTransparency = 0,

		Text = Color3.fromRGB(242, 244, 248),
		TextTransparency = 0,
		TextMuted = Color3.fromRGB(150, 156, 166),
		TextMutedTransparency = 0,

		Accent = accent,
		AccentTransparency = 0,
		AccentDim = mix(bg, accent, 0.24),
		AccentDimTransparency = 0,

		RowHover = mix(bg, accent, 0.14),
		RowHoverTransparency = 0,
		RowPress = mix(bg, accent, 0.30),
		RowPressTransparency = 0,
		RowSelectedTransparency = 0,

		ButtonHover = mix(bg, accent, 0.55),
		TabHover = mix(bg, accent, 0.24),
		Tab = mix(bg, accent, 0.14),
		TabTransparency = 0,
		TabActive = mix(bg, accent, 0.42),
		TabActiveTransparency = 0,
		TabHoverTransparency = 0,

		Separator = mix(bg, white, 0.18),
		SeparatorTransparency = 0,
		Scrollbar = mix(bg, white, 0.28),
		ScrollbarTransparency = 0,
	}
end

return ThemeFactory
end

__M[25] = function() --[[ Core/ThemeManager ]]
--!nocheck
--[[
    ThemeManager · 主题注册与切换（热切换的关键）

    做法：所有组件都持有同一个 palette 表的引用（require("./Theme")），
    切换主题时**原地改写这张表**，再通知每个窗口重新应用颜色，
    所以不需要重建 UI，也不会丢状态。

    两个硬约束（v0.23）：
      1. 调色板必须是**完整**的：自定义主题/老主题文件缺键时，用 Dark 的默认值补齐，
         否则组件读到 nil 会直接报错。
      2. 调色板必须是**全不透明**的：所有 *Transparency 一律归零，
         避免"换主题后窗口又变半透明"。
]]

local Dark = __require(47)
local Light = __require(48)

local ThemeManager = {
	palette = {},
	palettes = {
		Dark = Dark,
		Light = Light,
	},
	current = nil,
}

local function overwrite(target, source)
	for key in pairs(target) do
		target[key] = nil
	end
	for key, value in pairs(source) do
		target[key] = value
	end
end

-- 补全 + 归零透明度，返回一张可以直接用的调色板
function ThemeManager.Normalize(palette)
	local resolved = {}
	for key, value in pairs(Dark) do
		resolved[key] = value
	end
	if type(palette) == "table" then
		for key, value in pairs(palette) do
			resolved[key] = value
		end
	end
	for key in pairs(resolved) do
		if type(key) == "string" and string.sub(key, -12) == "Transparency" then
			resolved[key] = 0
		end
	end
	return resolved
end

function ThemeManager.Apply(name)
	local palette = ThemeManager.palettes[name]
	if not palette then
		return false, "没有这个主题: " .. tostring(name)
	end
	overwrite(ThemeManager.palette, ThemeManager.Normalize(palette))
	ThemeManager.current = name
	return true
end

function ThemeManager.Register(name, palette)
	if type(name) ~= "string" or type(palette) ~= "table" then
		return false, "参数错误"
	end
	ThemeManager.palettes[name] = ThemeManager.Normalize(palette)
	return true
end

function ThemeManager.Names()
	local names = {}
	for name in pairs(ThemeManager.palettes) do
		names[#names + 1] = name
	end
	table.sort(names)
	return names
end

function ThemeManager.Current()
	return ThemeManager.current
end

-- 当前是浅色还是深色模式。
-- 内置主题直接按名字；自定义主题按 Bg 的亮度判断（浅底 = Light）。
function ThemeManager.Mode()
	local current = ThemeManager.current
	if current == "Light" then
		return "Light"
	elseif current == "Dark" then
		return "Dark"
	end
	local bg = ThemeManager.palette.Bg
	if bg ~= nil then
		local luminance = 0.299 * bg.R + 0.587 * bg.G + 0.114 * bg.B
		return luminance > 0.62 and "Light" or "Dark"
	end
	return "Dark"
end

-- 必须先有一份初始调色板，组件 require 时才拿得到颜色
ThemeManager.Apply("Dark")

return ThemeManager
end

__M[26] = function() --[[ Elements/Button ]]
--!nocheck
--[[
    Button · 按钮
    默认整行；可选：
      Small      紧凑（小字号、20 高）
      AutoSize   宽度随文字（Row/SameLine 里并排用）
      Width      0..1 的比例宽度
      Height     固定高度

    Section:Button { Text = "执行", Callback = function() end }
    row:Button { Text = "确定", Small = true }        -- 见 Section:Row
]]

local Creator = __require(15)
local Device = __require(16)
local Motion = __require(18)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)

return function(parent, config, registry, window)
	config = config or {}

	local small = config.Small == true
	local autoSize = config.AutoSize == true
	local height = tonumber(config.Height) or (small and 20 or Device.RowHeight())
	local width = tonumber(config.Width)

	local size
	if autoSize then
		size = UDim2.new(0, 0, 0, height)
	elseif width ~= nil then
		size = UDim2.new(math.clamp(width, 0, 1), 0, 0, height)
	else
		size = UDim2.new(1, 0, 0, height)
	end

	local button = { Type = "Button" }

	local frame = Creator.New("TextButton", {
		Name = "Button",
		Size = size,
		AutomaticSize = autoSize and Enum.AutomaticSize.X or nil,
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = config.Text or "Button",
		FontFace = Creator.Font(),
		TextSize = small and Tokens.FontSizeSmall or Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		LayoutOrder = config.LayoutOrder,
		Parent = parent,
	})
	button.Frame = frame

	if autoSize or small then
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
			Parent = frame,
		})
	end

	Creator.Corner(frame, Tokens.Radius)
	local stroke = Creator.Stroke(frame, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	if registry then
		registry:Connect(frame.MouseEnter, function()
			Motion.To(frame, {
				BackgroundColor3 = Theme.ButtonHover,
				BackgroundTransparency = 0,
			}, Tokens.AnimFast)
		end)
		registry:Connect(frame.MouseLeave, function()
			Motion.To(frame, {
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
			}, Tokens.AnimFast)
		end)
		registry:Connect(frame.MouseButton1Click, function()
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback)
			end
		end)
	end

	function button:SetText(text)
		frame.Text = tostring(text or "")
	end

	function button:GetText()
		return frame.Text
	end

	function button:Destroy()
		frame:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			frame.TextColor3 = Theme.Text
			frame.BackgroundColor3 = Theme.AccentDim
			frame.BackgroundTransparency = Theme.AccentDimTransparency
			stroke.Color = Theme.Border
		end))
	end

	return button
end
end

__M[27] = function() --[[ Elements/Colorpicker ]]
--!nocheck
--[[
    Colorpicker · 紧凑色块 + 浮层取色器（v2，带透明度）

    触发器：48×22 的色块，透明度直接体现在色块上（半透明时能看到下面的行）
    浮层：  SV 大方块 + 右侧竖条色相 + 再右侧竖条 Alpha
            不显示 HEX / RGB 文本，和系统取色器一致

    值：
      State[key]        = Color3   （存档格式不变，老配置继续能读）
      State[key..".alpha"] = number 0..1（1 = 不透明）

    浮层是 TextButton，会吃掉区域内的所有点击，不会穿透到下面的 Card。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(15)
local Env = __require(17)
local Theme = __require(46)
local Tokens = __require(49)

local PAD = 8
local SV_SIZE = 150
local BAR_WIDTH = 14
local BAR_GAP = 6
local INFO_HEIGHT = 50
local FOOTER_HEIGHT = 128
local PANEL_WIDTH = PAD * 2 + SV_SIZE + BAR_GAP + BAR_WIDTH + BAR_GAP + BAR_WIDTH -- 206
local PANEL_HEIGHT = PAD * 2 + SV_SIZE + INFO_HEIGHT + FOOTER_HEIGHT -- 344

local HUE_X = PAD + SV_SIZE + BAR_GAP
local ALPHA_X = HUE_X + BAR_WIDTH + BAR_GAP

local function clamp01(value)
	value = tonumber(value) or 0
	return math.clamp(value, 0, 1)
end

-- Color3 一定自带 ToHSV；兼容普通 {R,G,B} 表（测试环境 / 外部传入）
local function colorToHSV(color)
	local ok, h, s, v = pcall(function()
		return color:ToHSV()
	end)
	if ok and type(h) == "number" then
		return h, s, v
	end

	local r, g, b = color.R or 0, color.G or 0, color.B or 0
	local maxValue = math.max(r, g, b)
	local minValue = math.min(r, g, b)
	local delta = maxValue - minValue
	local hue, saturation = 0, 0
	if maxValue > 0 then
		saturation = delta / maxValue
	end
	if delta > 0 then
		if maxValue == r then
			hue = ((g - b) / delta) % 6
		elseif maxValue == g then
			hue = ((b - r) / delta) + 2
		else
			hue = ((r - g) / delta) + 4
		end
		hue = hue / 6
	end
	return hue, saturation, maxValue
end

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()
	local alphaKey = key .. ".alpha"
	local window = card.Window

	local defaultColor = config.Default
	if typeof(defaultColor) ~= "Color3" and not (type(defaultColor) == "table" and defaultColor.R) then
		defaultColor = Theme.Accent
	end
	local defaultAlpha = clamp01(config.DefaultAlpha == nil and 1 or config.DefaultAlpha)
	local onThemeColor = type(card.Library.ApplyBaseColor) == "function"

	local panel
	local shield
	local openedAt = 0
	local closedAt = 0
	local svFrame, svCursor, hueBar, hueHandle, alphaBar, alphaHandle, alphaGradient
	local hexValueLabel, rgbValueLabel, panelTabs, paletteView, modeView
	local paletteButtons, modeButtons = {}, {}
	local panelTabRefs = {}
	local themedObjects = {}
	local selectedPanelView = "palette"
	local opened = false
	local dragging = false
	local dragMode = nil -- "sv" | "hue" | "alpha"

	local hue, saturation, value = 0, 1, 1
	-- 最近一次由本控件写进 State 的颜色（用来区分"外部改色"和"自己拖出来的颜色"）
	local lastEmittedColor = nil

	local picker = { Type = "Colorpicker", Opened = false, Mode = "无" }
	local modeConnection
	local modeClock = os.clock()
	local modeBaseHue, modeBaseSaturation, modeBaseValue = hue, saturation, value

	local function getColor()
		return state:Get(key) or defaultColor
	end

	local function getAlpha()
		return clamp01(state:Get(alphaKey))
	end

	local function setBaseColor(color)
		if onThemeColor then
			card.Library:ApplyBaseColor(color)
		else
			picker:SetValue(color)
		end
	end

	-- ===== 触发器 =====
	local trigger = Creator.New("TextButton", {
		Name = "Trigger",
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = defaultColor,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1,
		Parent = card.Slot,
	})
	Creator.Corner(trigger, Tokens.Radius)
	local triggerStroke = Creator.Stroke(trigger, Theme.Border, Theme.BorderTransparency)

	local function repaint()
		local color = getColor()
		local alpha = getAlpha()

		-- 只有颜色来自外部（SetValue / 读档 / 别的代码）时才从颜色反推 HSV。
		-- 自己拖出来的颜色保留本地 H/S/V：否则拖到 v=0（纯黑）时，
		-- 黑色反推回来 S=0，光标会从右下角突然跳到左下角。
		if lastEmittedColor == nil
			or color.R ~= lastEmittedColor.R
			or color.G ~= lastEmittedColor.G
			or color.B ~= lastEmittedColor.B
		then
			local h, s, v = colorToHSV(color)
			if s > 0.001 then
				hue = h
			end
			saturation, value = s, v
		end
		lastEmittedColor = color

		-- 触发器：透明度直接画出来（能看见底下的行）
		trigger.BackgroundColor3 = color
		trigger.BackgroundTransparency = 1 - alpha
		if hexValueLabel and rgbValueLabel then
			local r = math.floor(color.R * 255 + 0.5)
			local g = math.floor(color.G * 255 + 0.5)
			local b = math.floor(color.B * 255 + 0.5)
			hexValueLabel.Text = string.format("#%02X%02X%02X", r, g, b)
			rgbValueLabel.Text = string.format("%d, %d, %d", r, g, b)
		end

		if not panel then
			return
		end

		triggerStroke.Color = Theme.Border
		svFrame.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		svCursor.Position = UDim2.fromScale(saturation, 1 - value)
		hueHandle.Position = UDim2.fromScale(0.5, hue)
		alphaHandle.Position = UDim2.fromScale(0.5, 1 - alpha)

		alphaGradient.Color = ColorSequence.new(Color3.fromHSV(hue, saturation, value))
		alphaGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		})
	end

	-- ===== 拖动换算 =====
	local function updateSV(position)
		local absolute = svFrame.AbsolutePosition
		local size = svFrame.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local s = clamp01((position.X - absolute.X) / size.X)
		local v = 1 - clamp01((position.Y - absolute.Y) / size.Y)
		-- 本地先记下来，再写 State：Setter 里的 repaint 就不会用 HSV 反推把 S 抹掉
		saturation, value = s, v
		local color = Color3.fromHSV(hue, s, v)
		lastEmittedColor = color
		state:Set(key, color)
	end

	local function updateHue(position)
		local absolute = hueBar.AbsolutePosition
		local size = hueBar.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		local h = clamp01((position.Y - absolute.Y) / size.Y)

		-- 边缘退化：s=0 或 v=0 时颜色恒为白/黑，拖色相"看不出变化"，把退化值抬起来
		local s = saturation
		local v = value
		if s < 0.02 then
			s = 1
		end
		if v < 0.02 then
			v = 0.6
		end
		hue, saturation, value = h, s, v
		local color = Color3.fromHSV(h, s, v)
		lastEmittedColor = color
		state:Set(key, color)
	end

	local function updateAlpha(position)
		local absolute = alphaBar.AbsolutePosition
		local size = alphaBar.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		state:Set(alphaKey, 1 - clamp01((position.Y - absolute.Y) / size.Y))
	end

	local function updateFromInput(position)
		-- 只在浮层范围内（含 10px 容差）响应拖动：
		-- 拖到浮层外面时不再改颜色，也不会继续拖动
		if not panel then
			return
		end
		local absolute = panel.AbsolutePosition
		local size = panel.AbsoluteSize
		local insideX = position.X >= absolute.X - 10 and position.X <= absolute.X + size.X + 10
		local insideY = position.Y >= absolute.Y - 10 and position.Y <= absolute.Y + size.Y + 10
		if not (insideX and insideY) then
			return
		end

		if dragMode == "sv" then
			updateSV(position)
		elseif dragMode == "hue" then
			updateHue(position)
		elseif dragMode == "alpha" then
			updateAlpha(position)
		end
	end

	-- ===== 浮层 =====
	local function buildPanel()
		if panel then
			return
		end

		-- 遮罩：铺满窗口的 TextButton，打开时挡住下面所有控件的点击/悬停。
		-- 面板作为它的**子节点**，天然画在遮罩上面 —— 不依赖 ZIndex 排序，
		-- 这样"点面板"永远命中面板，"点面板以外"才命中遮罩。
		shield = Creator.New("TextButton", {
			Name = "ColorpickerShield",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
			Visible = false,
			ZIndex = 20,
			Parent = window.Overlay,
		})

		-- 必须是 TextButton：Frame 不吞输入，点击会穿透到下面的 Card
		panel = Creator.New("TextButton", {
			Name = "ColorpickerPanel",
			Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
			Visible = false,
			ZIndex = 21,
			Parent = shield,
		})
		Creator.Corner(panel, Tokens.Radius)
		picker.Panel = panel
		picker.Shield = shield
		picker._panelStroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)

		-- 点遮罩（= 面板以外的任何地方）关闭；openedAt 守卫避免"刚打开就被同一次点击关掉"
		card.Registry:Connect(shield.InputBegan, function()
			if not opened then
				return
			end
			if os.clock() - openedAt < 0.18 then
				return
			end
			picker:Close()
		end)

		-- 饱和度 / 明度方块
		svFrame = Creator.New("TextButton", {
			Name = "SV",
			Size = UDim2.fromOffset(SV_SIZE, SV_SIZE),
			Position = UDim2.fromOffset(PAD, PAD),
			BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
			ClipsDescendants = true,
			ZIndex = 22,
			Parent = panel,
		})

		Creator.New("Frame", {
			Name = "White",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 23,
			Parent = svFrame,
		}, {
			Creator.New("UIGradient", {
				Rotation = 0,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})

		Creator.New("Frame", {
			Name = "Black",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 24,
			Parent = svFrame,
		}, {
			Creator.New("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})

		svCursor = Creator.New("Frame", {
			Name = "Cursor",
			Size = UDim2.fromOffset(8, 8),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = false,
			ZIndex = 25,
			Parent = svFrame,
		})
		Creator.Stroke(svCursor, Color3.new(1, 1, 1), 0, 1)
		Creator.Stroke(svCursor, Color3.new(0, 0, 0), 0.5, 3)

		-- 色相条
		hueBar = Creator.New("TextButton", {
			Name = "Hue",
			Size = UDim2.fromOffset(BAR_WIDTH, SV_SIZE),
			Position = UDim2.fromOffset(HUE_X, PAD),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
			ZIndex = 30,
			Parent = panel,
		}, {
			Creator.New("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
					ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
					ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
					ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
					ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
					ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
				}),
			}),
		})

		hueHandle = Creator.New("Frame", {
			Name = "HueCursor",
			Size = UDim2.fromOffset(BAR_WIDTH + 4, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Active = false,
			ZIndex = 32,
			Parent = hueBar,
		})
		Creator.Stroke(hueHandle, Color3.new(0, 0, 0), 0.5, 1)

		-- Alpha 条：底色 = 面板色，渐变 = 当前色（下透明 → 上不透明）
		alphaBar = Creator.New("TextButton", {
			Name = "Alpha",
			Size = UDim2.fromOffset(BAR_WIDTH, SV_SIZE),
			Position = UDim2.fromOffset(ALPHA_X, PAD),
			BackgroundColor3 = Theme.Bg,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Active = true,
			Selectable = false,
			ZIndex = 30,
			Parent = panel,
		})

		local checker = Creator.New("Frame", {
			Name = "AlphaChecker",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.TextMuted,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 31,
			Parent = alphaBar,
		}, {
			Creator.New("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(Theme.Bg, Theme.Panel),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.2, 0),
					NumberSequenceKeypoint.new(0.2, 0.65),
					NumberSequenceKeypoint.new(0.4, 0.65),
					NumberSequenceKeypoint.new(0.4, 0),
					NumberSequenceKeypoint.new(0.6, 0),
					NumberSequenceKeypoint.new(0.6, 0.65),
					NumberSequenceKeypoint.new(0.8, 0.65),
					NumberSequenceKeypoint.new(0.8, 0),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})
		table.insert(themedObjects, { Instance = checker, Role = "checker" })
		alphaGradient = Creator.New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.new(1, 1, 1)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Parent = checker,
		})

		alphaHandle = Creator.New("Frame", {
			Name = "AlphaCursor",
			Size = UDim2.fromOffset(BAR_WIDTH + 4, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Active = false,
			ZIndex = 32,
			Parent = alphaBar,
		})
		Creator.Stroke(alphaHandle, Color3.new(0, 0, 0), 0.5, 1)

		local infoY = PAD + SV_SIZE + 8
		local function makeValueRow(name, valueY, buttonText, copyValue)
			local valueBox = Creator.New("TextLabel", {
				Name = name .. "Value",
				Text = "",
				FontFace = Creator.Font(),
				TextSize = 11,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BackgroundColor3 = Theme.Bg,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
			Position = UDim2.fromOffset(PAD, infoY + valueY),
			Size = UDim2.new(1, -PAD * 2 - 60, 0, 20),
				ZIndex = 23,
				Parent = panel,
			})
			Creator.Stroke(valueBox, Theme.Border, Theme.BorderTransparency)
			table.insert(themedObjects, { Instance = valueBox, Role = "value" })
			local copyButton = Creator.New("TextButton", {
				Name = name .. "Copy",
				Text = buttonText,
				FontFace = Creator.Font(),
				TextSize = 10,
				TextColor3 = Theme.Text,
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -PAD, 0, infoY + valueY),
			Size = UDim2.fromOffset(56, 20),
				ZIndex = 23,
				Parent = panel,
			})
			Creator.Stroke(copyButton, Theme.Border, Theme.BorderTransparency)
			table.insert(themedObjects, { Instance = copyButton, Role = "copy" })
			card.Registry:Connect(copyButton.MouseButton1Click, function()
				local text = copyValue()
				local setter = Env.Global("setclipboard") or Env.Global("toclipboard")
				if type(setter) == "function" then
					pcall(setter, text)
				end
				if type(card.Library.Notify) == "function" then
					card.Library:Notify { Title = "颜色已复制", Content = text, Duration = 2, Type = "success" }
				end
			end)
			return valueBox
		end
		hexValueLabel = makeValueRow("Hex", 0, "复制 HEX", function() return hexValueLabel.Text end)
		rgbValueLabel = makeValueRow("RGB", 24, "复制 RGB", function() return rgbValueLabel.Text end)

		local tabsY = infoY + INFO_HEIGHT
		panelTabs = Creator.New("Frame", {
			Name = "PickerTabs",
			Position = UDim2.fromOffset(PAD, tabsY),
			Size = UDim2.new(1, -PAD * 2, 0, 24),
			BackgroundTransparency = 1,
			ZIndex = 23,
			Parent = panel,
		})
		local function makePanelTab(text, x, viewName)
			local button = Creator.New("TextButton", {
				Name = viewName .. "Tab",
				Text = text,
				FontFace = Creator.Font(),
				TextSize = 11,
				TextColor3 = Theme.TextMuted,
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Position = UDim2.fromOffset(x, 0),
				Size = UDim2.new(0.5, -3, 1, 0),
				ZIndex = 24,
				Parent = panelTabs,
			})
			card.Registry:Connect(button.MouseButton1Click, function()
				selectedPanelView = viewName
				paletteView.Visible = viewName == "palette"
				modeView.Visible = viewName == "mode"
				paletteTab.BackgroundTransparency = viewName == "palette" and 0 or 1
				paletteTab.TextColor3 = viewName == "palette" and Theme.Text or Theme.TextMuted
				modeTab.BackgroundTransparency = viewName == "mode" and 0 or 1
				modeTab.TextColor3 = viewName == "mode" and Theme.Text or Theme.TextMuted
			end)
			return button
		end
		local paletteTab = makePanelTab("调色板", 0, "palette")
		local modeTab = makePanelTab("模式", math.floor(PANEL_WIDTH / 2) - PAD, "mode")
		panelTabRefs = { palette = paletteTab, mode = modeTab }
		paletteButtons = { paletteTab }
		modeButtons = { modeTab }
		table.insert(themedObjects, { Instance = paletteTab, Role = "tab" })
		table.insert(themedObjects, { Instance = modeTab, Role = "tab" })
		paletteTab.BackgroundTransparency = 0
		paletteTab.TextColor3 = Theme.Text
		paletteView = Creator.New("Frame", {
			Name = "PaletteView",
			Position = UDim2.fromOffset(PAD, tabsY + 26),
			Size = UDim2.new(1, -PAD * 2, 0, 24),
			BackgroundTransparency = 1,
			ZIndex = 23,
			Parent = panel,
		})
		modeView = Creator.New("Frame", {
			Name = "ModeView",
			Position = UDim2.fromOffset(PAD, tabsY + 26),
			Size = UDim2.new(1, -PAD * 2, 0, 92),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 23,
			Parent = panel,
		})
		local palette = {
			{ "红", Color3.fromRGB(239, 68, 68) }, { "橙", Color3.fromRGB(249, 115, 22) },
			{ "黄", Color3.fromRGB(234, 179, 8) }, { "绿", Color3.fromRGB(34, 197, 94) },
			{ "青", Color3.fromRGB(20, 184, 166) }, { "蓝", Color3.fromRGB(59, 130, 246) },
			{ "紫", Color3.fromRGB(168, 85, 247) }, { "粉", Color3.fromRGB(236, 72, 153) },
		}
		for index, item in ipairs(palette) do
			local swatch = Creator.New("TextButton", {
				Name = "Swatch" .. index,
				Text = "",
				BackgroundColor3 = item[2],
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Position = UDim2.fromOffset(((index - 1) % 8) * 23, 2),
			Size = UDim2.fromOffset(18, 18),
				ZIndex = 24,
				Parent = paletteView,
			})
			Creator.Stroke(swatch, Theme.Border, Theme.BorderTransparency)
			table.insert(themedObjects, { Instance = swatch, Role = "swatch" })
			card.Registry:Connect(swatch.MouseButton1Click, function()
				setBaseColor(item[2])
			end)
			if index == 1 then
				paletteButtons[2] = swatch
			end
		end
		local modeNames = { "无", "彩虹", "渐变", "振荡", "锯齿", "频闪" }
		local modeDescriptions = { "静态色", "循环色相", "双色往返", "平滑呼吸", "阶梯变化", "快速闪动" }
		modeButtons = {}
		for index, name in ipairs(modeNames) do
			local modeButton = Creator.New("TextButton", {
				Name = "Mode" .. index,
				Text = name .. "  " .. modeDescriptions[index],
				FontFace = Creator.Font(),
				TextSize = 10,
				TextColor3 = Theme.TextMuted,
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Position = UDim2.fromOffset(((index - 1) % 2) * 94, math.floor((index - 1) / 2) * 24),
				Size = UDim2.fromOffset(90, 22),
				ZIndex = 24,
				Parent = modeView,
			})
			table.insert(themedObjects, { Instance = modeButton, Role = "mode" })
			card.Registry:Connect(modeButton.MouseButton1Click, function()
				picker:SetMode(name)
				for _, candidate in ipairs(modeButtons) do
					if candidate:IsA("TextButton") then
						candidate.BackgroundTransparency = candidate == modeButton and 0 or 1
						candidate.TextColor3 = candidate == modeButton and Theme.Text or Theme.TextMuted
					end
				end
			end)
			table.insert(modeButtons, modeButton)
		end

		-- 三个区域的按下事件
		local function bind(target, mode)
			card.Registry:Connect(target.InputBegan, function(input)
				if input.UserInputType ~= Enum.UserInputType.MouseButton1
					and input.UserInputType ~= Enum.UserInputType.Touch
				then
					return
				end
				dragging = true
				dragMode = mode
				if mode == "sv" then
					updateSV(input.Position)
				elseif mode == "hue" then
					updateHue(input.Position)
				else
					updateAlpha(input.Position)
				end
			end)
		end

		bind(svFrame, "sv")
		bind(hueBar, "hue")
		bind(alphaBar, "alpha")

		repaint()
	end

	-- ===== 位置：贴在触发器旁边，横向左对齐、纵向上下翻 =====
	local function updateGeometry()
		if not panel or not window.Root then
			return
		end

		local rootPosition = window.Root.AbsolutePosition
		local rootSize = window.Root.AbsoluteSize
		local triggerPosition = trigger.AbsolutePosition
		local triggerSize = trigger.AbsoluteSize

		local x = math.clamp(
			triggerPosition.X - rootPosition.X - (PANEL_WIDTH - triggerSize.X),
			0,
			math.max(rootSize.X - PANEL_WIDTH, 0)
		)

		local y = (triggerPosition.Y - rootPosition.Y) + triggerSize.Y + 4
		if y + PANEL_HEIGHT > rootSize.Y - 4 then
			y = (triggerPosition.Y - rootPosition.Y) - PANEL_HEIGHT - 4
		end
		y = math.clamp(y, 0, math.max(rootSize.Y - PANEL_HEIGHT, 0))

		panel.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	end

	local function stopDrag()
		dragging = false
		dragMode = nil
	end

	function picker:Open()
		if opened then
			return
		end
		-- 同一时刻只留一个浮层
		if window._activeColorpicker and window._activeColorpicker ~= picker then
			window._activeColorpicker:Close()
		end
		if window._activeDropdown then
			window._activeDropdown:Close()
		end

		buildPanel()
		opened = true
		openedAt = os.clock()
		picker.Opened = true
		stopDrag()
		window._activeColorpicker = picker
		panel.Visible = true
		paletteView.Visible = selectedPanelView == "palette"
		modeView.Visible = selectedPanelView == "mode"
		if shield then
			shield.Visible = true
		end
		repaint()
		updateGeometry()
	end

	function picker:Close()
		-- 不做 early-return：遮罩/面板任何情况下都必须收起来，
		-- 否则一次异常就会留下"整窗点不动"的透明遮罩。
		opened = false
		picker.Opened = false
		closedAt = os.clock()
		stopDrag()
		if panel then
			panel.Visible = false
		end
		if shield then
			shield.Visible = false
		end
		if window._activeColorpicker == picker then
			window._activeColorpicker = nil
		end
	end

	function picker:Toggle()
		if opened then
			picker:Close()
		else
			picker:Open()
		end
	end

	-- ===== 状态 =====
	state:Define(key, {
		Default = defaultColor,
		Save = config.Name ~= nil,
		Normalize = function(color)
			if typeof(color) == "Color3" then
				return color
			end
			if type(color) == "table" and color.R ~= nil then
				return Color3.new(color.R or 0, color.G or 0, color.B or 0)
			end
			return defaultColor
		end,
		Setter = function()
			repaint()
		end,
		Action = function(color)
			if type(config.Callback) == "function" then
				config.Callback(color, getAlpha())
			end
		end,
	})

	state:Define(alphaKey, {
		Default = defaultAlpha,
		Save = config.Name ~= nil,
		Normalize = clamp01,
		Setter = function()
			repaint()
		end,
	})

	-- ===== 事件 =====
	card.Registry:Connect(trigger.MouseButton1Click, function()
		-- 刚被遮罩关掉时，同一次点击的抬起不要再把它打开（否则会"关了又开"）
		if os.clock() - closedAt < 0.2 then
			return
		end
		picker:Toggle()
	end)

	card.Registry:Connect(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		updateFromInput(input.Position)
	end)

	card.Registry:Connect(UserInputService.InputEnded, stopDrag)
	card.Registry:Connect(UserInputService.WindowFocusReleased, stopDrag)

	-- 点浮层/触发器以外的地方 → 关闭（窗口内由遮罩兜住，这里管窗口外的点击）
	card.Registry:Connect(UserInputService.InputBegan, function(input)
		if not opened then
			return
		end
		if os.clock() - openedAt < 0.18 then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local function inside(object)
			if not object or not object.Visible then
				return false
			end
			local position = object.AbsolutePosition
			local size = object.AbsoluteSize
			return input.Position.X >= position.X
				and input.Position.X <= position.X + size.X
				and input.Position.Y >= position.Y
				and input.Position.Y <= position.Y + size.Y
		end

		if inside(panel) or inside(trigger) then
			return
		end
		picker:Close()
	end)

	-- 跟着窗口移动 / 缩放 / 滚动
	card.Registry:Connect(trigger:GetPropertyChangedSignal("AbsolutePosition"), function()
		if opened then
			updateGeometry()
		end
	end)
	card.Registry:Connect(window.Root:GetPropertyChangedSignal("Position"), function()
		if opened then
			updateGeometry()
		end
	end)
	card.Registry:Connect(window.Root:GetPropertyChangedSignal("AbsoluteSize"), function()
		if opened then
			updateGeometry()
		end
	end)

	card.Registry:Add(card.Window:OnTheme(function()
		triggerStroke.Color = Theme.Border
		if panel then
			panel.BackgroundColor3 = Theme.Panel
			panel.BackgroundTransparency = Theme.PanelTransparency
			picker._panelStroke.Color = Theme.Border
			alphaBar.BackgroundColor3 = Theme.Bg
			for _, item in ipairs(themedObjects) do
				local object = item.Instance
				if object and object.Parent then
					if item.Role == "value" then
						object.BackgroundColor3 = Theme.Bg
						object.TextColor3 = Theme.Text
					elseif item.Role == "copy" then
						object.BackgroundColor3 = Theme.AccentDim
						object.TextColor3 = Theme.Text
					elseif item.Role == "tab" or item.Role == "mode" then
						object.BackgroundColor3 = Theme.AccentDim
						if item.Role == "tab" then
							local selected = (selectedPanelView == "palette" and object == panelTabRefs.palette)
								or (selectedPanelView == "mode" and object == panelTabRefs.mode)
							object.BackgroundTransparency = selected and 0 or 1
							object.TextColor3 = selected and Theme.Text or Theme.TextMuted
						end
					elseif item.Role == "checker" then
						object.BackgroundColor3 = Theme.TextMuted
					end
				end
			end
		end
		repaint()
	end))

	-- ===== 对外 API =====
	function picker:SetValue(color, alpha)
		state:Set(key, color, true)
		if alpha ~= nil then
			state:Set(alphaKey, alpha, true)
		end
	end

	function picker:GetValue()
		return state:Get(key)
	end

	function picker:SetAlpha(alpha)
		state:Set(alphaKey, alpha, true)
	end

	function picker:GetAlpha()
		return getAlpha()
	end

	function picker:OnChanged(callback)
		local offColor = state:On(key, function(color)
			callback(color, getAlpha())
		end)
		local offAlpha = state:On(alphaKey, function(alpha)
			callback(getColor(), alpha)
		end)
		return function()
			offColor()
			offAlpha()
		end
	end

	function picker:GetKey()
		return key
	end

	function picker:SetMode(name)
		local valid = false
		for _, modeName in ipairs({ "无", "彩虹", "渐变", "振荡", "锯齿", "频闪" }) do
			if modeName == name then
				valid = true
				break
			end
		end
		if not valid then
			return false
		end

		self.Mode = name
		modeClock = os.clock()
		local currentHue, currentSaturation, currentValue = colorToHSV(getColor())
		modeBaseHue, modeBaseSaturation, modeBaseValue = currentHue, currentSaturation, currentValue
		if currentSaturation < 0.001 then
			modeBaseSaturation = 1
		end
		if modeConnection then
			modeConnection:Disconnect()
			modeConnection = nil
		end

		if name ~= "无" then
			modeConnection = game:GetService("RunService").RenderStepped:Connect(function()
				if self.Mode == "无" then
					return
				end
				local elapsed = os.clock() - modeClock
				local animatedHue = modeBaseHue
				local animatedAlpha = getAlpha()
				if self.Mode == "彩虹" then
					animatedHue = (modeBaseHue + elapsed * 0.18) % 1
				elseif self.Mode == "渐变" then
					local blend = (math.sin(elapsed * 2) + 1) / 2
					animatedHue = (modeBaseHue + blend * 0.5) % 1
				elseif self.Mode == "振荡" then
					animatedAlpha = 0.35 + ((math.sin(elapsed * 2.5) + 1) / 2) * 0.65
				elseif self.Mode == "锯齿" then
					local step = math.floor(elapsed * 5) % 12
					animatedHue = (modeBaseHue + step / 12) % 1
				elseif self.Mode == "频闪" then
					animatedAlpha = math.floor(elapsed * 8) % 2 == 0 and 1 or 0.2
				end
				local animatedColor = Color3.fromHSV(animatedHue, modeBaseSaturation, modeBaseValue)
				state:Set(key, animatedColor, true)
				state:Set(alphaKey, animatedAlpha, true)
			end)
		end
		return true
	end

	function picker:Destroy()
		picker:SetMode("无")
		picker:Close()
		if shield then
			shield:Destroy()
			shield = nil
			panel = nil
		elseif panel then
			panel:Destroy()
			panel = nil
		end
		card.Frame:Destroy()
	end

	repaint()
	return picker
end
end

__M[28] = function() --[[ Elements/Divider ]]
--!nocheck
-- 分隔线：一条 1px 的横线，用来在长面板里分段

local Creator = __require(15)
local Theme = __require(46)

return function(parent, window, registry)
	local line = Creator.New("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	})

	if window and registry then
		registry:Add(window:OnTheme(function()
			line.BackgroundColor3 = Theme.Separator
			line.BackgroundTransparency = Theme.SeparatorTransparency
		end))
	end

	return {
		Frame = line,
		Destroy = function()
			line:Destroy()
		end,
	}
end
end

__M[29] = function() --[[ Elements/Drag ]]
--!nocheck
--[[
    Drag · 数值拖动框（Iris 的 Drag*）

    单击左右拖动改值；双击或 Ctrl+单击 变成输入框打字。
    Shift ×10、Alt ×0.1（拖的时候按住）。

    Section:Drag { Name = "aim.smooth", Text = "平滑", Min = 0, Max = 20, Increment = 0.1, Default = 5 }
]]

local NumberField = __require(19)
local Safe = __require(21)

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
end

__M[30] = function() --[[ Elements/Dropdown ]]
--!nocheck
--[[
    Dropdown · 下拉框（虚拟列表 + 搜索 + 单选/多选）

    值统一存在 Library.State：
      用户点选 → state:Set(key, value)        → 触发 Callback
      程序设定 → dropdown:SetValue(v)          → 静默刷新
      读档     → state:Restore(...)            → 静默刷新

    面板挂在 Window.Overlay 上（不在 ScrollingFrame 里），所以不会被裁剪；
    1000 项只创建十几个行实例，滚动时复用。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(15)
local Motion = __require(18)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)

local ROW_HEIGHT = 26
local MAX_PANEL_HEIGHT = 260
local OVERSCAN = 2
local MIN_PANEL_WIDTH = 180

return function(card, config)
	local window = card.Window
	local registry = card.Registry
	local library = card.Library
	local state = library.State
	local key = config.Name or state:NextKey()

	local multi = config.Multi == true
	local searchable = config.Searchable == true

	local displayer = config.Displayer or function(value)
		local kind = typeof(value)
		if kind == "Instance" then
			return value.Name
		end
		if kind == "EnumItem" then
			return value.Name
		end
		if kind == "string" then
			return value
		end
		return tostring(value)
	end

	-- ===== 数据 =====
	local items = {}
	local function rebuildItems(values)
		items = {}
		local list = values or {}
		if #list > 0 then
			for index = 1, #list do
				items[index] = { value = list[index], text = displayer(list[index]) }
			end
		else
			for _, value in pairs(list) do
				items[#items + 1] = { value = value, text = displayer(value) }
			end
		end
	end
	rebuildItems(config.Values)

	-- ===== 触发器 =====
	local trigger = Creator.New("TextButton", {
		Name = "Trigger",
		Size = UDim2.fromOffset(160, 22),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1,
		Visible = true,
		Parent = card.Slot,
	})
	Creator.Corner(trigger, Tokens.Radius)
	local triggerStroke = Creator.Stroke(trigger, Theme.Border, Theme.BorderTransparency)

	local triggerLabel = Creator.New("TextLabel", {
		Name = "Value",
		Text = "--",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -22, 1, 0),
		Parent = trigger,
	})

	local chevron = Creator.New("TextLabel", {
		Text = "v",
		FontFace = Creator.Font(),
		TextSize = 10,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(12, 12),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		ZIndex = 2,
		Parent = trigger,
	})

	-- ===== 面板 =====
	local panel
	local searchBox, scroll, canvas
	local rows = {}
	local filtered = {}
	local searchText = ""
	local startIndex = 1
	local opened = false
	local visibleRowCount = math.ceil(MAX_PANEL_HEIGHT / ROW_HEIGHT) + OVERSCAN

	local dropdown = {
		Type = "Dropdown",
		Opened = false,
		Multi = multi,
		Rows = rows,
	}

	local function currentValue()
		return state:Get(key)
	end

	local function isSelected(value)
		local current = currentValue()
		if multi then
			return type(current) == "table" and current[value] == true
		end
		return current == value
	end

	-- ===== 过滤 =====
	local function refilter()
		filtered = {}
		if searchText == "" then
			for index = 1, #items do
				filtered[index] = items[index]
			end
			return
		end
		local needle = string.lower(searchText)
		for index = 1, #items do
			local item = items[index]
			if string.find(string.lower(item.text), needle, 1, true) then
				filtered[#filtered + 1] = item
			end
		end
	end

	-- ===== 显示 =====
	local function updateDisplay(value)
		if multi then
			local names = {}
			local count = 0
			for index = 1, #items do
				if type(value) == "table" and value[items[index].value] then
					count = count + 1
					if count <= 2 then
						names[#names + 1] = items[index].text
					end
				end
			end
			if count == 0 then
				triggerLabel.Text = "--"
			elseif count <= 2 then
				triggerLabel.Text = table.concat(names, ", ")
			else
				triggerLabel.Text = count .. " selected"
			end
			return
		end

		if value == nil then
			triggerLabel.Text = "--"
			return
		end
		for index = 1, #items do
			if items[index].value == value then
				triggerLabel.Text = items[index].text
				return
			end
		end
		triggerLabel.Text = displayer(value)
	end

	-- ===== 行渲染 =====
	local function paintRows()
		if not rows then
			return
		end

		for index = 1, #rows do
			rows[index].Frame.Visible = false
			rows[index].Item = nil
		end

		local total = #filtered
		if total == 0 then
			return
		end

		local first = math.clamp(startIndex, 1, total)
		for index = 1, #rows do
			local dataIndex = first + index - 1
			local item = filtered[dataIndex]
			if not item then
				break
			end

			local row = rows[index]
			row.Item = item
			row.Frame.Visible = true
			row.Frame.Position = UDim2.fromOffset(0, (dataIndex - 1) * ROW_HEIGHT)
			row.Label.Text = item.text

			local selectedNow = isSelected(item.value)
			row.Bar.Visible = selectedNow
			row.Frame.BackgroundTransparency = selectedNow and Theme.RowSelectedTransparency or 1
		end
	end

	local function updateCanvas()
		local height = math.max(#filtered * ROW_HEIGHT, 1)
		-- 关键：宽度必须跟着滚动区走，否则行宽是 0，文字会被压成一条线
		canvas.Size = UDim2.new(1, 0, 0, height)
		scroll.CanvasSize = UDim2.fromOffset(0, height)
	end

	local function updateGeometry()
		if not panel then
			return
		end

		local root = window.Root
		local rootPosition = root.AbsolutePosition
		local rootSize = root.AbsoluteSize
		local triggerPosition = trigger.AbsolutePosition
		local triggerSize = trigger.AbsoluteSize

		local availableWidth = math.max(rootSize.X - 8, MIN_PANEL_WIDTH)
		local width = math.clamp(math.max(triggerSize.X, MIN_PANEL_WIDTH), MIN_PANEL_WIDTH, availableWidth)

		local listHeight = math.min(#filtered * ROW_HEIGHT, MAX_PANEL_HEIGHT)
		local searchHeight = searchable and 30 or 0
		local height = listHeight + searchHeight + 8

		local x = math.clamp(triggerPosition.X - rootPosition.X, 0, math.max(rootSize.X - width, 0))
		local y = (triggerPosition.Y - rootPosition.Y) + triggerSize.Y + 2

		if y + height > rootSize.Y - 4 then
			y = (triggerPosition.Y - rootPosition.Y) - height - 2
		end
		if y < 0 then
			y = 0
		end

		panel.Size = UDim2.fromOffset(width, height)
		panel.Position = UDim2.fromOffset(x, y)

		local innerHeight = math.max(height - searchHeight - 8, ROW_HEIGHT)
		scroll.Size = UDim2.new(1, -8, 0, innerHeight)
		updateCanvas()
	end

	local function selectValue(value)
		if multi then
			local current = currentValue()
			local nextSet = {}
			if type(current) == "table" then
				for item, flag in pairs(current) do
					if flag then
						nextSet[item] = true
					end
				end
			end
			nextSet[value] = (not nextSet[value]) or nil
			state:Set(key, nextSet)
			return
		end

		if currentValue() == value and config.AllowNull then
			state:Set(key, nil)
		else
			state:Set(key, value)
		end

		if not config.KeepOpen then
			dropdown:Close()
		end
	end

	-- ===== 创建面板 =====
	local function buildPanel()
		if panel then
			return
		end

		panel = Creator.New("Frame", {
			Name = "DropdownPanel",
			Size = UDim2.fromOffset(MIN_PANEL_WIDTH, 100),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			-- 吃掉落在面板空白处的点击，别让它穿透到下面的 Card
			Active = true,
			Visible = false,
			ZIndex = 21,
			Parent = window.Overlay,
		})
		Creator.Corner(panel, Tokens.Radius)
		local panelStroke = Creator.Stroke(panel, Theme.Border, Theme.BorderTransparency)
		dropdown._panelStroke = panelStroke

		if searchable then
			searchBox = Creator.New("TextBox", {
				Name = "Search",
				Size = UDim2.new(1, -8, 0, 22),
				Position = UDim2.fromOffset(4, 4),
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
				BorderSizePixel = 0,
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				PlaceholderText = "搜索…",
				PlaceholderColor3 = Theme.TextMuted,
				ClearTextOnFocus = false,
				Text = "",
				ZIndex = 22,
				Parent = panel,
			})
			Creator.Stroke(searchBox, Theme.Border, Theme.BorderTransparency)

			registry:Connect(searchBox:GetPropertyChangedSignal("Text"), function()
				searchText = searchBox.Text or ""
				refilter()
				startIndex = 1
				if scroll then
					scroll.CanvasPosition = Vector2.new(0, 0)
				end
				paintRows()
				updateGeometry()
			end)
		end

		scroll = Creator.New("ScrollingFrame", {
			Name = "List",
			Size = UDim2.new(1, -8, 0, 100),
			Position = UDim2.fromOffset(4, searchable and 30 or 4),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(0, 0),
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = Tokens.Scrollbar,
			ScrollBarImageColor3 = Theme.Scrollbar,
			ScrollBarImageTransparency = Theme.ScrollbarTransparency,
			ZIndex = 22,
			Parent = panel,
		})

		canvas = Creator.New("Frame", {
			Name = "Canvas",
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			ZIndex = 22,
			Parent = scroll,
		})

		rows = {}
		for index = 1, visibleRowCount do
			local rowFrame = Creator.New("TextButton", {
				Name = "Row" .. index,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				Visible = false,
				ZIndex = 23,
				Parent = canvas,
			})

			local bar = Creator.New("Frame", {
				Name = "Bar",
				Size = UDim2.fromOffset(3, ROW_HEIGHT - 8),
				Position = UDim2.fromOffset(0, 4),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = Theme.AccentTransparency,
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = 24,
				Parent = rowFrame,
			})

			local label = Creator.New("TextLabel", {
				Name = "Label",
				Text = "",
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				TextTransparency = Theme.TextTransparency,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(8, 0),
				Size = UDim2.new(1, -26, 1, 0),
				ZIndex = 24,
				Parent = rowFrame,
			})

			local row = { Frame = rowFrame, Bar = bar, Label = label, Item = nil }
			rows[index] = row

			registry:Connect(rowFrame.MouseEnter, function()
				if row.Item then
					Motion.To(rowFrame, { BackgroundTransparency = Theme.RowHoverTransparency }, Tokens.AnimFast)
				end
			end)

			registry:Connect(rowFrame.MouseLeave, function()
				if row.Item then
					local selectedNow = isSelected(row.Item.value)
					Motion.To(rowFrame, {
						BackgroundTransparency = selectedNow and Theme.RowSelectedTransparency or 1,
					}, Tokens.AnimFast)
				end
			end)

			registry:Connect(rowFrame.MouseButton1Click, function()
				if row.Item then
					selectValue(row.Item.value)
				end
			end)
		end

		dropdown.Rows = rows
		dropdown.Panel = panel
		dropdown.Canvas = canvas

		registry:Connect(scroll:GetPropertyChangedSignal("CanvasPosition"), function()
			local offset = math.floor(scroll.CanvasPosition.Y / ROW_HEIGHT)
			startIndex = offset + 1
			paintRows()
		end)
	end

	-- ===== 打开 / 关闭 =====
	function dropdown:Open()
		if opened then
			return
		end
		if window._activeDropdown and window._activeDropdown ~= dropdown then
			window._activeDropdown:Close()
		end
		if window._activeColorpicker then
			window._activeColorpicker:Close()
		end

		buildPanel()
		opened = true
		dropdown.Opened = true
		window._activeDropdown = dropdown

		if searchable and searchBox then
			searchBox.Text = ""
			searchText = ""
		end
		refilter()
		startIndex = 1
		if scroll then
			scroll.CanvasPosition = Vector2.new(0, 0)
		end
		paintRows()
		updateCanvas()
		panel.Visible = true
		updateGeometry()
		chevron.Text = "^"

		if searchable and searchBox then
			pcall(function()
				searchBox:CaptureFocus()
			end)
		end
	end

	function dropdown:Close()
		if not opened then
			return
		end
		opened = false
		dropdown.Opened = false
		if panel then
			panel.Visible = false
		end
		if searchable and searchBox then
			pcall(function()
				searchBox:ReleaseFocus()
			end)
		end
		if window._activeDropdown == dropdown then
			window._activeDropdown = nil
		end
		chevron.Text = "v"
	end

	function dropdown:SetValue(value)
		state:Set(key, value, true)
	end

	function dropdown:GetValue()
		local value = currentValue()
		if multi then
			local copy = {}
			if type(value) == "table" then
				for item, flag in pairs(value) do
					if flag then
						copy[item] = true
					end
				end
			end
			return copy
		end
		return value
	end

	function dropdown:SetValues(values)
		rebuildItems(values)
		refilter()
		updateDisplay(currentValue())
		if opened then
			startIndex = 1
			paintRows()
			updateGeometry()
		end
	end

	function dropdown:OnChanged(callback)
		return state:On(key, callback)
	end

	function dropdown:GetKey()
		return key
	end

	function dropdown:Destroy()
		dropdown:Close()
		if panel then
			panel:Destroy()
			panel = nil
		end
		card.Frame:Destroy()
	end

	-- ===== State 注册 =====
	state:Define(key, {
		Default = config.Default,
		Save = config.Name ~= nil,
		Normalize = function(value)
			if not multi then
				return value
			end
			local set = {}
			if type(value) == "table" then
				for item, flag in pairs(value) do
					if type(item) == "number" then
						set[flag] = true
					elseif flag then
						set[item] = true
					end
				end
			end
			return set
		end,
		Setter = function(value)
			updateDisplay(value)
			paintRows()
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	-- ===== 事件 =====
	registry:Connect(trigger.MouseButton1Click, function()
		if opened then
			dropdown:Close()
		else
			dropdown:Open()
		end
	end)

	registry:Connect(trigger.MouseEnter, function()
		Motion.To(trigger, { BackgroundColor3 = Theme.ButtonHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
	end)

	registry:Connect(trigger.MouseLeave, function()
		Motion.To(trigger, {
			BackgroundColor3 = Theme.AccentDim,
			BackgroundTransparency = Theme.AccentDimTransparency,
		}, Tokens.AnimFast)
	end)

	registry:Connect(trigger:GetPropertyChangedSignal("AbsolutePosition"), function()
		if opened then
			updateGeometry()
		end
	end)

	registry:Connect(window.Root:GetPropertyChangedSignal("Position"), function()
		if opened then
			updateGeometry()
		end
	end)

	registry:Connect(UserInputService.InputBegan, function(input)
		if not opened then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local function inside(object)
			if not object or not object.Visible then
				return false
			end
			local position = object.AbsolutePosition
			local size = object.AbsoluteSize
			return input.Position.X >= position.X
				and input.Position.X <= position.X + size.X
				and input.Position.Y >= position.Y
				and input.Position.Y <= position.Y + size.Y
		end

		if inside(panel) or inside(trigger) then
			return
		end
		dropdown:Close()
	end)

	-- 初始化
	refilter()

	card.Registry:Add(card.Window:OnTheme(function()
		trigger.BackgroundColor3 = Theme.AccentDim
		trigger.BackgroundTransparency = Theme.AccentDimTransparency
		triggerStroke.Color = Theme.Border
		triggerLabel.TextColor3 = Theme.Text
		chevron.TextColor3 = Theme.TextMuted

		if panel then
			panel.BackgroundColor3 = Theme.Panel
			panel.BackgroundTransparency = Theme.PanelTransparency
			dropdown._panelStroke.Color = Theme.Border
			scroll.ScrollBarImageColor3 = Theme.Scrollbar
			if searchBox then
				searchBox.BackgroundColor3 = Theme.AccentDim
				searchBox.BackgroundTransparency = Theme.AccentDimTransparency
				searchBox.TextColor3 = Theme.Text
				searchBox.PlaceholderColor3 = Theme.TextMuted
			end
			for _, row in ipairs(rows) do
				row.Frame.BackgroundColor3 = Theme.Accent
				row.Label.TextColor3 = Theme.Text
				row.Bar.BackgroundColor3 = Theme.Accent
			end
			paintRows()
		end
		updateDisplay(currentValue())
	end))

	return dropdown
end
end

__M[31] = function() --[[ Elements/Image ]]
--!nocheck
--[[
    Image · 图片 / 图标块
    Section:Image {
        Text = "预览",
        Image = "rbxassetid://1234567890",
        Height = 90,
        ScaleType = Enum.ScaleType.Fit,
        Rounded = true,
    }
]]

local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

return function(parent, config, registry, window)
	local frame = Creator.New("Frame", {
		Name = "Image",
		Size = UDim2.new(1, 0, 0, tonumber(config.Height) or 90),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	})

	if config.Rounded ~= false then
		Creator.Corner(frame, 4)
	end

	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = frame,
	})

	local image = Creator.New("ImageLabel", {
		Name = "Picture",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = config.Image or "",
		ScaleType = config.ScaleType or Enum.ScaleType.Fit,
		ImageTransparency = 0,
		Parent = frame,
	})

	if config.Rounded ~= false then
		Creator.Corner(image, 4)
	end

	local element = { Type = "Image", Frame = frame, Label = image }

	function element:SetImage(imageId)
		image.Image = imageId or ""
	end

	function element:Destroy()
		frame:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			frame.BackgroundColor3 = Theme.Bg
			stroke.Color = Theme.Border
		end))
	end

	return element
end
end

__M[32] = function() --[[ Elements/ImageButton ]]
--!nocheck
--[[
    ImageButton · 图标按钮

    Section:ImageButton { Image = "rbxassetid://123", Text = "打开", Callback = function() end, Height = 30 }
    Row 里用 Inline：row:ImageButton { Image = "…", Inline = true }

    整行模式：图标在左，文字在右，整行可点。
]]

local Creator = __require(15)
local Motion = __require(18)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)

return function(parent, config, registry, window)
	config = config or {}

	local height = tonumber(config.Height) or 30
	local iconSize = tonumber(config.IconSize) or math.min(height, 24)
	local inline = config.Inline == true

	local size
	if inline then
		size = UDim2.fromOffset(tonumber(config.Width) or (iconSize + 10), height)
	else
		size = UDim2.new(1, 0, 0, height)
	end

	local root = Creator.New("TextButton", {
		Name = "ImageButton",
		Size = size,
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = config.LayoutOrder,
		Parent = parent,
	})
	Creator.Corner(root, Tokens.Radius)
	local stroke = Creator.Stroke(root, Theme.Border, Theme.BorderTransparency)

	local icon = Creator.New("ImageLabel", {
		Name = "Icon",
		Size = UDim2.fromOffset(iconSize, iconSize),
		Position = UDim2.fromOffset(6, math.floor((height - iconSize) / 2)),
		BackgroundTransparency = 1,
		Image = config.Image or "",
		ScaleType = config.ScaleType or Enum.ScaleType.Fit,
		ImageColor3 = Theme.Text,
		Parent = root,
	})

	local label
	if not inline and config.Text then
		label = Creator.New("TextLabel", {
			Name = "Text",
			Text = config.Text,
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSize,
			TextColor3 = Theme.Text,
			TextTransparency = Theme.TextTransparency,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(iconSize + 12, 0),
			Size = UDim2.new(1, -(iconSize + 18), 1, 0),
			Parent = root,
		})
	end

	local element = { Type = "ImageButton", Frame = root, Icon = icon, Label = label }

	if registry then
		registry:Connect(root.MouseEnter, function()
			Motion.To(root, {
				BackgroundColor3 = Theme.ButtonHover,
				BackgroundTransparency = 0,
			}, Tokens.AnimFast)
		end)
		registry:Connect(root.MouseLeave, function()
			Motion.To(root, {
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
			}, Tokens.AnimFast)
		end)
		registry:Connect(root.MouseButton1Click, function()
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback)
			end
		end)
	end

	function element:SetImage(imageId)
		icon.Image = imageId or ""
	end

	function element:SetText(text)
		if label then
			label.Text = tostring(text or "")
		end
	end

	function element:Destroy()
		root:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			root.BackgroundColor3 = Theme.AccentDim
			root.BackgroundTransparency = Theme.AccentDimTransparency
			stroke.Color = Theme.Border
			icon.ImageColor3 = Theme.Text
			if label then
				label.TextColor3 = Theme.Text
				label.TextTransparency = Theme.TextTransparency
			end
		end))
	end

	return element
end
end

__M[33] = function() --[[ Elements/Input ]]
--!nocheck
--[[
    Input · 文本输入
    可选：Numeric（只允许数字和 . -）、MaxLength、Finished（只在回车/失焦时触发回调）
]]

local Creator = __require(15)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()

	local box = Creator.New("TextBox", {
		Name = "Input",
		Size = UDim2.new(0.48, 0, 0, 22),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ClearTextOnFocus = false,
		PlaceholderText = config.Placeholder or "…",
		PlaceholderColor3 = Theme.TextMuted,
		Text = "",
		LayoutOrder = 1,
		Parent = card.Slot,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}),
	})
	Creator.Stroke(box, Theme.Border, Theme.BorderTransparency)

	-- 右键菜单：复制 / 粘贴 / 清空
	if card.Window and card.Window.ContextMenu then
		card.Window.ContextMenu:AttachToTextBox(box)
	end

	local input = { Type = "Input", Value = "" }

	card.Registry:Add(card.Window:OnTheme(function()
		box.BackgroundColor3 = Theme.AccentDim
		box.BackgroundTransparency = Theme.AccentDimTransparency
		box.TextColor3 = Theme.Text
		box.PlaceholderColor3 = Theme.TextMuted
	end))

	local function sanitize(value)
		local text = tostring(value or "")
		if config.Numeric then
			text = string.gsub(text, "[^%d%.%-]", "")
		end
		if tonumber(config.MaxLength) then
			text = string.sub(text, 1, config.MaxLength)
		end
		return text
	end

	state:Define(key, {
		Default = tostring(config.Default or ""),
		Save = config.Name ~= nil,
		Normalize = sanitize,
		Setter = function(value)
			input.Value = value
			if box.Text ~= value then
				box.Text = value
			end
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	-- 输入中：Finished 时只静默暂存，否则实时触发
	card.Registry:Connect(box:GetPropertyChangedSignal("Text"), function()
		if config.Finished then
			state:Set(key, box.Text, true)
		else
			state:Set(key, box.Text)
		end
	end)

	-- 回车 / 失焦：Finished 在这里才真正触发回调
	card.Registry:Connect(box.FocusLost, function()
		if config.Finished then
			state:Set(key, box.Text)
		end
	end)

	function input:SetValue(value)
		state:Set(key, value, true)
	end

	function input:GetValue()
		return state:Get(key)
	end

	function input:OnChanged(callback)
		return state:On(key, callback)
	end

	function input:GetKey()
		return key
	end

	function input:Destroy()
		card.Frame:Destroy()
	end

	return input
end
end

__M[34] = function() --[[ Elements/Keybind ]]
--!nocheck
--[[
    Keybind · 按键绑定
    Mode：
      Toggle  按一下切换开关状态（默认）
      Hold    按住时 GetState() 为 true
      Always  永远 true
    键位存成字符串（"RightControl" / "MB1" / "MB2"），存档天然可读。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(15)
local Motion = __require(18)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()
	local mode = config.Mode or "Toggle"

	local toggled = false
	local picking = false

	local button = Creator.New("TextButton", {
		Name = "Keybind",
		Size = UDim2.fromOffset(110, 22),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 1,
		Parent = card.Slot,
	})
	Creator.Corner(button, Tokens.Radius)
	local stroke = Creator.Stroke(button, Theme.Border, Theme.BorderTransparency)

	local label = Creator.New("TextLabel", {
		Text = "…",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -10, 1, 0),
		Position = UDim2.fromOffset(5, 0),
		Parent = button,
	})

	local keybind = { Type = "Keybind", Mode = mode, Value = nil }

	local function prettify(value)
		if value == "MB1" then
			return "Mouse1"
		end
		if value == "MB2" then
			return "Mouse2"
		end
		-- RightControl -> Right Control
		return (string.gsub(tostring(value), "(%l)(%u)", "%1 %2"))
	end

	local function render(value)
		keybind.Value = value
		if not picking then
			label.Text = prettify(value)
		end
	end

	state:Define(key, {
		Default = config.Default or "RightControl",
		Save = config.Name ~= nil,
		Normalize = function(value)
			if typeof(value) == "EnumItem" then
				return value.Name
			end
			return tostring(value)
		end,
		Setter = function(value)
			render(value)
		end,
		Action = function(value)
			if type(config.ChangedCallback) == "function" then
				Safe.Call(config.ChangedCallback, value)
			end
		end,
	})

	local function firePressed()
		if mode == "Toggle" then
			toggled = not toggled
		elseif mode == "Hold" then
			toggled = true
		end
		if type(config.Callback) == "function" then
			Safe.Call(config.Callback, toggled)
		end
		if keybind.Clicked then
			Safe.Call(keybind.Clicked, toggled)
		end
	end

	-- 全局按键匹配
	card.Registry:Connect(UserInputService.InputBegan, function(input)
		if picking then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end

		local current = state:Get(key)
		local pressed

		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode then
			pressed = input.KeyCode.Name
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			pressed = "MB1"
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			pressed = "MB2"
		end

		if pressed and pressed == current then
			firePressed()
		end
	end)

	-- 点击开始监听新键位
	card.Registry:Connect(button.MouseButton1Click, function()
		if picking then
			return
		end
		picking = true
		label.Text = "按一个键…"

		task.delay(0.15, function()
			UserInputService.InputBegan:Once(function(input)
				if not picking then
					return
				end

				local captured
				if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode then
					captured = input.KeyCode.Name
				elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
					captured = "MB1"
				elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
					captured = "MB2"
				end

				picking = false
				if captured then
					state:Set(key, captured)
				else
					render(state:Get(key))
				end
			end)
		end)
	end)

	card.Registry:Connect(button.MouseEnter, function()
		Motion.To(button, { BackgroundColor3 = Theme.ButtonHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
	end)

	card.Registry:Connect(button.MouseLeave, function()
		Motion.To(button, {
			BackgroundColor3 = Theme.AccentDim,
			BackgroundTransparency = Theme.AccentDimTransparency,
		}, Tokens.AnimFast)
	end)

	function keybind:GetState()
		if mode == "Always" then
			return true
		end

		local current = state:Get(key)

		if mode == "Hold" then
			if current == "MB1" then
				return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
			end
			if current == "MB2" then
				return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			end
			local ok, isDown = pcall(function()
				return UserInputService:IsKeyDown(Enum.KeyCode[current])
			end)
			return ok and isDown == true
		end

		return toggled
	end

	function keybind:SetValue(value)
		state:Set(key, value, true)
	end

	function keybind:GetValue()
		return state:Get(key)
	end

	function keybind:OnChanged(callback)
		return state:On(key, callback)
	end

	function keybind:OnClick(callback)
		keybind.Clicked = callback
	end

	function keybind:GetKey()
		return key
	end

	function keybind:Destroy()
		card.Frame:Destroy()
	end

	card.Registry:Add(card.Window:OnTheme(function()
		button.BackgroundColor3 = Theme.AccentDim
		button.BackgroundTransparency = Theme.AccentDimTransparency
		label.TextColor3 = Theme.Text
		label.TextTransparency = Theme.TextTransparency
		stroke.Color = Theme.Border
	end))

	return keybind
end
end

__M[35] = function() --[[ Elements/Paragraph ]]
--!nocheck
--[[
    Paragraph · 多行说明文字（不是一行设置，所以没有右侧控件槽）
]]

local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

return function(parent, config, registry, window)
	local frame = Creator.New("Frame", {
		Name = "Paragraph",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = parent,
	}, {
		Creator.New("UIPadding", {
			PaddingTop = UDim.new(0, 2),
			PaddingBottom = UDim.new(0, 2),
		}),
	})

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = config.Text or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = frame,
	})

	local paragraph = { Type = "Paragraph", Frame = frame, Label = label }

	if window and registry then
		registry:Add(window:OnTheme(function()
			label.TextColor3 = Theme.TextMuted
			label.TextTransparency = Theme.TextMutedTransparency
			label.TextSize = Tokens.FontSizeSmall
		end))
	end

	function paragraph:SetText(text)
		label.Text = tostring(text or "")
	end

	function paragraph:GetText()
		return label.Text
	end

	function paragraph:Destroy()
		frame:Destroy()
	end

	return paragraph
end
end

__M[36] = function() --[[ Elements/Plot ]]
--!nocheck
--[[
    Plot · 折线图 / 柱状图
    Section:Plot { Values = { 1, 3, 2, 5, 4 }, Height = 80 }
    Section:Histogram { Values = { 1, 3, 2, 5, 4 }, Height = 80, Bars = true }
    用一段段细长 Frame 拼折线；尺寸变化时自动重算。
]]

local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

return function(parent, config, registry, window)
	local root = Creator.New("Frame", {
		Name = "Plot",
		Size = UDim2.new(1, 0, 0, tonumber(config.Height) or 80),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.BgTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = parent,
	})
	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = root,
	})

	local segments = {}
	local element = { Type = "Plot", Frame = root, Values = {} }

	local function clearSegments()
		for _, segment in ipairs(segments) do
			if segment.Parent then
				segment:Destroy()
			end
		end
		segments = {}
	end

	local function render()
		clearSegments()

		local values = element.Values
		if #values < 2 then
			return
		end

		local size = root.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end

		local minValue, maxValue = config.Min, config.Max
		if minValue == nil or maxValue == nil then
			minValue, maxValue = math.huge, -math.huge
			for _, value in ipairs(values) do
				if value < minValue then
					minValue = value
				end
				if value > maxValue then
					maxValue = value
				end
			end
		end
		if maxValue == minValue then
			maxValue = minValue + 1
		end

		local padding = 4
		local width = size.X - padding * 2
		local height = size.Y - padding * 2

		-- 柱状图：一根柱子一个 Frame（Histogram 用这个模式）
		if config.Bars then
			local count = #values
			local gap = 1
			local barWidth = (width - gap * (count - 1)) / count
			if barWidth <= 0 then
				return
			end
			for index = 1, count do
				local ratio = math.clamp((values[index] - minValue) / (maxValue - minValue), 0, 1)
				local barHeight = math.max(ratio * height, 1)
				local bar = Creator.New("Frame", {
					Name = "Bar" .. index,
					Size = UDim2.fromOffset(math.max(barWidth, 1), barHeight),
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromOffset(padding + (index - 1) * (barWidth + gap), padding + height),
					BackgroundColor3 = Theme.Accent,
					BackgroundTransparency = 0,
					BorderSizePixel = 0,
					Parent = root,
				})
				segments[#segments + 1] = bar
			end
			return
		end

		local function point(index)
			local x = padding + (index - 1) / (#values - 1) * width
			local ratio = (values[index] - minValue) / (maxValue - minValue)
			local y = padding + (1 - ratio) * height
			return x, y
		end

		for index = 1, #values - 1 do
			local x1, y1 = point(index)
			local x2, y2 = point(index + 1)
			local dx, dy = x2 - x1, y2 - y1
			local length = math.sqrt(dx * dx + dy * dy)
			if length > 0 then
				local segment = Creator.New("Frame", {
					Name = "Segment",
					Size = UDim2.fromOffset(length, 1.5),
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(x1, y1),
					Rotation = math.deg(math.atan2(dy, dx)),
					BackgroundColor3 = Theme.Accent,
					BackgroundTransparency = 0,
					BorderSizePixel = 0,
					Parent = root,
				})
				segments[#segments + 1] = segment
			end
		end
	end

	element.Values = config.Values or {}

	function element:SetValues(values)
		element.Values = values or {}
		render()
	end

	function element:Destroy()
		root:Destroy()
	end

	window._reg:Connect(root:GetPropertyChangedSignal("AbsoluteSize"), render)

	if window and registry then
		registry:Add(window:OnTheme(function()
			root.BackgroundColor3 = Theme.Bg
			stroke.Color = Theme.Border
			render()
		end))
	end

	render()

	return element
end
end

__M[37] = function() --[[ Elements/ProgressBar ]]
--!nocheck
--[[
    ProgressBar · 进度条（只读展示，不参与存档）

    Section:ProgressBar { Text = "下载中", Value = 0.4, Height = 22 }
      bar:SetProgress(0.8)   -- 0..1
      bar:SetText("解压中")

    想让它受存档管理就传 Name：值和存档绑定，再用 bar:SetValue 驱动。
]]

local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

return function(parent, config, registry, window)
	config = config or {}
	local state = window and window.Library and window.Library.State
	local key = config.Name or (state and state:NextKey())
	local useState = config.Name ~= nil and state ~= nil

	local height = tonumber(config.Height) or 22

	local root = Creator.New("Frame", {
		Name = "ProgressBar",
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = parent,
	})
	Creator.Corner(root, Tokens.Radius)
	local stroke = Creator.Stroke(root, Theme.Border, Theme.BorderTransparency)

	local fill = Creator.New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = Theme.AccentTransparency,
		BorderSizePixel = 0,
		Parent = root,
	})

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = config.Text or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -70, 1, 0),
		Parent = root,
	})

	local valueLabel = Creator.New("TextLabel", {
		Name = "Value",
		Text = "0%",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Right,
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -64, 0, 0),
		Size = UDim2.fromOffset(56, height),
		Parent = root,
	})

	local element = { Type = "ProgressBar", Value = 0, Frame = root }

	local function render(value)
		local ratio = math.clamp(tonumber(value) or 0, 0, 1)
		element.Value = ratio
		fill.Size = UDim2.fromScale(ratio, 1)
		valueLabel.Text = tostring(math.floor(ratio * 100 + 0.5)) .. "%"
	end

	if useState then
		state:Define(key, {
			Default = tonumber(config.Default) or tonumber(config.Value) or 0,
			Save = true,
			Normalize = function(value)
				return math.clamp(tonumber(value) or 0, 0, 1)
			end,
			Setter = render,
		})
	else
		render(tonumber(config.Value) or 0)
	end

	function element:SetProgress(value)
		if useState then
			state:Set(key, value, true)
		else
			render(value)
		end
	end

	function element:GetProgress()
		return element.Value
	end

	function element:SetValue(value)
		element:SetProgress(value)
	end

	function element:GetValue()
		return element.Value
	end

	function element:SetText(text)
		label.Text = tostring(text or "")
	end

	function element:Destroy()
		root:Destroy()
	end

	if registry and window then
		registry:Add(window:OnTheme(function()
			root.BackgroundColor3 = Theme.AccentDim
			fill.BackgroundColor3 = Theme.Accent
			stroke.Color = Theme.Border
			label.TextColor3 = Theme.Text
			valueLabel.TextColor3 = Theme.Text
		end))
	end

	return element
end
end

__M[38] = function() --[[ Elements/Radio ]]
--!nocheck
--[[
    Radio · 单选（分段控件）

    Section:Radio {
        Text = "模式",
        Name = "aim.mode",
        Options = { "最近", "头部", "随机" },   -- 或者 { { Text = "最近", Value = 1 }, ... }
        Default = "最近",
    }

    行风格：左边标题，右边一排小按钮，选中的那个用强调色。
]]

local Creator = __require(15)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)

local function normalizeOptions(options)
	local list = {}
	for index, option in ipairs(options or {}) do
		if type(option) == "table" then
			list[index] = {
				Text = tostring(option.Text or option[1] or index),
				Value = option.Value,
			}
			if list[index].Value == nil then
				list[index].Value = option.Text or option[1] or index
			end
		else
			list[index] = { Text = tostring(option), Value = option }
		end
	end
	return list
end

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()
	local options = normalizeOptions(config.Options)

	local holder = Creator.New("Frame", {
		Name = "Radio",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = card.Slot,
	}, {
		Creator.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local buttons = {}
	local element = { Type = "Radio", Value = nil }

	local function render()
		local current = state:Get(key)
		for index, option in ipairs(options) do
			local button = buttons[index]
			if button then
				local selected = current == option.Value
				button.BackgroundColor3 = selected and Theme.Accent or Theme.AccentDim
				button.BackgroundTransparency = selected and Theme.AccentTransparency or Theme.AccentDimTransparency
				button.TextColor3 = Theme.Text
				button.TextTransparency = 0
			end
		end
		element.Value = current
	end

	for index, option in ipairs(options) do
		local button = Creator.New("TextButton", {
			Name = "Option" .. index,
			Size = UDim2.new(0, 0, 0, 20),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Theme.AccentDim,
			BackgroundTransparency = Theme.AccentDimTransparency,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = option.Text,
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.Text,
			TextTransparency = 0,
			LayoutOrder = index,
			Parent = holder,
		}, {
			Creator.New("UIPadding", {
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
			}),
		})
		Creator.Corner(button, Tokens.Radius)
		buttons[index] = button

		card.Registry:Connect(button.MouseButton1Click, function()
			state:Set(key, option.Value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, option.Value)
			end
		end)
	end

	state:Define(key, {
		Default = config.Default or (options[1] and options[1].Value),
		Save = config.Name ~= nil,
		Normalize = function(value)
			return value
		end,
		Setter = function()
			render()
		end,
	})

	card.Registry:Add(card.Window:OnTheme(function()
		render()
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

	function element:Destroy()
		card.Frame:Destroy()
	end

	return element
end
end

__M[39] = function() --[[ Elements/Selectable ]]
--!nocheck
--[[
    Selectable · 可选行（Iris 的 Selectable）

    两个用法：

    1) 单选列表（多行共享同一个 Name，Value 是这一行的身份）
        local list = Section("目标")
        list:Selectable { Text = "最近", Name = "aim.target", Value = "nearest", Default = "nearest" }
        list:Selectable { Text = "头部", Name = "aim.target", Value = "head" }

    2) 布尔选中（不传 Value）
        Section:Selectable { Text = "显示坐标", Name = "esp.coords" }

    选中时左侧有一条强调色竖条。
]]

local Creator = __require(15)
local Device = __require(16)
local Motion = __require(18)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)

-- 同一个 Name 可能被多行共享（单选列表），所以这里的刷新要走一张模块级的观察者表：
-- State 的 Listener 只在非静默 Set 时触发，而读档 / SetSelected 都是静默的，
-- 因此必须把 render 挂进 Setter 里，才能保证静默恢复也刷新界面。
local watchers = {}

local function watch(state, key, config, render)
	if not watchers[key] then
		watchers[key] = {}
		state:Define(key, {
			Default = config.Default,
			Save = config.Name ~= nil,
			Normalize = function(value)
				return value
			end,
			Setter = function()
				local list = watchers[key]
				if not list then
					return
				end
				for index = 1, #list do
					list[index]()
				end
			end,
		})
	end

	local list = watchers[key]
	table.insert(list, render)

	return function()
		local index = table.find(list, render)
		if index then
			table.remove(list, index)
		end
		if #list == 0 then
			watchers[key] = nil
		end
	end
end

return function(parent, config, registry, window)
	config = config or {}

	local state = window.Library.State
	local key = config.Name or state:NextKey()
	local identity = config.Value
	local booleanMode = identity == nil
	if booleanMode then
		identity = true
	end

	local root = Creator.New("TextButton", {
		Name = "Selectable",
		Size = UDim2.new(1, 0, 0, Device.RowHeight()),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = config.LayoutOrder,
		Parent = parent,
	})
	Creator.Corner(root, Tokens.Radius)
	local stroke = Creator.Stroke(root, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	local bar = Creator.New("Frame", {
		Name = "Bar",
		Size = UDim2.new(0, 2, 1, -8),
		Position = UDim2.new(0, 0, 0.5, -0.5),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = false,
		Parent = root,
	})

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = config.Text or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSize,
		TextColor3 = Theme.Text,
		TextTransparency = Theme.TextTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -20, 1, 0),
		Parent = root,
	})

	local element = { Type = "Selectable", Frame = root, Value = nil }

	local function isSelected()
		local current = state:Get(key)
		if booleanMode then
			return current == true
		end
		return current == identity
	end

	local function render()
		local selected = isSelected()
		element.Value = selected
		bar.Visible = selected
		root.BackgroundColor3 = Theme.AccentDim
		root.BackgroundTransparency = selected and 0 or 1
		label.TextColor3 = Theme.Text
		label.TextTransparency = 0
	end

	registry:Add(watch(state, key, config, render))

	registry:Connect(root.MouseEnter, function()
		if not isSelected() then
			Motion.To(root, {
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
			}, Tokens.AnimFast)
		end
	end)
	registry:Connect(root.MouseLeave, function()
		render()
	end)

	registry:Connect(root.MouseButton1Click, function()
		local nextValue
		if booleanMode then
			nextValue = not isSelected()
		else
			nextValue = identity
		end
		state:Set(key, nextValue)
		if type(config.Callback) == "function" then
			Safe.Call(config.Callback, state:Get(key))
		end
	end)

	function element:IsSelected()
		return isSelected()
	end

	function element:SetSelected(selected)
		if booleanMode then
			state:Set(key, selected == true, true)
		elseif selected then
			state:Set(key, identity, true)
		end
	end

	function element:GetValue()
		return state:Get(key)
	end

	function element:GetKey()
		return key
	end

	function element:Destroy()
		root:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			stroke.Color = Theme.Border
			bar.BackgroundColor3 = Theme.Accent
			render()
		end))
	end

	render()
	return element
end
end

__M[40] = function() --[[ Elements/SeparatorText ]]
--!nocheck
--[[
    SeparatorText · 带标题的分隔线

    Section:SeparatorText("高级")   -- 也可以传 { Text = "高级" }

    做法：一条 1px 细线铺满，标题文字盖在上面并且底色和窗口底一致，
    这样不用测量文字宽度也能做出「线从文字两边断开」的效果。
]]

local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

return function(parent, config, registry, window)
	local text = type(config) == "string" and config or ((config or {}).Text or "")

	local root = Creator.New("Frame", {
		Name = "SeparatorText",
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Parent = parent,
	})

	local line = Creator.New("Frame", {
		Name = "Line",
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundColor3 = Theme.Separator,
		BackgroundTransparency = Theme.SeparatorTransparency,
		BorderSizePixel = 0,
		Parent = root,
	})

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = text,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.fromOffset(2, 0),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.BgTransparency,
		BorderSizePixel = 0,
		Parent = root,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}),
	})

	local element = { Type = "SeparatorText", Frame = root }

	function element:SetText(value)
		label.Text = tostring(value or "")
	end

	function element:Destroy()
		root:Destroy()
	end

	if registry and window then
		registry:Add(window:OnTheme(function()
			line.BackgroundColor3 = Theme.Separator
			line.BackgroundTransparency = Theme.SeparatorTransparency
			label.TextColor3 = Theme.TextMuted
			label.TextTransparency = Theme.TextMutedTransparency
			label.BackgroundColor3 = Theme.Bg
			label.BackgroundTransparency = Theme.BgTransparency
		end))
	end

	return element
end
end

__M[41] = function() --[[ Elements/Slider ]]
--!nocheck
--[[
    Slider · 滑块
    钳制/取整放在 State 的 Normalize 里，所以外部 SetValue 也一定是合法值。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = __require(15)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()

	local minValue = tonumber(config.Min) or 0
	local maxValue = tonumber(config.Max) or 100
	local rounding = tonumber(config.Rounding) or 0
	local dragging = false

	-- 数值框：可以直接点进去输入精确值
	local valueBox = Creator.New("TextBox", {
		Name = "Value",
		Text = tostring(minValue),
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.TextMuted,
		TextTransparency = Theme.TextMutedTransparency,
		TextXAlignment = Enum.TextXAlignment.Right,
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		LayoutOrder = 1,
		Parent = card.Slot,
	})

	local rail = Creator.New("Frame", {
		Name = "Rail",
		Size = UDim2.fromOffset(110, 4),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		Parent = card.Slot,
	})

	local fill = Creator.New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = Theme.AccentTransparency,
		BorderSizePixel = 0,
		Parent = rail,
	})

	local knob = Creator.New("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(8, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = Theme.AccentTransparency,
		BorderSizePixel = 0,
		Parent = rail,
	})
	Creator.Corner(knob, Tokens.Radius)

	local slider = { Type = "Slider", Value = minValue, ValueBox = valueBox }

	local function formatValue(number)
		if rounding <= 0 then
			return tostring(math.floor(number + 0.5))
		end
		local multiplier = 10 ^ rounding
		return tostring(math.floor(number * multiplier + 0.5) / multiplier)
	end

	local function isFocused()
		local ok, focused = pcall(function()
			return valueBox:IsFocused()
		end)
		return ok and focused == true
	end

	local function render(value)
		slider.Value = value

		local ratio = 0
		if maxValue ~= minValue then
			ratio = math.clamp((value - minValue) / (maxValue - minValue), 0, 1)
		end

		fill.Size = UDim2.fromScale(ratio, 1)
		knob.Position = UDim2.fromScale(ratio, 0.5)

		-- 正在输入时不要覆盖用户打的字
		if not isFocused() then
			valueBox.Text = formatValue(value)
		end
	end

	state:Define(key, {
		Default = tonumber(config.Default) or minValue,		Save = config.Name ~= nil,
		Normalize = function(value)
			value = tonumber(value) or minValue
			if rounding > 0 then
				local multiplier = 10 ^ rounding
				value = math.floor(value * multiplier + 0.5) / multiplier
			else
				value = math.floor(value + 0.5)
			end
			return math.clamp(value, minValue, maxValue)
		end,
		Setter = function(value)
			render(value)
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	local function updateFromX(x)
		local absolute = rail.AbsolutePosition
		local width = rail.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local ratio = math.clamp((x - absolute.X) / width, 0, 1)
		state:Set(key, minValue + (maxValue - minValue) * ratio)
	end

	card.Registry:Connect(rail.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			updateFromX(input.Position.X)
		end
	end)

	card.Registry:Connect(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		updateFromX(input.Position.X)
	end)

	card.Registry:Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)

	-- 点数值框 → 输入精确值（回车或失焦生效）
	card.Registry:Connect(valueBox.FocusLost, function()
		local typed = tonumber(valueBox.Text)
		if typed then
			state:Set(key, typed)
		else
			render(state:Get(key))
		end
	end)

	function slider:GetValueBox()
		return valueBox
	end

	function slider:SetValue(value)
		state:Set(key, value, true)
	end

	function slider:GetValue()
		return state:Get(key)
	end

	function slider:OnChanged(callback)
		return state:On(key, callback)
	end

	function slider:GetKey()
		return key
	end

	function slider:Destroy()
		card.Frame:Destroy()
	end

	card.Registry:Add(card.Window:OnTheme(function()
		rail.BackgroundColor3 = Theme.AccentDim
		fill.BackgroundColor3 = Theme.Accent
		knob.BackgroundColor3 = Theme.Accent
		valueBox.TextColor3 = Theme.TextMuted
		valueBox.TextTransparency = Theme.TextMutedTransparency
		render(state:Get(key))
	end))

	return slider
end
end

__M[42] = function() --[[ Elements/Table ]]
--!nocheck
--[[
    Table · 表格
    Section:Table {
        Columns = { "名称", "数值" },
        Rows = { { "A", "1" }, { "B", "2" } },
        Height = 160,
    }
]]

local Creator = __require(15)
local Theme = __require(46)
local Tokens = __require(49)

local ROW_HEIGHT = 24
local HEADER_HEIGHT = 24

return function(parent, config, registry, window)
	local root = Creator.New("Frame", {
		Name = "Table",
		Size = UDim2.new(1, 0, 0, tonumber(config.Height) or 160),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.BgTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	})
	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = root,
	})

	local header = Creator.New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		Parent = root,
	})

	local body = Creator.New("ScrollingFrame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT),
		Position = UDim2.fromOffset(0, HEADER_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = Tokens.Scrollbar,
		ScrollBarImageColor3 = Theme.Scrollbar,
		ScrollBarImageTransparency = Theme.ScrollbarTransparency,
		Parent = root,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local element = { Type = "Table", Frame = root, Body = body, Header = header }

	local function clearRows()
		for _, child in ipairs(body:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for _, child in ipairs(header:GetChildren()) do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
	end

	local function buildHeader(columns)
		local count = math.max(#columns, 1)
		for index, text in ipairs(columns) do
			Creator.New("TextLabel", {
				Text = tostring(text),
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				BackgroundTransparency = 1,
				Position = UDim2.fromScale((index - 1) / count, 0),
				Size = UDim2.fromScale(1 / count, 1),
				Parent = header,
			}, {
				Creator.New("UIPadding", { PaddingLeft = UDim.new(0, 8) }),
			})
		end
	end

	local function buildRows(columns, rows)
		local count = math.max(#columns, 1)
		for rowIndex, row in ipairs(rows or {}) do
			local rowFrame = Creator.New("Frame", {
				Name = "Row" .. rowIndex,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = (rowIndex % 2 == 0) and 0.95 or 1,
				BorderSizePixel = 0,
				LayoutOrder = rowIndex,
				Parent = body,
			})

			for columnIndex = 1, count do
				Creator.New("TextLabel", {
					Text = tostring(row[columnIndex] or ""),
					FontFace = Creator.Font(),
					TextSize = Tokens.FontSizeSmall,
					TextColor3 = Theme.Text,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					BackgroundTransparency = 1,
					Position = UDim2.fromScale((columnIndex - 1) / count, 0),
					Size = UDim2.fromScale(1 / count, 1),
					Parent = rowFrame,
				}, {
					Creator.New("UIPadding", { PaddingLeft = UDim.new(0, 8) }),
				})
			end
		end
	end

	local columns = config.Columns or { "列" }
	local rows = config.Rows or {}

	buildHeader(columns)
	buildRows(columns, rows)

	function element:SetRows(nextRows)
		rows = nextRows or {}
		for _, child in ipairs(body:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		buildRows(columns, rows)
	end

	function element:SetColumns(nextColumns, nextRows)
		columns = nextColumns or columns
		for _, child in ipairs(header:GetChildren()) do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		buildHeader(columns)
		element:SetRows(nextRows or rows)
	end

	function element:Destroy()
		root:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			root.BackgroundColor3 = Theme.Bg
			stroke.Color = Theme.Border
			header.BackgroundColor3 = Theme.AccentDim
			for _, child in ipairs(header:GetChildren()) do
				if child:IsA("TextLabel") then
					child.TextColor3 = Theme.Text
				end
			end
			for _, rowFrame in ipairs(body:GetChildren()) do
				if rowFrame:IsA("Frame") then
					rowFrame.BackgroundColor3 = Theme.Accent
					for _, label in ipairs(rowFrame:GetChildren()) do
						if label:IsA("TextLabel") then
							label.TextColor3 = Theme.Text
						end
					end
				end
			end
		end))
	end

	return element
end
end

__M[43] = function() --[[ Elements/Toggle ]]
--!nocheck
--[[
    Toggle · 开关
    值存在 Library.State 里，控件本身只负责画。
]]

local Creator = __require(15)
local Motion = __require(18)
local Safe = __require(21)
local Theme = __require(46)
local Tokens = __require(49)

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()

	local track = Creator.New("Frame", {
		Name = "Track",
		Size = UDim2.fromOffset(30, 14),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		Parent = card.Slot,
	})
	Creator.Corner(track, Tokens.Radius)
	local stroke = Creator.Stroke(track, Theme.Border, Theme.BorderTransparency, Tokens.Border)

	local knob = Creator.New("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(12, 12),
		Position = UDim2.fromOffset(1, 1),
		BackgroundColor3 = Theme.Text,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		Parent = track,
	})
	Creator.Corner(knob, Tokens.Radius)

	local toggle = { Type = "Toggle", Value = false }

	local function render(value, animate)
		toggle.Value = value

		local trackProps
		if value then
			trackProps = {
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = Theme.AccentTransparency,
			}
		else
			trackProps = {
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
			}
		end

		local knobProps = {
			Position = UDim2.fromOffset(value and 17 or 1, 1),
			BackgroundTransparency = 0,
		}

		if animate then
			Motion.To(track, trackProps, Tokens.AnimFast)
			Motion.To(knob, knobProps, Tokens.AnimFast)
		else
			Motion.Set(track, trackProps)
			Motion.Set(knob, knobProps)
		end

		Motion.Set(stroke, { Color = value and Theme.Accent or Theme.Border })
	end

	state:Define(key, {
		Default = config.Default == true,
		Save = config.Name ~= nil,
		Normalize = function(value)
			return value == true
		end,
		Setter = function(value)
			render(value, true)
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	-- 只有点在开关本身才切换（不再整行点击）
	local hit = Creator.New("TextButton", {
		Name = "Hit",
		Text = "",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(46, 24),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = 3,
		Parent = track,
	})

	card.Registry:Connect(hit.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			state:Set(key, not state:Get(key))
		end
	end)

	card.Registry:Add(card.Window:OnTheme(function()
		render(state:Get(key), false)
	end))

	function toggle:SetValue(value)
		state:Set(key, value, true)
	end

	function toggle:GetValue()
		return state:Get(key)
	end

	function toggle:OnChanged(callback)
		return state:On(key, callback)
	end

	function toggle:GetKey()
		return key
	end

	function toggle:Destroy()
		card.Frame:Destroy()
	end

	return toggle
end
end

__M[44] = function() --[[ Elements/Tree ]]
--!nocheck
--[[
    Tree · 折叠树
    Section:Tree {
        Nodes = {
            { Text = "Aimbot", Children = { { Text = "FOV" }, { Text = "Smooth" } } },
            { Text = "ESP" },
        },
    }
    点父节点前面的三角展开/收起。
]]

local Creator = __require(15)
local Motion = __require(18)
local Theme = __require(46)
local Tokens = __require(49)

local ROW_HEIGHT = 24
local INDENT = 14

return function(parent, config, registry, window)
	local root = Creator.New("Frame", {
		Name = "Tree",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = parent,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 2),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local element = { Type = "Tree", Frame = root }
	local order = 0

	local function buildNodes(nodes, container, depth)
		for _, node in ipairs(nodes or {}) do
			order = order + 1
			local nodeOrder = order
			local hasChildren = type(node.Children) == "table" and #node.Children > 0

			local row = Creator.New("TextButton", {
				Name = "Node",
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				LayoutOrder = nodeOrder,
				Parent = container,
			})

			Creator.New("UIPadding", {
				PaddingLeft = UDim.new(0, depth * INDENT),
				Parent = row,
			})

			if hasChildren then
				Creator.New("TextLabel", {
					Name = "Arrow",
					Text = "▾",
					FontFace = Creator.Font(),
					TextSize = 10,
					TextColor3 = Theme.TextMuted,
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(12, ROW_HEIGHT),
					Parent = row,
				})
			end

			Creator.New("TextLabel", {
				Name = "Label",
				Text = tostring(node.Text or "节点"),
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(hasChildren and 14 or 0, 0),
				Size = UDim2.new(1, hasChildren and -14 or 0, 1, 0),
				Parent = row,
			})

			window._reg:Connect(row.MouseEnter, function()
				Motion.To(row, { BackgroundColor3 = Theme.RowHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
			end)
			window._reg:Connect(row.MouseLeave, function()
				Motion.To(row, { BackgroundTransparency = 1 }, Tokens.AnimFast)
			end)

			if hasChildren then
				local childContainer = Creator.New("Frame", {
					Name = "Children",
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					LayoutOrder = nodeOrder,
					Parent = container,
				}, {
					Creator.New("UIListLayout", {
						Padding = UDim.new(0, 2),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
				})

				local expanded = node.Expanded ~= false
				childContainer.Visible = expanded

				local function setExpanded(value)
					expanded = value
					childContainer.Visible = value
					local arrow = row:FindFirstChild("Arrow")
					if arrow then
						arrow.Text = value and "▾" or "▸"
					end
				end

				window._reg:Connect(row.MouseButton1Click, function()
					setExpanded(not expanded)
				end)

				buildNodes(node.Children, childContainer, depth + 1)
			end

			if type(node.Callback) == "function" then
				window._reg:Connect(row.MouseButton1Click, function()
					__require(21).Call(node.Callback)
				end)
			end
		end
	end

	local function clear()
		for _, child in ipairs(root:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		order = 0
	end

	buildNodes(config.Nodes, root, 0)

	function element:SetNodes(nodes)
		clear()
		buildNodes(nodes, root, 0)
	end

	function element:Destroy()
		root:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			for _, node in ipairs(root:GetDescendants()) do
				if node:IsA("TextLabel") then
					if node.Name == "Arrow" then
						node.TextColor3 = Theme.TextMuted
					else
						node.TextColor3 = Theme.Text
					end
				elseif node:IsA("TextButton") then
					node.BackgroundColor3 = Theme.Accent
				end
			end
		end))
	end

	return element
end
end

__M[45] = function() --[[ Elements/Vector ]]
--!nocheck
--[[
    Vector · 多分量数值（Vector2 / Vector3）

    Section:Vector2 { Text = "位置", Default = Vector2.new(0, 0) }
    Section:Vector3 { Text = "速度", Increment = 0.1 }

    每个分量都是 NumberField：可拖动、可双击输入。
]]

local NumberField = __require(19)
local Safe = __require(21)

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
end

__M[46] = function() --[[ Theme ]]
--!nocheck
-- Theme · 当前生效的调色板（一张会被原地改写的表）
-- 组件只读这里；切换主题走 ThemeManager，不要直接改这张表。
return __require(25).palette
end

__M[47] = function() --[[ Themes/Dark ]]
--!nocheck
-- 深色主题（由主题色推导出来的蓝底，不再写死"经典 ImGui"配色）
-- 数值 = ThemeFactory.Build(Color3.fromRGB(86, 156, 255), "Dark") 的结果，
-- 也就是「模式 = 经典」时，主题色为默认蓝时推导出来的整套颜色。
-- 只放颜色，不放逻辑；改配色改这里，或者用 Library:RegisterTheme 自己加一套。

return {
	Bg = Color3.fromRGB(31, 38, 48),
	BgTransparency = 0,
	Border = Color3.fromRGB(76, 81, 90),
	BorderTransparency = 0,

	TitleBg = Color3.fromRGB(52, 83, 127),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(57, 95, 148),
	TitleBgActiveTransparency = 0,

	Panel = Color3.fromRGB(36, 50, 69),
	PanelTransparency = 0,

	Text = Color3.fromRGB(242, 244, 248),
	TextTransparency = 0,
	TextMuted = Color3.fromRGB(150, 156, 166),
	TextMutedTransparency = 0,

	Accent = Color3.fromRGB(86, 156, 255),
	AccentTransparency = 0,
	AccentDim = Color3.fromRGB(44, 66, 98),
	AccentDimTransparency = 0,

	RowHover = Color3.fromRGB(39, 55, 77),
	RowHoverTransparency = 0,
	RowPress = Color3.fromRGB(47, 73, 110),
	RowPressTransparency = 0,
	RowSelectedTransparency = 0,

	ButtonHover = Color3.fromRGB(61, 103, 162),
	TabHover = Color3.fromRGB(44, 66, 98),

	Tab = Color3.fromRGB(39, 55, 77),
	TabTransparency = 0,
	TabActive = Color3.fromRGB(54, 88, 135),
	TabActiveTransparency = 0,
	TabHoverTransparency = 0,

	Separator = Color3.fromRGB(71, 77, 86),
	SeparatorTransparency = 0,
	Scrollbar = Color3.fromRGB(94, 99, 106),
	ScrollbarTransparency = 0,
}
end

__M[48] = function() --[[ Themes/Light ]]
--!nocheck
-- 浅色主题（全不透明版本）
-- 键名必须和 Dark 完全一致，否则切换时会有属性残留。
-- 所有 *Transparency 都是 0；半透明效果改成"预先混好色的实色"。

return {
	-- 窗口（纯白）
	Bg = Color3.fromRGB(255, 255, 255),
	BgTransparency = 0,
	Border = Color3.fromRGB(196, 198, 204),
	BorderTransparency = 0,

	TitleBg = Color3.fromRGB(244, 245, 247),
	TitleBgTransparency = 0,
	TitleBgActive = Color3.fromRGB(226, 231, 240),
	TitleBgActiveTransparency = 0,

	Panel = Color3.fromRGB(252, 252, 253),
	PanelTransparency = 0,

	Text = Color3.fromRGB(22, 23, 26),
	TextTransparency = 0,
	TextMuted = Color3.fromRGB(112, 114, 122),
	TextMutedTransparency = 0,

	Accent = Color3.fromRGB(61, 133, 224),
	AccentTransparency = 0,
	AccentDim = Color3.fromRGB(218, 231, 248),
	AccentDimTransparency = 0,

	-- 行
	RowHover = Color3.fromRGB(232, 240, 251),
	RowHoverTransparency = 0,
	RowPress = Color3.fromRGB(204, 222, 245),
	RowPressTransparency = 0,
	RowSelectedTransparency = 0,

	-- 按钮 / 悬停（实色，不用透明度）
	ButtonHover = Color3.fromRGB(190, 214, 244),
	TabHover = Color3.fromRGB(218, 228, 242),

	-- Tab
	Tab = Color3.fromRGB(234, 239, 246),
	TabTransparency = 0,
	TabActive = Color3.fromRGB(198, 218, 246),
	TabActiveTransparency = 0,
	TabHoverTransparency = 0,

	Separator = Color3.fromRGB(223, 225, 230),
	SeparatorTransparency = 0,
	Scrollbar = Color3.fromRGB(196, 198, 204),
	ScrollbarTransparency = 0,
}
end

__M[49] = function() --[[ Tokens ]]
--!nocheck
--[[
    Tokens · 尺寸与动效常量（跟颜色无关，改风格改这里）
    A 风格（Iris 工具风）的关键：0 圆角、1px 描边、等宽字体、高密度
]]

return {
	-- 字体：Code = 等宽，这是 A 风格气质的来源
	-- 可选：Code / RobotoMono / Gotham / BuilderSans
	Font = "Code",
	FontSize = 13,
	FontSizeSmall = 11,

	-- 尺寸（ImGui 默认节奏；手机端见 RowHeightMobile）
	Radius = 0, -- A 风格 = 0；想变圆润改成 4 或 8
	Border = 1,
	TitleHeight = 26,
	TabHeight = 28,
	RowHeight = 30,
	RowHeightMobile = 38,
	Padding = 8,
	PaddingMobile = 10,
	Gap = 4,
	Scrollbar = 3,


	-- 动效（秒）
	Anim = 0.14,
	AnimFast = 0.08,
}
end

__M[50] = function() --[[ Version ]]
--!nocheck
-- 唯一版本号来源：改这里，打包器会自动写进产物头部
return "0.30.0"
end

return __require(1)
