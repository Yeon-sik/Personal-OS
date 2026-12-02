#!/usr/bin/env bash
set -euo pipefail

pair=$(xcrun simctl list devices available -j | python3 -c '
import json,re,sys
runtimes=json.load(sys.stdin)["devices"]
phones=[(r,d) for r,devices in runtimes.items() if ".iOS-27-" in r for d in devices if "iPhone" in d["name"] and d["isAvailable"]]
if not phones: sys.exit("An installed iOS 27 iPhone simulator is required")
def version(runtime):
    return tuple(map(int, re.search(r"\.iOS-(\d+(?:-\d+)*)", runtime).group(1).split("-")))
runtime,device=max(phones,key=lambda p:(p[1]["name"]=="iPhone 17 Pro", version(p[0]), p[1]["name"]))
print(runtime,device["deviceTypeIdentifier"])')
read -r runtime model <<< "$pair"
echo "Testing on $runtime with $model"
device=$(xcrun simctl create "Personal OS smoke $$" "$model" "$runtime")
cleanup() { xcrun simctl shutdown "$device" >/dev/null 2>&1 || true; xcrun simctl delete "$device"; }
trap cleanup EXIT
target=aarch64-sim
if [[ $(uname -m) == x86_64 ]]; then target=x86_64; fi
xcrun simctl bootstatus "$device" -b
# Xcode's simulator signing supplies the per-app Keychain identity without a developer account.
npm run build:ios -- --debug --target "$target" --archive-only --ci
app=$(python3 - <<'PY'
import os, pathlib, plistlib, sys
roots=[pathlib.Path("src-tauri/gen/apple"), pathlib.Path.home()/"Library/Developer/Xcode/DerivedData", pathlib.Path.home()/"Library/Developer/Xcode/Archives"]
for root in roots:
    for path in sorted(root.glob("**/*.xcarchive/Products/Applications/*.app/Info.plist"), key=lambda p: p.stat().st_mtime, reverse=True):
        with path.open("rb") as file:
            info=plistlib.load(file)
        if info.get("CFBundleIdentifier")=="com.yeonsik.note" and "iPhoneSimulator" in info.get("CFBundleSupportedPlatforms", []) and info.get("DTSDKName", "").startswith("iphonesimulator27."):
            print(path.parent.resolve())
            sys.exit(0)
sys.exit("Simulator app missing from the Xcode build")
PY
)
codesign --verify "$app"
xcrun simctl install "$device" "$app"
xcrun simctl launch "$device" com.yeonsik.note
xcrun simctl terminate "$device" com.yeonsik.note
suite=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/personal-os-smoke.XXXXXX")
cp -R scripts/ios-smoke/. "$suite"
(cd "$suite" && xcodegen generate)
xcodebuild test -project "$suite/PersonalOSSmoke.xcodeproj" -scheme PersonalOSSmoke \
  -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO \
  -resultBundlePath "$suite/result.xcresult" || {
    xcrun xcresulttool get test-results tests --path "$suite/result.xcresult" || true
    exit 1
  }
verify_records() {
  local container
  container=$(xcrun simctl get_app_container "$device" com.yeonsik.note data)
  python3 scripts/ios-smoke/verify-storage.py "$container"
}
before_reinstall=$(verify_records)
xcrun simctl install "$device" "$app"
xcrun simctl launch "$device" com.yeonsik.note
xcrun simctl terminate "$device" com.yeonsik.note
after_reinstall=$(verify_records)
if [[ "$before_reinstall" != "$after_reinstall" ]]; then
  echo "Record or device identity changed across the in-place reinstall." >&2
  exit 1
fi
echo "Verified the native memo, task and device identity after termination and an in-place reinstall."
