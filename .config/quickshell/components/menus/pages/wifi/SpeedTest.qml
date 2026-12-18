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
    property string speedErrorMsg: ""

    function runSpeedTest() {
        if (speedTesting) return
        speedTesting = true
        speedError = false
        speedErrorMsg = ""
        speedDown = ""
        speedUp = ""
        speedPing = ""
        speedTestProcess.running = true
    }

    // Results
    Row {
        width: parent.width
        visible: root.speedDown !== "" && !root.speedTesting
        Repeater {
            model: [
                { glyph: "󰁅", color: Theme.green,  value: root.speedDown },
                { glyph: "󰁝", color: Theme.accent, value: root.speedUp }
            ]
            Row {
                required property var modelData
                width: root.width / 2; spacing: Config.gapItem
                Glyph { text: modelData.glyph; color: modelData.color; size: Config.iconSm; anchors.verticalCenter: parent.verticalCenter }
                Label { text: modelData.value + " Mbps"; bold: true; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    // Ping + retest
    Item {
        width: parent.width; height: Config.controlSm
        visible: root.speedDown !== "" && !root.speedTesting

        Label {
            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
            text: root.speedPing + " ms ping"
            size: Config.textSmall
            color: Theme.fgAlpha(Config.alphaMeta)
        }
        Label {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            text: "↻ Retest"
            size: Config.textSmall
            color: retestMa.containsMouse ? Theme.accent : Theme.fgAlpha(Config.alphaMuted)
            Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
            MouseArea {
                id: retestMa
                anchors.fill: parent; anchors.margins: -Config.gapTight
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: root.runSpeedTest()
            }
        }
    }

    // Run / testing / error
    ActionButton {
        width: parent.width
        visible: root.speedTesting || root.speedError || root.speedDown === ""
        glyph: "󰓅"
        text: root.speedTesting ? "Testing..." : (root.speedError ? root.speedErrorMsg : "Run Speed Test")
        active: root.speedTesting
        busy: root.speedTesting
        danger: root.speedError && !root.speedTesting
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
                        root.speedErrorMsg = "Test failed — try again"
                        return
                    }
                    root.speedDown = (dl * 8 / 1000000).toFixed(1)
                    root.speedUp = (ul * 8 / 1000000).toFixed(1)
                    root.speedPing = data.ping.toString()
                    root.speedError = false
                } catch (e) {
                    root.speedError = true
                    root.speedErrorMsg = "Test failed — try again"
                }
            }
        }
    }
}
