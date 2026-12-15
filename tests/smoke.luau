--!nocheck
--[[
    冒烟测试：在模拟环境里把整个库跑一遍，验证：
      1. require 图能全部解析（打包器正确性）
      2. Window / Tab / Section / Card / Toggle / Slider / Button 能构造
      3. Options 写入、SetValue / GetValue、切 Tab、最小化、销毁
    由 tests/run_smoke.py 拼装执行，不会在真实 Roblox 里跑。
]]

local failures = {}

local function check(name, fn)
	local ok, err = pcall(fn)
	if ok then
		print("  PASS  " .. name)
	else
		print("  FAIL  " .. name .. "  ->  " .. tostring(err))
		table.insert(failures, name)
	end
end

local Library
check("加载单文件", function()
	Library = loadBundle()
	assert(type(Library) == "table", "返回的不是表")
	assert(Library.Version, "缺少 Version")
end)

local Window
check("创建窗口", function()
	Window = Library:Window {
		Title = "Smoke Test",
		Size = UDim2.fromOffset(620, 420),
	}
	assert(type(Window) == "table")
	assert(#Library.Windows == 1, "窗口未登记")
end)

local Tab1, Tab2
check("创建 Tab", function()
	Tab1 = Window:Tab { Name = "Combat" }
	Tab2 = Window:Tab { Name = "Visuals" }
	assert(Window.CurrentTab == Tab1, "第一个 Tab 应自动选中")
end)

local Section
check("创建 Section", function()
	Section = Tab1:Section("Aimbot")
	assert(type(Section) == "table")
end)

local Toggle, Slider
check("创建 Toggle", function()
	Toggle = Section:Toggle {
		Name = "a.enabled",
		Text = "Enabled",
		Default = false,
	}
	assert(Library.Options["a.enabled"] == false, "Options 未写入初始值")
end)

check("创建 Slider", function()
	Slider = Section:Slider {
		Name = "a.fov",
		Text = "FOV",
		Min = 0,
		Max = 360,
		Default = 90,
		Rounding = 0,
	}
	assert(Library.Options["a.fov"] == 90, "Slider 初值错误: " .. tostring(Library.Options["a.fov"]))
end)

check("创建小数 Slider", function()
	local smooth = Section:Slider {
		Name = "a.smooth",
		Text = "Smooth",
		Min = 0,
		Max = 1,
		Default = 0.25,
		Rounding = 2,
	}
	assert(math.abs(Library.Options["a.smooth"] - 0.25) < 1e-6, "小数初值错误")
	smooth:SetValue(0.333)
	assert(math.abs(Library.Options["a.smooth"] - 0.33) < 1e-6, "Rounding=2 结果错误: " .. tostring(Library.Options["a.smooth"]))
end)

check("创建 Button", function()
	local fired = false
	Section:Button {
		Text = "Go",
		Callback = function()
			fired = true
		end,
	}
	assert(fired == false)
end)

local Dropdown
check("创建 Dropdown（1000 项）", function()
	local values = {}
	for i = 1, 1000 do
		values[i] = "item_" .. i
	end
	Dropdown = Section:Dropdown {
		Name = "a.target",
		Text = "Target",
		Values = values,
		Searchable = true,
		Default = "item_5",
	}
	assert(Dropdown:GetValue() == "item_5", "默认值未生效: " .. tostring(Dropdown:GetValue()))
	assert(Library.Options["a.target"] == "item_5", "Options 未写入")
end)

check("打开下拉（虚拟列表）", function()
	Dropdown:Open()
	assert(Dropdown.Opened == true)
	assert(#Dropdown.Rows > 0, "没有创建行")
	assert(#Dropdown.Rows <= 20, "行实例太多，虚拟化失效: " .. #Dropdown.Rows)
	print("        1000 项只建了 " .. #Dropdown.Rows .. " 行")
end)

check("下拉面板的宽度/文字不能塌陷", function()
	local panel = Dropdown.Panel
	local canvas = Dropdown.Canvas
	assert(panel ~= nil and canvas ~= nil, "面板没有暴露出来")
	assert(canvas.Size.X.Scale == 1, "画布宽度没跟随滚动区（行会宽 0、文字被压成线）")

	local visible = 0
	for _, row in ipairs(Dropdown.Rows) do
		if row.Frame.Visible then
			visible = visible + 1
			assert(row.Label.Text ~= "", "行文字是空的")
		end
	end
	assert(visible > 0, "一行都没显示")
end)

check("关闭下拉", function()
	Dropdown:Close()
	assert(Dropdown.Opened == false)
end)

check("单选切换", function()
	Dropdown:Open()
	Dropdown:SetValue("item_900")
	assert(Dropdown:GetValue() == "item_900")
	assert(Library.Options["a.target"] == "item_900")
	Dropdown:Close()
end)

check("多选", function()
	local dropdown = Section:Dropdown {
		Name = "a.multi",
		Text = "Multi",
		Values = { "alpha", "bravo", "charlie" },
		Multi = true,
		Default = { "alpha" },
	}
	local value = dropdown:GetValue()
	assert(value.alpha == true and value.bravo == nil, "多选默认值错误")

	dropdown:SetValue({ bravo = true, charlie = true })
	value = dropdown:GetValue()
	assert(value.bravo == true and value.charlie == true and value.alpha == nil, "多选 SetValue 错误")
end)

-- ===== 新控件 =====
check("Input：长度与数字过滤", function()
	local name = Section:Input { Name = "a.name", Text = "Name", Default = "hello", MaxLength = 8 }
	assert(Library.Options["a.name"] == "hello", "初值错误")

	name:SetValue("1234567890")
	assert(#Library.Options["a.name"] == 8, "MaxLength 失效: " .. tostring(#Library.Options["a.name"]))

	local numeric = Section:Input { Text = "Num", Default = "1", Numeric = true }
	numeric:SetValue("a1b2c3")
	assert(numeric:GetValue() == "123", "数字过滤失效: " .. tostring(numeric:GetValue()))
end)

check("Keybind：键位读写与状态", function()
	local keybind = Section:Keybind { Name = "a.key", Text = "Key", Default = "RightControl", Mode = "Toggle" }
	assert(Library.Options["a.key"] == "RightControl", "初值错误")

	keybind:SetValue("MB2")
	assert(Library.Options["a.key"] == "MB2", "SetValue 失效")
	assert(keybind:GetState() == false, "Toggle 初始状态应为 false")
end)

check("Colorpicker：颜色读写", function()
	local picker = Section:Colorpicker {
		Name = "a.color",
		Text = "Color",
		Default = Color3.fromRGB(96, 205, 255),
	}
	assert(picker:GetValue() ~= nil, "没有初始颜色")

	picker:SetValue(Color3.fromRGB(255, 0, 0))
	local color = picker:GetValue()
	assert(color.R > 0.9 and color.G < 0.1, "颜色设置失败")
end)

-- ===== 状态层 =====
check("State：归一化 / 监听 / 静默", function()
	local state = Library.State
	state:Define("test.number", {
		Default = 1,
		Normalize = function(value)
			return math.floor(value)
		end,
	})
	assert(state:Get("test.number") == 1, "默认值错误")

	local seen
	state:On("test.number", function(value)
		seen = value
	end)

	state:Set("test.number", 5.9)
	assert(state:Get("test.number") == 5, "Normalize 未生效: " .. tostring(state:Get("test.number")))
	assert(seen == 5, "监听未触发")

	state:Set("test.number", 9, true)
	assert(state:Get("test.number") == 9)
	assert(seen == 5, "silent 不应触发监听")
end)

check("Options 代理读写", function()
	Library.Options["proxy.test"] = true
	assert(Library.Options["proxy.test"] == true)
	Library.Options["proxy.test"] = false
	assert(Library.Options["proxy.test"] == false)
end)

-- ===== 存档 =====
check("存档：保存 / 读取 / 列表 / 删除", function()
	local save = Library.SaveManager
	assert(save.HasFilesystem, "测试环境应启用假文件系统")
	save:SetFolder("MyUI/test")

	local savedValue = Library.Options["a.target"]
	local ok, err = save:Save("unit")
	assert(ok, "保存失败: " .. tostring(err))

	local content = readfile("MyUI/test/unit.luau")
	assert(type(content) == "string" and #content > 0, "文件内容为空")
	assert(string.find(content, "a.target", 1, true), "存档里没有 a.target")
	assert(not string.find(content, "__anon_", 1, true), "匿名控件不该被存档")

	local names = save:List()
	assert(#names == 1 and names[1] == "unit", "列表错误")

	Library.Options["a.target"] = "changed"
	assert(Library.Options["a.target"] == "changed")

	local ok2, err2 = save:Load("unit")
	assert(ok2, "读取失败: " .. tostring(err2))
	assert(Library.Options["a.target"] == savedValue, "未恢复: " .. tostring(Library.Options["a.target"]))

	local ok3 = save:Delete("unit")
	assert(ok3, "删除失败")
	assert(#save:List() == 0, "删除后列表不为空")
end)

check("Toggle SetValue / GetValue", function()
	Toggle:SetValue(true)
	assert(Toggle:GetValue() == true)
	assert(Library.Options["a.enabled"] == true, "SetValue 未同步到 Options")
	Toggle:SetValue(false)
	assert(Library.Options["a.enabled"] == false)
end)

check("Slider SetValue 钳制", function()
	Slider:SetValue(999)
	assert(Slider:GetValue() == 360, "上限钳制失败: " .. tostring(Slider:GetValue()))
	Slider:SetValue(-50)
	assert(Slider:GetValue() == 0, "下限钳制失败: " .. tostring(Slider:GetValue()))
end)

check("切换 Tab", function()
	Window:SelectTab(Tab2)
	assert(Window.CurrentTab == Tab2)
	Window:SelectTab(Tab2)
	assert(Window.CurrentTab == Tab2, "重复选择不应出错")
end)

check("无 Name 的快捷写法", function()
	local flat = Tab2:Toggle { Text = "Box", Default = true }
	assert(type(flat) == "table")
end)

check("最小化 / 聚焦", function()
	Window:Minimize()
	assert(Window.Minimized == true)
	Window:Minimize()
	assert(Window.Minimized == false)
	Window:SetFocused(true)
	assert(Window.Focused == true)
	Window:SetFocused(true)
	Window:SetFocused(false)
end)

check("销毁清理", function()
	Window:Destroy()
	assert(#Library.Windows == 0, "销毁后窗口仍在列表里")
	assert(Window.Destroyed == true)
end)

check("主题热切换", function()
	local window = Library:Window { Title = "ThemeTest", Size = UDim2.fromOffset(400, 300) }
	local darkText = Library.Theme.Text
	local darkR, darkG, darkB = darkText.R, darkText.G, darkText.B

	local ok, err = Library:SetTheme("Light")
	assert(ok, "切换失败: " .. tostring(err))
	assert(Library:GetTheme() == "Light")
	assert(Library.Theme.Text ~= darkText or Library.Theme.Text.R ~= darkR, "调色板没变")
	assert(window.Title.TextColor3 == Library.Theme.Text, "窗口标题没重新应用主题")
	assert(#Library:Themes() == 2, "主题数量不对")

	assert(Library:SetTheme("Dark"), "切回失败")
	assert(
		Library.Theme.Text.R == darkR and Library.Theme.Text.G == darkG and Library.Theme.Text.B == darkB,
		"没切回深色"
	)
	window:Destroy()
end)

check("旧的 Tooltip 配置被忽略但不报错", function()
	local window = Library:Window { Title = "NoTip", Size = UDim2.fromOffset(400, 300) }
	local tab = window:Tab { Name = "T" }
	local toggle = tab:Toggle { Text = "带旧配置", Tooltip = "这个字段现在会被忽略" }
	assert(toggle ~= nil, "创建失败")
	toggle:SetValue(true)
	assert(Library.Options[toggle:GetKey()] == true, "值没写进 State")
	window:Destroy()
end)

check("手机端适配工具", function()
	assert(Library.Device.IsMobile() == false, "测试环境应识别为桌面")
	assert(Library.Device.RowHeight() == Library.Tokens.RowHeight, "桌面行高不对")
	local size = Library.Device.DefaultWindowSize()
	assert(size.X and size.X.Offset == 640, "桌面默认宽度不对")
end)

check("Paragraph / Divider", function()
	local paragraph = Section:Paragraph { Text = "这是一段多行说明\n第二行" }
	assert(paragraph:GetText():find("多行", 1, true) ~= nil, "文字没设置")
	paragraph:SetText("改了")
	assert(paragraph:GetText() == "改了")

	local divider = Section:Divider()
	assert(divider.Frame ~= nil, "分隔线没创建")
end)

check("Notify / Toast", function()
	local toast = Library:Notify {
		Title = "已保存",
		Content = "配置 pvp",
		Duration = 0, -- 不自动关闭，方便断言
		Type = "success",
	}
	assert(toast ~= nil, "没有返回 toast")
	assert(Library.Toast ~= nil, "别名没挂上")
	assert(toast.Card ~= nil, "toast 卡片没创建")
	toast.Close()
end)

check("Watermark", function()
	local widget = Library:Watermark { Position = UDim2.fromOffset(20, 20) }
	assert(widget ~= nil, "没创建")
	assert(widget.Label ~= nil, "没有文字")
	assert(widget.Label.Text:find("MyUI v", 1, true) ~= nil, "水印文字不对: " .. tostring(widget.Label.Text))
	widget:Destroy()
	widget:Destroy() -- 重复销毁不应报错
end)

check("通知强调条不能撑爆卡片", function()
	local toast = Library:Notify { Title = "T", Content = "C", Duration = 0, Type = "error" }
	assert(toast.Accent ~= nil, "没有强调条")
	assert(toast.Accent.Size.Y.Scale == 0, "强调条用了百分比高度（会把卡片撑爆）")
	assert(toast.Accent.Size.Y.Offset <= 4, "强调条太高")
	toast.Close()
end)

check("通知刷屏不会死循环（上限 4 条）", function()
	local toasts = {}
	for index = 1, 8 do
		toasts[index] = Library:Notify {
			Title = "T" .. index,
			Content = "C",
			Duration = 0,
		}
	end
	assert(Library.Toast ~= nil)
	local count = 0
	for _, toast in ipairs(toasts) do
		if toast and not toast.Closed then
			count = count + 1
		end
	end
	assert(count <= 4, "同时存在的通知超过上限: " .. tostring(count))
end)

check("搜索：索引 / 匹配 / 跳转", function()
	local window = Library:Window { Title = "SearchTest", Size = UDim2.fromOffset(500, 400) }
	local tabA = window:Tab { Name = "AAA" }
	local sectionA = tabA:Section("分组一")
	sectionA:Toggle { Text = "Alpha Toggle" }
	sectionA:Slider { Text = "Beta Slider", Max = 10 }

	local tabB = window:Tab { Name = "BBB" }
	tabB:Button { Text = "Gamma Button", Callback = function() end }

	assert(#window._searchIndex >= 3, "索引没登记: " .. tostring(#window._searchIndex))

	local results = window:Search("beta")
	assert(#results >= 1, "没搜到 beta")
	assert(string.find(results[1].Path, "AAA", 1, true) ~= nil, "路径不对: " .. tostring(results[1].Path))

	assert(#window:Search("zzzzz") == 0, "不该有结果")
	assert(#window:Search("") == 0, "空查询不该有结果")

	window:SelectTab(tabB)
	assert(window.CurrentTab == tabB)

	local beta = window:Search("beta")[1]
	assert(window:Reveal(beta) == true, "跳转失败")
	assert(window.CurrentTab == tabA, "没切回 beta 所在的 Tab")

	window:Destroy()
end)

check("搜索视图铺在窗口内部", function()
	local window = Library:Window { Title = "PanelTest", Size = UDim2.fromOffset(500, 400) }
	local tab = window:Tab { Name = "Many" }
	local section = tab:Section("列表")
	for index = 1, 20 do
		section:Toggle { Text = "Item " .. index }
	end

	window.SearchUI:SetQuery("item")

	local view = window.SearchUI.Panel
	assert(view ~= nil, "视图没创建")
	assert(view.Visible == true, "视图没显示")
	assert(view.Size.X.Scale == 1, "视图应该铺满窗口宽度")
	assert(view.Position.Y.Offset == Library.Tokens.TitleHeight + 1, "视图应紧贴标题栏下方")

	local visible = 0
	for _, row in ipairs(window.SearchUI.Rows) do
		if row.Frame.Visible then
			visible = visible + 1
		end
	end
	assert(visible <= 10, "结果行数超过上限: " .. tostring(visible))

	window:Destroy()
end)

check("滑块数值可以直接输入", function()
	local window = Library:Window { Title = "SliderInput", Size = UDim2.fromOffset(500, 400) }
	local tab = window:Tab { Name = "A" }
	local slider = tab:Slider { Text = "精确值", Min = 0, Max = 100, Default = 10 }

	local valueBox = slider:GetValueBox()
	assert(valueBox ~= nil, "数值框没创建")

	valueBox.Text = "42"
	valueBox.FocusLost:Fire(true)
	assert(slider:GetValue() == 42, "没应用输入值: " .. tostring(slider:GetValue()))

	valueBox.Text = "abc"
	valueBox.FocusLost:Fire(true)
	assert(slider:GetValue() == 42, "非法输入不应该改值")

	window:Destroy()
end)

check("通知强调色跟随主题", function()
	Library:ApplyBaseColor(Color3.fromRGB(255, 0, 0))
	local toast = Library:Notify { Title = "T", Content = "C", Duration = 0 }
	assert(toast.Accent.BackgroundColor3.R > 0.9, "通知没跟随主题色")
	toast.Close()
	Library:SetTheme("Dark")
end)

check("窗口几何：设置 / 读取", function()
	local window = Library:Window { Title = "Geo", Size = UDim2.fromOffset(600, 400) }
	assert(window:SetGeometry { X = 120, Y = 80, Width = 700, Height = 520 }, "设置失败")
	assert(window.Root.Size.X.Offset == 700, "宽度没生效")
	assert(window.Root.Position.Y.Offset == 80, "位置没生效")

	local geometry = window:GetGeometry()
	assert(geometry.Width == 700 and geometry.X == 120, "读取不一致")
	window:Destroy()
end)

check("存档带上窗口位置/尺寸", function()
	local window = Library:Window { Title = "GeoSave", Size = UDim2.fromOffset(600, 400) }
	window:SetGeometry { X = 50, Y = 60, Width = 650, Height = 480 }

	local save = Library.SaveManager
	save:SetFolder("MyUI/geo-test")
	assert(save:Save("geo"), "保存失败")

	local content = readfile("MyUI/geo-test/geo.luau")
	assert(string.find(content, "Width", 1, true) ~= nil, "存档里没有尺寸")

	window:SetGeometry { X = 0, Y = 0, Width = 500, Height = 350 }
	assert(save:Load("geo"), "读取失败")
	assert(window.Root.Size.X.Offset == 650, "尺寸没恢复: " .. tostring(window.Root.Size.X.Offset))

	window:Destroy()
	save:Delete("geo")
end)

check("Tab 懒加载", function()
	local window = Library:Window { Title = "Lazy", Size = UDim2.fromOffset(500, 400) }
	local tabA = window:Tab { Name = "A" }
	local tabB = window:Tab { Name = "B" }

	local built = false
	tabB:LazySection("Lazy Group", function(section)
		built = true
		section:Toggle { Text = "Lazy Toggle" }
	end)

	assert(tabA ~= nil)
	assert(built == false, "还没切过去就构建了")

	window:SelectTab(tabB)
	assert(built == true, "切过去之后没有构建")

	window:Destroy()
end)

check("全局显示 / 隐藏", function()
	local window = Library:Window { Title = "ToggleUI", Size = UDim2.fromOffset(500, 400) }
	assert(window.Root.Visible == true, "初始应可见")

	assert(Library:SetUIVisible(false) == false, "隐藏失败")
	assert(window.Root.Visible == false, "窗口没隐藏")

	assert(Library:SetUIVisible(true) == true, "显示失败")
	assert(window.Root.Visible == true, "窗口没恢复")

	window:Destroy()
end)

check("Tab 不再有额外竖条", function()
	local window = Library:Window { Title = "NoBar", Size = UDim2.fromOffset(500, 400) }
	local tab = window:Tab { Name = "A" }
	assert(tab.Indicator == nil, "竖条应该已经删掉")
	window:Destroy()
end)

check("主题编辑器", function()
	local window = Library:Window { Title = "ThemeEdit", Size = UDim2.fromOffset(520, 420) }
	local tab = window:Tab { Name = "Theme" }
	local editor = Library.ThemeEditor

	assert(editor:Build(tab) == editor, "Build 返回值不对")

	assert(editor:SetBaseColor(Color3.fromRGB(255, 0, 0)), "设置失败")
	assert(Library.Theme.Accent.R > 0.9, "调色板没被改写")

	editor:Reset()
	window:Destroy()
end)

check("搜索：点击跳转（Reveal 冒号调用）", function()
	local window = Library:Window { Title = "ClickJump", Size = UDim2.fromOffset(500, 400) }
	local tabA = window:Tab { Name = "AlphaTab" }
	tabA:Toggle { Text = "Unique Alpha" }
	local tabB = window:Tab { Name = "BetaTab" }
	window:SelectTab(tabB)

	window.SearchUI:SetQuery("unique")
	local entry = window:Search("unique")[1]
	assert(entry ~= nil, "没搜到")

	window.SearchUI:Reveal(entry)
	assert(window.CurrentTab == tabA, "点击跳转没有切到目标 Tab")
	assert(window.SearchUI.Box.Text == "", "跳转后应该清空输入框")
	window:Destroy()
end)

check("搜索：回车不再跳转（防误触）", function()
	local window = Library:Window { Title = "NoEnter", Size = UDim2.fromOffset(500, 400) }
	local tabA = window:Tab { Name = "AlphaTab" }
	tabA:Toggle { Text = "Unique Alpha" }
	local tabB = window:Tab { Name = "BetaTab" }
	window:SelectTab(tabB)

	window.SearchUI:SetQuery("unique")
	UserInputService.InputBegan:Fire {
		UserInputType = Enum.UserInputType.Keyboard,
		KeyCode = Enum.KeyCode.Return,
		Position = Vector2.new(0, 0),
	}
	assert(window.CurrentTab == tabB, "回车不应该跳转")
	window:Destroy()
end)

check("多选下拉不再有方块标记", function()
	local window = Library:Window { Title = "NoDot", Size = UDim2.fromOffset(500, 400) }
	local tab = window:Tab { Name = "A" }
	local dropdown = tab:Dropdown { Text = "D", Values = { "x", "y" }, Multi = true }
	dropdown:Open()
	assert(dropdown.Rows[1] ~= nil, "没创建行")
	assert(dropdown.Rows[1].Dot == nil, "方块标记应该已经删掉")
	dropdown:Close()
	window:Destroy()
end)

check("窗口收起 / 展开（只留标题栏）", function()
	local window = Library:Window { Title = "Collapse", Size = UDim2.fromOffset(600, 420) }
	local fullHeight = window.Root.Size.Y.Offset

	window:SetCollapsed(true)
	assert(window.Root.Size.Y.Offset == Library.Tokens.TitleHeight + 1, "收起后高度不对: " .. tostring(window.Root.Size.Y.Offset))
	assert(window.TabBar.Visible == false, "收起后侧栏应该隐藏")
	assert(window.Content.Visible == false, "收起后内容应该隐藏")
	assert(window.CollapseButton.Text == "▶", "收起后箭头方向不对")

	window:SetCollapsed(false)
	assert(window.Root.Size.Y.Offset == fullHeight, "展开后高度没恢复")
	assert(window.TabBar.Visible == true, "展开后侧栏没恢复")
	assert(window.CollapseButton.Text == "▼", "展开后箭头方向不对")

	window:Destroy()
end)

check("一个颜色改全局", function()
	local window = Library:Window { Title = "ColorGlobal", Size = UDim2.fromOffset(520, 400) }
	local before = Library.Theme.Accent
	local beforeR, beforeG, beforeB = before.R, before.G, before.B

	assert(Library:ApplyBaseColor(Color3.fromRGB(255, 0, 0)), "应用失败")
	assert(Library.Theme.Accent.R > 0.9, "强调色没跟着变")
	assert(Library.Theme.Bg.R > Library.Theme.Bg.B, "背景没跟着色相走")

	Library:SetTheme("Dark")
	assert(
		Library.Theme.Accent.R == beforeR and Library.Theme.Accent.G == beforeG and Library.Theme.Accent.B == beforeB,
		"还原预设失败"
	)
	window:Destroy()
end)

check("确认弹窗 Dialog", function()
	local window = Library:Window { Title = "DialogTest", Size = UDim2.fromOffset(520, 400) }
	local dialog = window:Dialog {
		Title = "确认",
		Content = "确定吗？",
		Buttons = { { Title = "确定" }, { Title = "取消" } },
	}
	assert(dialog ~= nil, "没创建")
	assert(dialog.Closed == false, "刚打开的弹窗不该是关闭状态")

	dialog:Close()
	assert(dialog.Closed == true, "关闭状态没更新")

	window:Destroy()
end)

check("图片 / 表格 / 树 / 折线图", function()
	local window = Library:Window { Title = "Widgets", Size = UDim2.fromOffset(560, 460) }
	local tab = window:Tab { Name = "W" }
	local section = tab:Section("组件")

	local image = section:Image { Image = "rbxassetid://1", Height = 80 }
	assert(image.Frame ~= nil, "图片没创建")
	image:SetImage("rbxassetid://2")

	local table = section:Table { Columns = { "A", "B" }, Rows = { { "1", "2" } } }
	table:SetRows { { "3", "4" }, { "5", "6" } }

	local tree = section:Tree { Nodes = { { Text = "根", Children = { { Text = "子" } } } } }
	tree:SetNodes { { Text = "新根" } }

	local plot = section:Plot { Values = { 1, 3, 2, 5 } }
	plot:SetValues { 2, 4, 6 }

	window:Destroy()
end)

check("Tab 拖拽排序（MoveTab）", function()
	local window = Library:Window { Title = "Reorder", Size = UDim2.fromOffset(520, 400) }
	local first = window:Tab { Name = "A" }
	local second = window:Tab { Name = "B" }
	local third = window:Tab { Name = "C" }

	assert(window:MoveTab(third, 1), "移动失败")
	assert(window._tabs[1] == third and window._tabs[2] == first and window._tabs[3] == second, "顺序不对")
	assert(third.TabButton.LayoutOrder == 1, "LayoutOrder 没更新")

	window:Destroy()
end)

check("多窗口层级", function()
	local windowA = Library:Window { Title = "A", Size = UDim2.fromOffset(400, 300) }
	local windowB = Library:Window { Title = "B", Size = UDim2.fromOffset(400, 300) }

	local orderA = windowA.Gui.DisplayOrder
	windowB:SetFocused(true)
	assert(windowB.Gui.DisplayOrder > orderA, "聚焦后没有提升层级")

	windowA:Destroy()
	windowB:Destroy()
end)

check("右键菜单", function()
	local window = Library:Window { Title = "Menu", Size = UDim2.fromOffset(520, 400) }
	assert(window.ContextMenu ~= nil, "没创建")

	window.ContextMenu:Open(Vector2.new(40, 60), {
		{ Text = "复制", Callback = function() end },
		{ Text = "清空" },
	})
	assert(window.ContextMenu.Menu.Visible == true, "菜单没显示")

	window.ContextMenu:Close()
	assert(window.ContextMenu.Menu.Visible == false, "菜单没关闭")

	window:Destroy()
end)

check("标题栏不随聚焦变色", function()
	local window = Library:Window { Title = "Focus", Size = UDim2.fromOffset(500, 400) }
	local titleColor = Library.Theme.TitleBg

	window:SetFocused(true)
	assert(window.TitleBar.BackgroundColor3 == titleColor, "聚焦后标题栏颜色变了")
	window:SetFocused(false)
	assert(window.TitleBar.BackgroundColor3 == titleColor, "失焦后标题栏颜色变了")

	window:Destroy()
end)

check("可折叠分组", function()
	local window = Library:Window { Title = "Group", Size = UDim2.fromOffset(520, 400) }
	local tab = window:Tab { Name = "A" }
	local section = tab:Section("设置")

	local group = section:Group { Text = "高级选项", Expanded = false }
	group:Toggle { Text = "内部开关" }
	group:Slider { Text = "内部滑块", Max = 10 }

	assert(group.Body.Visible == false, "默认应该是收起的")

	group:SetExpanded(true)
	assert(group.Body.Visible == true, "展开失败")

	group:ToggleExpanded()
	assert(group.Body.Visible == false, "再次点击应该收起")

	window:Destroy()
end)

check("浅色模式：亮色主题色推导白底", function()
	local window = Library:Window { Title = "LightTheme", Size = UDim2.fromOffset(520, 400) }

	-- 显式传 "Light"：亮色主题色 → 白底深字（模式优先于亮度自动判断）
	Library:ApplyBaseColor(Color3.fromRGB(245, 245, 245), "Light")
	assert(Library.Theme.Bg.R > 0.8, "浅色主题背景下不对: " .. tostring(Library.Theme.Bg.R))
	assert(Library.Theme.Text.R < 0.3, "浅色主题文字应该是深色")

	Library:SetTheme("Dark")
	window:Destroy()
end)

check("Dark = ImGui 蓝 / Light = 纯白", function()
	Library:SetTheme("Dark")
	local dark = Library.Theme.Bg
	assert(dark.B > dark.R, "Dark 背景应该是 ImGui 蓝色（蓝色分量更高）")
	assert(dark.R + dark.G + dark.B > 0.15, "Dark 背景不该是纯黑")

	Library:SetTheme("Light")
	assert(Library.Theme.Bg.R == 1 and Library.Theme.Bg.G == 1 and Library.Theme.Bg.B == 1, "Light 背景应该是纯白")

	Library:SetTheme("Dark")
end)

check("主题全不透明（所有 *Transparency 归零）", function()
	local function assertOpaque(theme, label)
		for key, value in pairs(theme) do
			if type(key) == "string" and string.sub(key, -12) == "Transparency" then
				assert(value == 0, label .. " 的 " .. key .. " 不是 0: " .. tostring(value))
			end
		end
	end

	for _, name in ipairs({ "Dark", "Light" }) do
		Library:SetTheme(name)
		assertOpaque(Library.Theme, name)
	end

	Library:ApplyBaseColor(Color3.fromRGB(120, 200, 90))
	assertOpaque(Library.Theme, "基色推导（深色）")

	Library:ApplyBaseColor(Color3.fromRGB(240, 240, 240))
	assertOpaque(Library.Theme, "基色推导（浅色）")

	-- 半透明变体是同色系混出来的实色，不应再等于纯强调色
	Library:ApplyBaseColor(Color3.fromRGB(120, 200, 90))
	local accent = Library.Theme.Accent
	local dim = Library.Theme.AccentDim
	assert(dim.R ~= accent.R or dim.G ~= accent.G or dim.B ~= accent.B, "强调色底应该是混色后的实色")
	assert(Library.Theme.ButtonHover ~= nil, "缺少实色悬停色 ButtonHover")
	assert(Library.Theme.TabHover ~= nil, "缺少实色悬停色 TabHover")

	Library:SetTheme("Dark")
end)

check("浅色模式：任意主题色都保持白底", function()
	Library:SetTheme("Light")
	assert(Library.ThemeManager.Mode() == "Light", "Light 模式没识别出来")

	-- 很暗的主题色：浅色模式不能被翻成黑底
	Library:ApplyBaseColor(Color3.fromRGB(20, 20, 20))
	assert(
		Library.Theme.Bg.R > 0.9 and Library.Theme.Bg.G > 0.9 and Library.Theme.Bg.B > 0.9,
		"浅色模式被暗色主题色翻成黑底了"
	)

	Library:ApplyBaseColor(Color3.fromRGB(200, 30, 30), "Light")
	assert(Library.Theme.Bg.R > 0.9, "显式 Light 模式仍是黑底")

	-- 反过来：深色模式不能被亮色主题色翻成白底
	Library:SetTheme("Dark")
	assert(Library.ThemeManager.Mode() == "Dark", "Dark 模式没识别出来")
	Library:ApplyBaseColor(Color3.fromRGB(240, 240, 240), "Dark")
	assert(Library.Theme.Bg.R < 0.3, "深色模式被亮色主题色翻成白底")

	-- 不传 mode：跟随当前模式
	Library:SetTheme("Light")
	Library:ApplyBaseColor(Color3.fromRGB(30, 30, 30))
	assert(Library.Theme.Bg.R > 0.9, "不传 mode 时没有跟随当前浅色模式")

	Library:SetTheme("Dark")
end)

check("文件函数探测（Diagnose）", function()
	local diag = Library.ThemeLibrary:Diagnose()
	assert(type(diag) == "table", "Diagnose 没返回表")
	assert(type(diag.missing) == "table", "missing 不是表")
	assert(diag.ready == true, "mock 环境应该有文件函数，缺: " .. table.concat(diag.missing, ","))

	Library.SaveManager:_resolve()
	assert(Library.SaveManager.HasFilesystem == true, "SaveManager 文件系统探测失败")
end)

check("主题：缺键补齐 + 自定义主题透明度归零", function()
	Library:RegisterTheme("SmokeCustom", {
		Bg = Color3.fromRGB(10, 20, 30),
		BgTransparency = 0.5,
		PanelTransparency = 0.4,
		TabHoverTransparency = 0.6,
	})
	assert(Library:SetTheme("SmokeCustom"), "切换自定义主题失败")

	assert(Library.Theme.BgTransparency == 0, "BgTransparency 没归零")
	assert(Library.Theme.PanelTransparency == 0, "PanelTransparency 没归零")
	assert(Library.Theme.TabHoverTransparency == 0, "TabHoverTransparency 没归零")
	assert(Library.Theme.Accent ~= nil, "缺的键没有用 Dark 补齐")
	assert(Library.Theme.Text ~= nil, "缺的键没有用 Dark 补齐")
	assert(Library.Theme.ButtonHover ~= nil, "新键没有补齐")
	assert(Library.Theme.Scrollbar ~= nil, "缺的键没有用 Dark 补齐")

	Library:SetTheme("Dark")
end)

check("主题文件：创建 / 加载 / 默认 / 删除", function()
	local library = Library.ThemeLibrary
	assert(library ~= nil, "ThemeLibrary 没挂上")

	Library:ApplyBaseColor(Color3.fromRGB(200, 80, 60))
	assert(library:Save("SmokeTheme"), "保存失败")

	local found = false
	for _, name in ipairs(library:List()) do
		if name == "SmokeTheme" then
			found = true
		end
	end
	assert(found, "主题列表里没有新主题")

	assert(library:Load("SmokeTheme"), "加载失败")
	assert(library:SetDefault("SmokeTheme"), "设默认失败")
	assert(library:GetDefault() == "SmokeTheme", "默认主题没记录")
	assert(library:ClearDefault(), "清默认失败")
	assert(library:Delete("SmokeTheme"), "删除失败")

	Library:SetTheme("Dark")
end)

check("执行器返回完整 Windows 路径时也能认出主题/配置", function()
	local themeLibrary = Library.ThemeLibrary
	local configs = Library.SaveManager

	Library:ApplyBaseColor(Color3.fromRGB(10, 120, 200))
	assert(themeLibrary:Save("PathTest"), "主题保存失败")

	-- 模拟 Potassium 的 listfiles 返回完整路径（反斜杠）
	themeLibrary.ListFiles = function()
		return { [[C:\Users\someone\workspace\MyUI\themes\PathTest.luau]] }
	end
	local themes = themeLibrary:List()
	assert(#themes == 1 and themes[1] == "PathTest", "List 没取对文件名: " .. tostring(themes[1]))
	assert(themeLibrary:Exists("PathTest"), "Exists 认不出主题")
	assert(themeLibrary:Load("PathTest"), "Load 失败")
	themeLibrary.ListFiles = nil
	assert(themeLibrary:Delete("PathTest"), "删除失败")

	-- 名字里带路径/扩展名时要被清掉
	assert(themeLibrary:Save([[C:\somewhere\CleanName.luau]]), "带路径的名字保存失败")
	assert(themeLibrary:Exists("CleanName"), "名字没被清洗")
	assert(themeLibrary:Delete("CleanName"), "清理失败")

	-- 配置同理
	configs:SetFolder("MyUI/configs")
	assert(configs:Save([[C:\somewhere\WinCfg.luau]]), "配置保存失败")
	assert(configs:Exists("WinCfg"), "配置 Exists 失败")
	configs.ListFiles = function()
		return { [[C:\Users\someone\workspace\MyUI\configs\WinCfg.luau]] }
	end
	local configNames = configs:List()
	assert(#configNames == 1 and configNames[1] == "WinCfg", "配置 List 不对: " .. tostring(configNames[1]))
	configs.ListFiles = nil
	assert(configs:Delete("WinCfg"), "配置删除失败")

	Library:SetTheme("Dark")
end)

check("Tab:Pages 页面切换 + 新控件快捷方法", function()
	local window = Library:Window { Title = "Pages", Size = UDim2.fromOffset(560, 420) }
	local tab = window:Tab { Name = "设置" }

	local pages, switcher = tab:Pages {
		Text = "设置页面",
		Values = { "主题", "配置" },
		Default = "主题",
	}
	assert(pages["主题"] ~= nil and pages["配置"] ~= nil, "页面没创建")
	assert(switcher ~= nil, "切换下拉没创建")
	assert(pages["主题"].Frame.Visible == true, "默认页应该可见")
	assert(pages["配置"].Frame.Visible == false, "其它页应该隐藏")

	pages["主题"]:Section("主题"):Toggle { Text = "主题里的控件" }
	pages["配置"]:Section("配置"):Toggle { Text = "配置里的控件" }

	-- Tab 上的快捷方法（之前 example 调 Section 方法会报 missing）
	assert(tab:SeparatorText("排版") ~= nil, "SeparatorText 快捷方法缺失")
	local indented = tab:Indent(16)
	assert(indented ~= nil, "Indent 快捷方法缺失")
	indented:Toggle { Text = "缩进里的开关" }
	local row = tab:Row { Justify = "Left" }
	assert(row ~= nil, "Row 快捷方法缺失")
	row:SmallButton { Text = "小按钮" }

	window:Destroy()
end)

check("收起后标题栏是透明白体", function()
	local window = Library:Window { Title = "透明标题", Size = UDim2.fromOffset(500, 380) }

	window:SetCollapsed(true)
	local bg = window.TitleBar.BackgroundColor3
	assert(bg.R > 0.9 and bg.G > 0.9 and bg.B > 0.9, "收起后标题栏应该是白底")
	assert(window.TitleBar.BackgroundTransparency > 0.2, "收起后标题栏应该半透明")
	assert(window.Backdrop.Visible == false, "收起后窗口底应该隐藏（否则会挡住透明标题栏）")

	window:SetCollapsed(false)
	assert(window.Backdrop.Visible == true, "展开后窗口底应该恢复")
	assert(window.TitleBar.BackgroundTransparency == Library.Theme.TitleBgTransparency, "展开后透明度没恢复")
	assert(window.TitleBar.BackgroundColor3 == Library.Theme.TitleBg, "展开后颜色没恢复")

	window:Destroy()
end)

check("主题分享码：导出 / 解析 / 导入", function()
	local themeLibrary = Library.ThemeLibrary

	Library:ApplyBaseColor(Color3.fromRGB(120, 200, 90), "Dark")
	assert(themeLibrary:Save("ShareSource"), "保存失败")

	local code = themeLibrary:Export("ShareSource")
	assert(type(code) == "string" and string.sub(code, 1, 11) == "MYUI-THEME:", "导出格式不对")

	local palette = themeLibrary:DecodePalette(code)
	assert(palette ~= nil and palette.Accent ~= nil, "分享码解析失败")

	assert(themeLibrary:Import(code, "ShareTarget"), "导入失败")
	assert(themeLibrary:Exists("ShareTarget"), "导入后文件不存在")
	assert(Library:GetTheme() == "ShareTarget", "导入后没切换到新主题")

	themeLibrary:Delete("ShareSource")
	themeLibrary:Delete("ShareTarget")
	Library:SetTheme("Dark")
end)

check("配置会记住并恢复主题", function()
	local save = Library.SaveManager
	save:SetFolder("MyUI/theme-test")

	Library:ApplyBaseColor(Color3.fromRGB(30, 160, 90), "Dark")
	local savedAccent = Library.Theme.Accent
	local savedR, savedG, savedB = savedAccent.R, savedAccent.G, savedAccent.B

	assert(save:Save("theme-cfg"), "保存失败")

	Library:ApplyBaseColor(Color3.fromRGB(80, 140, 255), "Dark")
	assert(save:Load("theme-cfg"), "读取失败")
	assert(
		Library.Theme.Accent.R == savedR and Library.Theme.Accent.G == savedG and Library.Theme.Accent.B == savedB,
		"配置里的主题没有恢复"
	)

	save:Delete("theme-cfg")
	Library:SetTheme("Dark")
end)

check("收起时弹窗仍然居中（不被压扁到标题栏）", function()
	local window = Library:Window { Title = "DialogCollapsed", Size = UDim2.fromOffset(520, 400) }
	window:SetCollapsed(true)
	assert(window.DialogHost.Layer.Parent == window.Gui, "弹窗层应该挂在 ScreenGui 上，而不是窗口 Root")
	assert(window.DialogHost.Layer.Size.X.Scale == 1 and window.DialogHost.Layer.Size.Y.Scale == 1, "弹窗层应铺满屏幕")

	local dialog = window:Dialog { Title = "关闭界面", Content = "确定吗？", Buttons = { { Title = "确定" }, { Title = "取消" } } }
	assert(dialog.Closed == false, "弹窗没打开")
	dialog:Close()
	assert(dialog.Closed == true, "弹窗没关闭")
	window:Destroy()
end)

check("重复加载（热重载）", function()
	local second = loadBundle()
	assert(type(second) == "table")
	assert(#second.Windows == 0, "热重载后旧窗口未清理")
end)

-- ===== v0.21：Iris 移植进来的控件 =====

local NewTab = Window:Tab { Name = "v021" }
local NewSec = NewTab:Section("新控件")

check("Drag：拖动框读写 + 钳制", function()
	local drag = NewSec:Drag {
		Name = "v021.drag",
		Text = "平滑",
		Min = 0,
		Max = 20,
		Increment = 0.5,
		Default = 5,
	}
	assert(drag:GetValue() == 5, "默认值不对: " .. tostring(drag:GetValue()))

	drag:SetValue(99)
	assert(drag:GetValue() == 20, "Max 没钳住: " .. tostring(drag:GetValue()))

	drag:SetValue(-3)
	assert(drag:GetValue() == 0, "Min 没钳住: " .. tostring(drag:GetValue()))

	drag:SetValue(7.3)
	assert(drag:GetValue() == 7.5, "Increment 没对齐: " .. tostring(drag:GetValue()))
end)

check("Vector2 / Vector3：分量读写", function()
	local v2 = NewSec:Vector2 {
		Name = "v021.v2",
		Text = "位置",
		Default = Vector2.new(1, 2),
	}
	assert(v2:GetValue().X == 1 and v2:GetValue().Y == 2, "Vector2 默认值不对")
	assert(v2:GetComponent(2) == 2, "getComponent 不对")

	v2:SetValue(Vector2.new(10, -4))
	assert(v2:GetValue().X == 10 and v2:GetValue().Y == -4, "Vector2 写入不对")

	local v3 = NewSec:Vector3 {
		Name = "v021.v3",
		Text = "速度",
		Default = Vector3.new(0, 0, 0),
	}
	v3:SetValue(Vector3.new(1, 2, 3))
	assert(v3:GetComponent(3) == 3, "Vector3 Z 不对")
end)

check("Colorpicker：颜色 + 透明度 + 面板吃输入", function()
	local picker = NewSec:Colorpicker {
		Name = "v021.color",
		Text = "颜色",
		Default = Color3.fromRGB(96, 205, 255),
		DefaultAlpha = 0.8,
	}
	assert(picker:GetValue() ~= nil, "没有初始颜色")
	assert(picker:GetAlpha() == 0.8, "默认透明度不对: " .. tostring(picker:GetAlpha()))

	picker:Open()
	assert(picker.Opened == true, "没打开")
	assert(picker.Panel ~= nil, "没建面板")
	assert(picker.Panel.ClassName == "TextButton", "面板必须是 TextButton（Frame 会漏输入）")
	assert(picker.Panel.Active == true, "面板必须 Active")

	-- 遮罩：铺满窗口的 TextButton，面板必须是它的子节点（层级保证面板在上）
	assert(picker.Shield ~= nil, "没建遮罩")
	assert(picker.Shield.ClassName == "TextButton", "遮罩必须是 TextButton")
	assert(picker.Shield.Active == true, "遮罩必须 Active")
	assert(picker.Shield.Visible == true, "打开时遮罩应该可见")
	assert(picker.Panel.Parent == picker.Shield, "面板必须是遮罩的子节点")

	-- 重复打开 / 关闭 / 再打开：不能出现一开就关
	picker:Open()
	assert(picker.Opened == true, "重复打开后状态错了")
	picker:Close()
	assert(picker.Opened == false, "没关闭")
	assert(picker.Shield.Visible == false, "关闭后遮罩还留着（会挡住整个窗口）")
	picker:Open()
	assert(picker.Opened == true and picker.Shield.Visible == true, "关闭后打不开")

	picker:SetValue(Color3.fromRGB(255, 0, 0), 0.25)
	assert(picker:GetAlpha() == 0.25, "透明度写入不对")
	assert(picker:GetValue().R > 0.9, "颜色写入不对")

	picker:Close()
	assert(picker.Opened == false, "没关闭")
end)

check("ProgressBar：进度读写", function()
	local bar = NewSec:ProgressBar {
		Text = "下载中",
		Value = 0.4,
	}
	assert(math.abs(bar:GetProgress() - 0.4) < 0.001, "初始进度不对")

	bar:SetProgress(1.6)
	assert(bar:GetProgress() == 1, "进度没钳到 1")

	bar:SetProgress(-1)
	assert(bar:GetProgress() == 0, "进度没钳到 0")
end)

check("Radio / Selectable：单选", function()
	local radio = NewSec:Radio {
		Name = "v021.mode",
		Text = "模式",
		Options = { "最近", "头部" },
		Default = "最近",
	}
	assert(radio:GetValue() == "最近", "Radio 默认值不对")
	radio:SetValue("头部")
	assert(radio:GetValue() == "头部", "Radio 写入不对")

	local first = NewSec:Selectable { Text = "A", Name = "v021.pick", Value = "A" }
	local second = NewSec:Selectable { Text = "B", Name = "v021.pick", Value = "B" }

	first:SetSelected(true)
	assert(first:IsSelected() == true, "Selectable 没选中")
	assert(second:IsSelected() == false, "另一行不应被选中")

	second:SetSelected(true)
	assert(second:IsSelected() == true, "单选没切换")
	assert(first:IsSelected() == false, "旧选项应取消")
end)

check("布局：SeparatorText / Indent / Row", function()
	NewSec:SeparatorText("高级")

	local indent = NewSec:Indent(12)
	indent:Toggle { Name = "v021.indent", Text = "缩进里的开关" }

	local row = NewSec:Row { Justify = "Right" }
	row:Button { Text = "确定" }
	row:SmallButton { Text = "取消" }
	row:ImageButton { Image = "rbxassetid://0" }
end)

check("SmallButton / ImageButton / Histogram", function()
	NewSec:SmallButton { Text = "小按钮" }
	NewSec:ImageButton { Image = "rbxasset://textures/ui/common/robux.png", Text = "图标按钮" }

	local histogram = NewSec:Histogram {
		Values = { 3, 7, 2, 9 },
		Height = 60,
	}
	assert(histogram ~= nil, "Histogram 没建出来")
	histogram:SetValues({ 1, 2, 3 })
end)

local function walk(instance, out)
	out = out or {}
	for _, child in ipairs(instance:GetChildren()) do
		out[#out + 1] = child
		walk(child, out)
	end
	return out
end

local function findButtonByText(root, text)
	for _, obj in ipairs(walk(root)) do
		if obj.ClassName == "TextButton" and obj.Text == text then
			return obj
		end
	end
	return nil
end

check("取色器：拖到右下角不跳回左下角", function()
	local window = Library:Window { Title = "PickerDrag", Size = UDim2.fromOffset(520, 400) }
	local tab = window:Tab { Name = "P" }
	local sec = tab:Section("S")
	local picker = sec:Colorpicker { Name = "v24.color", Text = "Color", Default = Color3.fromHSV(0.6, 1, 1) }
	picker:Open()

	local sv, cursor
	for _, obj in ipairs(walk(window.Gui)) do
		if obj.Name == "SV" then
			sv = obj
		end
		if obj.Name == "Cursor" then
			cursor = obj
		end
	end
	assert(sv ~= nil and cursor ~= nil, "没找到 SV / 光标")

	local abs, size = sv.AbsolutePosition, sv.AbsoluteSize
	sv.InputBegan:Fire({
		UserInputType = Enum.UserInputType.MouseButton1,
		Position = Vector2.new(abs.X + size.X, abs.Y + size.Y),
	})

	local position = cursor.Position
	assert(
		position.X.Scale > 0.99 and position.Y.Scale > 0.99,
		"拖到右下角光标跳走了: " .. tostring(position.X.Scale) .. "," .. tostring(position.Y.Scale)
	)
	local color = picker:GetValue()
	assert(color.R < 0.01 and color.G < 0.01 and color.B < 0.01, "右下角不是纯黑")

	picker:Close()
	window:Destroy()
end)

check("主题页六个操作按钮可点", function()
	Library:SetTheme("Dark")
	local window = Library:Window { Title = "ThemeUI", Size = UDim2.fromOffset(520, 400) }
	local tab = window:Tab { Name = "Theme" }
	Library.ThemeEditor:Build(tab)

	local function click(text)
		local button = findButtonByText(window.Gui, text)
		assert(button ~= nil, "找不到按钮: " .. text)
		button.MouseButton1Click:Fire()
	end

	click("创建主题")
	assert(Library.ThemeLibrary:Exists("MyTheme"), "创建主题没有写文件")
	click("覆盖主题")
	click("加载主题")
	click("设为默认主题")
	assert(Library.ThemeLibrary:GetDefault() == "MyTheme", "设为默认主题没记下")
	click("重置默认主题")
	assert(Library.ThemeLibrary:GetDefault() == nil, "重置默认主题没清掉")
	click("删除主题")
	assert(not Library.ThemeLibrary:Exists("MyTheme"), "删除主题没有删掉")

	window:Destroy()
	Library:SetTheme("Dark")
end)

check("整个过程没有静默的内部错误", function()
	assert(Library.Safe ~= nil, "没有暴露 Safe")
	assert(Library.Safe.LastError == nil, "内部出错被吞了: " .. tostring(Library.Safe.LastError))
end)
print("")
if #failures == 0 then
	print("SMOKE OK")
else
	print("SMOKE FAIL: " .. table.concat(failures, ", "))
	error("冒烟测试有 " .. #failures .. " 项失败")
end
