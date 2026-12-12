# MyUI API 参考（v0.21）

> 单文件加载：`local Library = loadstring(game:HttpGet(LOADER))()`
> 全部控件都写进 `Library.State`，`Library.Options[name]` 是它的代理。

---

## 通知 / 水印

### 收起 / 展开窗口

标题栏**左上角有个 ▼**：

| 状态 | 效果 |
|---|---|
| 展开 | 完整窗口（侧栏 + 内容） |
| 收起 | 只留标题栏那一行（标题 + 搜索 + 按钮），▼ 变成 ▶ |

```lua
Window:SetCollapsed(true)
Window:SetCollapsed(false)
Window:ToggleCollapsed()
```

### 隐藏整个界面（快捷键）

```lua
Library:SetUIVisible(false)          -- 从屏幕上拿掉
Library:SetUIVisible(true)           -- 放回来
Library:ToggleUI()
Library:SetToggleKey(Enum.KeyCode.RightControl)   -- 默认 RightControl
```

> 收起是「窗口变矮」，隐藏是「整个界面消失」，两者互不影响。
> 标题栏的 × 是**销毁**，隐藏请用上面的方式。

```lua
Library:Notify {
    Title = "已保存",        -- string
    Content = "配置 pvp",    -- string?
    Duration = 3,            -- 秒；0 = 不自动关闭；nil = 默认 4
    Type = "success",        -- nil | "success" | "error"（左侧竖线颜色）
}
```
通知在右上角堆叠，最多 4 条，点一下可关闭。回调报错会自动弹一条 `error` 类型通知。

```lua
local wm = Library:Watermark {
    Text = "MyUI",                       -- 固定文字（可选）
    Position = UDim2.fromOffset(16, 16), -- 初始位置，可拖动
    Format = function(info)              -- 或自定义格式（每秒刷新）
        -- info = { Version, FPS, Ping, Player, Theme }
        return string.format("MyUI v%s | %d FPS | %s", info.Version, info.FPS, info.Player)
    end,
}
wm:SetText("随便什么")   -- 切到固定文字
wm:Destroy()
```

---

## 窗口

```lua
local Window = Library:Window {
    Title = "MyUI",                  -- string?
    Name = "MyUI",                   -- ScreenGui 名字，string?
    Size = UDim2.fromOffset(640, 460),
    Position = UDim2.fromOffset(100, 100),  -- 默认居中
    DisplayOrder = 100,
    MinimizeKey = Enum.KeyCode.RightControl,
}
```

| 方法 | 说明 |
|---|---|
| `Window:Tab(config)` | 建一个标签页，返回 Tab |
| `Window:SelectTab(tab)` | 切换标签页（会关掉打开的浮层） |
| `Window:Minimize()` | 隐藏/恢复窗口，返回当前是否隐藏 |
| `Window:SetFocused(bool)` | 手动改聚焦态（标题栏变蓝） |
| `Window:Destroy()` | 销毁窗口与所有连接 |
| `Window:Dialog(config)` | 打开确认弹窗（见下） |
| `Window:MoveTab(tab, index)` | 调整 Tab 顺序（拖拽排序内部用的就是它） |
| `Window:GetGeometry()` | 读窗口位置/尺寸 `{ X, Y, Width, Height }` |
| `Window:SetGeometry(geo)` | 设置窗口位置/尺寸（会按屏幕钳制） |
| `Window:Search(query)` | 搜索匹配的控件，返回结果数组（含 `Text` / `Path` / `Frame`） |
| `Window:Reveal(entry)` | 跳到某个搜索结果：切 Tab + 滚动 + 高亮 |
| `Window:RegisterSearchable(entry)` | 手动登记可搜索控件（自定义控件时用） |

窗口右下角有一个小把手，**拖动即可缩放**（最小 480×320，自动限制在屏幕内）。
缩放后的位置和尺寸会随配置一起存档（见 SaveManager）。

### 搜索

标题栏右侧有个**放大镜按钮**，点它会在窗口内部铺一层搜索视图（覆盖侧栏+内容，不悬浮、不会跑到窗口外）：

- 输入框在视图顶部，打开即自动聚焦
- 输入即筛选，匹配「控件文字 / 分组名 / Tab 名」，前缀匹配优先
- **点击结果直接跳转**；**回车不跳转**（避免误触）
- 跳转后自动关闭视图并清空关键词
- **Esc** 或右上角 × 关闭

