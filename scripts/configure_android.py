#!/usr/bin/env python3
"""Configure AndroidManifest.xml, Gradle desugaring, and SiKong app icons for CI builds."""

from pathlib import Path
import re
import shutil
import sys

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
GRADLE_KTS = ROOT / "android" / "app" / "build.gradle.kts"
GRADLE_GROOVY = ROOT / "android" / "app" / "build.gradle"
RES_DIR = ROOT / "android" / "app" / "src" / "main" / "res"
ICON_SRC = ROOT / "assets" / "icon" / "sikong_icon.png"


def patch_manifest() -> None:
    if not MANIFEST.exists():
        print(f"ERROR: {MANIFEST} not found", file=sys.stderr)
        sys.exit(1)

    text = MANIFEST.read_text(encoding="utf-8")

    # Set human-friendly app name
    text = re.sub(r'android:label="[^"]*"', 'android:label="UbiTrack"', text, count=1)

    permissions = [
        "android.permission.INTERNET",
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.RECEIVE_BOOT_COMPLETED",
        "android.permission.VIBRATE",
        "android.permission.CAMERA",
    ]
    perm_lines = []
    for perm in permissions:
        if perm not in text:
            perm_lines.append(f'    <uses-permission android:name="{perm}" />')

    if perm_lines:
        block = "\n".join(perm_lines) + "\n"
        text = text.replace("<application", block + "    <application", 1)

    # Allow launching WhatsApp / https links on Android 11+
    if 'android:scheme="https"' not in text:
        https_query = (
            "        <intent>\n"
            '            <action android:name="android.intent.action.VIEW" />\n'
            '            <data android:scheme="https" />\n'
            "        </intent>\n"
        )
        if "<queries>" in text:
            text = text.replace("<queries>", "<queries>\n" + https_query, 1)
        else:
            text = text.replace(
                "</manifest>",
                "    <queries>\n" + https_query + "    </queries>\n</manifest>",
                1,
            )

    MANIFEST.write_text(text, encoding="utf-8")
    print("Patched AndroidManifest.xml successfully.")


def patch_gradle_kts() -> None:
    text = GRADLE_KTS.read_text(encoding="utf-8")

    if "isCoreLibraryDesugaringEnabled" not in text:
        text = text.replace(
            "compileOptions {",
            "compileOptions {\n        isCoreLibraryDesugaringEnabled = true",
            1,
        )

    if "desugar_jdk_libs" not in text:
        if "dependencies {" in text:
            text = text.replace(
                "dependencies {",
                'dependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")',
                1,
            )
        else:
            text += (
                '\ndependencies {\n'
                '    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n'
                '}\n'
            )

    GRADLE_KTS.write_text(text, encoding="utf-8")
    print("Patched android/app/build.gradle.kts successfully.")


def patch_gradle_groovy() -> None:
    text = GRADLE_GROOVY.read_text(encoding="utf-8")

    if "coreLibraryDesugaringEnabled" not in text:
        text = text.replace(
            "compileOptions {",
            "compileOptions {\n        coreLibraryDesugaringEnabled true",
            1,
        )

    if "desugar_jdk_libs" not in text:
        if "dependencies {" in text:
            text = text.replace(
                "dependencies {",
                "dependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'",
                1,
            )
        else:
            text += (
                "\ndependencies {\n"
                "    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n"
                "}\n"
            )

    GRADLE_GROOVY.write_text(text, encoding="utf-8")
    print("Patched android/app/build.gradle successfully.")


def install_launcher_icons() -> None:
    if not ICON_SRC.exists():
        print("Icon source not found, keeping default launcher icons.")
        return

    sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }

    try:
        from PIL import Image  # type: ignore

        with Image.open(ICON_SRC) as img:
            rgba = img.convert("RGBA")
            for folder, px in sizes.items():
                target_dir = RES_DIR / folder
                target_dir.mkdir(parents=True, exist_ok=True)
                resized = rgba.resize((px, px), Image.Resampling.LANCZOS)
                resized.save(target_dir / "ic_launcher.png", format="PNG")
        print("Installed resized UbiTrack launcher icons via Pillow.")
    except Exception as exc:
        print(f"Pillow unavailable ({exc}); copying icon directly.")
        for folder in sizes:
            target_dir = RES_DIR / folder
            target_dir.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ICON_SRC, target_dir / "ic_launcher.png")


def main() -> None:
    patch_manifest()
    if GRADLE_KTS.exists():
        patch_gradle_kts()
    elif GRADLE_GROOVY.exists():
        patch_gradle_groovy()
    else:
        print("ERROR: Neither build.gradle.kts nor build.gradle found", file=sys.stderr)
        sys.exit(1)
    install_launcher_icons()


if __name__ == "__main__":
    main()
