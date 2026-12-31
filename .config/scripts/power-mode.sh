#!/usr/bin/env bash
# =============================================================================
# power-mode.sh — Power modes, Gaming, and the unplug rule
#
#   power-mode.sh low|balanced|max   switch mode (ends Gaming if it was on)
#   power-mode.sh gaming-on          Max Power + Gaming extras + DND, unloads
#                                    local AI models, pauses the voice agent
#   power-mode.sh gaming-off         back to the mode and DND from before Gaming
#   power-mode.sh unplugged          Gaming off; Max Power -> Balanced
#   power-mode.sh plugged            Low Power -> Balanced
#   power-mode.sh restore            login: re-apply the saved mode and charge limit.
#                                    Gaming is off after a restart, but its Max
#                                    Power stays: Balanced instead on battery.
#                                    Low Power stays Low Power
#   power-mode.sh charge preserve|full   charge limit on (default) or off; kept
#                                    until changed here, whatever else happens
#   power-mode.sh charge apply       set the saved choice again (after resume)
#   power-mode.sh mux hybrid|discrete   set the GPU MUX and reboot (Legion)
#   power-mode.sh status             key=value lines for QuickShell (Power.qml)
#
# Each mode sets every layer at once:
#   | layer                 | low         | balanced | max                  |
#   | power-profiles-daemon | power-saver | balanced | performance          |
#   | firmware profile      | low-power   | balanced | max-power (Extreme)  |
#   | nvidia-powerd         | stopped     | stopped  | running              |
#   | scx_lavd mode         | powersave   | auto     | auto (gaming: gaming)|
#   | panel / blur / anim   | 60 Hz, off, faster (hypr/power.lua)           |
# Balanced on battery: panel at 120 Hz, if it offers that.
#
# Desktop (no system battery): no modes and no Gaming. `restore` sets the
# performance profile at login, `status` reports Max Power, the rest is refused.
# What Gaming does on a laptop is always on there: hypr/hosts/desktop.lua.
#
# Root steps go through /usr/lib/dotfiles/power-helper (dotfiles-system
# package, passwordless sudo rule). They run on laptops only; everything else
# works without them.
#
# Exit 1 and a notification when the power profile could not be set; choosing
# the mode again retries. Failed root steps go to the journal (-t power-mode).
#
# State: ~/.local/state/quickshell/power-mode (persists), gaming flag and the
# pre-Gaming mode in $XDG_RUNTIME_DIR (cleared at logout/reboot).
# =============================================================================

set -u

STATE_DIR="$HOME/.local/state/quickshell"
MODE_FILE="$STATE_DIR/power-mode"
RUN_DIR="${XDG_RUNTIME_DIR:-/tmp}"
GAMING_FILE="$RUN_DIR/gaming-mode"
PREV_FILE="$RUN_DIR/gaming-prev-mode"
DND_FILE="$RUN_DIR/notifications-dnd"
PREV_DND_FILE="$RUN_DIR/gaming-prev-dnd"
PANEL_FILE="$RUN_DIR/panel-hz"             # read by hypr/power.lua; none = highest
SOURCE_FILE="$RUN_DIR/power-source"        # ac | battery, as last acted on
CHARGE_FILE="$STATE_DIR/charge-policy"     # preserve | full
CHARGE_LIMIT=/sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode

# The root steps are firmware profile, nvidia-powerd, scx and the GPU MUX:
# laptop hardware. No system battery, or helper not installed -> skip quietly
# instead of logging a failed sudo auth per call.
POWER_HELPER=/usr/lib/dotfiles/power-helper
# shellcheck source=power-source.sh
source "$HOME/.config/scripts/power-source.sh"
helper() {
    [[ -x "$POWER_HELPER" ]] && has_battery || return 0
    sudo -n "$POWER_HELPER" "$@" >/dev/null 2>&1 || logger -t power-mode "failed: power-helper $*"
}

# Desktop: always full power (see above).
if ! has_battery; then
    case "${1:-}" in
        restore) powerprofilesctl set performance 2>/dev/null \
                     || { logger -t power-mode "failed: powerprofilesctl set performance"; exit 1; } ;;
        status)  printf '%s\n' mode=max gaming=0 ;;
        charge)  ;;        # after resume (idle-gate.sh wake): no battery
        *)       echo "power-mode.sh: always full power on a desktop, nothing to switch" >&2; exit 2 ;;
    esac
    exit 0
fi

current_mode() {
    local m
    m="$(head -n1 "$MODE_FILE" 2>/dev/null)"
    case "$m" in low|balanced|max) echo "$m" ;; *) echo balanced ;; esac
}

