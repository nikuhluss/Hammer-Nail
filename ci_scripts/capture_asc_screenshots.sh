#!/bin/bash
# Capture App Store screenshots on required simulator sizes.
# Writes PNGs under ci_scripts/asc_screenshots/{iphone69,ipad13}/
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OUT_ROOT="${ASC_SCREENSHOT_ROOT:-$ROOT/ci_scripts/asc_screenshots}"
IPHONE_DIR="$OUT_ROOT/iphone69"
IPAD_DIR="$OUT_ROOT/ipad13"
mkdir -p "$IPHONE_DIR" "$IPAD_DIR"

pick_udid() {
  local name="$1"
  xcrun simctl list devices available | grep -F "$name" | grep -v unavailable | head -1 \
    | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/'
}

ensure_device() {
  local name="$1"
  local type="$2"
  local udid
  udid="$(pick_udid "$name" || true)"
  if [[ -n "${udid:-}" ]]; then
    echo "$udid"
    return 0
  fi
  # `simctl create` prints the new UDID; keep only pick_udid's stdout.
  xcrun simctl create "$name" "$type" >/dev/null
  pick_udid "$name"
}

export_attachments() {
  local xcresult="$1"
  local out_dir="$2"
  local staging
  staging="$(mktemp -d "${TMPDIR:-/tmp}/asc-xcresult.XXXXXX")"
  rm -rf "$out_dir"
  mkdir -p "$out_dir"

  xcrun xcresulttool export attachments \
    --path "$xcresult" \
    --output-path "$staging"

  if [[ -f "$staging/manifest.json" ]] && command -v python3 >/dev/null 2>&1; then
    python3 - "$staging" "$out_dir" <<'PY'
import json, shutil, sys
from pathlib import Path
staging, out = Path(sys.argv[1]), Path(sys.argv[2])
manifest = json.loads((staging / "manifest.json").read_text())
count = 0
for entry in manifest if isinstance(manifest, list) else []:
    for att in entry.get("attachments") or []:
        src_name = att.get("exportedFileName") or ""
        human = att.get("suggestedHumanReadableName") or src_name
        src = staging / src_name
        if not src.is_file():
            continue
        lower = human.lower()
        if not (lower.endswith(".png") or lower.endswith(".jpg") or lower.endswith(".jpeg")):
            # Attachments may omit extension; keep screenshot-named ones.
            if ".png" not in lower and "hammer" not in lower and any(
                k in lower for k in ("01-", "02-", "03-", "04-", "05-", "06-", "main", "yard", "customize", "renovation", "renovated", "workshop", "trophy")
            ):
                human = human if human.endswith(".png") else f"{human}.png"
            elif not lower.endswith(".png"):
                continue
        safe = "".join(c if c.isalnum() or c in "._-" else "_" for c in human)
        if not safe.lower().endswith((".png", ".jpg", ".jpeg")):
            safe += ".png"
        # xcresult suggested names append _0_<UUID>; keep the stable scene stem.
        stem = Path(safe).stem
        if "_0_" in stem:
            stem = stem.split("_0_")[0]
        safe = f"{stem}.png"
        shutil.copy2(src, out / safe)
        count += 1
print(f"Renamed {count} attachment(s)")
PY
  else
    # Fallback: copy any PNGs as-is.
    find "$staging" -type f \( -name '*.png' -o -name '*.PNG' \) -exec cp {} "$out_dir/" \;
  fi

  rm -rf "$staging"
  local count
  count="$(find "$out_dir" -name '*.png' | wc -l | tr -d ' ')"
  echo "Exported $count PNGs → $out_dir"
  [[ "$count" -ge 6 ]]
}

run_on_device() {
  local name="$1"
  local type="$2"
  local out_dir="$3"
  local scenes="${4:-testCaptureAppStoreScreenshots}"
  local udid xcresult status=0
  udid="$(ensure_device "$name" "$type")"
  if [[ -z "$udid" ]]; then
    echo "Could not resolve simulator for $name ($type)" >&2
    return 1
  fi
  echo "→ Capturing on $name ($udid) → $out_dir"
  xcrun simctl boot "$udid" 2>/dev/null || true
  # `boot` returns early. A half-started simulator makes the first launch crawl.
  xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true

  xcresult="$OUT_ROOT/${name// /_}-${scenes}.xcresult"
  rm -rf "$xcresult"

  # UITests need the runner signed for the simulator; do not set CODE_SIGNING_ALLOWED=NO.
  xcodebuild test \
    -project "Hammer + Nail.xcodeproj" \
    -scheme "Hammer + Nail" \
    -destination "platform=iOS Simulator,id=${udid}" \
    -only-testing:"Hammer + NailUITests/ASCScreenshotUITests/${scenes}" \
    -resultBundlePath "$xcresult" \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=NO || status=$?

  # The runner is too small for two simulators. With both up, opening the game on the second took 200 seconds.
  xcrun simctl shutdown "$udid" 2>/dev/null || true

  # Keep what was captured before a failure. It shows what went wrong.
  export_attachments "$xcresult" "$out_dir" || status=1
  return "$status"
}

IPHONE_NAME="iPhone 17 Pro Max"
IPHONE_TYPE="com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max"
IPAD_NAME="iPad Pro 13-inch (M5)"
IPAD_TYPE="com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB"

if ! xcrun simctl list devicetypes | grep -q "iPhone-17-Pro-Max"; then
  IPHONE_NAME="iPhone 16 Pro Max"
  IPHONE_TYPE="com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro-Max"
fi
if ! xcrun simctl list devicetypes | grep -q "iPad-Pro-13-inch-M5"; then
  if xcrun simctl list devicetypes | grep -q "iPad-Pro-13-inch-M4-8GB"; then
    IPAD_NAME="iPad Pro 13-inch (M4)"
    IPAD_TYPE="com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M4-8GB"
  fi
fi

# The real-money shelf, for the App Review picture on each in-app purchase.
if [[ "${CAPTURE_SUPPLIES:-false}" == "true" ]]; then
  run_on_device "$IPHONE_NAME" "$IPHONE_TYPE" "$OUT_ROOT/supplies" testCaptureSupplies
  exit
fi

# The other screens, for checking a design. They never go to the App Store.
if [[ "${CAPTURE_EXTRAS:-false}" == "true" ]]; then
  run_on_device "$IPHONE_NAME" "$IPHONE_TYPE" "$OUT_ROOT/extras" testCaptureDesignSystemExtras \
    || echo "Some extra screens were not captured" >&2
fi

run_on_device "$IPHONE_NAME" "$IPHONE_TYPE" "$IPHONE_DIR"
run_on_device "$IPAD_NAME" "$IPAD_TYPE" "$IPAD_DIR"

echo "Screenshots ready under $OUT_ROOT"
ls -la "$IPHONE_DIR" "$IPAD_DIR"
