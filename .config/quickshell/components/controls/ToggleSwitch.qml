import QtQuick
import "../../globals"

// On/off switch. small: for a setting that belongs to the row above.
//   ToggleSwitch { checked: Bt.powered; onToggled: Bt.setPowered(!Bt.powered) }
Rectangle {
    id: root
    property bool checked: false
    property bool small: false
    signal toggled()

    width: small ? Config.switchWidthSm : Config.switchWidth
    height: small ? Config.switchHeightSm : Config.switchHeight
    radius: height / 2
    color: checked ? Theme.accent : Theme.trackColor
    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

    Rectangle {
        readonly property int inset: 2
        width: parent.height - 2 * inset; height: width; radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? root.width - width - inset : inset
        color: root.checked ? Theme.bg : Theme.fgAlpha(Config.alphaSecondary)
        Behavior on x { Anim { duration: Config.animFast } }
    }

    MouseArea { anchors.fill: parent; anchors.margins: root.small ? -Config.gapTight : 0; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
}