```lua
-- 也可以用代码
local results = Window:Search("fov")
if results[1] then
    Window:Reveal(results[1])
end

Window.SearchUI:Open()
Window.SearchUI:Close()
```

```lua
-- 也可以用代码触发
local results = Window:Search("fov")
if results[1] then
    Window:Reveal(results[1])
end
```

> 用 `Section:Toggle{...}` 等方式创建的控件会自动登记，不需要手动做什么。
> 自己写的自定义控件可以用 `Window:RegisterSearchable{ Text = "…", Frame = frame, Tab = tab, Section = "…" }` 接入。


---

## Tab / Section

```lua
local Tab = Window:Tab { Name = "Combat" }
local Sec = Tab:Section("Aimbot")   -- 传 nil 或 "" 就没有分组标题
```

Tab 也可以直接建控件（内部自动用一个无标题分组）：`Tab:Toggle{...}` / `Tab:Slider{...}` / `Tab:Dropdown{...}` / `Tab:Input{...}` / `Tab:Keybind{...}` / `Tab:Colorpicker{...}`。

> Tab 显示在**窗口左侧的竖排侧栏**里，选中时只改变背景色。
> 侧栏宽度由 `Window { TabWidth = 150 }` 控制，默认 150。
> **按住 Tab 上下拖动可以排序**（移动超过 6px 才算拖拽，避免误触）。

### 懒加载分组

控件多的时候，可以让某个分组**第一次切到这个 Tab 时才创建**：

```lua
tab:LazySection("Aimbot", function(section)
    for i = 1, 50 do
        section:Toggle { Name = "aim." .. i, Text = "Option " .. i }
    end
end)
```

> 懒加载的控件在构建之前**不会出现在搜索结果里**（因为还不存在）。

---

## 控件

所有控件都有：`GetValue()`、`SetValue(v)`、`OnChanged(fn)`（返回取消订阅函数）、`GetKey()`、`Destroy()`。
`SetValue` 是**静默**的（不触发 `Callback`）；用户操作才触发 `Callback`。

### Toggle

```lua
Sec:Toggle { Name = "aimbot.enabled", Text = "Enabled", Default = false,
    Callback = function(v) end }
```

> 只有点击**开关本身**才会切换，点行内其他地方不会误触。

### Slider

```lua
Sec:Slider { Name = "aimbot.fov", Text = "FOV", Min = 0, Max = 360,
    Default = 90, Rounding = 0,     -- Rounding = 小数位数
    Callback = function(v) end }
```
越界值会被钳制到 `[Min, Max]`，并把值四舍五入到 `Rounding` 位。

**左侧的数字可以直接点击输入精确值**（回车或点别处生效；输入非法内容会还原）。

### Dropdown

```lua
Sec:Dropdown {
    Name = "aimbot.target", Text = "Target",
    Values = { "Head", "Torso", "Closest" },
    Default = "Head",
    Multi = false,
    Searchable = false,
    AllowNull = false,     -- 单选时是否允许再点一次取消
    KeepOpen = false,      -- 单选后是否保持打开
    Displayer = function(value) return tostring(value) end,
    Callback = function(v) end,
}
```
多选时 `GetValue()` 返回 `{ [value] = true }`。
实现是虚拟列表：1000 项只创建约 12 个行实例。

### Input

```lua
Sec:Input { Name = "esp.tag", Text = "Name Tag", Default = "player",
    Placeholder = "输入…", Numeric = false, MaxLength = 16,
    Finished = false,      -- true = 只在回车/失焦时触发 Callback
    Callback = function(v) end }
```

### Keybind

```lua
local bind = Sec:Keybind { Name = "aimbot.key", Text = "Key",
    Default = "RightControl", Mode = "Toggle",   -- Toggle / Hold / Always
    Callback = function(pressed) end,
    ChangedCallback = function(newKey) end }

bind:GetState()   -- Hold 模式返回是否按住；Toggle 返回开关状态
```
键位以字符串保存：`"RightControl"` / `"F"` / `"MB1"` / `"MB2"`。

### Colorpicker

