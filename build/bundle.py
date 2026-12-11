"""
MyUI 打包器：把 src/ 下的所有 .luau 合成一个可 loadstring 的单文件。

为什么不用 Rojo/Wally：
  产物只需要「一个字符串」，不需要 Studio 工程结构。
  自己写 100 行，路径规则完全可控，还能顺手注入版本号和哈希。

用法：
  python build/bundle.py
输出：
  dist/MyUI.luau
"""

import hashlib
import re
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
DIST = ROOT / "dist"
OUT = DIST / "MyUI.luau"


def read_version() -> str:
    """版本号唯一来源：src/Version.luau，避免出现三个地方对不上（Fluent 的老毛病）。"""
    path = SRC / "Version.luau"
    if not path.exists():
        return "0.0.0"
    match = re.search(r'"([^"]+)"', path.read_text(encoding="utf-8"))
    return match.group(1) if match else "0.0.0"


VERSION = read_version()

REQUIRE_RE = re.compile(r"""require\(\s*(["'])([^"']+)\1\s*\)""")


def mask_comments(source: str) -> str:
    """把注释替换成空格（保持长度和换行不变），避免注释里的 require(...) 被误当成依赖。"""
    out = list(source)
    index, length = 0, len(source)

    while index < length:
        char = source[index]

        # 字符串：整段跳过（里面的 -- 不是注释）
        if char in ("'", '"'):
            quote = char
            index += 1
            while index < length:
                if source[index] == "\\":
                    index += 2
                    continue
                if source[index] == quote:
                    index += 1
                    break
                index += 1
            continue

        # 注释
        if char == "-" and index + 1 < length and source[index + 1] == "-":
            scan = index + 2
            level = 0
            is_long = False
            if scan < length and source[scan] == "[":
                probe = scan + 1
                while probe < length and source[probe] == "=":
                    level += 1
                    probe += 1
                if probe < length and source[probe] == "[":
                    is_long = True
                    closer = "]" + "=" * level + "]"
                    end = source.find(closer, probe + 1)
                    end = length if end == -1 else end + len(closer)

            if is_long:
                for position in range(index, end):
                    if out[position] != "\n":
                        out[position] = " "
                index = end
                continue

            end = source.find("\n", index)
            end = length if end == -1 else end
            for position in range(index, end):
                out[position] = " "
            index = end
            continue

        index += 1

    return "".join(out)


def module_key(path: Path) -> str:
    return path.relative_to(SRC).with_suffix("").as_posix()


def resolve(base_key: str, relative: str) -> str:
    """把 ./X、../X 解析成 src 根下的路径。"""
    parts = base_key.split("/")[:-1]
    for segment in relative.split("/"):
        if segment in ("", "."):
            continue
        if segment == "..":
            if not parts:
                raise ValueError(f"路径越界: {relative} (from {base_key})")
            parts.pop()
        else:
            parts.append(segment)
    return "/".join(parts)


def main() -> int:
    files = sorted(SRC.rglob("*.luau"))
    if not files:
        print("找不到任何 .luau 文件，请在 MyUI/ 目录下运行")
        return 1

    key_to_path = {module_key(p): p for p in files}
    if "init" not in key_to_path:
        print("缺少 src/init.luau（入口）")
        return 1

    order = ["init"] + sorted(k for k in key_to_path if k != "init")
    ids = {key: index + 1 for index, key in enumerate(order)}

    errors: list[str] = []
    chunks: list[str] = []

    for key in order:
        # utf-8-sig：防止 Windows 编辑器写入的 BOM 被塞进产物（会导致 loadstring 解析失败）
        source = key_to_path[key].read_text(encoding="utf-8-sig").rstrip("\n")
        module_id = ids[key]

        masked = mask_comments(source)
        replacements: list[tuple[int, int, str]] = []

        for match in REQUIRE_RE.finditer(masked):
            raw = match.group(2)
            if not raw.startswith((".", "/")):
                errors.append(f"{key}: 只支持相对 require，遇到 {raw!r}")
                continue
            try:
                target = resolve(key, raw)
            except ValueError as exc:
                errors.append(f"{key}: {exc}")
                continue
            if target not in ids:
                errors.append(f"{key}: 找不到模块 {raw!r} → {target!r}")
                continue
            replacements.append((match.start(), match.end(), f"__require({ids[target]})"))

        for start, end, replacement in reversed(replacements):
            source = source[:start] + replacement + source[end:]

        chunks.append(f"__M[{module_id}] = function() --[[ {key} ]]\n{source}\nend")

    if errors:
        print("打包失败：")
        for error in errors:
            print("  -", error)
        return 1

    header = f"""--!nocheck
--[[
    MyUI v{VERSION}  |  A 风格（Iris 工具风）
    构建时间: {datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")}
    模块数量: {len(order)}
    由 build/bundle.py 生成，请勿手工修改（改 src/）
]]

local __M = {{}}
local __C = {{}}

local function __require(id)
	local cached = __C[id]
	if cached ~= nil then
		return cached
	end
	local factory = __M[id]
	if not factory then
		error("MyUI: 模块 " .. tostring(id) .. " 不存在", 2)
	end
	local value = factory()
	__C[id] = value
	return value
end
"""

    body = "\n\n".join(chunks)
    bundle = header + "\n" + body + "\n\nreturn __require(1)\n"

    DIST.mkdir(parents=True, exist_ok=True)
    OUT.write_text(bundle, encoding="utf-8", newline="\n")

    digest = hashlib.sha256(bundle.encode("utf-8")).hexdigest()[:16]
    size_kb = OUT.stat().st_size / 1024

    print(f"OK  {OUT.relative_to(ROOT)}")
    print(f"    模块 {len(order)} 个，{size_kb:.1f} KB，sha256 {digest}")
    print("    模块顺序：")
    for key in order:
        print(f"      [{ids[key]:2d}] {key}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
