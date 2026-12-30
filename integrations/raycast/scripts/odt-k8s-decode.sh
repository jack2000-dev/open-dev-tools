#!/usr/bin/env bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Kubernetes Secret Decode / Encode
# @raycast.mode compact

# Optional parameters:
# @raycast.icon ☸️
# @raycast.packageName Open Dev Tools
# @raycast.argument1 { "type": "dropdown", "placeholder": "Mode", "optional": true, "data": [{"title": "Decode (data -> stringData)", "value": "decode"}, {"title": "Encode (stringData -> data)", "value": "encode"}] }

# Documentation:
# @raycast.description Convert Kubernetes Secret YAML between base64 data and plaintext stringData offline.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_find_odt.sh
source "$SCRIPT_DIR/_find_odt.sh"

ODT="$(find_odt)"
MODE="${1:-decode}"
if [[ "$MODE" != "decode" && "$MODE" != "encode" ]]; then
  MODE="decode"
fi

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

RESP="$(printf '%s' "$INPUT" | "$ODT" k8s "$MODE" || true)"

python3 - "$RESP" "$MODE" "$DRY_CLIPBOARD" <<'PY'
import json
import subprocess
import sys

raw, mode, dry = sys.argv[1], sys.argv[2], sys.argv[3] == "1"
try:
    data = json.loads(raw)
except Exception:
    print("Failed to process Kubernetes Secret YAML")
    sys.exit(1)

if not data.get("ok"):
    print(data.get("error") or "Invalid Kubernetes Secret YAML")
    sys.exit(1)

converted = data.get("converted", 0)
output = data.get("output", "")

if converted == 0:
    print(f"No K8s Secret keys to {mode}")
    sys.exit(0)

if not dry:
    subprocess.run(["pbcopy"], input=output, text=True, check=True)

verb = "Decoded" if mode == "decode" else "Encoded"
print(f"{verb} {converted} K8s Secret key(s) — copied to clipboard")
PY