```lua
Sec:Colorpicker { Name = "esp.color", Text = "Color",
    Default = Color3.fromRGB(96, 205, 255),
    DefaultAlpha = 1,                       -- 0..1，1 = 不透明（可选）
    Callback = function(color, alpha) end }
```
面板 = **紧凑方块**：一个大正方形（饱和度/明度）+ 右侧**竖条色相** + 再右侧**竖条 Alpha**，不显示 HEX/RGB 文本。
半透明会直接体现在色块上（能看见下面的行）。颜色存档格式不变，透明度单独存在 `Name..".alpha"`。

```lua
picker:SetValue(Color3.fromRGB(255, 0, 0), 0.4)   -- 颜色 + 透明度
picker:SetAlpha(0.25)
picker:GetValue()   -- Color3
picker:GetAlpha()   -- number 0..1
picker:Open() / picker:Close()
```

### Button

```lua
Sec:Button { Text = "执行", Callback = function() end }

-- 变体
Sec:SmallButton { Text = "小按钮" }                 -- 小字号、20 高（整行）
Sec:ImageButton { Image = "rbxassetid://123", Text = "图标按钮", Callback = function() end }
Sec:Button { Text = "半宽", Width = 0.5 }           -- 0..1 比例宽度
```

### Drag（数值拖动框）

单击左右拖动改值；**双击或 Ctrl+单击**变成输入框打字；拖动时按住 Shift ×10、Alt ×0.1。

```lua
local drag = Sec:Drag {
    Name = "aim.smooth", Text = "平滑",
    Min = 0, Max = 20, Increment = 0.5, Default = 5,
    Callback = function(value) end,
}
drag:SetValue(8) / drag:GetValue() / drag:BeginEdit()
```

### Vector2 / Vector3

一个卡片行里放 X / Y (/ Z) 三个 `Drag` 分量框，值以 `Vector2` / `Vector3` 存。

```lua
local pos = Sec:Vector2 { Name = "esp.offset", Text = "偏移", Default = Vector2.new(0, 0) }
local vec = Sec:Vector3 { Name = "aim.vel", Text = "速度", Increment = 0.1 }

pos:SetValue(Vector2.new(10, -4))
pos:GetValue().X
pos:GetComponent(2)
```

### Radio（单选）

分段控件：左边标题，右边一排小按钮，选中的用强调色。

```lua
local mode = Sec:Radio {
    Name = "aim.mode", Text = "模式",
    Options = { "最近", "头部", "随机" },      -- 或 { { Text = "最近", Value = 1 }, ... }
    Default = "最近",
    Callback = function(value) end,
}
mode:SetValue("头部") / mode:GetValue()
```

### Selectable（可选行）

两种用法：

```lua
-- 1) 单选列表：多行共享同一个 Name，Value 是本行身份
local list = Tab:Section("目标")
list:Selectable { Text = "最近", Name = "aim.target", Value = "nearest", Default = "nearest" }
list:Selectable { Text = "头部", Name = "aim.target", Value = "head" }

-- 2) 布尔选中：不传 Value
list:Selectable { Text = "显示坐标", Name = "esp.coords" }

sel:IsSelected() / sel:SetSelected(true)
```
选中时左侧有一条强调色竖条。

### ProgressBar

只读展示，不参与存档（传 `Name` 就变成受存档管理的值）。

```lua
local bar = Sec:ProgressBar { Text = "下载中", Value = 0.4, Height = 22 }
bar:SetProgress(0.8)      -- 0..1，自动钳制
bar:GetProgress()
bar:SetText("解压中")
```

### SeparatorText / Indent / Row

```lua
Sec:SeparatorText("高级")          -- 带标题的分隔线

local inner = Sec:Indent(12)       -- 缩进块：里面的控件整体右移
inner:Toggle { Text = "缩进里的开关" }

local row = Sec:Row { Justify = "Right" }   -- 同一行并排（Iris 的 SameLine）
row:Button { Text = "确定" }
row:SmallButton { Text = "取消" }
row:ImageButton { Image = "rbxassetid://123" }
```

### Histogram（柱状图）

```lua
local hist = Sec:Histogram { Values = { 3, 7, 2, 9 }, Height = 60, Min = 0, Max = 10 }
hist:SetValues { 1, 2, 3 }
```

### Paragraph / Divider

```lua
Sec:Paragraph { Text = "多行说明文字，会自动换行并撑高。" }
Sec:Divider()   -- 一条 1px 分隔线
```

