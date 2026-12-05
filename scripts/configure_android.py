#!/usr/bin/env python3
"""Configure AndroidManifest.xml and Gradle desugaring for SiKong CI builds."""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
GRADLE_KTS = ROOT / "android" / "app" / "build.gradle.kts"
GRADLE_GROOVY = ROOT / "android" / "app" / "build.gradle"


def patch_manifest() -> None:
    if not MANIFEST.exists():
        print(f"ERROR: {MANIFEST} not found", file=sys.stderr)
        sys.exit(1)

    text = MANIFEST.read_text(encoding="utf-8")

    # Set human-friendly app name
    text = re.sub(r'android:label="[^"]*"', 'android:label="SiKong"', text, count=1)

    permissions = [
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


def main() -> None:
    patch_manifest()
    if GRADLE_KTS.exists():
        patch_gradle_kts()
    elif GRADLE_GROOVY.exists():
        patch_gradle_groovy()
    else:
        print("ERROR: Neither build.gradle.kts nor build.gradle found", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
