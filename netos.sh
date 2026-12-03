#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title netOS
# @raycast.mode compact

# Optional parameters:
# @raycast.icon 🌐
# @raycast.packageName netOS
# @raycast.argument1 { "type": "dropdown", "placeholder": "Action (Start / Open)", "optional": true, "data": [{"title": "Start / Open", "value": "start"}, {"title": "Stop", "value": "stop"}, {"title": "Restart", "value": "restart"}, {"title": "Update", "value": "update"}, {"title": "Status", "value": "status"}, {"title": "Open Browser", "value": "open"}, {"title": "Logs (iTerm2)", "value": "logs"}] }

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SCRIPT_PATH="$SCRIPT_DIR/$(basename "$0")"
NETOS_DIR="${NETOS_DIR:-$HOME/Hacks/git/netos}"
PM2_BIN="$NETOS_DIR/node_modules/.bin/pm2"
PIDFILE="/tmp/raycast-netos-menubar.pid"
MENUBAR_SWIFT="$SCRIPT_DIR/lib/netos-menubar.swift"

if [ ! -d "$NETOS_DIR" ]; then
    echo "Error: netOS directory not found ($NETOS_DIR)"
    exit 1
fi

if ! command -v node &>/dev/null || ! command -v npm &>/dev/null; then
    echo "Error: node/npm not found in PATH"
    exit 1
fi

if [ ! -x "$PM2_BIN" ]; then
    echo "Error: local PM2 not found — run npm install in $NETOS_DIR"
    exit 1
fi

get_service_states() {
    node -e '
const { spawnSync } = require("node:child_process");
const path = require("node:path");
const dir = process.argv[1];
const pm2Bin = path.join(dir, "node_modules", "pm2", "bin", "pm2");
const res = spawnSync(process.execPath, [pm2Bin, "jlist"], { cwd: dir, encoding: "utf8" });
let api = "stopped", web = "stopped";
if (!res.error && res.status === 0 && res.stdout) {
  const s = res.stdout.indexOf("["), e = res.stdout.lastIndexOf("]");
  if (s !== -1 && e >= s) {
    try {
      for (const p of JSON.parse(res.stdout.slice(s, e + 1))) {
        if (p && p.name === "netos-api") api = (p.pm2_env && p.pm2_env.status) || "unknown";
        if (p && p.name === "netos-x") web = (p.pm2_env && p.pm2_env.status) || "unknown";
      }
    } catch {}
  }
}
console.log(`${api} ${web}`);
' "$NETOS_DIR"
}

