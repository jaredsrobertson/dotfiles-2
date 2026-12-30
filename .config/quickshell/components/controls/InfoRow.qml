import QtQuick
import "../../globals"

// Label / value line (details lists).  InfoRow { label: "Uptime"; value: t }
Item {
    id: root
    property string label: ""
    property string value: ""
    property int size: Config.textBody
    property color valueColor: Theme.fg

    width: parent ? parent.width : 0
    height: Config.controlSm

    Label {
        anchors.left: parent.left; anchors.leftMargin: Config.rowPadding; anchors.verticalCenter: parent.verticalCenter
        width: parent.width * 0.35
        text: root.label
        size: root.size
        color: Theme.fgAlpha(Config.alphaSecondary)
    }
    Label {
        anchors.right: parent.right; anchors.rightMargin: Config.rowPadding; anchors.verticalCenter: parent.verticalCenter
        width: parent.width * 0.6
        horizontalAlignment: Text.AlignRight
        text: root.value
        size: root.size
        color: root.valueColor
    }
}
