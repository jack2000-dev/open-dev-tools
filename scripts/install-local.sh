#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_SRC="$ROOT/dist/OpenDevTools.app"
APP_DST="/Applications/OpenDevTools.app"

if [[ ! -d "$APP_SRC" ]]; then
  echo "==> Built app not found; running scripts/build-app.sh first..."
  "$ROOT/scripts/build-app.sh"
fi

echo "==> Stopping any running OpenDevTools instance..."
pkill -x OpenDevTools 2>/dev/null || true
sleep 0.3

echo "==> Installing ${APP_DST}..."
rm -rf "$APP_DST"
ditto "$APP_SRC" "$APP_DST"

BIN_DIR="/opt/homebrew/bin"
if [[ ! -d "$BIN_DIR" ]]; then
  BIN_DIR="/usr/local/bin"
fi

if [[ -d "$BIN_DIR" && -w "$BIN_DIR" ]]; then
  ln -sf "$APP_DST/Contents/MacOS/odt" "$BIN_DIR/odt"
  echo "==> Linked CLI: $BIN_DIR/odt -> $APP_DST/Contents/MacOS/odt"
else
  echo "NOTE: Could not write symlink into $BIN_DIR. You can link manually:"
  echo "  sudo ln -sf \"$APP_DST/Contents/MacOS/odt\" \"$BIN_DIR/odt\""
fi

echo "==> Verifying CLI:"
"$APP_DST/Contents/MacOS/odt" --version
echo "==> Done! Launch with: open /Applications/OpenDevTools.app"
