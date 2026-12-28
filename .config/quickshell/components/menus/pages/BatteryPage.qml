import QtQuick
import Quickshell
import "../../../globals"
import "../../../globals/util.js" as Util
import "../../controls"

// Battery, power mode, idle times, Gaming / Stay awake / Preserve (charge limit), GPU restart (laptops
// with a switchable MUX).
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
            width: tiles.cell
            active: Power.gaming
            glyph: "󰊴"
            label: "Gaming"
            onClicked: Power.setGaming(!Power.gaming)
        }
        ToggleTile {
            width: tiles.cell
            active: Power.stayAwake
            glyph: Power.stayAwake ? "󰅶" : "󰾪"
            label: "Awake"
            onClicked: Power.stayAwake = !Power.stayAwake
        }
        ToggleTile {
            visible: Power.canPreserve
            width: tiles.cell
            active: Power.preserve
            glyph: "󱈏"
            label: "Preserve"
            onClicked: Power.setPreserve(!Power.preserve)
        }
    }

    Column {
        width: parent.width
        InfoRow {
            visible: SystemState.battPowerDraw !== ""
            label: "Power draw"
            value: SystemState.battPowerDraw
        }
        InfoRow {
            visible: SystemState.battHealthPercent >= 0
            label: "Health"
            value: SystemState.battHealthPercent + "%  ·  " + SystemState.battEnergyFull.toFixed(0)
                 + " of " + SystemState.battEnergyDesign.toFixed(0) + " Wh"
            valueColor: SystemState.battHealthPercent >= 80 ? Theme.fg
                      : (SystemState.battHealthPercent >= 50 ? Theme.warn : Theme.red)
        }
        // What happens when the laptop is left alone (Home / Away: idle-gate.sh)
        InfoRow {
            readonly property bool held: Power.stayAwake || Power.gaming
            label: held ? "Idle" : (Power.idleProfile === "home" ? "Idle, home" : "Idle, away")
            value: held ? "Stays awake"
                 : [Power.idleLock > 0 ? "lock " + Util.duration(Power.idleLock) : "",
                    Power.idleSuspend > 0 ? "sleep " + Util.duration(Power.idleSuspend) : ""]
                   .filter(t => t !== "").join(", ")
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
}
