# Reminders app (stage 6)

Stage 6: the pinned card and a new home-screen widget now show a filled card
picture drawn by the app, in your design. Their buttons open the app, which
does the action and steps back out. Includes the pinned-button fix and a log
in Settings.

## Build the APK
1. Upload everything in this folder to your GitHub repository (main branch),
   replacing the old files. Keep `.github/workflows/build.yml` and `tool/`.
2. Wait for the "Build APK" run to turn green on the Actions tab.
3. Download `reminder-app-apk` from Artifacts and install `app-release.apk`
   over the old one.
4. To add the widget: long-press the home screen, choose Widgets, find
   Reminders, and drag it onto the screen.
