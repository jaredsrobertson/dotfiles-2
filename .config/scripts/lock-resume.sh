#!/usr/bin/env bash
# Replaces the lock screen after a suspend, unseen. Run by hypridle:
#
#   lock-resume.sh sleep    before_sleep_cmd, before locking: turn the panel off
#   lock-resume.sh wake     after_sleep_cmd: new locker, then the panel on
#
# On NVIDIA, a hyprlock that was running across suspend still takes input but
# never repaints (hyprlock #1030): it looks frozen. A fresh one renders fine.
# Until that one draws, Hyprland shows its "lockscreen died" picture, which
# cannot be configured away. So the panel is dark from before the suspend until
# the new lock screen is ready, and a key or the touchpad does not light it
# meanwhile (misc.*_enables_dpms, appearance.lua).
DPMS="$HOME/.config/scripts/dpms.sh"
LOG="${XDG_RUNTIME_DIR:-/tmp}/hyprlock.log"

locked() { [[ "$(hyprctl locked 2>/dev/null)" == true* ]]; }

wake_on_input() {
    hyprctl eval "hl.config({ misc = { mouse_move_enables_dpms = $1, key_press_enables_dpms = $1 } })" >/dev/null 2>&1
}

# Start hyprlock; true once it holds the lock (or after 4 s), false if it died. It loads first and locks then,
# so its first frame follows at once.
start_locker() {
    : > "$LOG"
    setsid -f stdbuf -oL hyprlock >"$LOG" 2>&1
    local i
    for i in {1..80}; do
        sleep 0.05
        grep -q "onLockLocked" "$LOG" && { sleep 0.3; return 0; }
        (( i < 20 )) || pgrep -x hyprlock >/dev/null || return 1
    done
    # Running but silent: not a failure, a second locker beside it would not help.
    logger -t lock-resume "hyprlock did not report the lock within 4 s"
}

case "${1:-}" in
    sleep)
        # Before the lock, not after: the suspend starts as soon as the session is
        # locked, and the panel would wake up with the old lock screen on it.
        wake_on_input false
        "$DPMS" off
        # In case `wake` never runs: 15 s awake (sleep does not count the
        # suspend), then a key lights the panel again.
        setsid -f "$0" input >/dev/null 2>&1
        ;;
    input)
        sleep 15
        wake_on_input true
        ;;
    wake)
        trap 'wake_on_input true; "$DPMS" on' EXIT      # never leave the panel off
        locked || exit 0
        wake_on_input false
        "$DPMS" off
        pkill -x hyprlock
        for _ in {1..20}; do pgrep -x hyprlock >/dev/null || break; sleep 0.05; done
        start_locker || start_locker || logger -t lock-resume "hyprlock did not start"
        ;;
    *)  echo "usage: lock-resume.sh sleep|wake" >&2; exit 2 ;;
esac
exit 0