write_mode() {
    mkdir -p "$STATE_DIR"
    printf '%s\n' "$1" > "$MODE_FILE.tmp" && mv "$MODE_FILE.tmp" "$MODE_FILE"
}

# Apply every non-Hyprland layer for a mode. Fails when the power profile did.
apply_system() {
    local mode="$1" ppd scx rc=0
    case "$mode" in
        low)      ppd=power-saver; scx=powersave ;;
        balanced) ppd=balanced;    scx=auto ;;
        max)      ppd=performance; scx=auto ;;
    esac
    [[ -e "$GAMING_FILE" ]] && scx=gaming

    if ! powerprofilesctl set "$ppd" 2>/dev/null; then
        rc=1
        logger -t power-mode "failed: powerprofilesctl set $ppd"
        notify-send -u critical -a "Power" "Power mode not fully applied" \
            "Could not set the '$ppd' profile. Choose the mode again to retry."
    fi
    # Firmware Extreme on top of ppd's "performance". The firmware may refuse
    # it on battery; ppd's performance stays in effect then.
    [[ "$mode" == max ]] && helper profile max-power

    if [[ "$mode" == max ]]; then helper powerd on; else helper powerd off; fi
    helper scx "$scx"
    return "$rc"
}

# Refresh rate for the mode and power source. True when it changed: the caller
# reloads Hyprland. Only a rate the panel lists: others may leave it dark.
update_panel() {
    local want="" has
    if [[ "$(current_mode)" == balanced ]] && on_battery \
        && hyprctl monitors -j 2>/dev/null | jq -e 'any(.[] | select(.name | startswith("eDP-")) | .availableModes[];
            test("^2560x1600@(119\\.[5-9]|120\\.)"))' >/dev/null 2>&1; then
        want=120
    fi
    has="$(cat "$PANEL_FILE" 2>/dev/null)"
    [[ "$want" != "$has" ]] || return 1
    if [[ -n "$want" ]]; then echo "$want" > "$PANEL_FILE"; else rm -f "$PANEL_FILE"; fi
}

# Charge limit (Lenovo conservation mode): preserve = on, full = off.
charge() {
    local policy="$1" want=1
    [[ -e "$CHARGE_LIMIT" ]] || return 0
    [[ "$policy" != apply ]] || policy="$(cat "$CHARGE_FILE" 2>/dev/null)"
    if [[ "$policy" == full ]]; then want=0; else policy=preserve; fi
    [[ "$(cat "$CHARGE_LIMIT")" == "$want" ]] || helper conservation "$want"
    if [[ "$(cat "$CHARGE_LIMIT")" != "$want" ]]; then
        notify-send -u critical -a "Power" "Charge limit not changed" "Run: dots doctor"
        return 1
    fi
    mkdir -p "$STATE_DIR"
    echo "$policy" > "$CHARGE_FILE"
}

reload_hypr() { hyprctl reload >/dev/null 2>&1; }

# Tell QuickShell to re-read the mode (Power.qml only reads it after its own
# switches): keeps the bar/panel right when the CLI or the agent switches.
notify_shell() {
    command -v quickshell >/dev/null 2>&1 || return 0
    quickshell ipc call shell refreshPowerProfile >/dev/null 2>&1 9>&- &
}

# Do-not-disturb flag read by QuickShell (globals/Notifs.qml)
dnd() { printf '%s\n' "$1" > "$DND_FILE"; }

# After Gaming: do-not-disturb as it was before (it may have been on already).
restore_dnd() {
    dnd "$(head -n1 "$PREV_DND_FILE" 2>/dev/null || echo 0)"
    rm -f "$PREV_DND_FILE"
}

set_mode() {
    local new="$1" old reload=false rc=0
    old="$(current_mode)"

    # Picking a mode by hand ends Gaming.
    if [[ -e "$GAMING_FILE" ]]; then
        rm -f "$GAMING_FILE" "$PREV_FILE"
        restore_dnd
        reload=true
    fi

    write_mode "$new"
    apply_system "$new" || rc=1
    if update_panel; then reload=true; fi
    # Otherwise only Low Power differs in Hyprland (60 Hz, no blur, faster anims).
    [[ "$old" != "$new" && ( "$old" == low || "$new" == low ) ]] && reload=true
    if $reload; then reload_hypr; fi
    notify_shell
    return "$rc"
}

