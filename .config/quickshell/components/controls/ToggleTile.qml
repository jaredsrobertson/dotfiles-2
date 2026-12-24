import QtQuick
import "../../globals"

// Quick toggle: glyph over a one-word label; tinted while on. The label may
// name the current mode instead ("Blur").
//   ToggleTile { width: cell; active: on; glyph: "󰅶"; label: "Awake"; onClicked: toggle() }
Rectangle {
    id: root

    property bool active: false
    property string glyph: ""
    property string label: ""
    signal clicked()

    height: Config.tileHeight
    radius: Config.radiusCard
    color: active ? Theme.activeBg : (ma.containsMouse ? Theme.hoverBg : Theme.cardBg)
    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

    Column {
        anchors.centerIn: parent
        width: parent.width - Config.gapItem
        spacing: Config.gapTight

        Glyph {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.glyph
            color: root.active ? Theme.accent : Theme.fg
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.label
            size: Config.textMeta
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
