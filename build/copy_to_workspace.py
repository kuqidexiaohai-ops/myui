"""把构建产物和 demo 复制到执行器 workspace，供 readfile 直接注入。"""

import pathlib
import shutil

SRC = pathlib.Path(__file__).resolve().parent.parent
WORKSPACE = pathlib.Path(r"C:\Users\gas\AppData\Local\Potassium\workspace")

LIB = SRC / "dist" / "MyUI.luau"
EXAMPLE = SRC / "example.luau"


def main() -> None:
    if not LIB.exists():
        raise SystemExit("先跑 python build/bundle.py")

    WORKSPACE.mkdir(parents=True, exist_ok=True)

    shutil.copy2(LIB, WORKSPACE / "MyUI.luau")

    text = EXAMPLE.read_text(encoding="utf-8-sig")
    text = text.replace(
        'local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/kuqidexiaohai-ops/myui/main/loader.luau"))()',
        'local Library = loadstring(readfile("MyUI.luau"))()',
    )
    (WORKSPACE / "MyUI-demo.luau").write_text(text, encoding="utf-8", newline="\n")

    print("lib :", (WORKSPACE / "MyUI.luau").stat().st_size, "bytes")
    print("demo:", (WORKSPACE / "MyUI-demo.luau").stat().st_size, "bytes")
    print("path:", WORKSPACE)


if __name__ == "__main__":
    main()
