#!/usr/bin/env bash
# Generates App Store screenshots at store-accepted pixel sizes.
#
# Drives integration_test/app_store_screenshots_test.dart with `flutter drive`
# and writes PNGs to app_store/<platform>/generated/:
#   iphone  iPhone 14 Plus simulator (6.5" display)   1284x2778 / 2778x1284
#   ipad    iPad Air 13-inch (M3) simulator (13")      2048x2732 / 2732x2048
#   macos   macOS desktop                               2560x1600
#
# Usage (macOS host, from anywhere in the repo):
#   bash app_store/generate-screenshots.sh            # all platforms
#   bash app_store/generate-screenshots.sh iphone     # one or more of
#                                                     # iphone ipad macos
#
# Missing simulators are created from the newest installed iOS runtime that
# supports the device type. Simulators this script boots are shut down again.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root"

iphone_type="com.apple.CoreSimulator.SimDeviceType.iPhone-14-Plus"
iphone_name="App Store iPhone 6.5"
ipad_type="com.apple.CoreSimulator.SimDeviceType.iPad-Air-13-inch-M3"
ipad_name="App Store iPad 13"

platforms=("$@")
if [[ ${#platforms[@]} -eq 0 ]]; then
  platforms=(iphone ipad macos)
fi

# Prints the UDID of the simulator named $1, creating it from device type $2.
ensure_simulator() {
  local name="$1" type="$2" udid runtime
  udid="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
name = sys.argv[1]
for devices in json.load(sys.stdin)["devices"].values():
    for d in devices:
        if d["name"] == name:
            print(d["udid"]); sys.exit()
' "$name")"
  if [[ -z "$udid" ]]; then
    runtime="$(xcrun simctl list runtimes -j | python3 -c '
import json, sys
dtype = sys.argv[1]
ios = [r for r in json.load(sys.stdin)["runtimes"]
       if r["platform"] == "iOS" and r["isAvailable"]
       and any(t["identifier"] == dtype for t in r.get("supportedDeviceTypes", []))]
ios.sort(key=lambda r: [int(p) for p in r["version"].split(".")])
print(ios[-1]["identifier"] if ios else "")
' "$type")"
    if [[ -z "$runtime" ]]; then
      echo "No installed iOS runtime supports $type" >&2
      exit 1
    fi
    udid="$(xcrun simctl create "$name" "$type" "$runtime")"
  fi
  echo "$udid"
}

# Runs the screenshot drive target on device $1, writing PNGs to dir $2.
drive() {
  local device="$1" out_dir="$2"
  shift 2
  rm -rf "$out_dir"
  mkdir -p "$out_dir"
  echo "==> $device -> $out_dir"
  SCREENSHOT_OUT_DIR="$out_dir" fvm flutter drive \
    --driver=test_driver/app_store_screenshots.dart \
    --target=integration_test/app_store_screenshots_test.dart \
    -d "$device" "$@" | grep -v '^result {'
}

# Boots simulator $1 (if needed), drives it, and shuts it down if we booted it.
drive_simulator() {
  local udid="$1" out_dir="$2" was_booted=0
  if xcrun simctl list devices | grep "$udid" | grep -q Booted; then
    was_booted=1
  else
    xcrun simctl boot "$udid"
  fi
  xcrun simctl bootstatus "$udid" >/dev/null
  drive "$udid" "$out_dir"
  if [[ $was_booted -eq 0 ]]; then
    xcrun simctl shutdown "$udid"
  fi
}

for platform in "${platforms[@]}"; do
  case "$platform" in
    iphone)
      drive_simulator "$(ensure_simulator "$iphone_name" "$iphone_type")" \
        app_store/iphone/generated
      ;;
    ipad)
      drive_simulator "$(ensure_simulator "$ipad_name" "$ipad_type")" \
        app_store/ipad/generated
      ;;
    macos)
      drive macos app_store/macos/generated --dart-define=SCREENSHOT_TARGET=mac
      ;;
    *)
      echo "Unknown platform '$platform' (expected iphone, ipad, macos)" >&2
      exit 1
      ;;
  esac
done

# Report each image's size so a wrong store size is caught before upload.
for platform in "${platforms[@]}"; do
  for png in app_store/"$platform"/generated/*.png; do
    sips -g pixelWidth -g pixelHeight "$png" |
      awk 'NR==1{f=$0} /pixelWidth/{w=$2} /pixelHeight/{h=$2} END{print w "x" h "  " f}'
  done
done
