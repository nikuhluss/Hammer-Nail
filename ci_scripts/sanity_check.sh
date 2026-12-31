#!/bin/bash
# Static config sanity checks for Hammer + Nail (runs in CI and locally).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

fail() { echo "❌ $1" >&2; exit 1; }
ok() { echo "✅ $1"; }

echo "==> Hammer + Nail config sanity"

# Required project files
[[ -f "Hammer + Nail/PrivacyInfo.xcprivacy" ]] || fail "Missing PrivacyInfo.xcprivacy"
[[ -f "Hammer + Nail/Hammer + Nail.entitlements" ]] || fail "Missing entitlements"
[[ -f "Shop.storekit/Configuration.storekit" ]] || fail "Missing StoreKit configuration"
[[ -f "Hammer + Nail.xcodeproj/project.pbxproj" ]] || fail "Missing Xcode project"
ok "Required project files present"

# Privacy manifest basics
/usr/libexec/PlistBuddy -c 'Print :NSPrivacyTracking' "Hammer + Nail/PrivacyInfo.xcprivacy" | grep -q 'false' \
  || fail "NSPrivacyTracking must be false"
ok "PrivacyInfo.xcprivacy tracking disabled"

# Entitlements include Game Center
/usr/libexec/PlistBuddy -c 'Print :com.apple.developer.game-center' "Hammer + Nail/Hammer + Nail.entitlements" | grep -q 'true' \
  || fail "Game Center entitlement missing"
ok "Game Center entitlement enabled"

# Entitlements include iCloud Key-Value Storage (Phase 4 save sync)
/usr/libexec/PlistBuddy -c 'Print :com.apple.developer.ubiquity-kvstore-identifier' "Hammer + Nail/Hammer + Nail.entitlements" \
  | grep -q 'TeamIdentifierPrefix' \
  || fail "iCloud Key-Value Storage entitlement missing"
ok "iCloud Key-Value Storage entitlement present"

# Achievement IDs stable (Phase 4)
grep -q 'com.app.Hammer_Nail.achievement.' "Hammer + Nail/Phase4Catalog.swift" \
  || fail "Game Center achievement ID prefix missing"
grep -q 'case nailsOneMillion' "Hammer + Nail/Phase4Catalog.swift" \
  || fail "Expected Phase 4 achievement cases missing"
ok "Game Center achievement catalog present"

# Export compliance key in generated Info.plist settings
grep -q 'INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO' "Hammer + Nail.xcodeproj/project.pbxproj" \
  || fail "ITSAppUsesNonExemptEncryption must be NO in project settings"
ok "Export compliance key set (ITSAppUsesNonExemptEncryption=NO)"

# App Store Connect rejects CFBundleExecutable names containing + (and other reserved chars).
# Home Screen label is "Hammer!"; the built product must stay HammerAndNail.
APP_PRODUCT_NAMES="$(awk '
  /PRODUCT_BUNDLE_IDENTIFIER = "com.app.Hammer---Nail";/ { in_app=1 }
  in_app && /PRODUCT_NAME = / { print; in_app=0 }
' "Hammer + Nail.xcodeproj/project.pbxproj")"
[[ "$(echo "$APP_PRODUCT_NAMES" | grep -c 'PRODUCT_NAME = HammerAndNail;')" -eq 2 ]] \
  || fail "App PRODUCT_NAME must be HammerAndNail in Debug and Release (got: $APP_PRODUCT_NAMES)"
DISPLAY_NAME_HITS="$(grep -c 'INFOPLIST_KEY_CFBundleDisplayName = "Hammer!";' "Hammer + Nail.xcodeproj/project.pbxproj" || true)"
[[ "$DISPLAY_NAME_HITS" -eq 2 ]] \
  || fail "CFBundleDisplayName must be Hammer! in Debug and Release (hits=$DISPLAY_NAME_HITS)"
ok "App executable name is HammerAndNail; Home Screen label is Hammer!"

# Versioning keys present
grep -q 'MARKETING_VERSION' "Hammer + Nail.xcodeproj/project.pbxproj" || fail "MARKETING_VERSION missing"
grep -q 'CURRENT_PROJECT_VERSION' "Hammer + Nail.xcodeproj/project.pbxproj" || fail "CURRENT_PROJECT_VERSION missing"
grep -q 'dwarf-with-dsym' "Hammer + Nail.xcodeproj/project.pbxproj" || fail "Release dSYM generation missing"
ok "Versioning and Release dSYM settings present"

# Product IDs must appear in StoreKit config
REQUIRED_IDS=(pro1 bb1 bb2 bb3 bb4 ht1 ho1 hp1 hy1 hdb1 hw1 hbs1 hsg1)
STOREKIT="Shop.storekit/Configuration.storekit"
for id in "${REQUIRED_IDS[@]}"; do
  grep -q "\"productID\" : \"$id\"" "$STOREKIT" || fail "StoreKit config missing productID $id"
done
ok "StoreKit configuration contains all ${#REQUIRED_IDS[@]} product IDs"

