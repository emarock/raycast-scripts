#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Antigravity IDE All Windows
# @raycast.mode silent

# Optional parameters:
# @raycast.packageName Windows

exec osascript "$(dirname "$0")/lib/show-app-windows.applescript" "Antigravity IDE" "Antigravity IDE"
