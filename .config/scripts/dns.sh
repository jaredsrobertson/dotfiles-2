#!/usr/bin/env bash
# =============================================================================
# dns.sh — the system's DNS provider (Wi-Fi page picker, `dots dns`)
#
#   dns.sh get         current=<id>, server=<address>, and one line per choice:
#                      option=<id><TAB><label><TAB><detail>
#   dns.sh set <id>    switch; the choice is remembered, so setup leaves it alone
#
# One provider for every network. The providers and the root step are in
# /usr/lib/dotfiles/set-dns (dotfiles-system package, passwordless sudo rule).
# =============================================================================
set -u

HELPER=/usr/lib/dotfiles/set-dns
CHOICE="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/dns"

case "${1:-}" in
    get)
        if [[ -x "$HELPER" ]]; then
            exec "$HELPER" get
        fi
        echo "current=auto"
        printf 'option=auto\tAuto (network)\tsystem package missing: dots system\n'
        ;;
    set)
        if ! sudo -n "$HELPER" "${2:-}"; then
            notify-send -u critical -a "Network" "DNS not changed" \
                "Could not switch to '${2:-}'. Run: dots doctor"
            exit 1
        fi
        mkdir -p "${CHOICE%/*}"
        echo "$2" > "$CHOICE"
        ;;
    *) echo "usage: dns.sh get | set <provider>" >&2; exit 2 ;;
esac
