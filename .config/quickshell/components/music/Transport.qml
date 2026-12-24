import QtQuick
import "../../globals"
import "../controls"

// Transport buttons of the now-playing column: shuffle, previous, play /
// pause, next, repeat.
Row {
    id: root
    spacing: Config.gapItem

    component Btn: IconButton {
        anchors.verticalCenter: parent.verticalCenter
        diameter: Config.transportButton
        hoverColor: glyphColor
        // Dot under a mode that is on
        Rectangle {
            visible: parent.lit; width: Config.gapTight; height: width; radius: height / 2; color: Theme.accent
            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: Config.gapHair
        }
    }

    Btn { glyph: "󰒝"; size: Config.iconMd; lit: Music.shuffled; onClicked: Music.shuffle() }
    Btn { glyph: "󰒮"; size: Config.iconXl; glyphColor: Theme.fg; onClicked: Music.prev() }

    Rectangle {
        width: Config.playButton; height: width; radius: height / 2
        anchors.verticalCenter: parent.verticalCenter
        color: playMa.containsMouse ? Qt.lighter(Theme.accent, 1.12) : Theme.accent
        scale: playMa.pressed ? 0.94 : 1
        Behavior on scale { Anim { duration: Config.animFast } }
        Label {
            anchors.centerIn: parent
            text: Music.playback === "playing" ? "󰏤" : "󰐊"
            color: Theme.bg; size: Config.displaySm
        }
        MouseArea { id: playMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.toggle() }
    }

    Btn { glyph: "󰒭"; size: Config.iconXl; glyphColor: Theme.fg; onClicked: Music.next() }
    Btn {
        glyph: Music.single ? "󰑘" : "󰑖"; size: Config.iconMd
        lit: Music.repeating
        onClicked: Music.repeat()
    }
}
