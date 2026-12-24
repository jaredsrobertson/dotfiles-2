import QtQuick
import Quickshell
import "../../globals"

// The music player as a normal window: tile it, float it, move it to any
// workspace. Hyprland rule "music-window" (rules.lua) floats it at the overlay size.
// The window button in the player, or closing the window, ends it.
FloatingWindow {
    id: root
    title: "Music - Quickshell"
    implicitWidth: Config.overlayMaxWidth * Config.overlayFraction
    implicitHeight: Config.overlayMaxHeight * Config.overlayFraction
    minimumSize: Qt.size(420, 520)
    color: Theme.panelBg

    onClosed: ShellBus.call("musicWindowClosed", "")

    MusicPlayer {
        anchors.fill: parent
        active: root.visible
        detached: true
        onAttachRequested: ShellBus.call("attachMusic", "")
    }
}
