# Shared by the scripts here. Uses the newest released Xcode in /Applications unless DEVELOPER_DIR is already set.
# An older Xcode builds fine but then can't start the tests, and just waits.
cd "$(dirname "$0")/.." || exit 1
if [ -z "$DEVELOPER_DIR" ]; then
  xcode=$(for x in /Applications/Xcode*.app; do
    case "$x" in (*beta*) continue;; esac
    echo "$(defaults read "$x/Contents/Info" CFBundleShortVersionString 2>/dev/null) $x"
  done | sort -V | tail -1 | cut -d' ' -f2-)
  export DEVELOPER_DIR="$xcode/Contents/Developer"
fi
APP_ID=com.jiawenzhu.littlefridge   # Little Wallet's legacy bundle id
APP=build/sim/Build/Products/Debug-iphonesimulator/LittleWallet.app
# The simulator with this exact name, booted if it was off.
sim() {
  local id
  id=$(xcrun simctl list devices available | grep -F "    $1 (" | grep -oE '[0-9A-F-]{36}' | head -1)
  [ -n "$id" ] || { echo "No simulator called '$1'. See: xcrun simctl list devices available" >&2; return 1; }
  xcrun simctl bootstatus "$id" -b >/dev/null 2>&1
  echo "$id"
}
