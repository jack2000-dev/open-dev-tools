#!/usr/bin/env bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Auto Detect Clipboard
# @raycast.mode silent

# Optional parameters:
# @raycast.icon ✨
# @raycast.packageName Open Dev Tools

# Documentation:
# @raycast.description Detect clipboard content offline and open the best matching tool in Open Dev Tools.

set -euo pipefail

URL="opendevtools://auto?clipboard"

if [[ "${ODT_DRY_RUN:-0}" == "1" ]]; then
  echo "$URL"
  exit 0
fi

open "$URL"