# Every Shop product must have a StoreKit promotional image (no empty purchase squares).
PROMO_IDS=(
  "ht1:BAAD34C0" "ho1:D067BB1A" "hp1:B572D620" "hy1:135FD1C6"
  "hdb1:E6DAD1EF" "hw1:FE9D2507" "hbs1:89079C91" "hsg1:EBEB105B"
  "pro1:PROHAMMER1" "bb1:BBCRATE001" "bb2:BBCRATE002" "bb3:BBCRATE003" "bb4:BBCRATE004"
)
for entry in "${PROMO_IDS[@]}"; do
  pid="${entry%%:*}"
  aid="${entry##*:}"
  grep -A6 "\"productID\" : \"$pid\"" "$STOREKIT" | grep -q "\"promotionalImageID\" : \"$aid\"" \
    || fail "StoreKit product $pid missing promotionalImageID $aid"
  [[ -f "Shop.storekit/Assets/${aid}.png" ]] || fail "Missing StoreKit promo asset ${aid}.png for $pid"
  # Reject tiny/empty legacy swatches — real workshop icons are ≥256px.
  WIDTH="$(sips -g pixelWidth "Shop.storekit/Assets/${aid}.png" 2>/dev/null | awk '/pixelWidth/ {print $2}')"
  [[ "${WIDTH:-0}" -ge 256 ]] || fail "Promo asset ${aid}.png too small (${WIDTH}px) for $pid"
done
ok "StoreKit promotional artwork present for all ${#PROMO_IDS[@]} products"

# App Store Connect IAP promotional images (payment sheet) — 1024×1024 RGB, no alpha.
ASC_DIR="ci_scripts/asc_iap_images"
[[ -d "$ASC_DIR" ]] || fail "Missing $ASC_DIR (run: swift ci_scripts/generate_shop_artwork.swift --asc-only)"
for id in "${REQUIRED_IDS[@]}"; do
  ASC_PNG="$ASC_DIR/${id}.png"
  [[ -f "$ASC_PNG" ]] || fail "Missing ASC IAP image $ASC_PNG"
  WIDTH="$(sips -g pixelWidth "$ASC_PNG" 2>/dev/null | awk '/pixelWidth/ {print $2}')"
  HEIGHT="$(sips -g pixelHeight "$ASC_PNG" 2>/dev/null | awk '/pixelHeight/ {print $2}')"
  HAS_ALPHA="$(sips -g hasAlpha "$ASC_PNG" 2>/dev/null | awk '/hasAlpha/ {print $2}')"
  [[ "$WIDTH" == "1024" && "$HEIGHT" == "1024" ]] || fail "ASC image $id must be 1024x1024 (got ${WIDTH}x${HEIGHT})"
  [[ "$HAS_ALPHA" == "no" ]] || fail "ASC image $id must have no alpha channel (hasAlpha=$HAS_ALPHA)"
  file "$ASC_PNG" | grep -q '8-bit/color RGB' || fail "ASC image $id must be 8-bit RGB (no alpha): $(file "$ASC_PNG")"
done
ok "App Store Connect IAP images present for all ${#REQUIRED_IDS[@]} products (1024×1024 RGB)"

# Crate / Pro descriptions must include exact numeric grants (not rough-size wording).
grep -q 'Adds +500 Builder Bucks' "$STOREKIT" || fail "bb1 StoreKit description missing +500"
grep -q 'Adds +1,500 Builder Bucks' "$STOREKIT" || fail "bb2 StoreKit description missing +1,500"
grep -q 'Adds +4,000 Builder Bucks' "$STOREKIT" || fail "bb3 StoreKit description missing +4,000"
grep -q 'Adds +10,000 Builder Bucks' "$STOREKIT" || fail "bb4 StoreKit description missing +10,000"
grep -q '2× nails' "$STOREKIT" || fail "pro1 StoreKit description missing 2×"
grep -q 'Offline cap 16 hr' "$STOREKIT" || fail "pro1 StoreKit description missing 16 hr"
ok "StoreKit numeric Shop descriptions include exact crate/Pro amounts"

# Source of truth in ProductIDs enum
for id in "${REQUIRED_IDS[@]}"; do
  grep -q "\"$id\"" "Hammer + Nail/StoreManager.swift" || fail "ProductIDs missing $id"
done
ok "ProductIDs enum lists all catalog IDs"

# Leaderboard ID stable
grep -q 'com.app.Hammer_Nail.highscores' "Hammer + Nail/GameCenterManager.swift" \
  || fail "Leaderboard ID missing/changed"
ok "Game Center leaderboard ID present"

# No retired currency name in product sources (exclude tests that assert the ban).
BANNED_HITS="$(grep -RIn --include='*.swift' --include='*.storyboard' --include='*.storekit' -e 'Job Pay' \
  "Hammer + Nail" "Shop.storekit" 2>/dev/null || true)"
if [[ -n "$BANNED_HITS" ]]; then
  echo "$BANNED_HITS"
  fail "Found retired currency name in product sources"
fi
ok "Currency copy uses Builder Bucks (no retired currency label in sources)"

