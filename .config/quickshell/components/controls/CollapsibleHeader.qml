import QtQuick
import "../../globals"

// Collapsible section header: label left, optional trailing text (the
// current value, like "Cloudflare") + chevron right. Click anywhere toggles.
// The PARENT owns `expanded`; pair with a Collapsible body:
//   CollapsibleHeader { label: "Networks"; expanded: x; onToggled: x = !x }
//   Collapsible { expanded: x; ... }
Item {
    id: root

    property string label: ""
    property string trailing: ""
    property bool expanded: false
    property color trailingColor: Theme.fgAlpha(Config.alphaSecondary)

    signal toggled()

    width: parent ? parent.width : 0
    height: Config.rowHeight

    Rectangle {
        anchors.fill: parent
        radius: Config.radiusControl
        color: ma.containsMouse ? Theme.hoverBg : "transparent"
        Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }

    Label {
        anchors.left: parent.left; anchors.leftMargin: Config.rowPadding
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: Theme.fg
    }

    Label {
        anchors.right: chevron.left; anchors.rightMargin: Config.gapItem
        anchors.verticalCenter: parent.verticalCenter
        visible: root.trailing !== ""
        text: root.trailing
        color: root.trailingColor
        size: Config.textSmall
    }

    Glyph {
        id: chevron
        anchors.right: parent.right; anchors.rightMargin: Config.rowPadding
        anchors.verticalCenter: parent.verticalCenter
        text: "󰅀"
        size: Config.iconSm
        color: Theme.fgAlpha(Config.alphaMuted)
        rotation: root.expanded ? 180 : 0
        Behavior on rotation { Anim {} }
    }
}
