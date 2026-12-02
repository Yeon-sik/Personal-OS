#!/usr/bin/env bash
set -euo pipefail
[[ $(adb shell getprop ro.kernel.qemu | tr -d '\r') == 1 ]] || { echo "A test emulator is required"; exit 1; }
abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r')
case $abi in
  x86_64) target=x86_64 ;;
  arm64-v8a) target=arm64 ;;
  x86) target=x86 ;;
  armeabi-v7a) target=arm ;;
  *) echo "Unsupported emulator ABI"; exit 1 ;;
esac
output=src-tauri/gen/android/app/build/outputs/apk
apk="$output/$target/debug/app-$target-debug.apk"
if [[ ! -f $apk ]]; then apk="$output/universal/debug/app-universal-debug.apk"; fi
[[ -f $apk ]] || { echo "Missing a debug APK for $abi in $output"; exit 1; }
unzip -Z1 "$apk" "lib/$abi/libyeonsik_note_lib.so" >/dev/null
if adb shell pm path com.yeonsik.note | grep -q '^package:'; then
  echo "Use a fresh emulator for the synthetic cold-start records"; exit 1
fi
adb install -r "$apk"
evidence=$(mktemp)
trap 'rm -f "$evidence"' EXIT
for step in memo task verify reopen; do
  if [[ $step == reopen ]]; then
    # An in-place update must retain the same records, identity and pending revisions.
    adb install -r "$apk"
  fi
  adb shell am start -W -n com.yeonsik.note/.MainActivity
  pid=$(adb shell pidof -s com.yeonsik.note | tr -d '\r')
  port=$(adb forward tcp:0 "localabstract:webview_devtools_remote_$pid")
  node scripts/webview-smoke.mjs "$port" "$step" "$evidence"
  adb shell am force-stop com.yeonsik.note
  adb forward --remove "tcp:$port"
done
