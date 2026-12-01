#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Chrome All Windows
# @raycast.mode silent

osascript -e '
set windowCount to 0
if application "Google Chrome" is running then
    tell application "Google Chrome"
        set windowCount to count of windows
    end tell
end if

tell application "Google Chrome" to activate

if windowCount is 0 then
    delay 0.1
    tell application "Google Chrome"
        if (count of windows) is 0 then make new window
    end tell
else
    delay 0.1
    tell application "System Events"
        tell process "Dock"
            perform action "AXShowExpose" of UI element "Google Chrome" of list 1
        end tell
    end tell
end if'

