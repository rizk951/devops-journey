#!/bin/bash
# Usage: ./netcheck.sh [host] [port]
HOST="${1:-google.com}"
PORT="${2:-443}"
GW=$(ip r | awk '/default/ {print $3; exit}')

check() { if eval "$2" >/dev/null 2>&1; then echo "OK   $1"; else echo "FAIL $1"; fi; }

echo "IP:      $(ip -br -4 a show scope global | awk '{print $1, $3}')"
echo "Gateway: ${GW:-none}"
check "ping gateway"      "ping -c 1 -W 2 $GW"
check "ping 8.8.8.8"      "ping -c 1 -W 2 8.8.8.8"
check "DNS $HOST"         "getent hosts $HOST"
check "TCP $HOST:$PORT"   "timeout 3 bash -c '</dev/tcp/$HOST/$PORT'"
echo "Listening: $(ss -tln | awk 'NR>1 {print $4}' | paste -sd' ')"
