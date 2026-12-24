import QtQuick
import "../../globals"

// Two targets in one row: the icon tile switches the thing on or off, the rest
// opens its details (Wi-Fi, Bluetooth in the control center).
//   DeviceRow { glyph: "󰤨"; on: Net.radioOn; label: Net.ssid; onToggled: ...; onOpened: ... }
Rectangle {
    id: root

    property string glyph: ""
    property bool on: false
    property string label: ""
    property string trailing: ""
    signal toggled()
    signal opened()

    width: parent ? parent.width : 0
    height: Config.tileSize
    radius: Config.radiusCard
    color: open.containsMouse ? Theme.hoverBg : "transparent"
    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

    MouseArea {
        id: open
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.opened()
    }

    Rectangle {
        id: tile
        width: Config.tileSize; height: Config.tileSize
        radius: Config.radiusCard
        color: root.on ? Theme.activeBg : (sw.containsMouse ? Theme.hoverBg : Theme.cardBg)
        Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
        Glyph {
            anchors.centerIn: parent
            text: root.glyph
            color: root.on ? Theme.accent : Theme.fgAlpha(Config.alphaSecondary)
        }
        MouseArea {
            id: sw
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggled()
        }
    }

    Label {
        anchors.left: tile.right; anchors.leftMargin: Config.gapBlock
        anchors.right: info.left; anchors.rightMargin: Config.gapItem
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
    }
    Label {
        id: info
        anchors.right: chevron.left; anchors.rightMargin: Config.gapItem
        anchors.verticalCenter: parent.verticalCenter
        text: root.trailing
        size: Config.textSmall
        color: Theme.fgAlpha(Config.alphaSecondary)
    }
    Glyph {
        id: chevron
        anchors.right: parent.right; anchors.rightMargin: Config.rowPadding
        anchors.verticalCenter: parent.verticalCenter
        text: "󰅂"
        size: Config.iconSm
        color: Theme.fgAlpha(Config.alphaMuted)
    }
}
