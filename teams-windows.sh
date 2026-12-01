#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Teams All Windows
# @raycast.mode silent

# Optional parameters:
# @raycast.packageName Windows

exec osascript "$(dirname "$0")/lib/show-app-windows.applescript" "Microsoft Teams" "MSTeams"
