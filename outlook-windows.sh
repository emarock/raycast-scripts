#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Outlook All Windows
# @raycast.mode silent

osascript -e '
set windowCount to 0
if application "Microsoft Outlook" is running then
    tell application "System Events"
        tell process "Microsoft Outlook"
            set windowCount to count of windows
        end tell
    end tell
end if

tell application "Microsoft Outlook" to activate

if windowCount is 0 then
    delay 0.5
    tell application "System Events"
        tell process "Microsoft Outlook"
            if (count of windows) is 0 then
                click menu item "Main Window" of menu "New" of menu item "New" of menu "File" of menu bar 1
            end if
        end tell
    end tell
else
    delay 0.1
    tell application "System Events"
        tell process "Dock"
            perform action "AXShowExpose" of UI element "Microsoft Outlook" of list 1
        end tell
    end tell
end if'

