import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent


def edit(path, fn):
    p = ROOT / path
    text = p.read_text(encoding="utf-8-sig")
    p.write_text(fn(text), encoding="utf-8", newline="\n")


def fix_example(t):
    t = t.replace(
        """-- 水印（左上角，可拖动）
local watermark = Library:Watermark {
	Position = UDim2.fromOffset(16, 16),
}

""",
        "",
    )
    t = t.replace(
        """		Window.Title.Text = value
		watermark:SetText("MyUI v" .. Library.Version .. "  |  " .. value)
""",
        "		Window.Title.Text = value\n",
    )
    return t


edit("example.luau", fix_example)
print("example cleaned")
