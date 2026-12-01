#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title VPN Connect (FiberCop)
# @raycast.mode compact

# Optional parameters:
# @raycast.icon 🔒
# @raycast.packageName Network

VPN="FiberCop (No Proxy)"

if scutil --nc status "$VPN" | grep -q "Connected"; then
    echo "$VPN: Already connected"
    exit 0
fi

echo "Connecting... approve PingID prompt"
scutil --nc start "$VPN"

while : ; do
    sleep 1
    scutil --nc status "$VPN" | grep -q "Connecting" || break
done

STATUS=$(scutil --nc status "$VPN" | head -n 1)

if [ "$STATUS" = "Connected" ]; then
    IFC=$(scutil --nc status "$VPN" | awk -F ": " '/InterfaceName.*utun/ {print $2}')

    osascript -e "do shell script \"
        route change default -interface en0 &&
        route add 10.0.0.0/8 -interface $IFC &&
        route add 163.162.0.0/16 -interface $IFC &&
        route add 172.22.5.0/24 -interface $IFC &&
        route add 172.22.202.0/24 -interface $IFC &&
        route add 172.25.0.0/16 -interface $IFC &&
        route add 156.54.208.80 -interface $IFC &&
        route add 156.54.242.110 -interface $IFC
    \" with administrator privileges" >/dev/null

    if [ $? -eq 0 ]; then
        echo "Connected & Routes Hacked 🤖 ($IFC)"
    else
        echo "Connected, but route update cancelled"
        exit 1
    fi
else
    echo "$VPN: $STATUS"
    exit 1
fi

