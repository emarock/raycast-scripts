#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title VPN Disconnect (FiberCop)
# @raycast.mode compact

# Optional parameters:
# @raycast.icon 🔓
# @raycast.packageName Network

VPN="FiberCop (No Proxy)"

scutil --nc stop "$VPN"
sleep 0.5
STATUS=$(scutil --nc status "$VPN" | head -n 1)
echo "$VPN: $STATUS"
