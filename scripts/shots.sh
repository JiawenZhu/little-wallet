#!/bin/bash
# Screenshots with made-up data. Usage: scripts/shots.sh "iPhone 17" light|dark [text-size] screen...
#   scripts/shots.sh "iPhone 17e" dark home activity friends penny
#   scripts/shots.sh "iPhone 17e" light accessibility-large home payment
# Screens: home activity friends penny menu add voice scan setup settings repeating report categories payment month groceries tap split friendsplit
# STYLE=aquarium or market shows that theme. EXTRA="-demo-tilt 0.3" adds launch arguments (this one rocks the water).
# Pictures go to build/shots/. WAIT=8 waits longer before each one. Build first with scripts/test.sh.
. "$(dirname "$0")/common.sh"
name=$1; look=$2; shift 2
id=$(sim "$name") || exit 1
size=large
case "$1" in extra-*|accessibility-*|small|medium|large) size=$1; shift;; esac
out=build/shots; mkdir -p "$out"
[ -d "$APP" ] || { echo "Build first: scripts/test.sh"; exit 1; }
xcrun simctl install "$id" "$APP"
xcrun simctl ui "$id" appearance "$look"; xcrun simctl ui "$id" content_size "$size"
for screen in "$@"; do
  args="-open-$screen"; [ "$screen" = tap ] && args="-demo-tap"
  xcrun simctl terminate "$id" $APP_ID >/dev/null 2>&1
  xcrun simctl launch "$id" $APP_ID -demo-wallet -demo-splits $args -app-style "${STYLE:-classic}" $EXTRA >/dev/null
  sleep "${WAIT:-5}"
  file="$out/$(echo "$name" | tr ' ' '-')-$look-$size-${STYLE:+$STYLE-}$screen.png"
  xcrun simctl io "$id" screenshot "$file" >/dev/null 2>&1 && echo "$file"
done
xcrun simctl ui "$id" content_size large; xcrun simctl ui "$id" appearance light
