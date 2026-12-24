#!/bin/bash
# Builds Little Wallet and runs every test. Usage: scripts/test.sh ["iPhone 17"]
# REGION=DE runs them as on a phone set to Germany. BUILT=1 skips the build, so two simulators can test one build at once.
# xcodebuild can hang for minutes after the tests end, so this stops as soon as the result line appears.
. "$(dirname "$0")/common.sh"
id=$(sim "${1:-iPhone 17}") || exit 1
log=$(mktemp -t littlewallet-tests)
if [ -z "$BUILT" ]; then
  build=$(xcodebuild build-for-testing -project LittleWallet.xcodeproj -scheme LittleWallet -destination "id=$id" -derivedDataPath build/sim 2>&1)
  echo "$build" | grep -E "error:|BUILD" | sort -u
  echo "$build" | grep -q "BUILD SUCCEEDED" || exit 1
fi
xcodebuild test-without-building -project LittleWallet.xcodeproj -scheme LittleWallet -destination "id=$id" -derivedDataPath build/sim ${REGION:+-testLanguage en -testRegion $REGION} >"$log" 2>&1 &
run=$!
for _ in $(seq 1 60); do
  grep -qE "Test Suite 'All tests' (passed|failed)" "$log" && break
  kill -0 $run 2>/dev/null || break
  sleep 1
done
sleep 1; kill $run 2>/dev/null; wait $run 2>/dev/null
grep -E "error:|' failed \(" "$log" | sort -u
grep -E "Executed [0-9]+ tests" "$log" | tail -1
if grep -q "Test Suite 'All tests' passed" "$log"; then echo "PASSED"; rm -f "$log"; elif grep -q "Test Suite 'All tests' failed" "$log"; then echo "FAILED. Log: $log"; exit 1
else echo "NEVER STARTED. Using $DEVELOPER_DIR: check it's the newest Xcode, and that no other xcodebuild holds this simulator (pgrep -fl xcodebuild). Log: $log"; exit 1; fi
