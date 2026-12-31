import QtQuick
import Quickshell.Io
import "../../../globals"
import "../../controls"

// Sound (desktop): volume, outputs, microphone, battery of a USB headset.
Column {
    id: soundRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapBlock

    property bool pageActive: false

    // From headsetcontrol (AUR, optional): the receiver tells the system nothing
    // about the battery. No tool, no headset, or switched off (0%): no row.
    property string headset: ""
    property int headsetBattery: 0

    function readHeadset(json) {
        let found = null;
        try { found = (JSON.parse(json).devices || []).find(d => d.battery && d.battery.level > 0); }
        catch (e) {}                                        // no output: not installed
        headset = found ? (found.product || found.device).trim() : "";
        headsetBattery = found ? found.battery.level : 0;
    }

    Timer {
        interval: 60000
        running: soundRoot.pageActive
        repeat: true
        triggeredOnStart: true
        onTriggered: headsetProc.running = true
    }
    Process {
        id: headsetProc
        command: ["sh", "-c", "command -v headsetcontrol >/dev/null && exec headsetcontrol -b -o json 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: soundRoot.readHeadset(text) }
    }

    VolumeControl {}

    OutputList { visible: Sound.sinks.length > 1 }

    Column {
        width: parent.width
        MicrophoneRow {}
        ListRow {
            visible: soundRoot.headset !== ""
            interactive: false
            glyph: "󰋎"
            label: soundRoot.headset
            trailing: soundRoot.headsetBattery + "%"
            trailingColor: soundRoot.headsetBattery <= 20 ? Theme.red : Theme.fgAlpha(Config.alphaSecondary)
        }
    }
}
