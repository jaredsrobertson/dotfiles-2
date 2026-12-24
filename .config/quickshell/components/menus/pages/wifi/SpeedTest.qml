import QtQuick
import Quickshell
import Quickshell.Io
import "../../../../globals"
import "../../../controls"

// Cloudflare speed test (ping + 10 MB down + 2 MB up) on demand.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: Config.gapTight

    property bool speedTesting: false
    property string speedDown: ""
    property string speedUp: ""
    property string speedPing: ""
    property bool speedError: false

    function runSpeedTest() {
        if (speedTesting) return
        speedTesting = true
        speedError = false
        speedDown = ""
        speedUp = ""
        speedPing = ""
        speedTestProcess.running = true
    }

    ListRow {
        busy: root.speedTesting
        label: "Speed test"
        trailing: root.speedTesting ? "Testing…" : root.speedError ? "Failed, try again"
            : root.speedDown === "" ? "Run"
            : "󰁅 " + root.speedDown + "   󰁝 " + root.speedUp + " Mbps   " + root.speedPing + " ms"
        trailingColor: root.speedError ? Theme.red : Theme.fgAlpha(Config.alphaSecondary)
        onClicked: root.runSpeedTest()
    }

    // Speed test process
    Process {
        id: speedTestProcess
        command: [Config.scriptsDir + "/speedtest.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.speedTesting = false
                try {
                    let data = JSON.parse(text.trim())
                    let dl = data.download || 0
                    let ul = data.upload || 0
                    if (dl <= 0 && ul <= 0) {
                        root.speedError = true
                        return
                    }
                    root.speedDown = (dl * 8 / 1000000).toFixed(0)
                    root.speedUp = (ul * 8 / 1000000).toFixed(0)
                    root.speedPing = data.ping.toString()
                    root.speedError = false
                } catch (e) {
                    root.speedError = true
                }
            }
        }
    }
}
