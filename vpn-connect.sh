#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title VPN Connect (FiberCop)
# @raycast.mode compact

# Optional parameters:
# @raycast.icon 🔒
# @raycast.packageName Network

VPN="FiberCop (No Proxy)"
CONNECT_TIMEOUT=90

ROUTES=(
    10.0.0.0/8
    163.162.0.0/16
    172.22.5.0/24
    172.22.202.0/24
    172.25.0.0/16
    156.54.208.80
    156.54.242.110
)

get_status() {
    scutil --nc status "$VPN" 2>/dev/null | head -n 1
}

get_vpn_if() {
    scutil --nc status "$VPN" 2>/dev/null | awk -F ": " '/InterfaceName.*utun/ {print $2; exit}'
}

get_default_gw() {
    netstat -rn -f inet | awk '$1 == "default" && $2 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ {print $2; exit}'
}

STATUS=$(get_status)

if [ "$STATUS" = "Connected" ]; then
    IFC=$(get_vpn_if)
    CURRENT_DEFAULT_IF=$(route -n get default 2>/dev/null | awk '/interface:/ {print $2}')
    if [ -n "$IFC" ] && [ "$CURRENT_DEFAULT_IF" != "$IFC" ]; then
        echo "$VPN: Already connected ($IFC)"
        exit 0
    fi
else
    PRIMARY_IF=$(route -n get default 2>/dev/null | awk '/interface:/ {print $2}')

    echo "Connecting... approve PingID prompt"
    scutil --nc start "$VPN"

    elapsed=0
    while [ "$elapsed" -lt "$CONNECT_TIMEOUT" ]; do
        sleep 1
        elapsed=$((elapsed + 1))
        STATUS=$(get_status)
        [ "$STATUS" = "Connecting" ] && continue
        [ "$STATUS" = "Disconnected" ] && [ "$elapsed" -lt 3 ] && continue
        break
    done

    if [ "$STATUS" != "Connected" ]; then
        echo "$VPN: ${STATUS:-Unknown}"
        exit 1
    fi

    IFC=$(get_vpn_if)
fi

if ! [[ "$IFC" =~ ^utun[0-9]+$ ]]; then
    echo "Connected, but could not determine VPN interface"
    exit 1
fi

DEFAULT_GW=$(get_default_gw)
if [[ "$DEFAULT_GW" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    CMD="route -n delete default >/dev/null 2>&1; route -n add default $DEFAULT_GW"
else
    PRIMARY_IF="${PRIMARY_IF:-$(scutil --nc status "$VPN" 2>/dev/null | awk -F ": " '/InterfaceName.*en/ {print $2; exit}')}"
    if ! [[ "$PRIMARY_IF" =~ ^[a-z]+[0-9]+$ ]]; then
        echo "Connected, but could not determine default gateway"
        exit 1
    fi
    CMD="route -n change default -interface $PRIMARY_IF"
fi

for r in "${ROUTES[@]}"; do
    CMD="$CMD && (route -n add $r -interface $IFC 2>/dev/null || route -n change $r -interface $IFC)"
done

if osascript -e "on run {cmd}" -e "do shell script cmd with administrator privileges" -e "end run" "$CMD" >/dev/null 2>&1; then
    echo "Connected & Routes Hacked 🤖 ($IFC)"
else
    echo "Connected, but route update failed or cancelled"
    exit 1
fi
