import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../globals"

// Animated wallpaper: a layer between awww's still wallpaper and the windows.
// Mapped only in animated mode. awww keeps the still picture, so there is
// always a wallpaper: at login, and while QuickShell restarts.
PanelWindow {
    id: root

    readonly property var monitor: Hyprland.monitors.values.find(m => screen && m.name === screen.name) || null
    readonly property bool covered: monitor !== null && monitor.activeWorkspace !== null
                                    && monitor.activeWorkspace.hasFullscreen

    visible: scene.shown
    color: Theme.desktop
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}                                     // clicks pass through
    WlrLayershell.namespace: "qs-wallpaper"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    BlobScene {
        id: scene
        anchors.fill: parent
        design: Appearance.design
        mode: Appearance.wallpaper
        running: Appearance.wallpaperHold === "" && !root.covered
        pixelRatio: root.devicePixelRatio
    }
}
