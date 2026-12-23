#!/bin/zsh
# Puts the pushed version on the owner's iPhone, only while it is plugged into this Mac by cable.
# No cable is normal: it says SKIPPED and ends without an error. The app is updated in place and never opened or removed.
# scripts/phone.sh --check   only says whether the phone is plugged in
. "$(dirname "$0")/common.sh"
PHONE=00008150-000240E10112401C
mkdir -p build
xcrun devicectl list devices --timeout 20 --json-output "build/phone-devices.json" >/dev/null 2>&1
python3 - "build/phone-devices.json" $PHONE <<'PY' || { echo "SKIPPED: the iPhone is not plugged in."; exit 0; }
import json, sys
try: devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception: sys.exit(1)
sys.exit(0 if any(d["hardwareProperties"].get("udid") == sys.argv[2]
                  and d["connectionProperties"].get("transportType") == "wired" for d in devices) else 1)
PY
[ "$1" = "--check" ] && { echo "The iPhone is plugged in."; exit 0; }

stop() { echo "NOT INSTALLED: $1"; exit 1; }
git fetch -q origin main || stop "could not reach GitHub."
[ -z "$(git status --porcelain --untracked-files=no)" ] || stop "there are uncommitted changes."
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || stop "this is not the version on GitHub main."
[ -f Config/Secrets.xcconfig ] || stop "Config/Secrets.xcconfig is missing here, so Penny would stop working. Run it from the main checkout."

prefs() { xcrun devicectl device copy from --device $PHONE --domain-type appDataContainer --domain-identifier $APP_ID \
  --source Library/Preferences --destination "$1" --timeout 60 >/dev/null 2>&1; [ -s "$1/$APP_ID.plist" ]; }
xcodebuild build -project LittleWallet.xcodeproj -scheme LittleWallet -configuration Release -destination "id=$PHONE" \
  -derivedDataPath build/device -allowProvisioningUpdates > build/phone.log 2>&1 || stop "the build failed. See build/phone.log."
# Payments, splits and bills. Kept outside the repo. Nothing here deletes old copies; that is up to the owner.
saved="$HOME/Library/Application Support/LittleWallet-phone-backups"
mkdir -p "$saved"; chmod 700 "$saved"
copy="$saved/$(date +%Y-%m-%d-%H%M%S)"
prefs "$copy" || stop "the phone's data could not be backed up."
xcrun devicectl device install app --device $PHONE build/device/Build/Products/Release-iphoneos/LittleWallet.app > "build/phone-install.log" 2>&1 \
  || { tail -3 "build/phone-install.log"; stop "the phone refused the app."; }
prefs "$copy/after" || stop "installed, but the saved data could not be read back. The backup is in $copy."
cmp -s "$copy/$APP_ID.plist" "$copy/after/$APP_ID.plist" && same="saved data unchanged" || same="saved data differs from the backup in $copy: check it"
echo "INSTALLED $(git rev-parse --short HEAD); $same."
