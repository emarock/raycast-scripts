#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Outlook All Windows
# @raycast.mode silent

APP_NAME="Microsoft Outlook"
PROCESS_NAME="Microsoft Outlook"

osascript -e '
on run {appName, processName}
    set windowCount to 0
    if application appName is running then
        tell application "System Events"
            if exists process processName then
                tell process processName
                    set windowCount to count of windows
                end tell
            end if
        end tell
    end if

    if windowCount is 0 then
        tell application appName
            reopen
            activate
        end tell
    else
        tell application appName to activate
        delay 0.1
        tell application "System Events"
            tell process "Dock"
                perform action "AXShowExpose" of UI element appName of list 1
            end tell
        end tell
    end if
end run' "$APP_NAME" "$PROCESS_NAME"
