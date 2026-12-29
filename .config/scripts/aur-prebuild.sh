#!/usr/bin/env bash
# =============================================================================
# aur-prebuild.sh — local changes to AUR packages (paru's PreBuildCommand)
#
# paru runs this for every AUR package, in the folder of its PKGBUILD, with
# PKGBASE set. It must never fail: that would stop the whole update.
# =============================================================================

case "${PKGBASE:-}" in
    qt6ct-kde)
        # Running Qt apps wait 3 s before they take new theme colors. Make it 0.
        # If the source changes and this no longer fits, the 3 s stay.
        if [[ -f PKGBUILD ]] && ! grep -q 'setInterval(0)' PKGBUILD; then
            sed -i "/^build() {/a\\  sed -i 's/setInterval(3000)/setInterval(0)/' */src/qt6ct-qtplugin/qt6ctplatformtheme.cpp || true" PKGBUILD
        fi
        if grep -qs 'setInterval(0)' PKGBUILD; then echo ":: qt6ct-kde: live colors without the 3 s wait"
        else echo ":: qt6ct-kde: PKGBUILD changed, 3 s wait stays"; fi
        ;;
esac
exit 0
