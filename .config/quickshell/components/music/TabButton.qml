import QtQuick
import "../../globals"
import "../controls"

// One tab of a tab row in the music panel (source tabs, Up next / Lyrics).
Rectangle {
    id: root
    property string icon: ""
    property string label: ""
    property bool selected: false
    property color iconColor: selected ? Theme.accent : Theme.fgAlpha(Config.alphaSecondary)
    property int iconSize: Config.iconSm
    signal clicked()

    height: Config.inputHeight; radius: Config.radiusControl
    color: selected ? Theme.activeBg : (ma.containsMouse ? Theme.hoverBg : Theme.cardBg)
    border.color: selected ? Theme.accent : "transparent"; border.width: 1
    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

    Row {
        anchors.centerIn: parent; spacing: Config.gapItem
        Glyph { text: root.icon; size: root.iconSize; color: root.iconColor; anchors.verticalCenter: parent.verticalCenter }
        Label {
            text: root.label; bold: root.selected
            color: root.selected ? Theme.accent : Theme.fg
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
