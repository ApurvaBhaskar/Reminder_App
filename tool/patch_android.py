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


# ------------------------------------------------------------------ widget
# Native pieces for the home-screen widget. The card picture is drawn by the
# app; the widget just shows it, with three buttons that open the app.
import glob

main_src = pathlib.Path("android/app/src/main")
activity_files = list(main_src.rglob("MainActivity.kt")) or list(main_src.rglob("MainActivity.java"))
if not activity_files:
    sys.exit("patch_android: MainActivity not found")
activity = activity_files[0]
pkg_match = re.search(r"package\s+([\w\.]+)", activity.read_text())
if not pkg_match:
    sys.exit("patch_android: package name not found in MainActivity")
pkg = pkg_match.group(1)
src_dir = main_src / "kotlin" / pathlib.Path(*pkg.split("."))
src_dir.mkdir(parents=True, exist_ok=True)

provider = """package PKG

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.BitmapFactory
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class ReminderWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_layout).apply {
                val path = widgetData.getString("widget_card", null)
                if (path != null) {
                    val bitmap = BitmapFactory.decodeFile(path)
                    if (bitmap != null) {
                        setImageViewBitmap(R.id.widget_image, bitmap)
                    }
                }
                setOnClickPendingIntent(
                    R.id.widget_image,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("reminder://open"))
                )
                setOnClickPendingIntent(
                    R.id.widget_done,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("reminder://done"))
                )
                setOnClickPendingIntent(
                    R.id.widget_next,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("reminder://next"))
                )
                setOnClickPendingIntent(
                    R.id.widget_open,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("reminder://open"))
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
""".replace("PKG", pkg)
(src_dir / "ReminderWidgetProvider.kt").write_text(provider)

res = main_src / "res"
for d in ("layout", "xml", "drawable"):
    (res / d).mkdir(parents=True, exist_ok=True)

def button(view_id, text, margin):
    return f"""        <TextView
            android:id="@+id/{view_id}"
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:layout_marginEnd="{margin}"
            android:background="@drawable/widget_btn"
            android:gravity="center"
            android:padding="9dp"
            android:text="{text}"
            android:textColor="#ECEEF2"
            android:textSize="14sp" />
"""

layout = """<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/widget_bg"
    android:orientation="vertical"
    android:padding="6dp">

    <ImageView
        android:id="@+id/widget_image"
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"
        android:scaleType="fitCenter" />

    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="6dp"
        android:orientation="horizontal">

""" + button("widget_done", "Done", "4dp") + button("widget_next", "Next", "4dp") + button("widget_open", "Open", "0dp") + """    </LinearLayout>
</LinearLayout>
"""
(res / "layout" / "widget_layout.xml").write_text(layout)

(res / "drawable" / "widget_bg.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="#0F1115" />
    <corners android:radius="20dp" />
</shape>
""")
(res / "drawable" / "widget_btn.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="#23272F" />
    <corners android:radius="12dp" />
</shape>
""")
(res / "xml" / "widget_info.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:initialLayout="@layout/widget_layout"
    android:minWidth="250dp"
    android:minHeight="140dp"
    android:resizeMode="horizontal|vertical"
    android:updatePeriodMillis="0"
    android:widgetCategory="home_screen" />
""")

manifest = root / "src/main/AndroidManifest.xml"
mtext = manifest.read_text()
if "ReminderWidgetProvider" not in mtext:
    widget_receiver = """
        <receiver android:name=".ReminderWidgetProvider" android:exported="true">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/widget_info" />
        </receiver>
"""
    mtext = mtext.replace("</application>", widget_receiver + "    </application>", 1)
    manifest.write_text(mtext)
print("patch_android: widget files written for package", pkg)
