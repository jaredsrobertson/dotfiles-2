import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../globals"

// Blob wallpaper, still or moving: a layer between awww and the windows, not
// mapped while the wallpaper is solid. A still frame costs nothing: no redraws.
// awww keeps the design's first frame underneath, so there is always a
// wallpaper: at login, and while QuickShell restarts.
PanelWindow {
    id: root

    readonly property var monitor: Hyprland.monitors.values.find(m => screen && m.name === screen.name) || null
    // From the windows themselves: HyprlandWorkspace.hasFullscreen can stay true
    // after a quick fullscreen on/off, which would hold the animation for good.
    readonly property bool covered: monitor !== null && monitor.activeWorkspace !== null
        && monitor.activeWorkspace.toplevels.values.some(t => t.wayland !== null && t.wayland.fullscreen)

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
        running: Appearance.wallpaper === "animated" && Appearance.wallpaperHold === ""
                 && !root.covered
        pixelRatio: root.devicePixelRatio
    }
}
