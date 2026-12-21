#!/usr/bin/env bash
# wallpaper.sh — generated wallpaper (seeded blob design in theme colors)
#
#   wallpaper.sh new                new design (SUPER+W); switches to generated
#   wallpaper.sh toggle             solid <-> generated (SUPER+SHIFT+W, menu chip)
#   wallpaper.sh path BG ACCENT     cache path for the current seed and screen
#   wallpaper.sh ensure BG ACCENT   render it on a cache miss, print the path
#
# The seed is the design; colors come from the theme. theme-switch keeps the
# seed and calls `path` + `ensure` with the new colors (prepare step), so a
# theme change redraws the same design. Renders are cached per
# seed + colors + screen size; going back to a theme is a cache hit.
set -euo pipefail

STATE_DIR="$HOME/.local/state/quickshell"
MODE_FILE="$STATE_DIR/wallpaper-mode"          # solid | generated
SEED_FILE="$STATE_DIR/wallpaper-seed"
CACHE="$STATE_DIR/wallpaper-generated"
CACHE_KEEP=24
SOLID="$STATE_DIR/theme-wallpaper-solid.png"   # written by theme-switch
LINK="$STATE_DIR/theme-wallpaper.png"          # hyprlock + awww restore
COLORS="$STATE_DIR/resolved-colors.json"
GEN="$HOME/.config/scripts/wallpaper-gen.py"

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

cache_path() {  # BG ACCENT
    echo "$CACHE/$(seed)-${1#\#}-${2#\#}-$(screen_size).png"
}

ensure() {  # BG ACCENT
    local out size tmp
    out=$(cache_path "$1" "$2")
    if [[ ! -f "$out" ]]; then
        mkdir -p "$CACHE"
        size=${out##*-}; size=${size%.png}
        tmp="$out.$$.tmp"
        python3 "$GEN" "$(seed)" "$1" "$2" "${size%x*}" "${size#*x}" "$tmp"
        mv "$tmp" "$out"
        # Drop the oldest renders (names hold no spaces)
        # shellcheck disable=SC2012
        ls -1t "$CACHE"/*.png | tail -n +$((CACHE_KEEP + 1)) | xargs -r rm -f
    fi
    echo "$out"
}

theme_colors() {  # prints: desktop accent
    jq -r '"\(.desktop // .bg) \(.accent)"' "$COLORS"
}

show() {  # PATH MODE
    awww img "$1" "${AWWW_FADE[@]}"
    ln -sf "$1" "$LINK"
    echo "$2" > "$MODE_FILE"
}

show_generated() {
    local bg accent
    read -r bg accent < <(theme_colors)
    show "$(ensure "$bg" "$accent")" generated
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
    path)   cache_path "$2" "$3" ;;
    ensure) ensure "$2" "$3" ;;
    *)
        echo "usage: wallpaper.sh new | toggle | path BG ACCENT | ensure BG ACCENT" >&2
        exit 2
        ;;
esac
