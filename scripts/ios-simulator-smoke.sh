#!/usr/bin/env bash
set -euo pipefail

pair=$(xcrun simctl list runtimes -j | python3 -c '
import json,re,sys
runtimes=json.load(sys.stdin)["runtimes"]
phones=[(r,d) for r in runtimes if ".iOS-27-" in r["identifier"] and r["isAvailable"] for d in r.get("supportedDeviceTypes",[]) if d["name"].startswith("iPhone")]
if not phones: sys.exit("An installed iOS 27 iPhone simulator is required")
runtime,device=max(phones,key=lambda p:(p[1]["name"] in ("iPhone 17 Pro","iPhone 18 Pro"), "Duo" not in p[1]["name"], tuple(map(int,re.findall(r"\d+",p[0]["version"]))), p[1]["name"]))
print(runtime["identifier"],device["identifier"])')
read -r runtime model <<< "$pair"
echo "Testing on $runtime with $model"
device=$(xcrun simctl create "Personal OS smoke $$" "$model" "$runtime")
fixture_dir=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/personal-os-fixture.XXXXXX")
cleanup() {
  if [[ -f "$fixture_dir/pid" ]]; then kill "$(cat "$fixture_dir/pid")" 2>/dev/null || true; fi
  rm -f "$fixture_dir/ca.key" "$fixture_dir/leaf.key"
  xcrun simctl shutdown "$device" >/dev/null 2>&1 || true
  xcrun simctl delete "$device"
}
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
test -s "$app/Metadata.appintents/extract.actionsdata"
python3 - "$app/Info.plist" <<'PY'
import plistlib, sys
with open(sys.argv[1], "rb") as plist:
    items = plistlib.load(plist)["UIApplicationShortcutItems"]
assert {item["UIApplicationShortcutItemType"] for item in items} >= {
    "com.yeonsik.note.quick-capture", "com.yeonsik.note.today-records",
}
PY
xcrun simctl install "$device" "$app"
xcrun simctl launch "$device" com.yeonsik.note
xcrun simctl terminate "$device" com.yeonsik.note
suite=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/personal-os-smoke.XXXXXX")
cp -R scripts/ios-smoke/. "$suite"
(cd "$suite" && xcodegen generate)
ui_test() {
  xcodebuild test -project "$suite/PersonalOSSmoke.xcodeproj" -scheme PersonalOSSmoke \
    -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO "$@"
}
verify_records() {
  local container
  container=$(xcrun simctl get_app_container "$device" com.yeonsik.note data)
  python3 scripts/ios-smoke/verify-storage.py "$container"
}
# Keep independent results when one UI assertion fails. Each destructive reset
# is limited to the simulator created by this script.
set +e
ui_test -skip-testing:SmokeTests/IntegrationTests -skip-testing:SmokeTests/NotificationPermissionTests -resultBundlePath "$suite/result.xcresult"
ui_status=$?
(
  set -e
  before_reinstall=$(verify_records)
  xcrun simctl install "$device" "$app"
  xcrun simctl launch "$device" com.yeonsik.note
  xcrun simctl terminate "$device" com.yeonsik.note
  after_reinstall=$(verify_records)
  [[ "$before_reinstall" == "$after_reinstall" ]]
  echo "Verified the native memo, task and device identity after termination and an in-place reinstall."
)
restore_status=$?
bash scripts/ios-smoke/web-tests.sh "$device" "$app" "$suite"
web_status=$?
(
  set -e
  xcrun simctl uninstall "$device" com.yeonsik.note
  xcrun simctl install "$device" "$app"
  bash scripts/ios-smoke-fixtures/start.sh "$device" "$fixture_dir"
  ui_test -only-testing:SmokeTests/IntegrationTests -resultBundlePath "$suite/integration.xcresult"
  node scripts/ios-smoke-fixtures/verify.mjs "$fixture_dir/evidence.json"
)
integration_status=$?
echo "Exit codes: UIKit=$ui_status reinstall=$restore_status WebView=$web_status local-integration=$integration_status"
[[ $ui_status == 0 && $restore_status == 0 && $web_status == 0 && $integration_status == 0 ]]
