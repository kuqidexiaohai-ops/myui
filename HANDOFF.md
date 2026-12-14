# MyUI 交接文档（HANDOFF）

> 给接手的人/模型看：读完这份就能继续开发，不需要翻历史对话。
> 最后更新：v0.24.0 / commit `dd06440`

---

## 1. 这是什么

一个**执行器注入用**的 Roblox UI 库（`loadstring` 注入，不做 Studio 兼容）。

- **定位**：给 cheats/工具脚本做设置面板用的轻量 UI 框架，单文件产物，零依赖
- **风格**：借鉴 Iris 的 A 风格（0 圆角、1px 边框、等宽字体、高密度、左侧竖排 Tab），**代码全部自写**，不是 fork
- **目标用户**：Roblox 执行器用户（当前主力 Potassium，Roblox 0.750，**桌面端优先**）
- **不做**：Studio 兼容、手游适配（暂时）、手柄/无障碍/本地化

## 2. 当前状态

| 项 | 值 |
|---|---|
| 版本 | **0.24.0**（`src/Version.luau` 是唯一版本号来源） |
| 仓库 | `https://github.com/kuqidexiaohai-ops/myui`，分支 `main` |
| 目录 | `D:\Example ui\MyUI` |
| 产物 | `dist/MyUI.luau`，**235.1 KB**，50 个模块打包成单文件 |
| 测试 | `tests/run_smoke.py` + `tests/smoke.luau`，**74 项**冒烟测试，全过 |
| 依赖 | 无（纯 Roblox API + 执行器函数） |

固定链接（排查用）：

```
https://cdn.jsdelivr.net/gh/kuqidexiaohai-ops/myui@dd064401175b26d2eb038aeced5332f8aed22537/dist/MyUI.luau
```

日常加载（走 loader，自动找最新 commit）：

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/loader.luau"))()
```

完整 demo：

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/example.luau"))()
```

离线（执行器 workspace 里）：

```lua
loadstring(readfile("MyUI-demo.luau"))()   -- 或 readfile("MyUI.luau") 拿库本身
```

## 3. 目录结构

```
MyUI/
├─ src/
│  ├─ init.luau              -- 入口：Library:Window / Notify / SetTheme / ApplyBaseColor / SetUIVisible ...
│  ├─ Version.luau           -- 版本号（唯一来源）
│  ├─ Tokens.luau            -- 字号/行高/间距/动画时长
│  ├─ Theme.luau             -- 当前调色板（可被原地改写，实现热切换）
│  ├─ Themes/{Dark,Light}.luau
│  ├─ Core/
│  │  ├─ Creator.luau        -- 统一建 Instance（props/children 表驱动）、List/Pad/Corner/Stroke/Font
│  │  ├─ State.luau          -- Define/Get/Set/On/OnAny/Snapshot/Restore/NextKey
│  │  ├─ Registry.luau       -- 统一管理连接，窗口销毁时一次性断开
│  │  ├─ Safe.luau           -- Safe.Call 包住用户回调，报错变一行日志 + 错误通知
│  │  ├─ Env.luau            -- gethui/cloneref/writefile/getcustomasset 适配
│  │  ├─ Device.luau         -- 视口/内边距/是否手机
│  │  ├─ Motion.luau         -- Tween 封装
│  │  ├─ Serializer.luau     -- 配置序列化（支持 Color3）
│  │  ├─ ThemeManager.luau   -- 注册/应用主题
│  │  └─ ThemeFactory.luau   -- 一个颜色 → 整套配色（自动深/浅模式）
│  ├─ Components/            -- Window, Tab, Section, Card, Toast, Search, Dialog, ContextMenu, Backdrop
│  ├─ Elements/              -- Toggle, Slider, Dropdown, Input, Keybind, Colorpicker, Button,
│  │                            Paragraph, Divider, Image, Table, Tree, Plot
│  └─ Addons/                -- SaveManager, ThemeEditor, Watermark
├─ build/bundle.py           -- 打包：__M[n] + __require，注释里出现 require 不会被误判
├─ build/copy_to_workspace.py-- 构建后复制到执行器 workspace（离线注入用）
├─ publish.ps1               -- 构建 → commit → push（3 次重试）→ 打印固定链接
├─ tests/{mock.luau,smoke.luau,run_smoke.py}
├─ docs/API.md               -- 完整 API 文档（写新控件时同步更新）
├─ types/MyUI.luau           -- 类型声明（不打进产物）
├─ loader.luau               -- 在线加载器：GitHub API 找最新 SHA → jsDelivr 固定地址
├─ example.luau              -- 6 个 Tab 的完整 demo
└─ README.md
```

## 4. 架构要点

- **打包**：`build/bundle.py` 把 `src/**` 按依赖序内联进单文件，`require` 改写成 `__require(id)`；读文件用 `utf-8-sig`；`mask_comments()` 防止注释里的 require 被当成依赖
- **状态**：每个控件自己有 `Name`（缺省自动生成），值进 `State`；`Library.Options[name]` 是读写代理
- **主题**：`Theme` 是可变的调色板表；`ThemeManager.Apply` 原地改写，然后 `Window:RefreshTheme()` 逐控件重设颜色 → 热切换不重建 UI、不丢状态
- **回调安全**：所有用户 `Callback` 都过 `Safe.Call`，报错只打印一行 `[MyUI] 回调报错: <msg>`，并弹错误通知，不炸 UI
- **销毁**：窗口所有连接进 `Registry`，`Window:Destroy()` 一次性清理；热重载靠 `getgenv()` 检测旧实例并销毁