# Workflow files are valid-enough YAML (python if available)
if command -v python3 >/dev/null 2>&1; then
  python3 - <<'PY'
import sys, pathlib
try:
    import yaml  # type: ignore
except ImportError:
    # Fallback: minimal structural check without PyYAML
    for path in pathlib.Path('.github/workflows').glob('*.yml'):
        text = path.read_text()
        assert text.lstrip().startswith('name:'), f"{path} missing name"
        assert 'on:' in text or 'on :' in text, f"{path} missing on:"
        assert 'jobs:' in text, f"{path} missing jobs:"
        print(f"YAML structure OK (no PyYAML): {path}")
    sys.exit(0)

for path in pathlib.Path('.github/workflows').glob('*.yml'):
    with path.open() as f:
        yaml.safe_load(f)
    print(f"YAML parsed OK: {path}")
PY
  ok "GitHub Actions workflow YAML validated"
else
  echo "⚠️  python3 unavailable; skipped YAML parse check"
fi

# Release pipeline artifacts
[[ -f "ci_scripts/ExportOptions.plist" ]] || fail "Missing ci_scripts/ExportOptions.plist"
[[ -f "ci_scripts/fast_check.sh" ]] || fail "Missing ci_scripts/fast_check.sh"
[[ -f "ci_scripts/needs_macos.py" ]] || fail "Missing ci_scripts/needs_macos.py"
[[ -f "docs/ci-speed.md" ]] || fail "Missing docs/ci-speed.md"
[[ -f "ci_scripts/cleanup_ci_certs.py" ]] || fail "Missing ci_scripts/cleanup_ci_certs.py"
[[ -f "ci_scripts/gha_auto_rerun.py" ]] || fail "Missing ci_scripts/gha_auto_rerun.py"
[[ -f "ci_scripts/asc_presubmission.py" ]] || fail "Missing ci_scripts/asc_presubmission.py"
[[ -f "ci_scripts/capture_asc_screenshots.sh" ]] || fail "Missing capture_asc_screenshots.sh"
[[ -f "docs/release-pipeline.md" ]] || fail "Missing docs/release-pipeline.md"
[[ -f "docs/app-store-submission.md" ]] || fail "Missing docs/app-store-submission.md"
[[ -f "site/privacy.html" ]] || fail "Missing site/privacy.html"
[[ -f "site/support.html" ]] || fail "Missing site/support.html"
[[ -f ".github/workflows/ci.yml" ]] || fail "Missing .github/workflows/ci.yml"
[[ -f ".github/workflows/release.yml" ]] || fail "Missing .github/workflows/release.yml"
[[ -f ".github/workflows/sync-app-store-connect.yml" ]] || fail "Missing sync-app-store-connect.yml"
[[ -f ".github/workflows/deploy-pages.yml" ]] || fail "Missing deploy-pages.yml"
[[ -f ".github/workflows/capture-asc-screenshots.yml" ]] || fail "Missing capture-asc-screenshots.yml"
[[ -f ".github/workflows/auto-rerun-release.yml" ]] || fail "Missing auto-rerun-release.yml"
[[ -f ".github/workflows/auto-rerun-ci.yml" ]] || fail "Missing auto-rerun-ci.yml"
grep -q 'asc_presubmission' ".github/workflows/sync-app-store-connect.yml" \
  || fail "sync-app-store-connect.yml must reference asc_presubmission"
grep -q 'Builder Bucks' "docs/app-store-submission.md" \
  || fail "app-store-submission.md must keep Builder Bucks currency name"
grep -q 'cleanup_ci_certs.py preflight' ".github/workflows/release.yml" \
  || fail "release.yml must run certificate preflight before Archive"
grep -q 'cleanup_ci_certs.py cleanup' ".github/workflows/release.yml" \
  || fail "release.yml must run certificate cleanup before API key removal"
grep -q 'gha_auto_rerun.py' ".github/workflows/auto-rerun-release.yml" \
  || fail "auto-rerun-release.yml must call gha_auto_rerun.py"
grep -q 'gha_auto_rerun.py' ".github/workflows/auto-rerun-ci.yml" \
  || fail "auto-rerun-ci.yml must call gha_auto_rerun.py"
grep -q 'fast_check.sh' ".github/workflows/ci.yml" \
  || fail "ci.yml must call ci_scripts/fast_check.sh"
grep -q 'fast_check.sh' ".github/workflows/release.yml" \
  || fail "release.yml must call ci_scripts/fast_check.sh"
grep -q 'collect-test-diagnostics never' "ci_scripts/fast_check.sh" \
  || fail "fast_check.sh must disable simulator diagnostic collection"
grep -q 'run_attempt < 8' ".github/workflows/auto-rerun-release.yml" \
  || fail "auto-rerun-release.yml must allow up to 8 attempts"
grep -q 'run_attempt < 8' ".github/workflows/auto-rerun-ci.yml" \
  || fail "auto-rerun-ci.yml must allow up to 8 attempts"
ok "CI/CD pipeline files present"

echo "==> All sanity checks passed"
