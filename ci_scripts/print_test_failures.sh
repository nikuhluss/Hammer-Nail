#!/bin/bash
# Prints each failed test with its messages. `xcodebuild` only logs the names.
set -uo pipefail
bundle="${1:-TestResults.xcresult}"
[ -d "$bundle" ] || { echo "No $bundle to read."; exit 0; }
xcrun xcresulttool get test-results tests --path "$bundle" --compact | jq -r '
  .. | objects | select(.nodeType? == "Test Case" and .result? == "Failed")
  | "✘ " + .name, (.. | objects | select(.nodeType? == "Failure Message") | "    " + .name)' | sort -u | head -400
