#!/usr/bin/env bash
# =============================================================================
# transparency-toggle.sh — window transparency: solid / blur / glass
#
# Usage:
#   transparency-toggle.sh global [solid|blur|glass]
#       All windows. No mode: cycle solid → blur → glass → solid.
#       Also drops every per-window override, so "all" means all.
#   transparency-toggle.sh window [auto|solid|blur|glass]
#       Focused window only. No mode: cycle auto → solid → blur → glass → auto.
#       auto = no override, the window follows the global mode.
#
# Two layers:
#   global      presets in ~/.config/hypr/transparency.lua, which also applies
#               the saved mode on every config load. Saved in
#               ~/.local/state/quickshell/transparency-mode.
#   per window  window props, gone when the window closes. Which windows have
#               one is tracked in $XDG_RUNTIME_DIR (cleared at logout).
#
# `hyprctl keyword` does not exist under the Lua config manager; runtime
# changes go through `hyprctl eval '<lua>'` and `hyprctl dispatch 'hl.dsp...'`.
# =============================================================================

STATE_DIR="$HOME/.local/state/quickshell"
GLOBAL_STATE="$STATE_DIR/transparency-mode"
WINDOW_STATES="${XDG_RUNTIME_DIR:-/tmp}/hypr-transparency-windows"

usage() { echo "Usage: transparency-toggle.sh global [solid|blur|glass] | window [auto|solid|blur|glass]" >&2; exit 2; }

SCOPE="${1:-global}"
WANT="${2:-}"
case "$SCOPE:$WANT" in
    global:|global:solid|global:blur|global:glass) ;;
    window:|window:auto|window:solid|window:blur|window:glass) ;;
    *) usage ;;
esac

mkdir -p "$STATE_DIR"

# next <current> <mode>...: the mode after <current> in the list (wraps).
next() {
    local current="$1" first="$2"; shift
    while (( $# > 1 )); do
        [[ "$1" == "$current" ]] && { echo "$2"; return; }
        shift
    done
    echo "$first"
}

notify_mode() {
    local mode="$1" scope="$2" icon label
    case "$mode" in
        solid) icon="󰈈"; label="Solid" ;;
        blur)  icon="󰂵"; label="Blur" ;;
        glass) icon="󰌵"; label="Glass" ;;
        auto)  icon="󰑓"; label="Follows global" ;;
    esac
    notify-send --app-name="Transparency" --transient --urgency=low -t 1500 "$icon $scope: $label"
}

apply_global() {
    # The state file is already written, so the reload fallback lands on the
    # same mode if eval cannot reach the module.
    local out
    if ! out=$(hyprctl eval "require(\"transparency\").apply(\"$1\")" 2>&1) || [[ "$out" == *[Ee]rror* ]]; then
        hyprctl reload >/dev/null
    fi
}

# set_prop <address> <prop> <value>
set_prop() {
    hyprctl dispatch "hl.dsp.window.set_prop({ window = \"address:$1\", prop = \"$2\", value = \"$3\" })" >/dev/null 2>&1
}

# apply_window <address> <mode>
# opacity has no "unset": plain factors of 1.0 (no `override`) leave the
# global opacity untouched, which is the same thing.
apply_window() {
    local addr="$1"
    case "$2" in
        auto)
            set_prop "$addr" opaque unset
            set_prop "$addr" opacity "1.0 1.0 1.0" ;;
        solid)
            set_prop "$addr" opacity "1.0 1.0 1.0"
            set_prop "$addr" opaque 1 ;;
        blur)
            set_prop "$addr" opaque 0
            set_prop "$addr" opacity "0.90 override 0.80 override 1.0 override" ;;
        glass)
            set_prop "$addr" opaque 0
            set_prop "$addr" opacity "0.94 override 0.86 override 1.0 override" ;;
    esac
}

case "$SCOPE" in
    global)
        CURRENT=$(cat "$GLOBAL_STATE" 2>/dev/null)
        NEXT="${WANT:-$(next "${CURRENT:-solid}" solid blur glass)}"
        echo "$NEXT" > "$GLOBAL_STATE"
        # Windows with their own look go back to following the global mode.
        if [[ -f "$WINDOW_STATES" ]]; then
            while IFS='=' read -r addr _; do
                [[ -n "$addr" ]] && apply_window "$addr" auto
            done < "$WINDOW_STATES"
            rm -f "$WINDOW_STATES"
        fi
        apply_global "$NEXT"
        notify_mode "$NEXT" "Global"
        ;;
    window)
        ACTIVE=$(hyprctl activewindow -j)
        ADDR=$(jq -r '.address // empty' <<< "$ACTIVE" 2>/dev/null)
        [[ -n "$ADDR" ]] || exit 0

        CURRENT=$(command grep "^${ADDR}=" "$WINDOW_STATES" 2>/dev/null | cut -d= -f2)
        NEXT="${WANT:-$(next "${CURRENT:-auto}" auto solid blur glass)}"
        apply_window "$ADDR" "$NEXT"

        # One line per window that has an override.
        TMP="${WINDOW_STATES}.tmp"
        command grep -v "^${ADDR}=" "$WINDOW_STATES" > "$TMP" 2>/dev/null || true
        [[ "$NEXT" == auto ]] || echo "${ADDR}=${NEXT}" >> "$TMP"
        mv "$TMP" "$WINDOW_STATES"

        notify_mode "$NEXT" "$(jq -r '.class // "window"' <<< "$ACTIVE" | head -c 20)"
        ;;
esac
