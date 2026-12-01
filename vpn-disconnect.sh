#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title VPN Disconnect (FiberCop)
# @raycast.mode compact

# Optional parameters:
# @raycast.icon 🔓
# @raycast.packageName Network

VPN="FiberCop (No Proxy)"

get_status() {
    scutil --nc status "$VPN" 2>/dev/null | head -n 1
}

STATUS=$(get_status)
if [ "$STATUS" = "Disconnected" ]; then
    echo "$VPN: Already disconnected"
    exit 0
fi

scutil --nc stop "$VPN"

for _ in $(seq 1 25); do
    sleep 0.2
    STATUS=$(get_status)
    [ "$STATUS" = "Disconnected" ] && break
done

echo "$VPN: ${STATUS:-Unknown}"
