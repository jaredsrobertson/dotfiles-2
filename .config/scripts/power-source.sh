# shellcheck shell=bash
# power-source.sh — battery or charger. Sourced by power-mode.sh and idle-gate.sh.
#
#   has_battery    a system battery is there (laptop)
#   on_battery     it is in use: no charger online. Never true on a desktop
#
# Peripheral batteries (mouse, controller) have scope=Device and don't count.
# USB = charging over USB-C.

_supply() {  # <directory> <file>: its first line
    local line=""
    read -r line 2>/dev/null < "$1/$2"
    printf '%s' "$line"
}

has_battery() {
    local s
    for s in /sys/class/power_supply/*; do
        [[ "$(_supply "$s" type)" == Battery && "$(_supply "$s" scope)" != Device ]] && return 0
    done
    return 1
}

on_battery() {
    local s
    has_battery || return 1
    for s in /sys/class/power_supply/*; do
        [[ "$(_supply "$s" type)" == @(Mains|USB) && "$(_supply "$s" scope)" != Device \
            && "$(_supply "$s" online)" == 1 ]] && return 1
    done
    return 0
}