# Gaming: unload the local AI models so the game gets the whole GPU.
# llama-swap (computer-agent's model server, 127.0.0.1:9292) drops every
# loaded model on GET /unload; nothing listening -> nothing to do. The voice
# agent sees $GAMING_FILE and ignores the wake word until it's gone.
free_gpu() {
    curl -fsS -m 3 -o /dev/null http://127.0.0.1:9292/unload 2>/dev/null || true
}

gaming_on() {
    [[ -e "$GAMING_FILE" ]] && return 0
    local rc=0
    current_mode > "$PREV_FILE"
    { head -n1 "$DND_FILE" 2>/dev/null || echo 0; } > "$PREV_DND_FILE"
    touch "$GAMING_FILE"
    free_gpu
    dnd 1
    write_mode max
    apply_system max || rc=1
    update_panel
    reload_hypr
    notify_shell
    return "$rc"
}

gaming_off() {
    [[ -e "$GAMING_FILE" ]] || return 0
    local prev rc=0
    prev="$(head -n1 "$PREV_FILE" 2>/dev/null)"
    case "$prev" in low|balanced|max) ;; *) prev=balanced ;; esac
    rm -f "$GAMING_FILE" "$PREV_FILE"
    restore_dnd
    write_mode "$prev"
    apply_system "$prev" || rc=1
    update_panel
    reload_hypr
    notify_shell
    return "$rc"
}

status() {
    echo "mode=$(current_mode)"
    [[ -e "$GAMING_FILE" ]] && echo "gaming=1" || echo "gaming=0"
    # MUX: Intel iGPU visible on PCI = Hybrid. Switchable from Linux when the
    # LenovoLegionLinux module is installed (power-helper loads it on demand).
    [[ -e /sys/bus/pci/devices/0000:00:02.0 ]] && echo "mux=hybrid" || echo "mux=discrete"
    modinfo -n legion_laptop >/dev/null 2>&1 && echo "mux_switchable=1" || echo "mux_switchable=0"
    echo "charge_limit=$(cat "$CHARGE_LIMIT" 2>/dev/null)"         # 1 | 0 | none here
}

# One switch at a time: panel, command line and agent may overlap.
case "${1:-}" in
    low|balanced|max|gaming-on|gaming-off|unplugged|plugged|charge|restore)
        exec 9> "$RUN_DIR/power-mode.lock"; flock 9 ;;
esac

case "${1:-}" in
    low|balanced|max) set_mode "$1" ;;
    gaming-on)        gaming_on ;;
    gaming-off)       gaming_off ;;
    unplugged)
        # QuickShell reports battery again when it starts: a mode picked on
        # battery since then stays.
        [[ "$(cat "$SOURCE_FILE" 2>/dev/null)" != battery ]] || exit 0
        echo battery > "$SOURCE_FILE"
        gaming_off
        if [[ "$(current_mode)" == max ]]; then set_mode balanced
        elif update_panel; then reload_hypr; fi
        ;;
    plugged)
        echo ac > "$SOURCE_FILE"
        if [[ "$(current_mode)" == low ]]; then set_mode balanced; exit; fi
        # Back in time during Gaming: the firmware may have left max-power.
        if [[ -e "$GAMING_FILE" ]]; then apply_system max; fi
        if update_panel; then reload_hypr; fi
        ;;
    charge)
        case "${2:-}" in preserve|full|apply) charge "$2" ;;
            *) echo "usage: power-mode.sh charge preserve|full|apply" >&2; exit 2 ;; esac
        ;;
    restore)
        # The runtime directory can outlive the session
        if [[ -e "$GAMING_FILE" ]]; then restore_dnd; fi
        rm -f "$GAMING_FILE" "$PREV_FILE"
        # Unplugged while it was off: the unplug rule applies now.
        if on_battery; then
            echo battery > "$SOURCE_FILE"
            [[ "$(current_mode)" == max ]] && write_mode balanced
        else
            echo ac > "$SOURCE_FILE"
        fi
        apply_system "$(current_mode)"
        charge apply
        if update_panel; then reload_hypr; fi
        ;;
    mux)
        case "${2:-}" in hybrid|discrete) ;; *) echo "usage: power-mode.sh mux hybrid|discrete" >&2; exit 2 ;; esac
        # On success the reboot is on its way (or the mode was set already).
        sudo -n "$POWER_HELPER" mux "$2" >/dev/null 2>&1 && exit 0
        notify-send -u critical -a "Power" "GPU switch failed" "Could not set the MUX. Run: dots doctor"
        exit 1
        ;;
    status)           status ;;
    *) echo "usage: power-mode.sh low|balanced|max|gaming-on|gaming-off|unplugged|plugged|restore|charge <policy>|mux <mode>|status" >&2; exit 2 ;;
esac