## 5. 已实现功能

**窗口**
- 拖动、多窗口置顶（点谁谁上）、`DisplayOrder` 自增
- 标题栏左上角 `▼/▶` 收起（只留标题行）、右上角放大镜 + 加大的 `×`
- 右下角 L 形缩放把手、`MinSize 480×320`、位置尺寸可存档
- `RightControl` 隐藏整个界面（`SetUIVisible` / `ToggleUI` / `SetToggleKey`）

**Tab / 分组**
- 左侧竖排 Tab，选中只变背景色（无额外竖条）
- **Tab 拖拽排序**（移动 >6px 才判定拖拽）
- Tab 懒加载 `LazySection`
- **可折叠分组** `Section:Group{ Text, Expanded }`，`▼/▶` 三角，可嵌套

**控件（20 种 + 3 个布局件）**
- 数值：Toggle、Slider、**Drag**（拖动/双击输入）、**Vector2 / Vector3**、**Radio**（分段单选）
- 选择：Dropdown（虚拟化/搜索/多选）、**Selectable**（单选列表 / 布尔行）、Colorpicker（**紧凑方块 + 竖条色相 + 竖条 Alpha**，无 HEX 文本）、Keybind
- 输入：Input（右键复制/粘贴/清空）、**ProgressBar**、Button、**SmallButton**、**ImageButton**
- 展示：Paragraph、Divider、**SeparatorText**、Image、Table、Tree、Plot、**Histogram**
- 布局：**Indent**（缩进块）、**Row**（同一行并排）

**系统**
- 通知：右上角栈，最多 4 条，颜色跟随主题
- 搜索：放大镜 / `Ctrl+F` 打开**窗口内视图**，点击结果跳转 + 高亮，回车**故意不跳转**（防误触）
- 主题：Dark（纯黑）/ Light（纯白）/ 自定义；Theme 页有「模式」下拉 + 一个调色框；选浅色自动切浅色界面
- 存档：SaveManager（含窗口几何、删除有二次确认）
- 弹窗 Dialog、右键菜单 ContextMenu、水印 Watermark（可选）

## 6. 用户明确的设计偏好（**必须遵守**）

| 偏好 | 说明 |
|---|---|
| 不要 Tooltip | 已彻底移除 |
| **设置行不要悬停变色** | Card 的 hover/press 动画删掉，鼠标划过不改变背景 |
| **标题栏不随聚焦变色** | 始终用主题的 `TitleBg`，点击不发蓝 |
| **开关只有点开关才切换** | 点整行无效 |
| 半透明要同源 | 半透明变体用与强调色**相同的 RGB**，只改透明度，别用另一种深色 |
| Dark = 纯黑 `#000`，Light = 纯白 `#FFF` | 用户明确要求 |
| 搜索面板必须在窗口内部 | 不要浮层/不要越界 |
| 色相条要竖着放右边、不要 HEX/RGB 文本 | 对标系统取色器 |
| 分组要有三角图标 | `▼/▶`，不要 `▾/▸`（等宽字体缺字形，会显示成方块） |
| 关闭按钮要大 | 30px 宽、× 字号 20 |

## 7. 开发流程（每次改动都要走）

```powershell
cd "D:\Example ui\MyUI"

python build\bundle.py                                   # 1. 构建
$env:PYTHONIOENCODING = "utf-8"
python tests\run_smoke.py                                # 2. 跑 61 项冒烟测试
powershell -ExecutionPolicy Bypass -File publish.ps1 "feat: 说明（v0.x.0）"   # 3. 发布
python build\copy_to_workspace.py                        # 4. 可选：同步到执行器 workspace 供离线注入
```

发布后 `publish.ps1` 会打印 commit 固定的 jsDelivr / raw 链接，**把这个链接给用户**。
不要给 `@main` 的链接——分支地址会被 CDN 缓存，可能落后几个版本。

测试环境没有 Studio：用 `luau.exe` + `tests/mock.luau`（手写的 Roblox API 模拟，含 Color3/Enum/信号/FS）。

## 8. 约定与坑（踩过的）

1. **Luau 语法限制**：只写 Lua 5.1 兼容语法 —— 不用 `+=`、不用反引号、不用 `::` 类型断言、不用 `continue`
2. **发表格**：`function a:b()` 必须用 `a:b()` 调用；曾经写成 `a.b(...)` 导致参数错位（搜索跳转失效的真凶）
3. **透明 Frame 收不到点击**：命中区别用 `BackgroundTransparency = 1` 的 Frame，用 `TextButton` 或可见元素
4. **Toast 上限**：关闭必须**立即**从 live 列表移除，否则 `while #live > MAX` 会死循环卡死游戏
5. **`publish.ps1` 必须是 UTF-8 带 BOM**：PS 5.1 否则按 ANSI 读中文会解析失败；`write` 工具会去 BOM，改完要补
6. **jsDelivr**：只用 commit 固定链接
7. **网络抖动**：`git push` 偶发失败，`publish.ps1` 内部重试 3 次；仍失败就手动多推几次
8. **命名冲突**：控件对象的方法别和「创建控件」的方法重名（例：`group:Toggle` 会撞 `Section:Toggle`，所以叫 `ToggleExpanded`）
9. **搜素索引**：新控件要在 `Section:_index(config, frame)` 注册，才能被搜索到

