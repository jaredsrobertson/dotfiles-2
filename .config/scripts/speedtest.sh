#!/usr/bin/env bash
# =============================================================================
# speedtest.sh — ping, download and upload against Cloudflare (Wi-Fi page)
#
# Prints one JSON object: {"download": <bytes/s>, "upload": <bytes/s>,
# "ping": <ms>}; a step that failed reports 0. 10 MB down, 2 MB up, each
# capped at 15 s.
# =============================================================================

ping_ms="$(ping -c 3 -q 1.1.1.1 2>/dev/null | awk -F/ '/rtt/ { printf "%.0f", $5 }')"
down="$(curl -o /dev/null -s -w '%{speed_download}' --connect-timeout 5 --max-time 15 \
    'https://speed.cloudflare.com/__down?bytes=10000000' 2>/dev/null)"
up="$(head -c 2000000 /dev/zero | curl -o /dev/null -s -w '%{speed_upload}' \
    --connect-timeout 5 --max-time 15 -X POST -H 'Content-Type: application/octet-stream' \
    --data-binary @- 'https://speed.cloudflare.com/__up' 2>/dev/null)"

printf '{"download":%s,"upload":%s,"ping":%s}\n' "${down:-0}" "${up:-0}" "${ping_ms:-0}"
