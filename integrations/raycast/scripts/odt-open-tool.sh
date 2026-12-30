#!/usr/bin/env bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Open Dev Tools
# @raycast.mode silent

# Optional parameters:
# @raycast.icon 🛠️
# @raycast.packageName Open Dev Tools
# @raycast.argument1 { "type": "dropdown", "placeholder": "Tool", "optional": true, "data": [{"title": "Connection String", "value": "connstr"}, {"title": ".env & Escaper", "value": "env"}, {"title": "Secret Scrubber", "value": "scrub"}, {"title": "JWT & Auth", "value": "jwt"}, {"title": "K8s Secret", "value": "k8s"}, {"title": "JSON Diff", "value": "json"}] }

# Documentation:
# @raycast.description Jump directly to a tool in the native Open Dev Tools macOS app.

set -euo pipefail

TOOL="${1:-connstr}"
URL="opendevtools://${TOOL}"

if [[ "${ODT_DRY_RUN:-0}" == "1" ]]; then
  echo "$URL"
  exit 0
fi

open "$URL"
