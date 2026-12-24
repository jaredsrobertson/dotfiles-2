import QtQuick
import "../../globals"

// Read-only level: glyph, label and value over a thin track (CPU, GPU,
// memory, disk). `level` colors the track and the extra text: accent while
// fine, yellow / red when it is a problem.
//   Meter { glyph: "󰻠"; label: "CPU"; value: 12; valueText: "12%"; extraText: "54°C" }
Column {
    id: root

    property string glyph: ""
    property string label: ""
    property real value: 0             // 0-100
    property string valueText: ""
    property string extraText: ""      // before the value (temperature)
    property string note: ""           // under the track
    property int level: 0              // 0 fine, 1 high, 2 critical
    readonly property color tint: level === 2 ? Theme.red : level === 1 ? Theme.warn : Theme.accent

    width: parent ? parent.width : 0
    spacing: Config.gapTight

    Item {
        width: parent.width
        height: Config.controlSm

        Glyph {
            id: icon
            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
            text: root.glyph
            color: Theme.fgAlpha(Config.alphaSecondary)
        }
        Label {
            anchors.left: icon.right; anchors.leftMargin: Config.gapItem
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
        }
        Row {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            spacing: Config.gapBlock
            Label {
                visible: text !== ""
                text: root.extraText
                color: root.level > 0 ? root.tint : Theme.fgAlpha(Config.alphaSecondary)
            }
            Label { visible: text !== ""; text: root.valueText }
        }
    }

    Rectangle {
        width: parent.width; height: Config.trackHeight; radius: height / 2
        color: Theme.trackColor
        Rectangle {
            width: parent.width * Math.max(0, Math.min(root.value, 100)) / 100
            height: parent.height; radius: height / 2
            color: root.tint
            Behavior on width { Anim {} }
            Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
        }
    }

    Label {
        visible: text !== ""
        width: parent.width
        text: root.note
        size: Config.textSmall
        color: Theme.fgAlpha(Config.alphaSecondary)
    }
}
