#!/usr/bin/env python3
"""Configure Windows runner title, UbiTrack.exe binary name, metadata, and ICO icon for CI builds."""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent.parent
WIN_DIR = ROOT / "windows"
CMAKE_FILE = WIN_DIR / "CMakeLists.txt"
MAIN_CPP = WIN_DIR / "runner" / "main.cpp"
RUNNER_RC = WIN_DIR / "runner" / "Runner.rc"
ICO_DEST = WIN_DIR / "runner" / "resources" / "app_icon.ico"
ICON_SRC = ROOT / "assets" / "icon" / "sikong_icon.png"


def patch_cmake() -> None:
    if not CMAKE_FILE.exists():
        print(f"ERROR: {CMAKE_FILE} not found", file=sys.stderr)
        sys.exit(1)
    text = CMAKE_FILE.read_text(encoding="utf-8")
    text = re.sub(
        r'set\(BINARY_NAME\s+"[^"]+"\)',
        'set(BINARY_NAME "UbiTrack")',
        text,
        count=1,
    )
    # MSVC 14.52+ (VS 18 on windows-latest) rejects <experimental/coroutine> used by
    # flutter_local_notifications_windows unless this macro is defined globally.
    if "_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS" not in text:
        text = re.sub(
            r'(project\([^)]+\))',
            r'\1\nadd_compile_definitions(_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS)',
            text,
            count=1,
        )
    CMAKE_FILE.write_text(text, encoding="utf-8")
    print("Patched windows/CMakeLists.txt -> BINARY_NAME = UbiTrack + MSVC coroutine macro")


def patch_main_cpp() -> None:
    if not MAIN_CPP.exists():
        return
    text = MAIN_CPP.read_text(encoding="utf-8")
    text = text.replace('L"sikong"', 'L"UbiTrack"')
    MAIN_CPP.write_text(text, encoding="utf-8")
    print("Patched windows/runner/main.cpp -> window title = UbiTrack")


def patch_runner_rc() -> None:
    if not RUNNER_RC.exists():
        return
    text = RUNNER_RC.read_text(encoding="utf-8", errors="ignore")
    text = re.sub(
        r'VALUE "FileDescription",\s*"[^"]*"',
        'VALUE "FileDescription", "UbiTrack - Aplikasi Budidaya Singkong"',
        text,
    )
    text = re.sub(
        r'VALUE "InternalName",\s*"[^"]*"',
        'VALUE "InternalName", "UbiTrack"',
        text,
    )
    text = re.sub(
        r'VALUE "OriginalFilename",\s*"[^"]*"',
        'VALUE "OriginalFilename", "UbiTrack.exe"',
        text,
    )
    text = re.sub(
        r'VALUE "ProductName",\s*"[^"]*"',
        'VALUE "ProductName", "UbiTrack"',
        text,
    )
    RUNNER_RC.write_text(text, encoding="utf-8")
    print("Patched windows/runner/Runner.rc metadata -> UbiTrack")


def install_windows_icon() -> None:
    if not ICON_SRC.exists():
        print("Icon source not found; keeping default Windows icon.")
        return
    try:
        from PIL import Image  # type: ignore

        ICO_DEST.parent.mkdir(parents=True, exist_ok=True)
        with Image.open(ICON_SRC) as img:
            rgba = img.convert("RGBA")
            rgba.save(
                ICO_DEST,
                format="ICO",
                sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
            )
        print(f"Generated multi-resolution Windows icon at {ICO_DEST}")
    except Exception as exc:
        print(f"WARNING: Failed to generate app_icon.ico ({exc}); keeping default icon.")


def main() -> None:
    patch_cmake()
    patch_main_cpp()
    patch_runner_rc()
    install_windows_icon()


if __name__ == "__main__":
    main()
