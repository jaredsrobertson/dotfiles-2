#!/usr/bin/env bash
# wallpaper.sh — generated wallpaper (seeded design in theme colors)
#
#   wallpaper.sh new            new design in the next style (SUPER+W); from
#                               solid: animated
#   wallpaper.sh solid | generated | animated
#                               set the mode (menu chip, SUPER+SHIFT+W)
#   wallpaper.sh design-path    design file for the current seed + screen
#   wallpaper.sh color BG ACCENT FG
#                               color the design (rendered on a miss), print
#                               the colored file; does not show it
#   wallpaper.sh solid-png BG   write the one-color picture, print its file
#
# A design (wallpaper-gen.py, under 1 s) depends only on seed + screen size and
# is cached until the generator changes. Coloring it (wallpaper-color.py) only
# swaps the PNG palette, ~10 ms, so theme-switch recolors the current design in
# its prepare step and cross-fades it in with the rest of the switch.
#
# generated = still, animated = moving. Both are drawn by QuickShell's layer
# above awww (components/wallpaper), which follows MODE_FILE and DESIGN; awww
# holds the design's first frame under it, for login and QuickShell restarts.
set -euo pipefail

STATE_DIR="$HOME/.local/state/quickshell"
MODE_FILE="$STATE_DIR/wallpaper-mode"          # solid | generated | animated
SEED_FILE="$STATE_DIR/wallpaper-seed"
CACHE="$STATE_DIR/wallpaper-designs"
CACHE_KEEP=12
DESIGN="$STATE_DIR/wallpaper-design.json"      # current design's numbers (QuickShell)
SOLID="$STATE_DIR/theme-wallpaper-solid.png"
LINK="$STATE_DIR/theme-wallpaper.png"          # hyprlock + awww restore
COLORS="$STATE_DIR/resolved-colors.json"
SCRIPTS="$HOME/.config/scripts"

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
    local out size tmp old
    out=$(design_path)
    # Missing, or drawn by an older version of the generator
    if [[ ! -f "$out" || ! -f "${out%.png}.json" ||
          -n "$(find "$SCRIPTS/wallpaper" "$SCRIPTS/wallpaper-gen.py" -name '*.py' -newer "$out" -print -quit)" ]]; then
        mkdir -p "$CACHE"
        size=${out##*-}; size=${size%.png}
        tmp="$out.$$.tmp"
        python3 "$SCRIPTS/wallpaper-gen.py" "$(seed)" "${size%x*}" "${size#*x}" "$tmp" "$tmp.json"
        mv "$tmp.json" "${out%.png}.json"
        mv "$tmp" "$out"
        # Drop the oldest designs (names hold no spaces)
        # shellcheck disable=SC2012
        ls -1t "$CACHE"/*.png | tail -n +$((CACHE_KEEP + 1)) | while read -r old; do
            rm -f "$old" "${old%.png}.json"
        done
    fi
    echo "$out"
}

# Two output slots, used in turn: the file on screen (and behind hyprlock's
# link) is never rewritten while in use.
color() {  # BG ACCENT FG
    local design out tmp
    design=$(ensure_design)
    out="$STATE_DIR/theme-wallpaper-generated-a.png"
    [[ "$(readlink "$LINK" 2>/dev/null)" == "$out" ]] && out="${out%-a.png}-b.png"
    tmp="$out.$$.tmp"
    python3 "$SCRIPTS/wallpaper-color.py" "$design" "$1" "$2" "$3" "$tmp"
    mv "$tmp" "$out"
    # Only when it changed: QuickShell starts the animation over on a new one
    if ! cmp -s "${design%.png}.json" "$DESIGN"; then
        cp "${design%.png}.json" "$DESIGN.tmp"
        mv "$DESIGN.tmp" "$DESIGN"
    fi
    echo "$out"
}

# Drawn when needed: the theme may have changed since the last time.
solid_png() {  # BG
    python3 "$SCRIPTS/wallpaper-color.py" --solid "$1" "$SOLID.tmp"
    mv "$SOLID.tmp" "$SOLID"
    echo "$SOLID"
}

theme_colors() { jq -r '"\(.desktop // .bg) \(.accent) \(.fg)"' "$COLORS"; }

mode() { cat "$MODE_FILE" 2>/dev/null || echo solid; }

# Renamed into place: QuickShell must never read it half written
save_mode() {
    echo "$1" > "$MODE_FILE.tmp"
    mv "$MODE_FILE.tmp" "$MODE_FILE"
}

# Mode first: QuickShell's layer covers awww before the picture under it changes
show() {  # PATH MODE
    save_mode "$2"
    ln -sf "$1" "$LINK"
    awww img "$1" --transition-type none       # QuickShell, above, does the fading
}

show_generated() {  # MODE
    local bg accent fg
    read -r bg accent fg < <(theme_colors)
    show "$(color "$bg" "$accent" "$fg")" "$1"
}

set_mode() {  # MODE
    case "$1" in
        solid)
            local bg
            read -r bg _ < <(theme_colors)
            show "$(solid_png "$bg")" solid
            ;;
        *)
            # Still <-> animated: the picture is already up
            if [[ "$(mode)" != solid && -f "$DESIGN" && "$(readlink "$LINK")" == *-generated-?.png ]]; then
                save_mode "$1"
            else
                show_generated "$1"
            fi
            ;;
    esac
}

# Quick key presses: one change after the other
lock() { exec 9> "${XDG_RUNTIME_DIR:-/tmp}/wallpaper.lock"; flock 9; }

mkdir -p "$STATE_DIR"

case "${1:-}" in
    new)
        lock
        echo "$(($(seed) + 1))" > "$SEED_FILE"     # next seed = next style
        if [[ "$(mode)" == generated ]]; then show_generated generated; else show_generated animated; fi
        ;;
    solid|generated|animated) lock; set_mode "$1" ;;
    design-path) design_path ;;
    color)       color "$2" "$3" "$4" ;;
    solid-png)   solid_png "$2" ;;
    *)
        echo "usage: wallpaper.sh new | solid | generated | animated | design-path | color BG ACCENT FG | solid-png BG" >&2
        exit 2
        ;;
esac
