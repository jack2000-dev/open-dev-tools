#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${VERSION:-1.2.0}"
ARCH="${ARCH:-arm64}"
SKIP_BUILD="${SKIP_BUILD:-0}"

APP_BUNDLE="$ROOT/dist/OpenDevTools.app"
DMG_NAME="OpenDevTools-${VERSION}-${ARCH}.dmg"
ZIP_NAME="OpenDevTools-${VERSION}-${ARCH}.zip"
DMG_PATH="$ROOT/dist/${DMG_NAME}"
ZIP_PATH="$ROOT/dist/${ZIP_NAME}"
SUMS_PATH="$ROOT/dist/SHA256SUMS.txt"

DMG_STAGE=""
cleanup() {
  if [[ -n "$DMG_STAGE" && -d "$DMG_STAGE" ]]; then
    rm -rf "$DMG_STAGE"
  fi
}
trap cleanup EXIT

cd "$ROOT"

if [[ "$SKIP_BUILD" != "1" ]]; then
  if [[ ! -f "$ROOT/macos/Resources/AppIcon.icns" ]]; then
    echo "==> Generating macOS AppIcon.icns..."
    swift "$ROOT/scripts/generate-icon.swift"
  fi

  echo "==> Building Open Dev Tools v${VERSION} (${ARCH})..."
  VERSION="$VERSION" "$ROOT/scripts/build-app.sh"

  echo "==> Running end-to-end real-usage CLI test suite..."
  "$ROOT/scripts/test-real-usage.sh"
elif [[ ! -d "$APP_BUNDLE" ]]; then
  echo "ERROR: SKIP_BUILD=1 set, but $APP_BUNDLE does not exist." >&2
  exit 1
fi

# Optional Apple Developer ID signing (skipped gracefully in $0 ad-hoc mode)
if [[ -n "${DEVELOPER_ID_APP:-}" ]]; then
  echo "==> Signing bundle with Developer ID (${DEVELOPER_ID_APP})..."
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID_APP" "$APP_BUNDLE/Contents/MacOS/odt"
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID_APP" "$APP_BUNDLE"
  codesign --verify --deep --strict "$APP_BUNDLE"
else
  echo "==> Skipping Developer ID signing (DEVELOPER_ID_APP not set; using ad-hoc signature)."
fi

# Build drag-and-drop .dmg with Applications symlink
echo "==> Creating ${DMG_NAME}..."
rm -f "$DMG_PATH" "$ZIP_PATH" "$SUMS_PATH"
DMG_STAGE="$(mktemp -d "${TMPDIR:-/tmp}/odt-dmg-XXXXXX")"
ditto "$APP_BUNDLE" "$DMG_STAGE/OpenDevTools.app"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create \
  -volname "Open Dev Tools" \
  -srcfolder "$DMG_STAGE" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

if [[ -n "${DEVELOPER_ID_APP:-}" ]]; then
  echo "==> Signing ${DMG_NAME}..."
  codesign --force --timestamp --sign "$DEVELOPER_ID_APP" "$DMG_PATH"
fi

# Optional Apple notarization via xcrun notarytool (skipped gracefully when not configured)
if [[ -n "${DEVELOPER_ID_APP:-}" && -n "${NOTARY_KEYCHAIN_PROFILE:-}" ]]; then
  echo "==> Submitting ${DMG_NAME} for Apple notarization (keychain profile)..."
  xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_KEYCHAIN_PROFILE" --wait
  xcrun stapler staple "$DMG_PATH"
  xcrun stapler staple "$APP_BUNDLE" || true
elif [[ -n "${DEVELOPER_ID_APP:-}" && -n "${APPLE_ID:-}" && -n "${APPLE_TEAM_ID:-}" && -n "${APPLE_APP_SPECIFIC_PASSWORD:-}" ]]; then
  echo "==> Submitting ${DMG_NAME} for Apple notarization (Apple ID)..."
  xcrun notarytool submit "$DMG_PATH" \
    --apple-id "$APPLE_ID" \
    --team-id "$APPLE_TEAM_ID" \
    --password "$APPLE_APP_SPECIFIC_PASSWORD" \
    --wait
  xcrun stapler staple "$DMG_PATH"
  xcrun stapler staple "$APP_BUNDLE" || true
else
  echo "==> Skipping Apple notarization (notary credentials not set)."
fi

# Build .zip archive (after optional stapling so .zip carries stapled ticket too)
echo "==> Creating ${ZIP_NAME}..."
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

# Generate SHA256SUMS.txt
(
  cd "$ROOT/dist"
  shasum -a 256 "$DMG_NAME" "$ZIP_NAME" > "$SUMS_PATH"
)

DMG_SHA256="$(awk -v f="$DMG_NAME" '$2 == f {print $1}' "$SUMS_PATH")"

echo ""
echo "==> Release artifacts ready:"
ls -lh "$DMG_PATH" "$ZIP_PATH" "$SUMS_PATH"
echo ""
cat "$SUMS_PATH"
echo ""
echo "Update jack2000-dev/homebrew-tap (Casks/open-dev-tools.rb) with:"
echo "  version \"${VERSION}\""
echo "  sha256 \"${DMG_SHA256}\""
