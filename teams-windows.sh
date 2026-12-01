#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Teams All Windows
# @raycast.mode silent

osascript -e '
set windowCount to 0
if application "Microsoft Teams" is running then
    tell application "System Events"
        tell process "MSTeams"
            set windowCount to count of windows
        end tell
    end tell
end if

if windowCount is 0 then
    tell application "Microsoft Teams"
        reopen
        activate
    end tell
else
    tell application "Microsoft Teams" to activate
    delay 0.1
    tell application "System Events"
        tell process "Dock"
            perform action "AXShowExpose" of UI element "Microsoft Teams" of list 1
        end tell
    end tell
end if'
