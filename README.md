# MyUI v0.3

A 风格（Iris 工具风）Roblox UI 库 · 单文件 loadstring 注入 · 零依赖

> 目标场景：执行器脚本 Hub（不做 Studio 兼容）。参考了 Iris（MIT）的配色、密度与窗口 chrome，代码全部自写。

---

## 现在是什么样

| 项 | 值 |
|---|---|
| 产物 | `dist/MyUI.luau`，**66.6 KB**，单文件 |
| 模块 | 21 个（`src/` 下，可读可改） |
| 风格 | 0 圆角 / 1px 描边 / 等宽字体 / 深色 / 高密度 |
| 已实现 | Window（拖动/聚焦/最小化键/关闭）、Tab、Section、Card、Toggle、Slider、**Dropdown**（虚拟化+搜索+多选）、Button |
| 框架层 | **State**（状态层）、**Options 代理**、**SaveManager**（存档）、**SafeCallback**（回调保护） |
| 未实现 | Input、Keybind、Colorpicker、Tooltip、主题热切换 |

## 快速开始

```powershell
# 1. 构建（把 src/ 合成单文件）
cd MyUI
python build/bundle.py

# 2. 开热重载服务器（一直开着）
python -m http.server 8088

# 3. 执行器里跑
loadstring(game:HttpGet("http://127.0.0.1:8088/dist/MyUI.luau?t=" .. os.time()))()
```

改完 `src/` 里的代码 → 重跑第 1 步 → 再执行第 3 步，窗口会**自动替换**（库里做了热重载销毁）。

## 目录

```
MyUI/
├── src/
│   ├── init.luau                 入口：Library:Window / Options / Destroy
│   ├── Theme.luau                ★ 全部颜色（改这里）
│   ├── Tokens.luau               ★ 尺寸/字体/动效（改这里）
│   ├── Core/
│   │   ├── Env.luau              执行器能力探测（唯一出现 gethui 的地方）
│   │   ├── Registry.luau         连接/实例登记，一次销毁
│   │   ├── Creator.luau          实例工厂
│   │   └── Motion.luau           Tween 封装（以后换 ripple 只改这里）
│   ├── Components/
│   │   ├── Backdrop.luau         窗口底板
│   │   ├── Window.luau           标题栏 / Tab 栏 / 内容区 / 拖动
│   │   ├── Tab.luau              标签页
│   │   ├── Section.luau          分组
│   │   └── Card.luau             一行设置的壳（左文字 + 右控件槽）
│   └── Elements/
│       ├── Toggle.luau           开关（30×14 直角轨道）
│       ├── Slider.luau           滑块
│       └── Button.luau           按钮
├── build/bundle.py               打包器（约 130 行，不依赖 Rojo/Wally）
├── tests/
│   ├── mock.luau                 极简 Roblox 模拟环境
│   ├── smoke.luau                冒烟测试（15 项）
│   └── run_smoke.py              用 luau CLI 跑，不需要 Studio
├── dist/MyUI.luau                产物（自动生成，别手改）
└── example.luau                  用法示例
```

## 改风格只改两张表

**颜色** `src/Theme.luau`：

```lua
Bg        = Color3.fromRGB(15, 15, 15),   -- 窗口底
Accent    = Color3.fromRGB(66, 150, 250), -- 开关/滑块/选中
Text      = Color3.fromRGB(255, 255, 255),
Border    = Color3.fromRGB(110, 110, 125),
TabActive = Color3.fromRGB(51, 105, 173),
```

**尺寸/字体** `src/Tokens.luau`：

```lua
Font = "Code",     -- 换成 "BuilderSans" 就是现代无衬线
Radius = 0,        -- 换成 4 / 8 立刻变圆润
RowHeight = 30,     -- 密度
```

改完跑一次 `python build/bundle.py`。

## 写一个元素

```lua
local Win = Library:Window { Title = "MyUI", Size = UDim2.fromOffset(620, 420) }
local Tab = Win:Tab { Name = "Combat" }
local Sec = Tab:Section("Aimbot")

Sec:Toggle {
    Name = "aimbot.enabled",      -- 写进 Library.Options
    Text = "Enabled",
    Default = false,
    Callback = function(value) print(value) end,
}

Sec:Slider {
    Name = "aimbot.fov",
    Text = "FOV",
    Min = 0, Max = 360, Default = 90, Rounding = 0,
}

print(Library.Options["aimbot.enabled"])
```

