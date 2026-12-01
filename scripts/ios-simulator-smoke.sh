#!/usr/bin/env bash
set -euo pipefail

device=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
runtimes=json.load(sys.stdin)["devices"]
phones=[d for r,devices in runtimes.items() if ".iOS-" in r for d in devices if "iPhone" in d["name"] and d["isAvailable"]]
if not phones: sys.exit("No iPhone simulator is available")
print(phones[-1]["udid"])')
target=aarch64-sim
if [[ $(uname -m) == x86_64 ]]; then target=x86_64; fi
xcrun simctl bootstatus "$device" -b
npm run build:ios -- --debug --target "$target" --no-sign --ci
app=$(python3 - <<'PY'
import os, pathlib, plistlib, sys
roots=[pathlib.Path("src-tauri/gen/apple"), pathlib.Path.home()/"Library/Developer/Xcode/DerivedData", pathlib.Path.home()/"Library/Developer/Xcode/Archives"]
for root in roots:
    for path in root.rglob("*.app/Info.plist"):
        with path.open("rb") as file:
            info=plistlib.load(file)
        if info.get("CFBundleIdentifier")=="com.yeonsik.note" and "iPhoneSimulator" in info.get("CFBundleSupportedPlatforms", []):
            print(path.parent.resolve())
            sys.exit(0)
sys.exit("Simulator app missing from the Xcode build")
PY
)
xcrun simctl install "$device" "$app"
xcrun simctl launch "$device" com.yeonsik.note
