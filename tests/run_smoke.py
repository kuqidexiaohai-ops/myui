"""
把 mock + 打包产物 + 冒烟测试拼成一个文件，用 luau CLI 跑。
不需要 Roblox / Studio。

用法：
    python tests/run_smoke.py           # 自动找 %TEMP%\\luau-cli\\luau.exe
    python tests/run_smoke.py path\\to\\luau.exe
"""

import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUNDLE = ROOT / "dist" / "MyUI.luau"
MOCK = ROOT / "tests" / "mock.luau"
SMOKE = ROOT / "tests" / "smoke.luau"


def find_luau() -> str | None:
    if len(sys.argv) > 1:
        return sys.argv[1]
    candidate = Path(tempfile.gettempdir()) / "luau-cli" / "luau.exe"
    if candidate.exists():
        return str(candidate)
    return shutil.which("luau")


def main() -> int:
    luau = find_luau()
    if not luau:
        print("找不到 luau 可执行文件。下载：https://github.com/luau-lang/luau/releases")
        return 1
    if not BUNDLE.exists():
        print("先跑 python build/bundle.py")
        return 1

    bundle = BUNDLE.read_text(encoding="utf-8")
    # 产物结尾是 return __require(1)，包进函数里才能和 mock 拼在一起
    wrapped = (
        "local function loadBundle()\n"
        "  return (function()\n"
        + bundle
        + "\n  end)()\n"
        "end\n"
    )

    assembled = MOCK.read_text(encoding="utf-8") + "\n" + wrapped + "\n" + SMOKE.read_text(encoding="utf-8")

    target = Path(tempfile.gettempdir()) / "myui_smoke.luau"
    target.write_text(assembled, encoding="utf-8")

    print(f"用 {luau} 运行冒烟测试…")
    result = subprocess.run([luau, str(target)], capture_output=True, text=True, encoding="utf-8")
    print(result.stdout)
    if result.stderr.strip():
        print(result.stderr)
    return result.returncode


if __name__ == "__main__":
    sys.exit(main())
