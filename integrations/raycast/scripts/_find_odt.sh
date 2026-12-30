#!/usr/bin/env bash
# Shared helper to locate the local `odt` CLI binary (zero network, offline-only).

find_odt() {
  if [[ -n "${ODT_BIN:-}" && -x "${ODT_BIN}" ]]; then
    echo "$ODT_BIN"
    return 0
  fi

  if command -v odt >/dev/null 2>&1; then
    command -v odt
    return 0
  fi

  local script_dir repo_odt
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  repo_odt="$script_dir/../../../dist/OpenDevTools.app/Contents/MacOS/odt"

  local candidates=(
    "/opt/homebrew/bin/odt"
    "/usr/local/bin/odt"
    "/Applications/OpenDevTools.app/Contents/MacOS/odt"
    "$HOME/Applications/OpenDevTools.app/Contents/MacOS/odt"
    "$repo_odt"
  )

  for bin in "${candidates[@]}"; do
    if [[ -x "$bin" ]]; then
      echo "$bin"
      return 0
    fi
  done

  echo "Open Dev Tools CLI (odt) not found. Install via Homebrew or scripts/install-local.sh." >&2
  return 1
}
