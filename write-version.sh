#!/bin/zsh
# Writes website/public/version.json only when both apps match VERSION.
set -e
cd "$(dirname "$0")"
VERSION="$(tr -d '[:space:]' < VERSION)"
ZIP="website/public/CheckUpdates.zip"
EXE="website/public/CheckUpdates.exe"
[ -n "$VERSION" ] || { echo "VERSION is empty"; exit 1; }
[ -f "$ZIP" ] && [ -f "$EXE" ] || { echo "Need both $ZIP and $EXE before version.json"; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ditto -x -k "$ZIP" "$TMP"
ZIPVER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$TMP/Check Updates.app/Contents/Info.plist")"
[ "$ZIPVER" = "$VERSION" ] || { echo "Mac zip is $ZIPVER, VERSION is $VERSION"; exit 1; }

python3 - "$EXE" "$VERSION" <<'PY'
import sys
exe, ver = sys.argv[1], sys.argv[2]
data = open(exe, "rb").read()
needles = [(ver + ".0.0").encode("utf-16le"), ver.encode("utf-16le")]
if not any(n in data for n in needles):
    sys.exit(f"Windows exe does not contain version {ver}")
PY

MAC="$(shasum -a 256 "$ZIP" | awk '{print $1}')"
WIN="$(shasum -a 256 "$EXE" | awk '{print $1}')"
printf '{"version":"%s","mac":"%s","windows":"%s"}\n' "$VERSION" "$MAC" "$WIN" > website/public/version.json
echo "Wrote website/public/version.json for $VERSION"
