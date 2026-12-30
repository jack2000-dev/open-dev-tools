#!/usr/bin/env bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Fix Connection String
# @raycast.mode compact

# Optional parameters:
# @raycast.icon 🔗
# @raycast.packageName Open Dev Tools

# Documentation:
# @raycast.description Encode special characters and fix a database connection string from your clipboard (100% offline).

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

printf '%s' "$INPUT" | ("$ODT" connstr fix || true) | python3 -c '
import json, subprocess, sys
dry = sys.argv[1] == "1"
raw = sys.stdin.read()
try:
    data = json.loads(raw)
except Exception:
    print("Could not parse connection string")
    sys.exit(1)
if not data.get("ok"):
    print(data.get("error") or "Invalid connection string")
    sys.exit(1)
diags = data.get("diagnostics") or []
errors = [d for d in diags if d.get("sev") == "err"]
if errors:
    print(errors[0].get("msg") or "Invalid connection string")
    sys.exit(1)
uri = data.get("outputs", {}).get("uri", "")
if not uri:
    print("No fixed URI produced")
    sys.exit(1)
if not dry:
    subprocess.run(["pbcopy"], input=uri, text=True, check=True)
dialect = data.get("dialect") or data.get("scheme") or "database"
if len(diags) == 0:
    print(f"Fixed {dialect} URI — copied to clipboard")
else:
    print(f"Fixed {dialect} URI ({len(diags)} warning(s) remain) — copied")
' "$DRY_CLIPBOARD"
