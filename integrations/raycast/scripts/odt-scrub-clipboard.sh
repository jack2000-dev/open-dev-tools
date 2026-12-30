#!/usr/bin/env bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Scrub Secrets from Clipboard
# @raycast.mode compact

# Optional parameters:
# @raycast.icon 🛡️
# @raycast.packageName Open Dev Tools

# Documentation:
# @raycast.description Redact API keys, tokens, PEM keys, and credentials from clipboard text before pasting (100% offline).

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_find_odt.sh
source "$SCRIPT_DIR/_find_odt.sh"

ODT="$(find_odt)"

if [[ -n "${ODT_TEST_INPUT+x}" ]]; then
  INPUT="$ODT_TEST_INPUT"
  DRY_CLIPBOARD=1
else
  INPUT="$(pbpaste)"
  DRY_CLIPBOARD=0
fi

if [[ -z "${INPUT//[[:space:]]/}" ]]; then
  echo "Clipboard is empty"
  exit 1
fi

RESP="$(printf '%s' "$INPUT" | "$ODT" scrub || true)"

python3 - "$RESP" "$DRY_CLIPBOARD" <<'PY'
import json
import subprocess
import sys

raw, dry = sys.argv[1], sys.argv[2] == "1"
try:
    data = json.loads(raw)
except Exception:
    print("Failed to scrub clipboard")
    sys.exit(1)

if not data.get("ok"):
    print(data.get("error") or "Scrub failed")
    sys.exit(1)

scrubbed = data.get("scrubbed", "")
count = len(data.get("findings") or [])

if not dry:
    subprocess.run(["pbcopy"], input=scrubbed, text=True, check=True)

if count == 0:
    print("No secrets detected — clipboard unchanged")
elif count == 1:
    print("Scrubbed 1 secret — safe text copied to clipboard")
else:
    print(f"Scrubbed {count} secrets — safe text copied to clipboard")
PY
