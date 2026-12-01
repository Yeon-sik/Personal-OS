#!/usr/bin/env bash
set -euo pipefail
apk=$(find src-tauri/gen/android/app/build/outputs/apk -name '*debug*.apk' | head -1)
test -f "$apk"
adb install -r "$apk"
for step in memo task verify; do
  adb shell am start -W -n com.yeonsik.note/.MainActivity
  pid=$(adb shell pidof -s com.yeonsik.note | tr -d '\r')
  port=$(adb forward tcp:0 "localabstract:webview_devtools_remote_$pid")
  node scripts/webview-smoke.mjs "$port" "$step"
  adb shell am force-stop com.yeonsik.note
  adb forward --remove "tcp:$port"
done
