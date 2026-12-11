import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent


def edit(path, fn):
    p = ROOT / path
    text = p.read_text(encoding="utf-8-sig")
    p.write_text(fn(text), encoding="utf-8", newline="\n")


def fix_readme(t):
    t = t.replace("# MyUI v0.12", "# MyUI v0.13")
    t = t.replace("**137.7 KB**", "**140.9 KB**")
    t = t.replace("| 模块 | 33 个", "| 模块 | 34 个")
    t = t.replace(
        "| 主题 | **热切换**（Dark / Light / 自定义，不重建 UI） |",
        "| 主题 | **热切换**（Dark / Light / 自定义，不重建 UI）+ **可视化主题编辑器** |",
    )
    return t


edit("README.md", fix_readme)
print("readme updated")