is_menubar_running() {
    if [ -f "$PIDFILE" ]; then
        local pid
        pid=$(cat "$PIDFILE" 2>/dev/null)
        if [[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null \
            && ps -p "$pid" -o comm= 2>/dev/null | grep -q "swift"; then
            return 0
        fi
        rm -f "$PIDFILE"
    fi
    return 1
}

start_menubar() {
    [ "${NETOS_FROM_MENUBAR:-0}" = "1" ] && return 0
    is_menubar_running && return 0
    [ -f "$MENUBAR_SWIFT" ] || return 0

    swift - "$NETOS_DIR" "$PIDFILE" "$SCRIPT_PATH" < "$MENUBAR_SWIFT" >/dev/null 2>&1 &
    echo $! > "$PIDFILE"
}

stop_menubar() {
    [ "${NETOS_FROM_MENUBAR:-0}" = "1" ] && return 0
    if is_menubar_running; then
        local pid
        pid=$(cat "$PIDFILE" 2>/dev/null)
        kill "$pid" 2>/dev/null || true
        rm -f "$PIDFILE"
    fi
}

open_browser() {
    (cd "$NETOS_DIR" && npm run open >/dev/null 2>&1)
}

open_logs() {
    local cmd="cd $(printf '%q' "$NETOS_DIR") && npm run logs"
    if [ -d "/Applications/iTerm.app" ]; then
        osascript - "$cmd" << 'EOF' >/dev/null 2>&1
on run argv
    set cmd to item 1 of argv
    tell application "iTerm"
        activate
        if (count of windows) = 0 then
            set newWin to (create window with default profile)
            tell current session of newWin to write text cmd
        else
            tell current window
                set newTab to (create tab with default profile)
                tell current session of newTab to write text cmd
            end tell
        end if
    end tell
end run
EOF
    else
        osascript - "$cmd" << 'EOF' >/dev/null 2>&1
on run argv
    set cmd to item 1 of argv
    tell application "Terminal"
        activate
        do script cmd
    end tell
end run
EOF
    fi
}

run_update() {
    local output status
    output=$(cd "$NETOS_DIR" && npm run update 2>&1)
    status=$?

    local updated skipped failed
    updated=$(printf '%s\n' "$output" | sed -n 's/^[[:space:]]*Updated:[[:space:]]*//p' | tail -n 1)
    skipped=$(printf '%s\n' "$output" | sed -n 's/^[[:space:]]*Skipped:[[:space:]]*//p' | tail -n 1)
    failed=$(printf '%s\n' "$output" | sed -n 's/^[[:space:]]*Failed:[[:space:]]*//p' | tail -n 1)

    if [ "$status" -ne 0 ]; then
        if [ -n "$failed" ]; then
            echo "netOS update failed: $failed"
        else
            local last_line
            last_line=$(printf '%s\n' "$output" | awk 'NF {line=$0} END {print line}')
            echo "netOS update failed: ${last_line:-unknown error}"
        fi
        exit 1
    fi

    local parts=()
    if [ -n "$updated" ] && [ "$updated" != "none" ]; then
        parts+=("Updated: $updated")
    fi
    if [ -n "$skipped" ] && [ "$skipped" != "none" ]; then
        parts+=("Skipped: $skipped")
    fi

    if [ "${#parts[@]}" -eq 0 ]; then
        echo "netOS already up to date ✓"
    else
        local joined
        joined=$(IFS=" | "; echo "${parts[*]}")
        echo "netOS update — $joined"
    fi
}

ACTION="${1:-start}"

case "$ACTION" in
    start)
        read -r api_status web_status <<< "$(get_service_states)"
        if [ "$api_status" = "online" ] && [ "$web_status" = "online" ]; then
            start_menubar
            open_browser
            echo "netOS already running — focused browser 🌐"
        else
            if ! (cd "$NETOS_DIR" && "$PM2_BIN" start ecosystem.config.cjs >/dev/null 2>&1); then
                echo "Error: failed to start netOS"
                exit 1
            fi
            start_menubar
            open_browser
            echo "netOS started & opened 🌐"
        fi
        ;;
    stop)
        read -r api_status web_status <<< "$(get_service_states)"
        if [ "$api_status" = "stopped" ] && [ "$web_status" = "stopped" ]; then
            stop_menubar
            echo "netOS already stopped"
        else
            (cd "$NETOS_DIR" && "$PM2_BIN" delete ecosystem.config.cjs >/dev/null 2>&1 || true)
            stop_menubar
            echo "netOS stopped 🛑"
        fi
        ;;
    restart)
        read -r api_status web_status <<< "$(get_service_states)"
        if [ "$api_status" = "stopped" ] && [ "$web_status" = "stopped" ]; then
            if ! (cd "$NETOS_DIR" && "$PM2_BIN" start ecosystem.config.cjs >/dev/null 2>&1); then
                echo "Error: failed to start netOS"
                exit 1
            fi
            start_menubar
            echo "netOS started 🌐"
        else
            if ! (cd "$NETOS_DIR" && "$PM2_BIN" restart ecosystem.config.cjs >/dev/null 2>&1); then
                echo "Error: failed to restart netOS"
                exit 1
            fi
            start_menubar
            echo "netOS restarted 🔄"
        fi
        ;;
    update)
        run_update
        ;;
    status)
        read -r api_status web_status <<< "$(get_service_states)"
        if [ "$api_status" = "online" ] && [ "$web_status" = "online" ]; then
            echo "netOS: running (api ✓ · web ✓)"
        elif [ "$api_status" = "stopped" ] && [ "$web_status" = "stopped" ]; then
            echo "netOS: stopped"
        else
            echo "netOS: degraded (api $api_status · web $web_status)"
        fi
        ;;
    open)
        open_browser
        echo "netOS opened in browser 🌐"
        ;;
    logs)
        open_logs
        echo "netOS logs opened in iTerm2 📜"
        ;;
    *)
        echo "Unknown action: $ACTION"
        exit 1
        ;;
esac
