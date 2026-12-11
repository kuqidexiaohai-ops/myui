import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent


def edit(path, fn):
    p = ROOT / path
    text = p.read_text(encoding="utf-8-sig")
    p.write_text(fn(text), encoding="utf-8", newline="\n")


def fix_readme(t):
    t = t.replace("# MyUI v0.17", "# MyUI v0.18")
    t = t.replace("**141.0 KB**", "**169.5 KB**")
    t = t.replace("| 模块 | 35 个", "| 模块 | 41 个")
    t = t.replace(
        "| 控件 | Toggle、Slider、**Dropdown**（虚拟化+搜索+多选）、Button、Input、Keybind、Colorpicker、**Paragraph**、**Divider** |",
        "| 控件 | Toggle、Slider、**Dropdown**、Button、Input、Keybind、Colorpicker、Paragraph、Divider、**Image**、**Table**、**Tree**、**Plot** |",
    )
    t = t.replace(
        "| 窗口 | **标题栏 ▼ 收起/展开**、**右下角拖拽缩放**、**位置/尺寸随配置存档**、Tab 懒加载、RightControl 隐藏 |",
        "| 窗口 | 标题栏 ▼ 收起、右下角缩放、位置尺寸存档、**Tab 拖拽排序**、**多窗口置顶**、RightControl 隐藏 |",
    )
    return t


edit("README.md", fix_readme)
print("readme updated")