## 9. 已知问题 / 下一步候选

- Colorpicker 边缘拖拽问题已在 v0.20.0 修（退化色值抬高），**用户尚未确认**
- v0.20.1 修：取色器面板由 Frame 改 TextButton（吃输入），并给 SV/色相条加 `Active = true`，解决"点调色板穿透到下面控件 / 光标卡在调色板里"；Dropdown 面板与右键菜单也加了 `Active = true`。**浮层只要是 Frame 就会漏输入，以后新写浮层一律用 TextButton 或加 Active。**
- v0.22 加了主题文件与配置的六个操作（`ThemeLibrary` / `SaveManager`）。
- **v0.23 修：取色器"打不开 / 一开就关"**——遮罩不再和面板平级，而是**把面板做成遮罩的子节点**（层级保证面板在上），遮罩点击关闭加了 0.18s 的"刚打开"保护，`Close()` 改成无条件收起（不会留下挡住整窗的透明遮罩）。
- **v0.23 修：主题全不透明**——`ThemeManager.Normalize` 会把任何来源（内置 / 基色推导 / 自定义 / 老主题文件）的 `*Transparency` 一律归零，并用 Dark 补齐缺失键；悬停/按下改成实色 `ButtonHover` / `RowHover` / `RowPress` / `TabHover`，不再靠透明度。
- **v0.24 修：Light 模式被暗色主题色翻成黑底**——`ThemeFactory.Build(color, mode)` 增加 mode 参数，**模式优先于亮度自动判断**；`Library:ApplyBaseColor(color, mode)` 省略 mode 时跟随 `ThemeManager.Mode()`。主题编辑器切换模式时用当前主题色重新推导，换模式不丢颜色。
- **v0.24 修：主题文件六个操作**——`Env.Global` 改为 `getgenv()` → `_G` → `getfenv(0/1)` 并支持常见函数别名；`ThemeLibrary` / `SaveManager` 每次操作前懒探测文件函数（不再在 new 时定格），新增 `:Diagnose()`，UI 顶部直接显示存储位置或缺哪个函数。「已有主题/已有配置」下拉只负责把名字填进输入框，**六个按钮一律以输入框的名字为准**（修掉"输入新名字却操作了旧列表项"）；主题名输入框不再需要先回车/失焦。
- **v0.24 修：取色器 SV 光标从右下角跳左下角**——拖动时保留本地 H/S/V，只有外部改色才从颜色反推；原来拖到 v=0（纯黑）时黑色反推 S=0，光标会跳到左边。
- 没有：手柄导航、无障碍、本地化、多语言
- 没有：Plot 的坐标轴/网格、Tree 的多选、Table 的排序
- 可考虑：配置导入/导出字符串、主题分享、窗口透明度、控件级 Tooltip（用户明确不要，别再提）

## 10. 新对话开场建议

直接把本文件路径发给新模型，或粘贴这段：

```
项目在 D:\Example ui\MyUI，先读 HANDOFF.md 和 docs/API.md 了解现状。
我的需求：<这里写新需求>
```

---

## 附：API 速查

```lua
local Library = loadstring(game:HttpGet(".../loader.luau"))()

local Win = Library:Window { Title = "我的脚本", Size = UDim2.fromOffset(640, 460) }
local Tab = Win:Tab { Name = "Main" }
local Sec = Tab:Section("设置")

Sec:Toggle   { Name = "a.on",  Text = "启用", Default = false }
Sec:Slider   { Name = "a.fov", Text = "FOV", Min = 0, Max = 360, Default = 90 }
Sec:Dropdown { Name = "a.tgt", Text = "目标", Values = { "Head", "Torso" } }
Sec:Input    { Name = "a.name", Text = "名字", Default = "me" }
Sec:Keybind  { Name = "a.key", Text = "快捷键", Default = "RightControl" }
Sec:Colorpicker { Name = "a.color", Text = "颜色", Default = Color3.fromRGB(96,205,255) }
Sec:Button   { Text = "执行", Callback = function() end }

local G = Sec:Group { Text = "高级", Expanded = false }
G:Slider { Text = "平滑", Min = 0, Max = 20, Default = 5 }

Win:Dialog { Title = "确认", Content = "确定？", Buttons = { { Title = "确定" }, { Title = "取消" } } }
Library:Notify { Title = "标题", Content = "内容", Duration = 3 }
Library:SetTheme("Dark") / ("Light")
Library:ApplyBaseColor(Color3.fromRGB(255, 120, 90))
Library:SetUIVisible(false)   -- RightControl 切回
```
