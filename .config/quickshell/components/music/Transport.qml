import QtQuick
import "../../globals"
import "../controls"

// Transport buttons of the now-playing column: shuffle, previous, play /
// pause, next, repeat.
Row {
    id: root
    spacing: 6

    component Btn: Item {
        id: btn
        property string icon: ""
        property bool lit: false
        property int size: 20
        property bool dim: false
        signal clicked()
        width: 42; height: 42
        Rectangle {
            anchors.fill: parent; radius: height / 2
            color: ma.containsMouse ? Theme.hoverBg : "transparent"
            Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
        }
        Text {
            anchors.centerIn: parent; text: btn.icon
            color: btn.lit ? Theme.accent : (btn.dim ? Theme.fgAlpha(Config.alphaSecondary) : Theme.fg)
            font.family: Theme.fontFamily; font.pixelSize: btn.size
        }
        Rectangle {
            visible: btn.lit; width: 4; height: 4; radius: height / 2; color: Theme.accent
            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 4
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.clicked() }
    }


    Btn { icon: "󰒝"; size: 17; dim: true; lit: Music.shuffled; anchors.verticalCenter: parent.verticalCenter; onClicked: Music.shuffle() }
    Btn { icon: "󰒮"; size: 24; anchors.verticalCenter: parent.verticalCenter; onClicked: Music.prev() }

    Rectangle {
        width: 56; height: 56; radius: height / 2
        anchors.verticalCenter: parent.verticalCenter
        color: playMa.containsMouse ? Qt.lighter(Theme.accent, 1.12) : Theme.accent
        scale: playMa.pressed ? 0.94 : 1
        Behavior on scale { Anim { duration: Config.animFast } }
        Text {
            anchors.centerIn: parent
            text: Music.playback === "playing" ? "󰏤" : "󰐊"
            color: Theme.bg; font.family: Theme.fontFamily; font.pixelSize: Config.displaySm
        }
        MouseArea { id: playMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.toggle() }
    }

    Btn { icon: "󰒭"; size: 24; anchors.verticalCenter: parent.verticalCenter; onClicked: Music.next() }
    Btn {
        icon: Music.single ? "󰑘" : "󰑖"; size: 17; dim: true
        lit: Music.repeating; anchors.verticalCenter: parent.verticalCenter
        onClicked: Music.repeat()
    }
}
