# MyUI v0.23

A 风格（Iris 工具风）Roblox UI 库 · 单文件 loadstring 注入 · 零依赖

> 目标场景：执行器脚本 Hub（不做 Studio 兼容）。参考了 Iris（MIT）的配色、密度与窗口 chrome，代码全部自写。
> API 参考：[docs/API.md](docs/API.md)

---

## 现在是什么样

| 项 | 值 |
|---|---|
| 产物 | `dist/MyUI.luau`，**227.7 KB**，单文件 |
| 模块 | 50 个（`src/` 下，可读可改） |
| 风格 | 0 圆角 / 1px 描边 / 等宽字体 / 深色 / 高密度 |
| 控件 | Toggle、Slider、**Drag**、**Vector2/3**、**Radio**、**Selectable**、**Colorpicker（带透明度）**、Dropdown、Button、**SmallButton**、**ImageButton**、Input、Keybind、Paragraph、Divider、**SeparatorText**、**ProgressBar**、**Histogram**、Image、Table、Tree、Plot |
| 布局 | **Indent**（缩进块）、**Row**（同一行并排） |
| 框架层 | **State** 状态层、**Options** 代理、**SaveManager** 存档、**Safe** 回调保护 |
| 反馈 | **Notify / Toast**（右上角卡片）、**Watermark**（FPS/Ping，可拖动） |
| 查找 | **窗口内搜索视图**（放大镜打开，点击跳转并高亮） |
| 窗口 | 标题栏 ▼ 收起、右下角缩放、位置尺寸存档、**Tab 拖拽排序**、**多窗口置顶**、RightControl 隐藏 |
| 主题 | **热切换** + **一个调色框定全局**（由基色自动推导整套配色）+ **全不透明**（所有 `*Transparency = 0`，悬停用实色混色） |
| 持久化 | **主题文件**（创建/加载/覆盖/删除/设默认/重置默认）、**配置**（创建/加载/覆盖/删除/设自动加载/重置自动加载） |
| 体验 | **左侧竖排 Tab 侧栏**、左侧强调条、手机端行高与隐藏按钮 |
| 未实现 | 手柄导航、无障碍、本地化 |

---

## 快速开始

```lua
-- 用 loader（自动查最新提交，永远最新）
loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/loader.luau"))()

-- 或者直接跑完整 demo
loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/example.luau"))()
```

写自己的脚本：

```lua
local Library = loadstring(game:HttpGet(LOADER))()

local Window = Library:Window { Title = "我的脚本", Size = UDim2.fromOffset(640, 460) }
local Tab = Window:Tab { Name = "Main" }
local Sec = Tab:Section("设置")

Sec:Toggle {
    Name = "aimbot.enabled",
    Text = "Enabled",
    Default = false,
    Callback = function(value) print(value) end,
}
```

---

## 目录

```
MyUI/
├── src/
│   ├── init.luau                 入口：Window / SetTheme / Options / SaveManager
│   ├── Theme.luau                当前调色板（会被原地改写，所以能热切换）
│   ├── Tokens.luau               尺寸/字体/动效/手机行高
│   ├── Core/
│   │   ├── Env.luau              执行器能力探测（唯一出现 gethui 的地方）
│   │   ├── Registry.luau         连接/实例/清理函数登记，一次销毁
│   │   ├── Creator.luau          实例工厂
│   │   ├── Motion.luau           Tween 封装
│   │   ├── State.luau            状态层（Normalize / Setter / Action / Save）
│   │   ├── Serializer.luau       Lua 字面量序列化（含 Color3）
│   │   ├── Safe.luau             回调保护
│   │   ├── ThemeManager.luau     主题注册 / 切换
│   │   └── Device.luau           手机/桌面判定、尺寸适配
│   ├── Components/
│   │   ├── Backdrop.luau         窗口底板
│   │   ├── Window.luau           标题栏 / Tab 栏 / 内容区 / 拖动 / 手机隐藏
│   │   ├── Tab.luau              标签页
│   │   ├── Section.luau          分组
│   │   ├── Card.luau             一行设置的壳
│   ├── Elements/                 Toggle / Slider / Drag / Vector / Radio / Selectable /
│   │                             Dropdown / Button / ImageButton / Input / Keybind /
│   │                             Colorpicker / ProgressBar / Plot / Table / Tree …
│   └── Themes/                   Dark.luau / Light.luau
├── types/MyUI.luau               公开类型定义（export type，不进产物）
├── docs/API.md                   API 参考
├── build/bundle.py               打包器（约 200 行，不依赖 Rojo/Wally）
├── tests/                        假 Roblox 环境 + 70 项冒烟测试
├── dist/MyUI.luau                产物（自动生成，别手改）
├── loader.luau                   带日志、多镜像、自动取最新提交的加载器
└── example.luau                  完整用法示例
```

