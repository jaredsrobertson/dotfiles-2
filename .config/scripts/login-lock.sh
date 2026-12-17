#!/usr/bin/env bash
# Session-start lock for autologin setups: hyprlock is the login screen.
# First entry in autostart.lua. Does nothing unless `dots autologin on` was
# run on this machine (gate file in ~/.local/state/dotfiles).
#
# Fail closed: if hyprlock dies during startup (twice), end the session so the
# SDDM greeter takes over — never leave an autologged-in desktop unlocked.
[[ -f "${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/lock-on-login" ]] || exit 0

for _ in 1 2; do
    start=$SECONDS
    systemd-cat -t hyprlock hyprlock && exit 0        # unlocked normally
    (( SECONDS - start >= 3 )) && exit 0              # ran, then was replaced/killed later
    sleep 0.5
done

logger -t login-lock "hyprlock failed at session start — ending session"
uwsm check is-active >/dev/null 2>&1 && exec uwsm stop
hyprctl dispatch 'hl.dsp.exit()'
