import QtQuick
import "../../globals"

// Quiet text button.  TextLink { text: "Clear"; onClicked: clear() }
Label {
    id: root
    signal clicked()
    size: Config.textSmall
    color: ma.containsMouse ? Theme.fg : Theme.fgAlpha(Config.alphaSecondary)
    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
    MouseArea {
        id: ma
        anchors.fill: parent; anchors.margins: -Config.gapItem
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
