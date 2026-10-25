#!/bin/bash
# Build, launch in the simulator with demo data, and save a screenshot.
#   scripts/shot.sh <name> [TAB=home|routine|insight|mypage] [THEME=MONO] [extra ENV=VALUE ...]
# Output: build/shots/<name>.png. Use PG_DEMO=0 to see the real on-disk store instead of demo data, DEMO=empty for a first launch.
set -euo pipefail
cd "$(dirname "$0")/.."
NAME="${1:?name}"; shift || true
DEVICE="${PG_DEVICE:-7D9D2619-F07B-4D5D-B4E9-7E39193D182A}"   # an iPhone 17 Pro simulator UDID (xcrun simctl list devices)
DERIVED="${PG_DERIVED:-build/dd}"
mkdir -p build/shots
xcrun simctl boot "$DEVICE" 2>/dev/null || true
if [ "${PG_SKIP_BUILD:-0}" != "1" ]; then
  xcodegen generate >/dev/null
  LOG=$(xcodebuild build -quiet -project PoketGym.xcodeproj -scheme PoketGym -destination "platform=iOS Simulator,id=$DEVICE" -derivedDataPath "$DERIVED" 2>&1) || {
    echo "$LOG" | grep -E "error:" | head -20
    echo "build failed" >&2
    exit 1
  }
fi
APP=$(find "$DERIVED/Build/Products" -name PoketGym.app -maxdepth 3 | head -1)
xcrun simctl install "$DEVICE" "$APP"
ENVS=(SIMCTL_CHILD_PG_DEMO=1)
for kv in "$@"; do ENVS+=("SIMCTL_CHILD_PG_$kv"); done
env "${ENVS[@]}" xcrun simctl launch --terminate-running-process "$DEVICE" com.poketgym.app >/dev/null
sleep "${PG_WAIT:-2}"
xcrun simctl io "$DEVICE" screenshot "build/shots/$NAME.png" >/dev/null
echo "build/shots/$NAME.png"
