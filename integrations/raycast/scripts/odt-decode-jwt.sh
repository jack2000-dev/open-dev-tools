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

RESP="$(printf '%s' "$INPUT" | "$ODT" auth || true)"

python3 - "$RESP" <<'PY'
import json
import sys

try:
    data = json.loads(sys.argv[1])
except Exception:
    print("Could not decode JWT or Authorization header")
    sys.exit(1)

if not data.get("ok"):
    print(data.get("error") or "Not a valid JWT or Auth header")
    sys.exit(1)

kind = data.get("kind", "auth")
print(f"Kind: {kind}")
if data.get("alg"):
    print(f"Algorithm: {data['alg']}")
if data.get("summary"):
    print(f"Summary: {data['summary']}")
print("")
print("--- Redacted Payload (safe to share) ---")
redacted = data.get("redacted_json") or ""
try:
    parsed = json.loads(redacted)
    print(json.dumps(parsed, indent=2))
except Exception:
    print(redacted)
PY