### Image

```lua
Sec:Image {
    Image = "rbxassetid://1234567890",   -- 或 "rbxasset://textures/..."
    Height = 90,
    ScaleType = Enum.ScaleType.Fit,
    Rounded = true,
}
```

### Table

```lua
local table = Sec:Table {
    Columns = { "项目", "数值" },
    Rows = { { "FPS", "60" }, { "Ping", "42ms" } },
    Height = 140,
}
table:SetRows { { "FPS", "58" } }
```

### Tree

```lua
local tree = Sec:Tree {
    Nodes = {
        { Text = "Aimbot", Children = { { Text = "FOV" }, { Text = "Smooth" } } },
        { Text = "ESP", Callback = function() print("点击 ESP") end },
    },
}
tree:SetNodes { { Text = "新根" } }
```
点父节点行展开/收起（`Expanded = false` 可以默认收起）。

### Plot

```lua
local plot = Sec:Plot { Values = { 12, 28, 20, 44 }, Height = 90, Min = 0, Max = 60 }
plot:SetValues { 2, 4, 6 }
```

### 确认弹窗

```lua
Window:Dialog {
    Title = "删除配置",
    Content = "确定要删除吗？此操作不可恢复。",
    Buttons = {
        { Title = "删除", Callback = function() end },
        { Title = "取消" },
    },
    Yield = false,   -- true 则等弹窗关闭后才继续（会阻塞调用方）
}
```
带遮罩挡住后面的点击，`Esc` / 取消 都能关。
存档页的「删除」按钮已经接了二次确认。

### 右键菜单

输入框自带：**复制 / 粘贴 / 清空**（需要执行器支持 `setclipboard`，没有时用内部剪贴板兜底）。

```lua
Window.ContextMenu:Open(Vector2.new(x, y), {
    { Text = "复制", Callback = function() end },
})
Window.ContextMenu:Close()
```

---

## 状态层

```lua
Library.Options["aimbot.fov"]            -- 读
Library.Options["aimbot.fov"] = 120      -- 写（会触发控件 Callback）
Library.State:Get("aimbot.fov")          -- 同上
Library.State:Set("aimbot.fov", 120, true) -- 写但不触发 Callback
Library.State:On("aimbot.fov", fn)       -- 监听，返回取消函数
Library.State:Snapshot()                 -- 存档用快照（深拷贝）
Library.State:Restore(values)            -- 静默恢复
```

> 没有 `Name` 的控件使用内部键，**不参与存档**。

---

## 主题

```lua
Library:GetTheme()                       -- "Dark"
Library:Themes()                         -- { "Dark", "Light" }
Library:SetTheme("Light")                -- 热切换：原地换调色板 + 通知所有窗口
Library:RegisterTheme("Mine", { Bg = ..., Accent = ... })  -- 自定义
```

调色板键：`Bg BgTransparency Border BorderTransparency TitleBg TitleBgActive Panel
Text TextMuted Accent AccentDim RowHover RowTransparency RowPress RowSelected
Tab TabActive Separator Scrollbar`（完整清单见 `src/Themes/Dark.luau`）。

> 新主题**必须提供与 Dark 相同的键**，否则切过去会有属性残留。

### 主题编辑器（一个颜色定全局）

```lua
local ThemeTab = Window:Tab { Name = "Theme" }
Library.ThemeEditor:Build(ThemeTab)
```

只有一个调色框：**选什么颜色，整个 UI 就跟着走**。

Theme 页顶部还有一个「模式」：

| 模式 | 效果 |
|---|---|
| **Dark** | 背景 **纯黑** `#000000` |
| **Light** | 背景 **纯白** `#FFFFFF` |

然后再用「主题色」调色框决定强调色；选浅色会自动切到浅色界面。

内部由 `Core/ThemeFactory` 用这一个颜色的色相推导出整套配色，并且会**按颜色明暗自动选择深色/浅色模式**：

| 选的颜色 | 结果 |
|---|---|
| 深色（如深蓝、暗紫） | 深色界面 + 该色作强调色 |
| 浅色（如白色、米色、淡黄） | **浅色界面** + 自动转深文字、灰边、浅底 |
| 接近灰白（无明显色相） | 默认取蓝色作为强调色 |

