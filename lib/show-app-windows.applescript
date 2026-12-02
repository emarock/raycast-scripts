on run {appName, processName}
    if application appName is not running then
        my dismissExposeIfActive()
        tell application appName to activate
        return
    end if

    set windowCount to my countAppWindows(processName)
    if windowCount is -1 then
        -- Fallback for apps without a standard Window menu
        my dismissExposeIfActive()
        tell application appName to activate
        delay 0.15
        set windowCount to my countVisibleWindows(processName)
    end if

    if windowCount > 1 then
        tell application "System Events"
            if exists process processName then
                if visible of process processName is false then
                    set visible of process processName to true
                    delay 0.1
                end if
            end if
        end tell
        my performDockAction(appName, processName, "AXShowExpose")
    else
        set wasExpose to my dismissExposeIfActive()
        set pressed to my performDockAction(appName, processName, "AXPress")
        if pressed and wasExpose then
            set reached to false
            repeat 4 times
                delay 0.08
                if my isProcessFrontmost(processName) and (windowCount is 0 or my currentSpaceWindowCount(processName) > 0) then
                    set reached to true
                    exit repeat
                end if
            end repeat
            if not reached then
                my dismissExposeIfActive()
                my performDockAction(appName, processName, "AXPress")
            end if
        else if not pressed then
            tell application appName
                if windowCount is 0 then reopen
                activate
            end tell
        end if
    end if
    return
end run

on countAppWindows(processName)
    tell application "System Events"
        if not (exists process processName) then return 0
        tell process processName
            try
                set winMenu to menu "Window" of menu bar item "Window" of menu bar 1
                set totalItems to count of menu items of winMenu
                set cnt to 0
                repeat with i from totalItems to 1 by -1
                    set anId to ""
                    try
                        set anId to value of attribute "AXIdentifier" of menu item i of winMenu
                    end try
                    if anId is "makeKeyAndOrderFront:" then
                        set cnt to cnt + 1
                    else if cnt > 0 or anId is "_removeWindowFromStageManagerSet:" then
                        exit repeat
                    end if
                end repeat
                return cnt
            on error
                return -1
            end try
        end tell
    end tell
end countAppWindows

on currentSpaceWindowCount(processName)
    tell application "System Events"
        if not (exists process processName) then return 0
        try
            return count of windows of process processName
        on error
            return 0
        end try
    end tell
end currentSpaceWindowCount

on countVisibleWindows(processName)
    set cnt to my currentSpaceWindowCount(processName)
    if cnt is 0 then
        delay 0.4
        set cnt to my currentSpaceWindowCount(processName)
    end if
    return cnt
end countVisibleWindows

on isExposeActive()
    tell application "System Events"
        if not (exists process "WindowManager") then return false
        tell process "WindowManager"
            repeat with u in UI elements
                try
                    if (value of attribute "AXIdentifier" of u) is "appexpose.display" then
                        return true
                    end if
                end try
            end repeat
        end tell
    end tell
    return false
end isExposeActive

on dismissExposeIfActive()
    if not my isExposeActive() then return false
    tell application "System Events" to key code 53
    repeat 6 times
        delay 0.05
        if not my isExposeActive() then
            delay 0.45
            return true
        end if
    end repeat
    -- Retry Escape once in case a hotkey modifier was still held during the first keystroke
    tell application "System Events" to key code 53
    repeat 10 times
        delay 0.05
        if not my isExposeActive() then
            delay 0.45
            return true
        end if
    end repeat
    return true
end dismissExposeIfActive

on isProcessFrontmost(processName)
    tell application "System Events"
        if not (exists process processName) then return false
        try
            return frontmost of process processName
        on error
            return false
        end try
    end tell
end isProcessFrontmost

on performDockAction(appName, processName, actionName)
    tell application "System Events"
        tell process "Dock"
            try
                if exists UI element appName of list 1 then
                    perform action actionName of UI element appName of list 1
                    return true
                else if exists UI element processName of list 1 then
                    perform action actionName of UI element processName of list 1
                    return true
                else
                    perform action actionName of (first UI element of list 1 whose name ends with appName)
                    return true
                end if
            on error
                return false
            end try
        end tell
    end tell
end performDockAction
