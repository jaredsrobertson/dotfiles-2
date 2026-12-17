#!/usr/bin/env bash
# =============================================================================
# reboot-windows.sh — restart straight into Windows, once
#
#   reboot-windows.sh check   exit 0 if this machine can do it (a Windows
#                             entry exists and the root helper is installed);
#                             the launcher hides its entry otherwise
#   reboot-windows.sh         set UEFI BootNext to Windows, then reboot
#
# BootNext applies to the next boot only; the boot after that is Limine again.
# The root step is /usr/lib/dotfiles/boot-windows (dotfiles-system package,
# passwordless sudo rule).
# =============================================================================
set -u

HELPER=/usr/lib/dotfiles/boot-windows

has_windows() {
    # efibootmgr lists entries without root.
    grep -q "Windows Boot Manager" <<< "$(efibootmgr 2>/dev/null)"
}

if [[ "${1:-}" == check ]]; then
    [[ -x "$HELPER" ]] && has_windows
    exit
fi

if ! sudo -n "$HELPER"; then
    notify-send -u critical -a "Power" "Reboot to Windows failed" \
        "Could not set the next boot entry. Run: dots doctor"
    exit 1
fi
systemctl reboot --no-wall
