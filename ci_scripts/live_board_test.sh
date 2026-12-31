#!/bin/bash
# Plays the real, moving game on a simulator and fails if it crashes or stops responding.
# Crash reports and samples of what the app was doing go to live-board/.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/live-board"
mkdir -p "$OUT"
MARK="$OUT/.start"
touch "$MARK"

UDID="$(xcrun simctl list devices available | grep -E "${LIVE_DEVICE:-iPhone}" | grep -v unavailable | head -1 | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/')"
[[ -n "$UDID" ]] || { echo "No ${LIVE_DEVICE:-iPhone} simulator" >&2; exit 1; }
# Started first, so the game doesn't compete with a simulator that is still booting.
xcrun simctl bootstatus "$UDID" -b >/dev/null 2>&1 || true

# If the app hangs, these show where.
(
  n=0
  while true; do
    sleep 15
    PID="$(pgrep -f 'HammerAndNail.app/HammerAndNail' | head -1)"
    [[ -n "$PID" ]] || continue
    n=$((n + 1))
    sample "$PID" 1 -file "$OUT/sample-$n.txt" >/dev/null 2>&1
  done
) &
SAMPLER=$!
trap 'kill "$SAMPLER" 2>/dev/null' EXIT

STATUS=0
xcodebuild test \
  -project "Hammer + Nail.xcodeproj" \
  -scheme "Hammer + Nail" \
  -destination "platform=iOS Simulator,id=$UDID" \
  -only-testing:"Hammer + NailUITests/LiveBoardUITests" \
  -resultBundlePath "$OUT/LiveBoard.xcresult" \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO > "$OUT/xcodebuild.log" 2>&1 || STATUS=$?
grep -E "Test Case|error:|rashed|\*\* " "$OUT/xcodebuild.log" | cut -c1-300 | tail -30
# What the main thread was doing while the first frame was held back.
sed -n '/^SCENEWAIT launch/,/^SCENEWAIT END/p' "$OUT/xcodebuild.log" | cut -c1-160

sleep 10 # Crash reports are written a moment after the crash.
while IFS= read -r report; do
  echo "=== $(basename "$report")"
  cp "$report" "$OUT/"
done < <(find "$HOME/Library/Logs/DiagnosticReports" -name '*HammerAndNail*' -newer "$MARK" 2>/dev/null)
rm -f "$MARK"
exit "$STATUS"
