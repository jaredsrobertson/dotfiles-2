import QtQuick
import Quickshell
import "../../../globals"
import "../../controls"

// Battery, power mode, Preserve (charge limit) / Stay awake / Gaming, GPU
// restart (laptops with a switchable MUX), power draw and battery health.
Column {
    id: battRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapBlock

    Item {
        width: parent.width; height: Config.rowHeight
        Label {
            anchors.left: parent.left; anchors.leftMargin: Config.rowPadding
            anchors.verticalCenter: parent.verticalCenter
            text: SystemState.battPercent + "%"
            size: Config.displaySm
            color: SystemState.isBattLow && !SystemState.isCharging ? Theme.red : Theme.fg
        }
        Label {
            anchors.right: parent.right; anchors.rightMargin: Config.rowPadding
            anchors.verticalCenter: parent.verticalCenter
            text: SystemState.battTimeRemaining === "" ? (SystemState.isCharging ? "Charging" : "")
                : SystemState.battTimeRemaining + (SystemState.isCharging ? " to full" : " left")
            color: Theme.fgAlpha(Config.alphaSecondary)
        }
    }

    PowerProfileChips {}

    Row {
        id: tiles
        width: parent.width
        spacing: Config.gapItem
        readonly property real cell: Power.canPreserve ? (width - 2 * spacing) / 3 : (width - spacing) / 2
        ToggleTile {
            visible: Power.canPreserve
            width: tiles.cell
            active: Power.preserve
            glyph: "󱈏"
            label: "Preserve"
            onClicked: Power.setPreserve(!Power.preserve)
        }
        ToggleTile {
            width: tiles.cell
            active: Power.stayAwake
            glyph: Power.stayAwake ? "󰅶" : "󰾪"
            label: "Awake"
            onClicked: Power.stayAwake = !Power.stayAwake
        }
        ToggleTile {
            width: tiles.cell
            active: Power.gaming
            glyph: "󰊴"
            label: "Gaming"
            onClicked: Power.setGaming(!Power.gaming)
        }
    }

    // GPU MUX: reboot into the other mode. The second click within 4 s does it.
    ActionButton {
        id: gpuRestart
        property bool armed: false
        visible: Power.muxSwitchable
        width: parent.width
        glyph: "󰢮"
        danger: armed
        text: armed ? "Click again to restart now" : "Restart in " + (Power.mux === "hybrid" ? "Discrete" : "Hybrid") + " mode"
        onClicked: {
            if (armed) { armed = false; Power.restartGpu(); }
            else { armed = true; disarm.restart(); }
        }
        Timer { id: disarm; interval: 4000; onTriggered: gpuRestart.armed = false }
    }

    Column {
        width: parent.width
        InfoRow {
            visible: SystemState.battPowerDraw !== ""
            label: "Power draw"
            value: SystemState.battPowerDraw
            size: Config.textMeta; valueColor: Theme.fgAlpha(Config.alphaSecondary)
        }
        InfoRow {
            visible: SystemState.battHealthPercent >= 0
            label: "Health"
            value: SystemState.battHealthPercent + "%  ·  " + SystemState.battEnergyFull.toFixed(0)
                 + " of " + SystemState.battEnergyDesign.toFixed(0) + " Wh"
            size: Config.textMeta
            valueColor: SystemState.battHealthPercent >= 80 ? Theme.fgAlpha(Config.alphaSecondary)
                      : (SystemState.battHealthPercent >= 50 ? Theme.warn : Theme.red)
        }
    }
}
