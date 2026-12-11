import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent


def edit(path, fn):
    p = ROOT / path
    text = p.read_text(encoding="utf-8-sig")
    p.write_text(fn(text), encoding="utf-8", newline="\n")


def strip_tooltip_lines(text):
    return re.sub(r"(?m)^[ \t]*Tooltip = .*,\n", "", text)


edit("example.luau", lambda t: strip_tooltip_lines(t).replace(
    "提示：控件支持 Tooltip，鼠标悬停可看详情。",
    "这是说明文字，用来写使用须知。",
))

edit("docs/API.md", lambda t: strip_tooltip_lines(t).replace(
    '{ Name = "Combat", Tooltip = "可选" }', '{ Name = "Combat" }'
))

def fix_readme(t):
    t = t.replace(
        "| 体验 | **Tooltip**、Tab 横向滚动、手机端行高与隐藏按钮 |",
        "| 体验 | Tab 横向滚动、手机端行高与隐藏按钮 |",
    )
    t = re.sub(r"(?m)^.*Tooltip\.luau.*\n", "", t)
    t = t.replace(
        "│   │   ├── Card.luau             一行设置的壳（+ Tooltip）",
        "│   │   ├── Card.luau             一行设置的壳",
    )
    t = strip_tooltip_lines(t)
    t = t.replace("4. 低端机降级策略（关动效/关 Tooltip 延迟）", "4. 低端机降级策略（关动效）")
    return t

edit("README.md", fix_readme)

edit("types/MyUI.luau", lambda t: re.sub(r"(?m)^[ \t]*Tooltip: string\?,\n", "", t))

edit("src/Tokens.luau", lambda t: t.replace(
    "\t-- Tooltip\n\tTooltipDelay = 0.35,\n\tTooltipMaxWidth = 260,\n", ""
))

edit("src/Components/Card.luau", lambda t: t.replace(
    "    支持 Tooltip（悬停显示说明）。\n", ""
))

edit("src/Components/Section.luau", lambda t: t.replace(
    '        sec:Toggle{ Text = "Enabled", Tooltip = "说明文字" }',
    '        sec:Toggle{ Text = "Enabled" }',
))

edit("src/Components/Tab.luau", lambda t: t.replace(
    "\tself.Tooltip = config.Tooltip\n", ""
))

edit("src/Components/Window.luau", lambda t: t.replace(
    "浮层（下拉 / 取色器 / Tooltip）", "浮层（下拉 / 取色器 / 搜索结果）"
))

edit("src/Themes/Dark.luau", lambda t: t.replace(
    "-- 浮层（下拉 / 取色器 / Tooltip）", "-- 浮层（下拉 / 取色器 / 搜索结果）"
))

print("cleanup done")
