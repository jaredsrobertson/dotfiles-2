import QtQuick
import "../../globals"
import "../controls"

// Small type label in a track or result row.  Tag { text: "Album" }
Rectangle {
    property alias text: label.text

    width: label.implicitWidth + 2 * Config.gapTight
    height: Config.iconMd
    radius: Config.radiusSmall
    color: Theme.cardBg
    border.color: Theme.borderColor; border.width: 1

    Label {
        id: label
        anchors.centerIn: parent
        size: Config.textBadge
        color: Theme.fgAlpha(Config.alphaSecondary)
    }
}
