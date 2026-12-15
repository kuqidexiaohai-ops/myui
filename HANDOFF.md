# MyUI 交接文档（HANDOFF）

> 给接手的人/模型看：读完这份就能继续开发，不需要翻历史对话。
> 最后更新：**v0.28.3 / commit `8ac2cdb`**（2026-12-15）

---

## 1. 这是什么

一个**执行器注入用**的 Roblox UI 库（`loadstring` 注入，不做 Studio 兼容）。

- **定位**：给脚本做设置面板用的轻量 UI 框架，单文件产物，零依赖
- **风格**：A 风格（0 圆角、1px 边框、等宽字体、高密度、左侧竖排 Tab）+ ImGui 式配色
- **目标用户**：Roblox 执行器用户（主力 Potassium，Roblox 0.750，**桌面端优先**）
- **不做**：Studio 兼容、手游适配（暂时）、手柄/无障碍/本地化

## 2. 当前状态

| 项 | 值 |
|---|---|
| 版本 | **0.28.3**（`src/Version.luau` 是唯一版本号来源） |
| 仓库 | `https://github.com/kuqidexiaohai-ops/myui`，分支 `main`，HEAD `8ac2cdb` |
| 目录 | `D:\Example ui\MyUI` |
| 产物 | `dist/MyUI.luau`，**249.5 KB**，50 个模块打包成单文件 |
| 测试 | `tests/run_smoke.py` + `tests/smoke.luau`，**80 项**冒烟测试，全过 |
| 依赖 | 无（纯 Roblox API + 执行器函数） |

固定链接（排查用）：

```
https://cdn.jsdelivr.net/gh/kuqidexiaohai-ops/myui@8ac2cdbf97dcfc50e4d03a0f8c80c4e1d3638d63/dist/MyUI.luau
```

日常加载（loader 自动找最新 commit）：

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/loader.luau"))()
```

完整 demo：

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/example.luau"))()
```

本地（执行器 workspace 已是最新）：

```lua
loadstring(readfile("MyUI-demo.luau"))()
```

> **排查"改了没生效"**：先看标题栏版本号是不是最新。执行器可能缓存旧文件；
> loader 已加时间戳防缓存（v0.28.3）。还可以用固定链接或本地 readfile。

## 3. 目录结构

```
MyUI/
├─ src/
│  ├─ init.luau              -- Library：Window / Notify / SetTheme / ApplyBaseColor / SetUIVisible / RaiseWindow ...
│  ├─ Version.luau           -- 版本号（唯一来源）
│  ├─ Tokens.luau            -- 字号/行高/间距/动画时长
│  ├─ Theme.luau             -- 当前调色板（可被原地改写）
│  ├─ Themes/{Dark,Light}.luau
│  ├─ Core/
│  │  ├─ Creator.luau        -- 建 Instance（props/children）、List/Pad/Corner/Stroke/Font
│  │  ├─ State.luau          -- Define/Get/Set/On/OnAny/Snapshot/Restore/NextKey
│  │  ├─ Registry.luau       -- 统一管理连接
│  │  ├─ Safe.luau           -- Safe.Call 包回调
│  │  ├─ Env.luau            -- gethui/cloneref/writefile 等探测（Env.Global）
│  │  ├─ Device.luau / Motion.luau / Serializer.luau / NumberField.luau
│  │  ├─ ThemeManager.luau   -- 注册/应用主题；Normalize（补键+透明度归零）；Mode()
│  │  └─ ThemeFactory.luau   -- Build(color, mode) 一个颜色推导整套配色
│  ├─ Components/            -- Window, Tab, Section, Card, Toast, Search, Dialog, ContextMenu, Backdrop
│  ├─ Elements/              -- Toggle, Slider, Dropdown, Input, Keybind, Colorpicker, Button,
│  │                            Paragraph, Divider, Image, ImageButton, Table, Tree, Plot,
│  │                            Drag, Vector(2/3), Radio, Selectable, ProgressBar, SeparatorText
│  └─ Addons/                -- SaveManager, ThemeEditor, ThemeLibrary, Watermark
├─ build/
│  ├─ bundle.py              -- 打包成单文件
│  ├─ copy_to_workspace.py   -- 复制到 Potassium workspace（MyUI.luau + MyUI-demo.luau）
│  ├─ gen_dark_palette.py    -- 生成 Dark.luau 推导值用
│  └─ opaque_pass.py / bump_readme*.py  -- 一次性脚本
├─ tests/{mock.luau,smoke.luau,run_smoke.py}
├─ docs/API.md               -- 完整 API（新功能要同步）
├─ loader.luau               -- GitHub API 找最新 SHA → jsDelivr 固定地址（带防缓存）
├─ example.luau              -- demo（当前：Combat/Visuals/Heavy/Widgets/New/设置）
└─ README.md / HANDOFF.md
```

