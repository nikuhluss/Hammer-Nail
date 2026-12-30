#!/bin/bash
# Prints each failed test with its messages. `xcodebuild` only logs the names.
set -uo pipefail
bundle="${1:-TestResults.xcresult}"
[ -d "$bundle" ] || { echo "No $bundle to read."; exit 0; }

echo "== Failure summary"
xcrun xcresulttool get test-results summary --path "$bundle" --compact \
  | jq -r '.testFailures[]? | "✘ \(.testName): \(.failureText)"' | sort -u | head -200

echo "== Failed tests"
tests="$(xcrun xcresulttool get test-results tests --path "$bundle" --compact)"
jq -r '
  .. | objects | select(.nodeType? == "Test Case" and .result? == "Failed")
  | "✘ \(.nodeIdentifier // .name)",
    (.children // [] | .. | objects | select(.name?) | "    [\(.nodeType)] \(.name) \(.details // "")")
' <<<"$tests" | awk '!seen[$0]++' | head -300

echo "== Details"
jq -r '.. | objects | select(.nodeType? == "Test Case" and .result? == "Failed") | .nodeIdentifier // empty' <<<"$tests" \
  | sort -u | head -10 | while read -r id; do
  xcrun xcresulttool get test-results test-details --test-id "$id" --path "$bundle" --compact \
    | jq -r '.. | objects | select(.nodeType? == "Failure Message") | "    \(.name)"' | sort -u | head -150
done
