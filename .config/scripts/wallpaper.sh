#!/usr/bin/env bash
# wallpaper.sh — generated wallpaper (seeded blob design in theme colors)
#
#   wallpaper.sh new            new design (SUPER+W); switches to generated
#   wallpaper.sh toggle         solid <-> generated (SUPER+SHIFT+W, menu chip)
#   wallpaper.sh design-path    design file for the current seed + screen
#   wallpaper.sh color BG ACCENT
#                               color the design (rendered on a miss), print
#                               the colored file; does not show it
#
# A design (wallpaper-gen.py, ~0.4 s) depends only on seed + screen size and
# is cached. Coloring it (wallpaper-color.py) only swaps the PNG palette,
# ~10 ms, so theme-switch recolors the current design in its prepare step and
# cross-fades it in with the rest of the switch.
set -euo pipefail

STATE_DIR="$HOME/.local/state/quickshell"
MODE_FILE="$STATE_DIR/wallpaper-mode"          # solid | generated
SEED_FILE="$STATE_DIR/wallpaper-seed"
CACHE="$STATE_DIR/wallpaper-designs"
CACHE_KEEP=12
SOLID="$STATE_DIR/theme-wallpaper-solid.png"   # written by theme-switch
LINK="$STATE_DIR/theme-wallpaper.png"          # hyprlock + awww restore
COLORS="$STATE_DIR/resolved-colors.json"
SCRIPTS="$HOME/.config/scripts"

# Keep in step with AWWW_FADE in theme-switch
AWWW_FADE=(--transition-type fade --transition-duration 0.15 --transition-fps 60)

# Focused monitor in physical pixels, axes swapped when rotated 90/270.
screen_size() {
    local size
    size=$(hyprctl monitors -j 2>/dev/null | jq -r '
        (map(select(.focused)) + .)[0]
        | if .transform % 2 == 1 then "\(.height)x\(.width)" else "\(.width)x\(.height)" end
    ' 2>/dev/null) || true
    [[ "$size" =~ ^[0-9]+x[0-9]+$ ]] && echo "$size" || echo "2560x1600"
}

seed() {
    [[ -s "$SEED_FILE" ]] || echo "$SRANDOM" > "$SEED_FILE"
    cat "$SEED_FILE"
}

design_path() {
    echo "$CACHE/$(seed)-$(screen_size).png"
}

ensure_design() {
    local out size tmp
    out=$(design_path)
    if [[ ! -f "$out" ]]; then
        mkdir -p "$CACHE"
        size=${out##*-}; size=${size%.png}
        tmp="$out.$$.tmp"
        python3 "$SCRIPTS/wallpaper-gen.py" "$(seed)" "${size%x*}" "${size#*x}" "$tmp"
        mv "$tmp" "$out"
        # Drop the oldest designs (names hold no spaces)
        # shellcheck disable=SC2012
        ls -1t "$CACHE"/*.png | tail -n +$((CACHE_KEEP + 1)) | xargs -r rm -f
    fi
    echo "$out"
}

# Two output slots, used in turn: the file on screen (and behind hyprlock's
# link) is never rewritten while in use.
color() {  # BG ACCENT
    local design out tmp
    design=$(ensure_design)
    out="$STATE_DIR/theme-wallpaper-generated-a.png"
    [[ "$(readlink "$LINK" 2>/dev/null)" == "$out" ]] && out="${out%-a.png}-b.png"
    tmp="$out.$$.tmp"
    python3 "$SCRIPTS/wallpaper-color.py" "$design" "$1" "$2" "$tmp"
    mv "$tmp" "$out"
    echo "$out"
}

show() {  # PATH MODE
    awww img "$1" "${AWWW_FADE[@]}"
    ln -sf "$1" "$LINK"
    echo "$2" > "$MODE_FILE"
}

show_generated() {
    local bg accent
    read -r bg accent < <(jq -r '"\(.desktop // .bg) \(.accent)"' "$COLORS")
    show "$(color "$bg" "$accent")" generated
}

mkdir -p "$STATE_DIR"

case "${1:-}" in
    new)
        echo "$SRANDOM" > "$SEED_FILE"
        show_generated
        ;;
    toggle)
        if [[ "$(cat "$MODE_FILE" 2>/dev/null || echo solid)" == "solid" ]]; then
            show_generated
        elif [[ -f "$SOLID" ]]; then
            show "$SOLID" solid
        fi
        ;;
    design-path) design_path ;;
    color)       color "$2" "$3" ;;
    *)
        echo "usage: wallpaper.sh new | toggle | design-path | color BG ACCENT" >&2
        exit 2
        ;;
esac
