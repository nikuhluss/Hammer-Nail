#!/bin/bash
# TEMPORARY: compares ways to start the 3D board, each on a fresh install.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/live-board"; mkdir -p "$OUT"
UDID="$(xcrun simctl list devices available | grep -E 'iPhone' | grep -v unavailable | head -1 | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/')"
ARGS=(-project "Hammer + Nail.xcodeproj" -scheme "Hammer + Nail" -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$PWD/dd" CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO)
xcodebuild build-for-testing "${ARGS[@]}" > "$OUT/build.log" 2>&1 || { grep error: "$OUT/build.log"; exit 1; }
for RUN in O-0 A-1 B-1 E-1 EB-1 E-0 EB-0 B-0; do
  xcrun simctl uninstall "$UDID" com.app.Hammer---Nail 2>/dev/null
  LOG="$OUT/$RUN.log"
  TEST_RUNNER_BOARD_START=${RUN%-*} TEST_RUNNER_BOARD_SLOW=${RUN#*-} xcodebuild test-without-building "${ARGS[@]}" \
    -only-testing:"Hammer + NailUITests/LiveBoardUITests/testNothingWaitsForTheFirstFrame" > "$LOG" 2>&1
  echo "######## $RUN"
  sed -n '/^SCENEWAIT launch/,/^SCENEWAIT END/p' "$LOG" | grep -vE "UIKitCore|GraphicsServices|CFRunLoop|CFRUNLOOP|SCENEWAIT END|XCTAuto|libdispatch" | cut -c1-500
  grep -E "error:|Test Case.*(passed|failed)" "$LOG" | cut -c60-300
done
