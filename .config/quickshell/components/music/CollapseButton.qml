import QtQuick
import "../../globals"
import "../controls"

// Collapses a column of the music panel; hidden when it is the last one open.
Rectangle {
    id: cb
    property string icon: "󰅁"
    property string tip: "Collapse"
    signal clicked()
    width: 28; height: Config.inputHeight; radius: Config.radiusControl
    visible: (MusicView.colNow + MusicView.colBrowse + MusicView.colSide) > 1
    color: cbMa.containsMouse ? Theme.hoverBg : "transparent"
    Text {
        anchors.centerIn: parent; text: cb.icon
        color: cbMa.containsMouse ? Theme.accent : Theme.fgAlpha(Config.alphaMeta)
        font.family: Theme.fontFamily; font.pixelSize: Config.textBody
    }
    MouseArea { id: cbMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cb.clicked() }
    Tooltip { text: cb.tip; shown: cbMa.containsMouse; side: "below"; align: "end" }
}
