#!/bin/zsh
# Builds "Check Updates.app" (Apple Silicon + Intel) and a zip to share.
set -e
cd "$(dirname "$0")"
VERSION="$(tr -d '[:space:]' < VERSION)"
[ -n "$VERSION" ] || { echo "VERSION is empty"; exit 1; }
# iCloud puts Finder data on files in the Desktop folder, and codesign then refuses them: build in a temporary folder
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
APP="$OUT/Check Updates.app"
rm -rf build.noindex website/public/CheckUpdates.zip # a failed build must not leave the old zip
mkdir -p build.noindex "$APP/Contents/MacOS"
for arch in arm64 x86_64; do
  xcrun swiftc -O -parse-as-library -target $arch-apple-macos13.0 main.swift -o $OUT/CheckUpdates-$arch
done
lipo -create $OUT/CheckUpdates-* -output "$APP/Contents/MacOS/CheckUpdates"
rm $OUT/CheckUpdates-*
mkdir -p "$APP/Contents/Resources" && cp AppIcon.icns "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Check Updates</string>
  <key>CFBundleIdentifier</key><string>com.armanalis.checkupdates</string>
  <key>CFBundleExecutable</key><string>CheckUpdates</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
EOF
xattr -cr "$APP"
codesign --force -s - "$APP"
codesign --verify --strict "$APP"
ditto -c -k --keepParent "$APP" build.noindex/CheckUpdates.zip
cp build.noindex/CheckUpdates.zip website/public/CheckUpdates.zip
ditto "$APP" "build.noindex/Check Updates.app"
"$APP/Contents/MacOS/CheckUpdates" --selftest
./write-version.sh || echo "version.json not updated until the Windows exe is also $VERSION"
echo "Built: build.noindex/Check Updates.app ($VERSION), build.noindex/CheckUpdates.zip and website/public/CheckUpdates.zip"