---

## 改风格

**颜色** → `src/Themes/Dark.luau` / `Light.luau`，或者运行时：

```lua
Library:SetTheme("Light")        -- 热切换，立刻生效
Library:RegisterTheme("Mine", {  -- 自定义（键要和 Dark 一致）
    Bg = Color3.fromRGB(20, 22, 28),
    Accent = Color3.fromRGB(255, 120, 90),
    -- ...
})
Library:SetTheme("Mine")
```

**尺寸/字体** → `src/Tokens.luau`：

```lua
Font = "Code",            -- 换 "BuilderSans" 就是现代无衬线
Radius = 0,               -- 换 4 / 8 立刻圆润
RowHeight = 30,           -- 桌面行高
RowHeightMobile = 38,     -- 手机行高
```

改完跑一次 `python build/bundle.py`。

---

## 状态与存档

```lua
Library.Options["aimbot.fov"]              -- 读
Library.Options["aimbot.fov"] = 120        -- 写（触发控件 Callback）
Library.State:Set("aimbot.fov", 120, true) -- 写但不触发 Callback
Library.State:On("aimbot.enabled", fn)     -- 监听
```

```lua
local save = Library.SaveManager
save:SetFolder("MyUI/configs")
save:BuildSection(tab)      -- 一键生成：名字输入 + 保存/读取/删除/自动加载
save:Save("pvp")
save:Load("pvp")
```

文件落在执行器 workspace 的 `MyUI/configs/<名字>.luau`，格式是 Lua 字面量（多选的任意键值都能原样往返）。

---

## 测试

```powershell
python build/bundle.py       # 产物
python tests/run_smoke.py    # 31 项冒烟测试（luau CLI，不需要 Studio）
```

测试跑的是 `tests/mock.luau` 的假 Roblox 环境（含假文件系统、假 Color3 HSV 转换），
最后一项断言要求 **全程没有静默的内部错误**——内部 bug 藏不住。

---

## 发布到 GitHub

仓库已经在本地初始化好了（分支 `main`）。建好空仓库后：

```powershell
cd "D:\Example ui\MyUI"
git remote add origin https://github.com/你的用户名/myui.git
git push -u origin main
```

之后每次发版：

```powershell
powershell -ExecutionPolicy Bypass -File publish.ps1 "改了什么"
```

脚本会：构建 → 提交 → 推送 → 打印**固定到本次提交**的链接。

> 缓存实情（实测）：`cdn.jsdelivr.net/...@main/...` 会被 CDN 缓存，可能落后好几个版本；
> `@<提交SHA>` 或 `raw.githubusercontent.com/.../<SHA>/...` 是不可变的，永远正确。
> `loader.luau` 就是先查 GitHub API 拿最新 SHA、再拉固定地址，所以它永远是最新版。

---

## 下一步

1. 输入框右键菜单（复制/粘贴/清空）
2. 拖拽排序 Tab
3. 主题编辑器 UI（不写代码就能调色）
4. 低端机降级策略（关动效）

## 归属

- 配色与尺寸参考 [Iris](https://github.com/Michael-48/Iris)（MIT，© Michael-48 / SirMallard），未复制源码。
- 本库代码 MIT。
