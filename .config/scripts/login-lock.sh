#!/usr/bin/env bash
# Session-start lock for autologin setups: hyprlock is the login screen.
#
#   login-lock.sh         lock, until unlocked
#   login-lock.sh wait    return once the session is locked (at once when it will
#                         not be): autostart.lua holds the desktop back with it, so
#                         the lock screen is the first thing shown and does not
#                         compete with everything else starting
#
# First entry in autostart.lua. Does nothing unless `dots autologin on` was
# run on this machine (gate file in ~/.local/state/dotfiles).
#
# SDDM logs in by itself only once per boot; after a logout (or when its
# autologin fails) its own login screen has just asked for the password. Then
# this lock would ask a second time, so it is skipped. logind keeps the PAM
# service of each session: "sddm" = typed there, "sddm-autologin" = nobody has.
#
# Fail closed: anything but a clear "sddm" locks, and if hyprlock dies during
# startup (twice), end the session so the SDDM greeter takes over — never leave
# an autologged-in desktop unlocked.
[[ -f "${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/lock-on-login" ]] || exit 0

session="$(loginctl show-user "$UID" -p Display --value 2>/dev/null)"
service="$(loginctl show-session "$session" -p Service --value 2>/dev/null)"
logger -t login-lock "session ${session:-?}, service ${service:-?}"
[[ -n "$session" && "$service" == sddm ]] && exit 0

if [[ "${1:-}" == wait ]]; then
    for _ in {1..100}; do
        [[ "$(hyprctl locked 2>/dev/null)" == true* ]] && exit 0
        sleep 0.05
    done
    logger -t login-lock "not locked after 5 s: starting the desktop anyway"
    exit 0
fi

# hyprlock's first frame after a cold boot can take longer than Hyprland waits
# (1 s) before it shows its "lockscreen died" picture. Only here: on a lock that
# replaces another one, waiting longer could show the desktop instead.
lockdead_delay() {
    hyprctl eval "hl.config({ misc = { lockdead_screen_delay = $1 } })" >/dev/null 2>&1
}
lockdead_delay 5000
DPMS="$HOME/.config/scripts/dpms.sh"
trap 'lockdead_delay 1000; "$DPMS" on' EXIT

for _ in 1 2; do
    start=$SECONDS
    systemd-cat -t hyprlock hyprlock && exit 0        # unlocked normally
    logger -t login-lock "hyprlock ended with an error after $((SECONDS - start)) s"
    (( SECONDS - start >= 3 )) && exit 0              # ran, then was replaced/killed later
    # Second try with the panel dark: a dead locker shows that picture at once.
    "$DPMS" off
    ( sleep 2; "$DPMS" on ) &
done

logger -t login-lock "hyprlock failed at session start — ending session"
uwsm check is-active >/dev/null 2>&1 && exec uwsm stop
hyprctl dispatch 'hl.dsp.exit()'