| 推导项 | 规则 |
|---|---|
| 强调色 | 原色 |
| 窗口底 / 浮层 / 标题栏 | 同色相、低饱和、深色 |
| 标题栏（聚焦）/ Tab（选中） | 同色相、中明度 |
| 边框 / 分隔线 | 同色相、低饱和、中性灰阶 |
| 文字 | 保持中性灰白，避免染色影响可读性 |

另外两个按钮：**保存为自定义主题**（填名字）、**还原默认**、**导出为 Lua 代码**。

代码调用：

```lua
Library:ApplyBaseColor(Color3.fromRGB(120, 180, 255))
```

---

## 存档

```lua
local save = Library.SaveManager
save:SetFolder("MyUI/configs")
save:Save("pvp")        -- (ok, err)
save:Load("pvp")
save:List()             -- { "pvp", "legit" }
save:Delete("pvp")
save:SetAutoload("pvp") -- 下次启动自动加载
save:LoadAutoload()
save:BuildSection(tab)  -- 生成整套配置 UI（名字输入 + 保存/读取/删除/自动加载）
```

文件位置：执行器的 workspace 目录下的 `MyUI/configs/<名字>.luau`，格式是 Lua 字面量。

存档里除了控件值，还有一段 `ui`，记录**窗口位置和尺寸**（读档时自动恢复）。

---

## 其他

```lua
Library.Version            -- "0.5.0"
Library.Device.IsMobile()  -- 手机端为 true
Library.Device.RowHeight() -- 手机 38 / 桌面 30
Library.Device.Viewport()
Library.Safe.LastError     -- 最近一次被捕获的回调错误（nil 表示没有）
Library:Destroy()          -- 卸载整个 UI
```


## 主题文件 / 配置操作

### 主题（持久化）

```lua
Library.ThemeLibrary:Save("Neon")        -- 创建 / 覆盖（用当前调色板）
Library.ThemeLibrary:Load("Neon")
Library.ThemeLibrary:List()
Library.ThemeLibrary:Delete("Neon")
Library.ThemeLibrary:SetDefault("Neon")  -- 下次启动自动用
Library.ThemeLibrary:GetDefault()
Library.ThemeLibrary:ClearDefault()
```

Theme 页按钮：创建主题 / 加载主题 / 覆盖主题 / 删除主题 / 设为默认主题 / 重置默认主题。
文件：`MyUI/themes/<名字>.luau`，默认主题记录在 `MyUI/themes/_default.txt`。

### 配置

```lua
Library.SaveManager:Save("pvp")        -- 创建 / 覆盖
Library.SaveManager:Load("pvp")
Library.SaveManager:Exists("pvp")
Library.SaveManager:List()
Library.SaveManager:Delete("pvp")
Library.SaveManager:SetAutoload("pvp")
Library.SaveManager:GetAutoload()
Library.SaveManager:ClearAutoload()    -- 重置自动加载
```

配置页按钮：创建配置 / 加载配置 / 覆盖配置 / 删除配置（二次确认）/ 设为自动加载 / 重置自动加载。

### 不透明主题

内置 Dark / Light 与 `ApplyBaseColor` 推导的配色都是**全不透明**（`*Transparency = 0`）。
需要"半透明"观感的地方用**预先混色**得到的实色（`ButtonHover`、`RowHover`、`RowPress`、`TabHover`），
所以拖动窗口或滑动取色器不会透出后面的内容。

`Library:RegisterTheme` / `ThemeLibrary:Load` 进来的主题会被 `ThemeManager.Normalize` 处理：

1. 缺的键用 Dark 的默认值补齐（老主题文件、手写主题都不会因为少键报错）；
2. 所有 `*Transparency` 强制归零（老主题里存的 0.46 之类不会再让界面变透）。

### 取色器浮层的行为

- 打开时会在窗口内放一层**铺满的遮罩**（TextButton），面板是遮罩的子节点：
  点面板 = 操作取色器，点面板以外 = 关闭取色器，期间下面的控件收不到点击/悬停。
- 面板以外点击关闭有 0.18s 的"刚打开"保护，避免打开的那一次点击把它立刻关掉。
- 拖动 SV / 色相 / Alpha 时，即使指针移出面板也不会把事件漏给下面（`updateFromInput` 只认面板范围）。
