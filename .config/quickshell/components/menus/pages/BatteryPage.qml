import QtQuick
import Quickshell
import "../../../globals"
import "../../../globals/util.js" as Util
import "../../controls"

// Battery status + details, power mode, idle profile, Gaming / Stay Awake,
// GPU MUX restart (laptops with a switchable MUX).
Column {
    id: battRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapItem

    BatteryStatus {
        glyphSize: Config.iconLg
        detail: "·  " + (SystemState.isCharging ? "Charging" : "On battery")
    }

    Column {
        width: parent.width
        InfoRow {
            visible: SystemState.battTimeRemaining !== ""
            label: SystemState.isCharging ? "Time to full" : "Time remaining"
            value: SystemState.battTimeRemaining
        }
        InfoRow {
            visible: SystemState.battPowerDraw !== ""
            label: "Power draw"
            value: SystemState.battPowerDraw
        }
        InfoRow {
            visible: SystemState.battHealthPercent >= 0
            label: "Battery health"
            value: SystemState.battHealthPercent + "%"
            valueColor: SystemState.battHealthPercent >= 80 ? Theme.fg
                      : (SystemState.battHealthPercent >= 50 ? Theme.yellow : Theme.red)
        }
        InfoRow {
            visible: SystemState.battEnergyDesign > 0
            label: "Capacity"
            value: SystemState.battEnergyFull.toFixed(1) + " / " + SystemState.battEnergyDesign.toFixed(1) + " Wh"
            valueColor: Theme.fgAlpha(Config.alphaMeta)
        }
    }

    Separator { gap: Config.gapTight }

    PowerProfileChips {}

    // Idle profile: what happens when the laptop is left alone
    Label {
        width: parent.width
        text: {
            if (Power.stayAwake || Power.gaming) return "Idle: stays awake";
            let parts = ["Idle: " + (Power.idleProfile === "home" ? "Home" : "Away")];
            if (Power.idleLock > 0) parts.push("lock at " + Util.duration(Power.idleLock));
            if (Power.idleSuspend > 0) parts.push("sleep at " + Util.duration(Power.idleSuspend));
            return parts.join("  ·  ");
        }
        size: Config.textSmall
        color: Theme.fgAlpha(Config.alphaMeta)
    }

    Grid {
        id: powerToggles
        width: parent.width
        columns: 2
        rowSpacing: Config.gapItem
        columnSpacing: Config.gapItem
        readonly property real cellW: (width - columnSpacing) / 2

        ToggleChip {
            cellWidth: powerToggles.cellW
            active: Power.gaming
            icon: "󰊴"
            label: "Gaming"
            sublabel: Power.gaming ? "Max Power · VRR · DND" : "Off"
            onClicked: Power.setGaming(!Power.gaming)
        }

        StayAwakeChip { cellWidth: powerToggles.cellW }
    }

    // GPU MUX: reboot into the other mode. Two clicks (the second within 4 s)
    // because it restarts the laptop.
    ToggleChip {
        id: gpuRestart
        visible: Power.muxSwitchable
        cellWidth: parent.width
        property bool armed: false
        readonly property string target: Power.mux === "hybrid" ? "Discrete" : "Hybrid"
        active: armed
        icon: "󰢮"
        label: "Restart in " + target
        sublabel: armed ? "Click again to restart now"
                        : (target === "Discrete" ? "NVIDIA renders + drives the display" : "Intel display, NVIDIA sleeps · better battery")
        onClicked: {
            if (armed) { armed = false; Power.restartGpu(); }
            else { armed = true; disarm.restart(); }
        }
        Timer { id: disarm; interval: 4000; onTriggered: gpuRestart.armed = false }
    }
}
