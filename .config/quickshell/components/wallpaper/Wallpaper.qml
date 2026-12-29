import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../globals"

// Generated wallpaper, still or moving: a layer between awww and the windows, not
// mapped while the wallpaper is solid. A still frame costs nothing: no redraws.
// awww keeps the design's first frame underneath, so there is always a
// wallpaper: at login, and while QuickShell restarts.
PanelWindow {
    id: root

    readonly property var monitor: Hyprland.monitors.values.find(m => screen && m.name === screen.name) || null
    // From the windows themselves: HyprlandWorkspace.hasFullscreen can stay true
    // after a quick fullscreen on/off, which would hold the animation for good.
    readonly property var windows: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.toplevels.values : []
    // Nothing to see but the gaps: a fullscreen window, or solid tiled windows
    // (tiling fills the screen). Floating windows leave the wallpaper in view.
    readonly property bool solid: Appearance.transparency === "solid"
    readonly property bool covered: windows.some(t => (t.wayland !== null && t.wayland.fullscreen)
        || (solid && t.lastIpcObject.floating === false))

    // Floating or tiled is not in Quickshell's live window data: read it again
    // when it can have changed.
    readonly property bool watching: Appearance.wallpaper === "animated" && solid
    onWatchingChanged: if (watching) Hyprland.refreshToplevels()
    Connections {
        target: Hyprland
        enabled: root.watching
        function onRawEvent(event) {
            if (event.name === "openwindow" || event.name === "changefloatingmode") Hyprland.refreshToplevels();
        }
    }

    visible: scene.shown
    color: Theme.desktop
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}                                     // clicks pass through
    WlrLayershell.namespace: "qs-wallpaper"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    WallpaperScene {
        id: scene
        anchors.fill: parent
        design: Appearance.design
        mode: Appearance.wallpaper
        running: Appearance.wallpaper === "animated" && Appearance.wallpaperHold === ""
                 && !root.covered && !SystemState.sessionLocked
        pixelRatio: root.devicePixelRatio
    }
}
