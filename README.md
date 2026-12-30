# Reminders app (stage 2, fix 2)

Stage 2 adds: deadlines, repeating nag notifications (sound + vibration, never
stop until Done), tasks that slip to the next day and move to the top, and a
Settings tab with a test-reminder button and Samsung battery steps.

Habit and Goal tabs are still placeholders.

## Build the APK (no installs needed)
1. Upload all files in this folder to your GitHub repository (main branch),
   replacing the stage 1 files. Do not forget `.github/workflows/build.yml`
   and the `tool` folder.
2. The "Build APK" run starts on the Actions tab.
3. When it turns green, download `reminder-app-apk` from Artifacts, unzip it,
   and install `app-release.apk` on your phone (it updates stage 1 in place).
