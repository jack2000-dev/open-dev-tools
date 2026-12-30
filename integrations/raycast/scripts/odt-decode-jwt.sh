#!/usr/bin/env bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Decode JWT / Auth Header (Redacted)
# @raycast.mode fullOutput

# Optional parameters:
# @raycast.icon 🔑
# @raycast.packageName Open Dev Tools

# Documentation:
# @raycast.description Inspect a JWT or Authorization header from your clipboard offline with sensitive claims redacted.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_find_odt.sh
source "$SCRIPT_DIR/_find_odt.sh"

ODT="$(find_odt)"

if [[ -n "${ODT_TEST_INPUT+x}" ]]; then
  INPUT="$ODT_TEST_INPUT"
else
  INPUT="$(pbpaste)"
fi

if [[ -z "${INPUT//[[:space:]]/}" ]]; then
  echo "Clipboard is empty"
  exit 1
fi

printf '%s' "$INPUT" | ("$ODT" auth || true) | python3 -c '
import json, sys
raw = sys.stdin.read()
try:
    data = json.loads(raw)
except Exception:
    print("Could not decode JWT or Authorization header")
    sys.exit(1)
if not data.get("ok"):
    print(data.get("status") or data.get("error") or "Not a valid JWT or Auth header")
    sys.exit(1)
scheme = data.get("scheme") or "auth"
print(f"Scheme: {scheme}")
left_json = data.get("left_json") or ""
if left_json:
    try:
        hdr = json.loads(left_json)
        if isinstance(hdr, dict) and hdr.get("alg"):
            alg = hdr["alg"]
            print(f"Algorithm: {alg}")
    except Exception:
        pass
status = data.get("status") or ""
if status:
    prefix = "WARNING: " if data.get("is_error") else "Status: "
    print(f"{prefix}{status}")
print("")
print("--- Redacted Payload (safe to share) ---")
redacted = data.get("redacted_json") or ""
try:
    print(json.dumps(json.loads(redacted), indent=2))
except Exception:
    print(redacted)
'
