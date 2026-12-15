"""用 mock + 打包产物跑一段 Lua，把 ApplyBaseColor 推导出的调色板打印成 Dark.luau 的内容。"""

import pathlib
import re
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
LUAU = pathlib.Path(tempfile.gettempdir()) / "luau-cli" / "luau.exe"

SNIPPET = r"""
local Library = loadBundle()
Library:ApplyBaseColor(Color3.fromRGB(86, 156, 255), "Dark")
local order = {
	"Bg","BgTransparency","Border","BorderTransparency",
	"TitleBg","TitleBgTransparency","TitleBgActive","TitleBgActiveTransparency",
	"Panel","PanelTransparency",
	"Text","TextTransparency","TextMuted","TextMutedTransparency",
	"Accent","AccentTransparency","AccentDim","AccentDimTransparency",
	"RowHover","RowHoverTransparency","RowPress","RowPressTransparency","RowSelectedTransparency",
	"ButtonHover","TabHover",
	"Tab","TabTransparency","TabActive","TabActiveTransparency","TabHoverTransparency",
	"Separator","SeparatorTransparency","Scrollbar","ScrollbarTransparency",
}
for _, key in ipairs(order) do
	local value = Library.Theme[key]
	if type(value) == "table" and value.R ~= nil then
		local r = math.floor(value.R * 255 + 0.5)
		local g = math.floor(value.G * 255 + 0.5)
		local b = math.floor(value.B * 255 + 0.5)
		print(string.format("\t%s = Color3.fromRGB(%d, %d, %d),", key, r, g, b))
	else
		print(string.format("\t%s = %s,", key, tostring(value)))
	end
end
"""


def main() -> None:
    bundle = (ROOT / "dist" / "MyUI.luau").read_text(encoding="utf-8")
    wrapped = "local function loadBundle()\n  return (function()\n" + bundle + "\n  end)()\nend\n"
    assembled = (ROOT / "tests" / "mock.luau").read_text(encoding="utf-8") + "\n" + wrapped + SNIPPET
    target = pathlib.Path(tempfile.gettempdir()) / "gen_palette.luau"
    target.write_text(assembled, encoding="utf-8")
    result = subprocess.run([str(LUAU), str(target)], capture_output=True, text=True, encoding="utf-8")
    print(result.stdout)
    if result.stderr.strip():
        print("STDERR:", result.stderr)


if __name__ == "__main__":
    main()
