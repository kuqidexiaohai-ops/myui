import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent


def edit(path, fn):
    p = ROOT / path
    text = p.read_text(encoding="utf-8-sig")
    p.write_text(fn(text), encoding="utf-8", newline="\n")


def fix_readme(t):
    t = t.replace("# MyUI v0.13", "# MyUI v0.15")
    t = t.replace("**140.9 KB**", "**142.6 KB**")
    t = t.replace(
        "| 主题 | **热切换**（Dark / Light / 自定义，不重建 UI）+ **可视化主题编辑器** |",
        "| 主题 | **热切换**（Dark / Light / 自定义）+ **一体化调色**（选项目 → 一个调色框 → 保存） |",
    )
    t = t.replace(
        "| 窗口 | **右下角拖拽缩放**、**位置/尺寸随配置存档**、Tab 懒加载（`LazySection`）、**全局显示/隐藏（RightControl）** |",
        "| 窗口 | **右下角拖拽缩放**、**位置/尺寸随配置存档**、Tab 懒加载、**左侧倒三角收起/展开**（或 RightControl） |",
    )
    return t


edit("README.md", fix_readme)
print("readme updated")
