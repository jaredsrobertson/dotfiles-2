#!/usr/bin/env bash
# =============================================================================
# dns-link.sh — DNS provider of one network connection (Wi-Fi page picker)
#
#   dns-link.sh get <device>              current=<id> plus one line per choice:
#                                         option=<id><TAB><label><TAB><detail>
#   dns-link.sh set <device> <id>         apply and reconnect
#
# Per connection, through NetworkManager. Both address families are set, and
# the router's own servers are ignored on both: with only IPv4 set, the
# router's IPv6 resolver stays on the link and answers next to the chosen one.
# "default" hands both back to DHCP / RA.
#
# The system-wide resolver (`dots dns on`) is separate from this.
# =============================================================================
set -u

# id|label|IPv4 servers|IPv6 servers
PROVIDERS='default|Auto (DHCP)||
adguard|AdGuard|94.140.14.14,94.140.15.15|2a10:50c0::ad1:ff,2a10:50c0::ad2:ff
cloudflare|Cloudflare|1.1.1.1,1.0.0.1|2606:4700:4700::1111,2606:4700:4700::1001
google|Google|8.8.8.8,8.8.4.4|2001:4860:4860::8888,2001:4860:4860::8844
quad9|Quad9|9.9.9.9,149.112.112.112|2620:fe::fe,2620:fe::9'

connection() {
    local c
    c="$(nmcli -e no -g GENERAL.CONNECTION device show "$1" 2>/dev/null)"
    [[ -n "$c" && "$c" != "--" ]] && printf '%s\n' "$c"
}

case "${1:-}" in
    get)
        conn="$(connection "${2:-}")" || exit 0
        current=default
        if [[ "$(nmcli -g ipv4.ignore-auto-dns connection show "$conn" 2>/dev/null)" == yes ]]; then
            first="$(nmcli -g ipv4.dns connection show "$conn" 2>/dev/null)"
            first="${first%%,*}"
            while IFS='|' read -r id _ v4 _; do
                [[ -n "$v4" && "${v4%%,*}" == "$first" ]] && current="$id"
            done <<< "$PROVIDERS"
        fi
        echo "current=$current"
        while IFS='|' read -r id label v4 _; do
            printf 'option=%s\t%s\t%s\n' "$id" "$label" "${v4:-from router}"
        done <<< "$PROVIDERS"
        ;;
    set)
        conn="$(connection "${2:-}")" || { echo "dns-link: no active connection on '${2:-}'" >&2; exit 1; }
        while IFS='|' read -r id _ v4 v6; do
            [[ "$id" == "${3:-}" ]] || continue
            ignore=yes; [[ -z "$v4" ]] && ignore=no
            # A connection with IPv6 switched off rejects IPv6 servers: IPv4 only then.
            nmcli connection modify "$conn" \
                    ipv4.dns "$v4" ipv4.ignore-auto-dns "$ignore" \
                    ipv6.dns "$v6" ipv6.ignore-auto-dns "$ignore" 2>/dev/null \
                || nmcli connection modify "$conn" ipv4.dns "$v4" ipv4.ignore-auto-dns "$ignore" \
                || exit 1
            nmcli connection up "$conn" >/dev/null 2>&1
            exit
        done <<< "$PROVIDERS"
        echo "dns-link: unknown provider '${3:-}'" >&2; exit 2
        ;;
    *) echo "usage: dns-link.sh get <device> | set <device> <provider>" >&2; exit 2 ;;
esac
