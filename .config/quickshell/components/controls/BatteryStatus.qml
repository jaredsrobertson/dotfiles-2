import QtQuick
import "../../globals"

// Battery glyph + percentage + one detail line, colored by state (charging
// green, low red).
//   BatteryStatus { detail: "On battery" }
Row {
    id: root
    property string detail: ""
    property int glyphSize: Config.iconMd

    readonly property bool low: SystemState.battPercent <= 20

    spacing: Config.gapItem

    Glyph {
        anchors.verticalCenter: parent.verticalCenter
        size: root.glyphSize
        text: SystemState.isCharging ? "󰂄" : (root.low ? "󰁻" : "󰁹")
        color: SystemState.isCharging ? Theme.green : (root.low ? Theme.red : Theme.fg)
    }
    Label {
        anchors.verticalCenter: parent.verticalCenter
        text: SystemState.battPercent + "%"
        bold: true
        color: SystemState.isCharging ? Theme.green : Theme.fg
    }
    Label {
        anchors.verticalCenter: parent.verticalCenter
        visible: text !== ""
        text: root.detail
        color: Theme.fgAlpha(Config.alphaMeta)
    }
}
