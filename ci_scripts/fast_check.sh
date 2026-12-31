#!/bin/bash
# Single entry point for local checks and GitHub Actions.
# Usage:
#   ./ci_scripts/fast_check.sh              # tooling + sanity + unit tests + Release build
#   ./ci_scripts/fast_check.sh tooling      # Python unit tests (macOS or Ubuntu)
#   ./ci_scripts/fast_check.sh sanity       # macOS config sanity
#   ./ci_scripts/fast_check.sh test         # iOS Simulator unit tests
#   ./ci_scripts/fast_check.sh release-build
#   ./ci_scripts/fast_check.sh needs-macos  # print true/false from changed paths on stdin
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

MODE="${1:-all}"
PROJECT="Hammer + Nail.xcodeproj"
SCHEME="Hammer + Nail"
RESULT_BUNDLE="${RESULT_BUNDLE:-TestResults.xcresult}"
TEST_LOG="${TEST_LOG:-xcodebuild-test.log}"
RELEASE_LOG="${RELEASE_LOG:-xcodebuild-release.log}"

# Shared xcodebuild settings. Coverage is unused in CI and slows compile + tests.
# Diagnostics default to a simulator sysdiagnose that can stall for ~10 minutes.
# -enableCodeCoverage is valid only for test actions; Release builds use the setting.
XCODE_SPEED_SETTINGS=(
  CODE_SIGNING_ALLOWED=NO
  COMPILER_INDEX_STORE_ENABLE=NO
  ENABLE_CODE_COVERAGE=NO
  ONLY_ACTIVE_ARCH=YES
)

resolve_destination() {
  if [[ -n "${DESTINATION:-}" ]]; then
    echo "$DESTINATION"
    return
  fi
  local line udid
  line="$(xcrun simctl list devices available | grep -E 'iPhone' | grep -v unavailable | head -1 || true)"
  if [[ -z "$line" ]]; then
    echo "No available iPhone simulator" >&2
    xcrun simctl list devices >&2
    exit 1
  fi
  udid="$(echo "$line" | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/')"
  echo "platform=iOS Simulator,id=${udid}"
}

ensure_python_deps() {
  # Same pins as the Sync App Store Connect workflow. Stdlib-only tests still run
  # if pip is unavailable, but the ASC script tests need PyJWT.
  if python3 -c 'import jwt, cryptography, requests' >/dev/null 2>&1; then
    return
  fi
  echo "==> Installing Python tooling dependencies"
  python3 -m pip install "PyJWT==2.10.1" "cryptography==44.0.2" "requests==2.32.3"
}

run_tooling() {
  echo "==> Python tooling tests"
  ensure_python_deps
  local failed=0
  local test
  shopt -s nullglob
  for test in ci_scripts/test_*.py; do
    echo "--- $test"
    python3 "$test" || failed=1
  done
  shopt -u nullglob
  if [[ "$failed" -ne 0 ]]; then
    echo "Python tooling tests failed" >&2
    exit 1
  fi
}

run_sanity() {
  echo "==> Config sanity"
  chmod +x ci_scripts/sanity_check.sh
  ./ci_scripts/sanity_check.sh
}

run_test() {
  local destination
  destination="$(resolve_destination)"
  echo "==> Unit tests on ${destination}"
  rm -rf "$RESULT_BUNDLE"
  set -o pipefail
  xcodebuild test \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -destination "$destination" \
    -only-testing:"Hammer + NailTests" \
    -skip-testing:"Hammer + NailUITests" \
    -resultBundlePath "$RESULT_BUNDLE" \
    -collect-test-diagnostics never \
    -enableCodeCoverage NO \
    "${XCODE_SPEED_SETTINGS[@]}" \
    | tee "$TEST_LOG"
}

run_release_build() {
  echo "==> Unsigned Release build"
  set -o pipefail
  xcodebuild build \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    "${XCODE_SPEED_SETTINGS[@]}" \
    | tee "$RELEASE_LOG"
}

run_needs_macos() {
  python3 ci_scripts/needs_macos.py --from-stdin
}

case "$MODE" in
  tooling) run_tooling ;;
  sanity) run_sanity ;;
  test) run_test ;;
  release-build) run_release_build ;;
  needs-macos) run_needs_macos ;;
  all)
    run_tooling
    run_sanity
    run_test
    run_release_build
    ;;
  *)
    echo "Unknown mode: $MODE" >&2
    echo "Use tooling | sanity | test | release-build | needs-macos | all" >&2
    exit 2
    ;;
esac
