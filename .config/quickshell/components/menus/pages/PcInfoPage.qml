import QtQuick
import Quickshell
import "../../../globals"
import "../../controls"

// CPU / GPU / memory / disk, anything that needs attention, boot time and uptime.
// SystemMonitors polls sysinfo.sh every 3 s while this page is shown.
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
            glyph: "󰻠"; label: SystemState.cpuModel || "CPU"
            extraText: SystemState.cpuTemp + "°C"
            level: pcRoot.high(SystemState.cpuTemp, 75, 90)
            valueText: SystemState.cpuUsage + "%"
            value: SystemState.cpuUsage
        }
        Meter {
            glyph: "󰢮"; label: SystemState.gpuModel || "GPU"
            extraText: SystemState.gpuSuspended ? "" : SystemState.gpuTemp + "°C"
            level: SystemState.gpuSuspended ? 0 : pcRoot.high(SystemState.gpuTemp, 70, 85)
            valueText: SystemState.gpuSuspended ? "Suspended" : SystemState.gpuUsage + "%"
            value: SystemState.gpuSuspended ? 0 : SystemState.gpuUsage
        }
        Meter {
            visible: !SystemState.gpuSuspended && SystemState.gpuMemTotal > 0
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

    // --- Details -----------------------------------------------------------------
    Column {
        width: parent.width
        Separator { gap: 0 }
        Item { width: 1; height: Config.gapItem }
        InfoRow {
            visible: value !== ""
            label: "Boot"; value: SystemState.bootSpeed
            size: Config.textMeta; valueColor: Theme.fgAlpha(Config.alphaSecondary)
        }
        InfoRow {
            label: "Uptime"; value: SystemState.uptime
            size: Config.textMeta; valueColor: Theme.fgAlpha(Config.alphaSecondary)
        }
    }
}
