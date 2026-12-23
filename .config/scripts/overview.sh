#!/usr/bin/env bash
# overview.sh — workspace overview (SUPER+Tab, computer-agent)
#
# The overview is a second QuickShell. It starts on the first use of a session
# and stays for the next ones, instead of running from login.
set -u

ipc() { quickshell ipc -c overview call overview "$1" >/dev/null 2>&1; }

ipc toggle && exit 0

# Not running. `open`, not `toggle`: a second key press while it starts must
# not close it again.
systemctl --user start quickshell-overview || exit 1
for _ in {1..60}; do
    ipc open && exit 0
    sleep 0.05
done
notify-send --app-name="Overview" "Overview did not start" "journalctl --user -u quickshell-overview"
exit 1
