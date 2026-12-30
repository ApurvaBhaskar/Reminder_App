"""Patches the generated Android project for scheduled notifications.

Runs in the cloud build right after `flutter create`. Nothing to do by hand.
"""
import pathlib
import re
import sys

APP_NAME = "Reminders"  # name shown under the app icon on the phone

root = pathlib.Path("android/app")

# ---------------------------------------------------------------- manifest
manifest = root / "src/main/AndroidManifest.xml"
text = manifest.read_text()

permissions = [
    "POST_NOTIFICATIONS",
    "VIBRATE",
    "WAKE_LOCK",
    "RECEIVE_BOOT_COMPLETED",
    "USE_EXACT_ALARM",
    "SCHEDULE_EXACT_ALARM",
]
perm_xml = "".join(
    f'    <uses-permission android:name="android.permission.{p}"/>\n'
    for p in permissions
    if f"android.permission.{p}" not in text
)
if "<application" not in text:
    sys.exit("patch_android: <application> not found in AndroidManifest.xml")
text = text.replace("<application", perm_xml + "    <application", 1)

receivers = """
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""
if "ScheduledNotificationReceiver" not in text:
    text = text.replace("</application>", receivers + "    </application>", 1)

text = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', text, count=1)
manifest.write_text(text)
print("patch_android: manifest updated")

# ------------------------------------------------------------------ gradle
kts = root / "build.gradle.kts"
groovy = root / "build.gradle"

if kts.exists():
    g = kts.read_text()
    if "isCoreLibraryDesugaringEnabled" not in g:
        g, n = re.subn(
            r"(compileOptions\s*\{)",
            r"\1\n        isCoreLibraryDesugaringEnabled = true",
            g,
            count=1,
        )
        if n == 0:
            sys.exit("patch_android: compileOptions not found in build.gradle.kts")
        g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    if "isMinifyEnabled" not in g:
        # The notification library breaks if R8 shrinks the release build
        # ("Missing type parameter"), so shrinking is switched off.
        g, n = re.subn(
            r"(buildTypes\s*\{\s*release\s*\{)",
            r"\1\n            isMinifyEnabled = false\n            isShrinkResources = false",
            g,
            count=1,
        )
        if n == 0:
            g += (
                "\nandroid {\n    buildTypes {\n        getByName(\"release\") {\n"
                "            isMinifyEnabled = false\n            isShrinkResources = false\n"
                "        }\n    }\n}\n"
            )
    kts.write_text(g)
    print("patch_android: build.gradle.kts updated")
elif groovy.exists():
    g = groovy.read_text()
    if "coreLibraryDesugaringEnabled" not in g:
        g, n = re.subn(
            r"(compileOptions\s*\{)",
            r"\1\n        coreLibraryDesugaringEnabled true",
            g,
            count=1,
        )
        if n == 0:
            sys.exit("patch_android: compileOptions not found in build.gradle")
        g += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
    if "minifyEnabled" not in g:
        g, n = re.subn(
            r"(buildTypes\s*\{\s*release\s*\{)",
            r"\1\n            minifyEnabled false\n            shrinkResources false",
            g,
            count=1,
        )
        if n == 0:
            g += (
                "\nandroid {\n    buildTypes {\n        release {\n"
                "            minifyEnabled false\n            shrinkResources false\n"
                "        }\n    }\n}\n"
            )
    groovy.write_text(g)
    print("patch_android: build.gradle updated")
else:
    sys.exit("patch_android: no app-level gradle file found")