## 4. 关键机制

- **打包**：`build/bundle.py` 把 `src/**` 内联成单文件，`require` 改写成 `__require(id)`；`mask_comments()` 防止注释里的 require 被当依赖；读文件 `utf-8-sig`
- **状态**：控件 `Name`（缺省自动生成）→ `State`；`Library.Options[name]` 读写；`SetValue` 静默、用户操作触发回调
- **主题热切换**：`ThemeManager.Apply` 原地改写 `Theme` 表 → `Window:RefreshTheme()`；不重建 UI
- **主题推导**：`ThemeFactory.Build(color, mode)`；`Dark`/`Light` 模块是预设，`"Dark"` 预设 = 默认蓝推导结果
- **主题文件**：`ThemeLibrary` → `MyUI/themes/<名>.luau`，默认主题 `_default.txt`
- **配置**：`SaveManager` → `MyUI/configs/<名>.luau`，含 values + ui（窗口几何）+ theme（调色板）；`_autoload.txt`
- **回调安全**：用户 `Callback` 都过 `Safe.Call`，报错变一行日志 + 错误通知

## 5. 已实现功能

**窗口**
- 拖动、多窗口置顶（`DisplayOrder`）、`MinSize 480×320`、右下角 L 形缩放、位置尺寸可存档
- 标题栏左上 `▼/▶` 收起；**收起后标题栏完全透明**（`Backdrop.Visible=false` + 标题栏 100% 透明），只留白色文字/图标（带深色描边）
- 右上角 放大镜（30px）+ ×（30px，间隔 8px）
- **点 × 先弹确认弹窗**（`Window:Dialog`），确认才销毁
- `RightControl` 隐藏整个界面（`SetUIVisible` / `ToggleUI` / `SetToggleKey`）

**Tab / 分组**
- 左侧竖排 Tab，选中只变背景色；拖拽排序（>6px 判定）；懒加载 `LazySection`
- **`Tab:Pages { Text, Values, Default }`**：一个下拉切换若干页，每页可 `:Section(title)`
- **`Section:Group { Text, Expanded }`**：可折叠分组（▼/▶ 三角、可嵌套）；展开用 `ToggleExpanded()`（`Toggle` 是建控件）
- Tab 现在直接支持全部 Section 方法（Drag/Vector/Radio/ProgressBar/SeparatorText/SmallButton/ImageButton/Selectable/Histogram/Indent/Row）

**控件**
Toggle（只点开关热区）、Slider（点数字精确输入）、Dropdown（虚拟化/搜索/多选）、Input（右键复制/粘贴/清空）、Keybind、Colorpicker（紧凑方块：SV + 右侧竖条色相 + 竖条透明度；面板带全窗口拦截层）、Button、Paragraph、Divider、Image、ImageButton、Table（SetRows/SetColumns）、Tree（SetNodes）、Plot、Drag、Vector2/Vector3、Radio、Selectable、ProgressBar、SeparatorText、SmallButton

