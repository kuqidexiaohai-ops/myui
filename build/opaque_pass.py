"""把各控件里写死的半透明背景改成主题驱动（全不透明主题下自动变实色）。"""

import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent / "src"

REPLACEMENTS = {
    "Elements/Button.luau": [("BackgroundTransparency = 0.4,", "BackgroundTransparency = Theme.AccentDimTransparency,")],
    "Elements/Toggle.luau": [("BackgroundTransparency = 0.4,", "BackgroundTransparency = Theme.AccentDimTransparency,")],
    "Elements/Slider.luau": [("BackgroundTransparency = 0.2,", "BackgroundTransparency = Theme.AccentDimTransparency,")],
    "Elements/Dropdown.luau": [
        ("BackgroundTransparency = 0.5,", "BackgroundTransparency = Theme.AccentDimTransparency,"),
        ("searchBox.BackgroundTransparency = 0.5", "searchBox.BackgroundTransparency = Theme.AccentDimTransparency"),
    ],
    "Elements/Table.luau": [
        ("BackgroundTransparency = 0.5,", "BackgroundTransparency = Theme.BgTransparency,"),
        ("BackgroundTransparency = 0.6,", "BackgroundTransparency = Theme.AccentDimTransparency,"),
    ],
    "Elements/Image.luau": [("BackgroundTransparency = 0.4,", "BackgroundTransparency = Theme.AccentDimTransparency,")],
    "Elements/ImageButton.luau": [("BackgroundTransparency = 0.4,", "BackgroundTransparency = Theme.AccentDimTransparency,")],
    "Elements/Plot.luau": [("BackgroundTransparency = 0.55,", "BackgroundTransparency = Theme.BgTransparency,")],
    "Elements/ProgressBar.luau": [("BackgroundTransparency = 0.55,", "BackgroundTransparency = Theme.AccentDimTransparency,")],
    "Elements/Radio.luau": [("BackgroundTransparency = 0.46,", "BackgroundTransparency = Theme.AccentDimTransparency,")],
    "Elements/NumberField.luau": [("BackgroundTransparency = 0.35,", "BackgroundTransparency = Theme.AccentDimTransparency,")],
}


def main() -> None:
    for relative, pairs in REPLACEMENTS.items():
        path = ROOT / relative
        if not path.exists():
            print("skip (missing):", relative)
            continue
        text = path.read_text(encoding="utf-8-sig")
        changed = 0
        for old, new in pairs:
            count = text.count(old)
            if count:
                text = text.replace(old, new)
                changed += count
        if changed:
            path.write_text(text, encoding="utf-8", newline="\n")
            print(f"{relative}: {changed} 处")
        else:
            print(f"{relative}: 无匹配")


if __name__ == "__main__":
    main()
