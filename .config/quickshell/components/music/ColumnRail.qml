import QtQuick
import "../../globals"
import "../controls"

// A collapsed column of the music panel: a thin strip, click to open it again.
Rectangle {
    id: rl
    property string icon: ""
    property string tip: ""
    property string tipSide: "right"
    signal expand()
    anchors.fill: parent
    radius: Config.radiusControl
    color: rlMa.containsMouse ? Theme.hoverBg : Theme.cardBg
    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top; anchors.topMargin: 10; spacing: 8
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: rl.icon; color: rlMa.containsMouse ? Theme.accent : Theme.fgAlpha(Config.alphaSecondary)
            font.family: Theme.fontFamily; font.pixelSize: Config.iconMd
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "󰅂"; color: Theme.fgAlpha(Config.alphaMuted)
            font.family: Theme.fontFamily; font.pixelSize: Config.textSmall
        }
    }
    MouseArea { id: rlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rl.expand() }
    Tooltip { text: rl.tip; shown: rlMa.containsMouse; side: rl.tipSide; align: "start" }
}
