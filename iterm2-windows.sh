#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title iTerm2 All Windows
# @raycast.mode silent

# Optional parameters:
# @raycast.packageName Windows

exec osascript "$(dirname "$0")/lib/show-app-windows.applescript" "iTerm" "iTerm2"
