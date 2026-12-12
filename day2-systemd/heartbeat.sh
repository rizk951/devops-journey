#!/bin/bash
while true; do
  echo "heartbeat $(date +%T) load=$(cut -d' ' -f1 /proc/loadavg)"
  sleep 10
done
