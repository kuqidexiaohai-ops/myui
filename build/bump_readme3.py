import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent


def edit(path, fn):
    p = ROOT / path
    text = p.read_text(encoding="utf-8-sig")
    p.write_text(fn(text), encoding="utf-8", newline="\n")


def fix_readme(t):
    t = t.replace("# MyUI v0.15", "# MyUI v0.16")
    t = t.replace("**142.6 KB**", "**143.6 KB**")
    t = t.replace("| 模块 | 34 个", "| 模块 | 35 个")
    t = t.replace(
        "| 主题 | **热切换**（Dark / Light / 自定义）+ **一体化调色**（选项目 → 一个调色框 → 保存） |",
        "| 主题 | **热切换** + **一个调色框定全局**（由基色自动推导整套配色） |",
    )
    t = t.replace(
        "| 窗口 | **右下角拖拽缩放**、**位置/尺寸随配置存档**、Tab 懒加载、**左侧倒三角收起/展开**（或 RightControl） |",
        "| 窗口 | **标题栏 ▼ 收起/展开**、**右下角拖拽缩放**、**位置/尺寸随配置存档**、Tab 懒加载、RightControl 隐藏 |",
    )
    return t


edit("README.md", fix_readme)
print("readme updated")