三种取值方式：`Library.Options[name]` / `element:GetValue()` / `Callback(value)`。
区别：**用户点击**会触发 `Callback`，程序 `:SetValue()` 不会（避免回调风暴）。

## 状态与存档（v0.3 新增）

所有控件的值都在 `Library.State` 里，`Library.Options` 是它的兼容代理。

```lua
-- 读
Library.Options["aimbot.enabled"]      -- 等价于 Library.State:Get("aimbot.enabled")

-- 程序写入（会触发控件的 Callback）
Library.Options["aimbot.fov"] = 120

-- 程序写入但不触发回调（等价于 element:SetValue）
Library.State:Set("aimbot.fov", 120, true)

-- 监听变化
Library.State:On("aimbot.enabled", function(value, old)
    print("变了", value, old)
end)

-- 只要存档数据
local snapshot = Library.State:Snapshot()
```

**存档**：

```lua
local save = Library.SaveManager
save:SetFolder("MyUI/configs")
save:Save("pvp")        -- 返回 ok, err
save:Load("pvp")
save:List()             -- { "pvp", "legit" }
save:Delete("pvp")
save:SetAutoload("pvp") -- 下次启动自动加载
save:LoadAutoload()

-- 或者直接生成一整套配置 UI（保存/读取/删除/自动加载）
save:BuildSection(tab)
```

存档格式是 Lua 字面量（不是 JSON），所以多选下拉的任意键值都能原样往返。

**回调保护**：用户 Callback 报错不会炸 UI，只会打一条带 traceback 的 `warn`。



```powershell
python build/bundle.py       # 先产物
python tests/run_smoke.py    # 15 项冒烟测试（需 luau.exe，脚本里有下载说明）
```

测试跑的是 `tests/mock.luau` 里的假 Roblox 环境：能抓 nil 索引、require 顺序、拼写错误、状态逻辑，**但不能替代真机看效果**。

## 发布到 GitHub（拿到别人能用的链接）

仓库已经在本地初始化并提交好了（分支 `main`，2 个提交）。你只需要建远端再推一次：

**1. 建空仓库**：打开 https://github.com/new
- Repository name 填 `myui`
- 选 **Public**（Private 的 raw 链接需要 token，执行器用不了）
- **不要**勾 Add a README / .gitignore / license

**2. 推送**（Git Credential Manager 会弹浏览器登录，登录一次即可）

```powershell
cd "D:\Example ui\MyUI"
git remote add origin https://github.com/你的用户名/myui.git
git push -u origin main
```

**3. 拿原始链接**

```
https://raw.githubusercontent.com/你的用户名/myui/main/dist/MyUI.luau
```

**4. 改 `loader.luau` 顶部三行**

```lua
local USER = "你的用户名"
local REPO = "myui"
local BRANCH = "main"
```

然后整段复制 `loader.luau` 进执行器执行。

**以后更新**（改完 src 一行就发版）：

```powershell
powershell -ExecutionPolicy Bypass -File publish.ps1 "改了开关颜色"
```

> 缓存实情（实测过的，不是猜的）：
> - `jsDelivr` 由 `publish.ps1` 自动调用 purge 接口刷新，**推完立刻生效**，推荐日常用。
> - `raw.githubusercontent.com` 按路径缓存约 **5 分钟**，加 `?t=` 也**不一定**能绕过（实测无效），要立刻生效就用「固定到提交」的链接：
>   `https://raw.githubusercontent.com/用户名/myui/<提交SHA>/dist/MyUI.luau`
> - `publish.ps1` 每次结束会把这两条链接都打印出来，复制即可。



## 下一步

1. `Input`（文本框）—— 存档配置命名、搜索框都复用它
2. `Keybind` —— 键盘 + 鼠标 + 手柄，逻辑独立
3. `Colorpicker` —— 复用 Slider 的归一化
4. 主题运行时切换（现在改颜色要重新注入）
5. 类型定义（`export type`）+ API 文档

## 归属

- 配色与尺寸参考 [Iris](https://github.com/Michael-48/Iris)（MIT，© Michael-48 / SirMallard），未复制源码。
- 本库代码 MIT。
