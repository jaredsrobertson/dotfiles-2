import QtQuick
import Quickshell
import "../../../globals"
import "../../controls"

// CPU / GPU / memory / disk, the busiest programs, anything that needs
// attention, and system details. SystemMonitors polls sysinfo.sh every 3 s
// while the menu is open; GPU, programs and checks only on this page.
Column {
    id: pcRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapBlock

    function high(v, warn, hot) { return v >= hot ? 2 : (v >= warn ? 1 : 0) }
    function gb(mb) { return (mb / 1024).toFixed(1) }

    // --- Needs attention: hidden while all is well ---------------------------
    Column {
        width: parent.width
        visible: SystemState.rebootNeeded || SystemState.failedUnits.length > 0
        spacing: Config.gapHair
        ListRow {
            visible: SystemState.rebootNeeded
            interactive: false
            glyph: "󱄌"; glyphColor: Theme.warn
            label: "Restart to use the new kernel"
        }
        ListRow {
            visible: SystemState.failedUnits.length > 0
            glyph: "󰀨"; glyphColor: Theme.red
            label: SystemState.failedUnits.length === 1 ? "1 service failed" : SystemState.failedUnits.length + " services failed"
            sublabel: SystemState.failedUnits.join(", ")
            onClicked: {
                ShellBus.call("closeMenu", "");
                Config.launchApp(["kitty", "-e", "bash", "-c",
                    "systemctl --failed; systemctl --user --failed; read -n1 -r -p 'Press any key'"]);
            }
        }
    }

    // --- Load ----------------------------------------------------------------
    Column {
        x: Config.rowPadding
        width: parent.width - 2 * x
        spacing: Config.gapItem

        Meter {
            glyph: "󰻠"; label: "CPU"
            extraText: SystemState.cpuTemp + "°C"
            level: pcRoot.high(SystemState.cpuTemp, 75, 90)
            valueText: SystemState.cpuUsage + "%"
            value: SystemState.cpuUsage
        }
        Meter {
            glyph: "󰢮"; label: "GPU"
            extraText: SystemState.gpuAsleep ? "" : SystemState.gpuTemp + "°C"
            level: SystemState.gpuAsleep ? 0 : pcRoot.high(SystemState.gpuTemp, 70, 85)
            valueText: SystemState.gpuAsleep ? "Asleep" : SystemState.gpuUsage + "%"
            value: SystemState.gpuAsleep ? 0 : SystemState.gpuUsage
        }
        Meter {
            visible: !SystemState.gpuAsleep && SystemState.gpuMemTotal > 0
            glyph: "󰍛"; label: "VRAM"
            valueText: pcRoot.gb(SystemState.gpuMemUsed) + " / " + pcRoot.gb(SystemState.gpuMemTotal) + " GB"
            value: SystemState.gpuMemTotal > 0 ? 100 * SystemState.gpuMemUsed / SystemState.gpuMemTotal : 0
        }
        Meter {
            glyph: "󰍛"; label: "Memory"
            valueText: pcRoot.gb(SystemState.ramUsed) + " / " + pcRoot.gb(SystemState.ramTotal) + " GB"
            value: SystemState.ramTotal > 0 ? 100 * SystemState.ramUsed / SystemState.ramTotal : 0
            level: pcRoot.high(value, 85, 95)
        }
        Meter {
            glyph: "󰋊"; label: "Disk"
            valueText: SystemState.diskUsed + " / " + SystemState.diskTotal + " GB"
            value: SystemState.diskTotal > 0 ? 100 * SystemState.diskUsed / SystemState.diskTotal : 0
            level: pcRoot.high(value, 75, 90)
        }
    }

    // --- Busiest programs (all processes of a name together) -------------------
    Column {
        width: parent.width
        visible: SystemState.topApps.length > 0
        Separator { gap: 0 }
        Item { width: 1; height: Config.gapItem }
        Repeater {
            model: SystemState.topApps
            Item {
                required property var modelData      // { name, cpu, mem }
                width: parent.width; height: Config.controlSm
                Label {
                    anchors.left: parent.left; anchors.leftMargin: Config.rowPadding
                    anchors.right: cpu.left; anchors.rightMargin: Config.gapItem
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name
                }
                Label {
                    id: cpu
                    anchors.right: mem.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.cpu + "%"
                }
                Label {
                    id: mem
                    anchors.right: parent.right; anchors.rightMargin: Config.rowPadding
                    anchors.verticalCenter: parent.verticalCenter
                    width: Config.tileHeight + Config.gapBlock
                    horizontalAlignment: Text.AlignRight
                    text: pcRoot.gb(modelData.mem) + " GB"
                    color: Theme.fgAlpha(Config.alphaSecondary)
                }
            }
        }
    }

    // --- Details -----------------------------------------------------------------
    Column {
        width: parent.width
        Separator { gap: 0 }
        Item { width: 1; height: Config.gapItem }
        InfoRow { label: "CPU"; value: SystemState.cpuModel.replace(/^\d+th Gen | \d+-Core Processor$/g, "") }
        InfoRow { label: "GPU"; value: SystemState.gpuModel; visible: value !== "" }
        InfoRow { label: "Kernel"; value: SystemState.kernel }
        InfoRow { label: "Uptime"; value: SystemState.uptime }
        InfoRow { label: "Boot"; value: SystemState.bootSpeed; visible: value !== "" }
    }
}
