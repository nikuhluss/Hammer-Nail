#!/bin/bash
# Plays the real, moving game on a simulator and fails if it crashes or stops responding.
# Crash reports and samples of what the app was doing go to live-board/.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/live-board"
mkdir -p "$OUT"
MARK="$OUT/.start"
touch "$MARK"

UDID="$(xcrun simctl list devices available | grep -E 'iPhone' | grep -v unavailable | head -1 | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/')"
[[ -n "$UDID" ]] || { echo "No iPhone simulator" >&2; exit 1; }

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

# play <name> <test> runs one pass and prints how it went.
play() {
  local status=0
  xcodebuild test \
    -project "Hammer + Nail.xcodeproj" \
    -scheme "Hammer + Nail" \
    -destination "platform=iOS Simulator,id=$UDID" \
    -only-testing:"Hammer + NailUITests/LiveBoardUITests$2" \
    -resultBundlePath "$OUT/$1.xcresult" \
    CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO > "$OUT/$1.log" 2>&1 || status=$?
  echo "=== $1: exit $status"
  grep -E "Test Case|error:|rashed|\*\* " "$OUT/$1.log" | cut -c1-300 | tail -30
  return "$status"
}

# Everyone changes task many times a second, so a rare crash shows up quickly.
rush() {
  sed -i '' -E 's/(static let duration: TimeInterval = ).*/\10.05/; s/(static let spread: TimeInterval = ).*/\10.04/' "Hammer + Nail/WorkerTasks.swift"
  grep -nE "static let (duration|spread)" "Hammer + Nail/WorkerTasks.swift"
}

STATUS=0
if [[ -n "${COMPARE_REF:-}" ]]; then
  STRESS="/testShiftReportClosesAndTheBoardKeepsRunning"
  rush
  play rush-now "$STRESS" || STATUS=$?
  git checkout -q -f HEAD -- .
  rm -rf "Hammer + Nail" "Hammer + NailTests"
  git checkout -q "$COMPARE_REF" -- "Hammer + Nail" "Hammer + NailTests"
  rush
  play rush-before "$STRESS" # Expected to fail when the old code has the bug.
  rm -rf "Hammer + Nail" "Hammer + NailTests"
  git checkout -q -f HEAD -- .
fi
play live "" || STATUS=$?

sleep 10 # Crash reports are written a moment after the crash.
while IFS= read -r report; do
  echo "=== $(basename "$report")"
  cp "$report" "$OUT/"
done < <(find "$HOME/Library/Logs/DiagnosticReports" -name '*HammerAndNail*' -newer "$MARK" 2>/dev/null)
rm -f "$MARK"
exit "$STATUS"
