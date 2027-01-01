#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BLOOD="${BLOOD:-$HOME/.blood/bin/blood}"
APP_NAME="OpenDevTools"
APP_BUNDLE="$ROOT/dist/${APP_NAME}.app"
VERSION="${VERSION:-1.2.1}"
BUILD_NUM="${BUILD_NUM:-1}"

cd "$ROOT"

echo "==> 1/5 Checking & testing pure Blood core..."
"$BLOOD" check
"$BLOOD" test

echo "==> 2/5 Building Blood staticlib (libodtcore.a) & C header..."
mkdir -p "$ROOT/build" "$ROOT/macos/Sources/COdtCore"
"$BLOOD" build odt_core --release \
  --emit staticlib \
  --emit-header "$ROOT/macos/Sources/COdtCore/odtcore.h" \
  --rt-prefix odt \
  -o "$ROOT/build/libodtcore.a"

echo "==> 3/5 Building Blood CLI (odt)..."
"$BLOOD" build odt_cli.main --release -o "$ROOT/build/odt"

echo "==> 4/5 Building native SwiftUI macOS app..."
SDK="$(xcrun --show-sdk-path)"
swiftc -O -parse-as-library \
  -target arm64-apple-macosx15.0 \
  -sdk "$SDK" \
  -I "$ROOT/macos/Sources/COdtCore" \
  -L "$ROOT/build" -lodtcore \
  -framework SwiftUI -framework AppKit -framework Foundation \
  "$ROOT/macos/Sources/OpenDevTools/"*.swift \
  "$ROOT/macos/Sources/OpenDevTools/Views/"*.swift \
  -o "$ROOT/build/${APP_NAME}"
SWIFT_BIN="$ROOT/build/${APP_NAME}"

echo "==> 5/5 Assembling ${APP_BUNDLE}..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$SWIFT_BIN" "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"
cp "$ROOT/build/odt" "$APP_BUNDLE/Contents/MacOS/odt"
chmod +x "$APP_BUNDLE/Contents/MacOS/${APP_NAME}" "$APP_BUNDLE/Contents/MacOS/odt"

ICON_PLIST_ENTRY=""
if [[ -f "$ROOT/macos/Resources/AppIcon.icns" ]]; then
  cp "$ROOT/macos/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
  ICON_PLIST_ENTRY="  <key>CFBundleIconFile</key>
  <string>AppIcon</string>"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>OpenDevTools</string>
  <key>CFBundleIdentifier</key>
  <string>dev.opendevtools.app</string>
  <key>CFBundleName</key>
  <string>Open Dev Tools</string>
  <key>CFBundleDisplayName</key>
  <string>Open Dev Tools</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${BUILD_NUM}</string>
${ICON_PLIST_ENTRY}
  <key>LSMinimumSystemVersion</key>
  <string>15.0</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.developer-tools</string>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSSupportsAutomaticGraphicsSwitching</key>
  <true/>
  <key>CFBundleURLTypes</key>
  <array>
    <dict>
      <key>CFBundleURLName</key>
      <string>dev.opendevtools.app</string>
      <key>CFBundleURLSchemes</key>
      <array>
        <string>opendevtools</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
PLIST

echo "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

# Verify zero non-system third-party dynamic libraries
echo "==> Verifying dynamic library links (zero third-party dylibs)..."
LEAKS=$(otool -L "$APP_BUNDLE/Contents/MacOS/${APP_NAME}" "$APP_BUNDLE/Contents/MacOS/odt" | grep -vE '^\t(/usr/lib/|/System/Library/)|:$' || true)
if [[ -n "$LEAKS" ]]; then
  echo "ERROR: Unexpected non-system dylib links found:"
  echo "$LEAKS"
  exit 1
fi

# Ad-hoc sign inside-out (mandatory on Apple Silicon arm64)
echo "==> Ad-hoc code signing bundle..."
codesign --force --sign - "$APP_BUNDLE/Contents/MacOS/odt"
codesign --force --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Done! Bundle size:"
du -sh "$APP_BUNDLE"
ls -lh "$APP_BUNDLE/Contents/MacOS/"
