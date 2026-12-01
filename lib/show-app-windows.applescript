on run {appName, processName}
    if application appName is not running then
        tell application appName to activate
        return
    end if

    tell application appName to activate
    delay 0.15

    set windowCount to 0
    tell application "System Events"
        if exists process processName then
            tell process processName
                set windowCount to count of windows
                if windowCount is 0 then
                    delay 0.4
                    set windowCount to count of windows
                end if
            end tell
        end if
    end tell

    if windowCount is 0 then
        tell application appName
            reopen
            activate
        end tell
    else
        tell application "System Events"
            tell process "Dock"
                if exists UI element appName of list 1 then
                    perform action "AXShowExpose" of UI element appName of list 1
                else if exists UI element processName of list 1 then
                    perform action "AXShowExpose" of UI element processName of list 1
                else
                    perform action "AXShowExpose" of (first UI element of list 1 whose name ends with appName)
                end if
            end tell
        end tell
    end if
end run
