#!/bin/bash
# TEMPORARY: compares ways to start the 3D board, each on a fresh install.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/live-board"; mkdir -p "$OUT"
UDID="$(xcrun simctl list devices available | grep -E 'iPhone' | grep -v unavailable | head -1 | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/')"
ARGS=(-project "Hammer + Nail.xcodeproj" -scheme "Hammer + Nail" -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$PWD/dd" CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO)
xcodebuild build-for-testing "${ARGS[@]}" > "$OUT/build.log" 2>&1 || { grep error: "$OUT/build.log"; exit 1; }
for WAY in O D A B D A; do
  xcrun simctl uninstall "$UDID" com.app.Hammer---Nail 2>/dev/null
  TEST_RUNNER_BOARD_START=$WAY xcodebuild test-without-building "${ARGS[@]}" \
    -only-testing:"Hammer + NailUITests/LiveBoardUITests/testNothingWaitsForTheFirstFrame" > "$OUT/$WAY-$RANDOM.log" 2>&1
  LOG="$(ls -t "$OUT"/$WAY-*.log | head -1)"
  echo "######## $WAY"
  sed -n '/^SCENEWAIT launch/,/^SCENEWAIT END/p' "$LOG" | grep -vE "UIKitCore|GraphicsServices|HammerAndNail|CFRunLoopRun|SCENEWAIT END" | cut -c1-120
  grep -E "error:|Test Case.*(passed|failed)" "$LOG" | cut -c1-300
done
