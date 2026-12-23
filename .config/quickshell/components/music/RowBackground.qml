import QtQuick
import "../../globals"
import "../controls"

// Background of every row in the music lists: playing, keyboard cursor, hover.
Rectangle {
    property bool current: false
    property bool selected: false
    property bool hovered: false
    anchors.fill: parent
    radius: Config.radiusControl
    color: current ? Theme.activeBg : (selected || hovered) ? Theme.hoverBg : "transparent"
    border.color: selected ? Theme.accentAlpha(0.5) : "transparent"
    border.width: 1
    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
}