**系统**
- 通知：右上角栈，最多 4 条，强调色跟随主题
- 搜索：放大镜 / `Ctrl+F` → **窗口内视图**；点结果跳转 + 高亮；回车不跳转；顶部搜索栏一体 + 竖分割线 + 「关闭」
- Dialog：二次确认弹窗，**弹窗层挂在 ScreenGui（window.Gui）上**，不受窗口高度影响
- Theme：模式「蓝色 / 白色」；主题色一个调色框定全局；主题文件六个操作；**分享码**（`MYUI-THEME:...`）；默认主题
- Config：存储状态行 / 配置名 / 已有配置 / 刷新 / 创建 / 加载 / 覆盖 / 删除（确认）/ 设为自动加载 / 重置自动加载；**配置记住主题**
- 设置菜单（example 里）：一个「设置」Tab，顶部「设置页面」下拉（主题 / 配置，默认主题）；主题页顺序：界面（只留按键绑定）→ 主题 → 主题文件

## 6. 用户设计偏好（**必须遵守**）

| 偏好 | 说明 |
|---|---|
| 不要 Tooltip | 已彻底移除 |
| 设置行不要悬停变色 | Card 的 hover/press 动画已删 |
| 标题栏不随聚焦变色 | 展开时用 `Theme.TitleBg` |
| 开关只点开关切换 | 行文字点了无效 |
| 主题全不透明 | 所有 `*Transparency = 0`；半透明观感用预混实色 |
| 深色底跟随主题色 | **不是纯黑也不是写死的经典 ImGui 色**；蓝色→蓝底、绿色→绿底 |
| Dark 预设 = 默认蓝推导结果 | `Dark.luau` 数值 = ThemeFactory.Build(#569CFF, "Dark") |
| 模式名：蓝色 / 白色 | 内部仍是 Dark / Light |
| 收起的标题栏 | 100% 透明、无窗口底、白色文字/图标带描边（"完全透明也可以，图案有一点颜色就行"） |
| 关闭 × 弹确认 | 展开/收起两种状态都要弹 |
| 设置页 | 一个 Tab + 下拉切 主题/配置，默认主题；「界面」置最上且只留按键绑定；不要"窗口"分组和两个快捷按钮 |
| 搜索关闭 | 文字「关闭」，不要 ×；搜索栏一体加分割线 |

## 7. 开发流程

```powershell
cd "D:\Example ui\MyUI"

python build\bundle.py                         # 构建
$env:PYTHONIOENCODING = "utf-8"
python tests\run_smoke.py                      # 80 项冒烟测试
powershell -ExecutionPolicy Bypass -File publish.ps1 "feat: 说明（v0.x.0）"   # 发布
python build\copy_to_workspace.py              # 同步到执行器 workspace
```

发布后把 `publish.ps1` 打印的 **commit 固定链接**给用户。不要给 `@main` 链接（CDN 缓存）。

测试环境无 Studio：`luau.exe` + `tests/mock.luau`。

## 8. 约定与坑（踩过的）

1. **Luau 语法**：只写 Lua 5.1 兼容语法——不用 `+=`、反引号、`::`、`continue`；表键不能是裸中文（用 `["蓝色"]`）
2. **冒号调用**：`function a:b()` 必须 `a:b()`；曾经 `search.Reveal(entry)` 传错 self 导致跳转失效
3. **透明 Frame 收不到点击**：命中区用 `TextButton`；搜索/取色器/下拉的面板都做成 TextButton 吃输入
4. **收起时 Root 只有 27px 高**：
   - Dialog 层**必须挂 `window.Gui`**（挂 Root 会被压到标题栏，点两下 × 就误触弹窗按钮并关闭）
   - 收起时**必须隐藏 Backdrop**，否则标题栏再透明也露出不透明窗口底（用户看到的"灰色"）
   - 标题栏文字要加深色描边，否则白字在亮背景上看不清
5. **Toast 上限**：关闭必须立刻从 live 移除，否则 `while #live > MAX` 死循环卡死
6. **listfiles 路径**：Potassium 返回完整 Windows 路径（反斜杠）→ 必须 `basename` 处理 `/` 和 `\`；`isfile` 不可靠时用 `readfile` 兜底；目录只 `makefolder(目标)` 一次，避免多套一层
7. **主题列表污染**：从配置恢复主题时直接写 `Library.Theme` + `RefreshTheme()`，**不要 RegisterTheme**（会多出主题条目，`#Themes()==2` 测试会挂）
8. **主题缺键**：新主题必须和 Dark 键一致（RowPress / ButtonHover / TabHover 等都要有），`ThemeManager.Normalize` 会补键并归零透明度
9. **透明混合**：白底 22% 透明度叠在灰墙上就是灰——别误以为是 bug
10. **publish.ps1 必须 UTF-8 带 BOM**（PS 5.1）
11. **网络抖动**：`git push` 偶尔失败，publish.ps1 重试 3 次；还会再失败就手动多推
12. **命名冲突**：控件对象的方法别和"创建控件"方法重名（`group:Toggle` 撞 `Section:Toggle` → 用 `ToggleExpanded`）
13. **搜索索引**：新控件要 `Section:_index(config, frame)`
14. **改完对比旧版**：用户截图里的版本号很重要（本次"透明没生效"其实是运行的 v0.28.1）

## 9. 当前状态 / 待验证

- **v0.28.3 的收起透明**：代码已按上述修复，但用户最后一次截图是 v0.28.1，**尚未确认新版本效果**
- 若新版本仍不透明：检查是否还有别的层（Backdrop 子元素、Separator 线等），让用户报版本号
- 搜索索引目前只搜控件；主题名/配置名不在搜索里
- 没有：界面缩放、配置快捷键、移动端适配、手柄、本地化

## 10. 下一步候选

| 优先 | 功能 |
|---|---|
| 1 | **界面缩放** `Library:SetScale(0.8~1.3)`（UIScale 滑块，存进配置） |
| 2 | **配置快捷键**（F1/F2/F3 快速保存/加载）+ 当前配置名显示 |
| 3 | 搜索覆盖主题名 / 配置名 |
| 4 | 配置记住主题已做；可加"恢复默认设置"按钮 |
| 5 | 移动端适配（窗口布局/尺寸） |

## 11. 新对话开场

```
项目在 D:\Example ui\MyUI，先读 HANDOFF.md 和 docs/API.md 了解现状。
当前版本 v0.28.3，提交 8ac2cdb。
我的需求：<新需求>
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

-- 设置页式多页
local pages = Tab:Pages { Text = "设置页面", Values = { "主题", "配置" }, Default = "主题" }
pages["主题"]:Section("界面"):Keybind { Text = "显示/隐藏界面", Default = "RightControl" }

-- 弹窗
Win:Dialog { Title = "确认", Content = "确定？", Buttons = { { Title = "确定" }, { Title = "取消" } } }

-- 系统
Library:Notify { Title = "标题", Content = "内容", Duration = 3 }
Library:SetTheme("Dark") / ("Light")
Library:ApplyBaseColor(Color3.fromRGB(86,156,255), "Dark")   -- mode 可选
Library:SetUIVisible(false)                                   -- RightControl 切回
Win:SetCollapsed(true) / Win:ToggleCollapsed()

-- 主题文件
Library.ThemeLibrary:Save("Neon") / :Load("Neon") / :Delete("Neon") / :List()
Library.ThemeLibrary:SetDefault("Neon") / :ClearDefault()
Library.ThemeLibrary:Export() / :Import(code, "Neon")

-- 配置
Library.SaveManager:Save("pvp") / :Load("pvp") / :Delete("pvp") / :List()
Library.SaveManager:SetAutoload("pvp") / :ClearAutoload() / :Exists("pvp")
```
