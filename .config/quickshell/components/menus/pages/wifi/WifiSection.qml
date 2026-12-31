import QtQuick
import Quickshell
import "../../../../globals"
import "../../../../globals/util.js" as Util
import "../../../controls"

// Wi-Fi + primary connection (Net = NetworkManager via Quickshell.Networking).
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: Config.gapTight

    property bool active: true           // scan only while the page is current and shown
    property bool scanListExpanded: false

    // Reflects the PRIMARY link (ethernet wins over wifi), like the bar icon.
    readonly property bool ethUp: Net.primary === "eth" && Net.ethUp
    readonly property bool wifiUp: Net.wifiUp
    readonly property bool anyUp: ethUp || wifiUp

    function _watch(on) { Net.setScanning(on); Net.measuring = on; }
    onActiveChanged: _watch(active)
    Component.onCompleted: _watch(active)
    Component.onDestruction: _watch(false)

    // Primary connection + Wi-Fi radio. Glyphs match the bar.
    ListRow {
        interactive: false
        glyph: root.wifiUp ? "󰤨" : (root.ethUp ? "󰖟" : "󰖪")
        glyphColor: root.anyUp ? Theme.accent : Theme.red
        label: root.wifiUp ? Net.ssid : (root.ethUp ? "Ethernet" : (Net.radioOn ? "Not connected" : "Wi-Fi off"))
        sublabel: !root.anyUp ? "" : [Net.ip, "󰁅 " + Util.speed(Net.downSpeed),
                                      "󰁝 " + Util.speed(Net.upSpeed)].filter(t => t !== "").join("   ")
        ToggleSwitch {
            visible: Net.wifi !== null
            checked: Net.radioOn
            onToggled: Net.setRadio(!Net.radioOn)
        }
    }

    // Belongs to the row above: small, in line with its text.
    // Trusted = Home idle times while plugged in (idle-gate.sh). A desktop always has them.
    Item {
        visible: root.wifiUp && Power.onWifi && SystemState.hasBattery
        width: parent.width; height: Config.controlSm
        Label {
            anchors.left: parent.left; anchors.leftMargin: Config.rowTextInset
            anchors.verticalCenter: parent.verticalCenter
            text: "Trusted network"
            size: Config.textMeta
            color: Theme.fgAlpha(Config.alphaSecondary)
        }
        ToggleSwitch {
            anchors.right: parent.right; anchors.rightMargin: Config.rowPadding
            anchors.verticalCenter: parent.verticalCenter
            small: true
            checked: Power.wifiTrusted
            onToggled: Power.toggleTrust()
        }
    }

    // =========================================================================
    // Available networks (collapsible). Known / open: click connects.
    // Secured + unknown: click opens a password field (Enter or Join).
    // =========================================================================

    CollapsibleHeader {
        visible: Net.wifi !== null
        label: "Networks"
        expanded: root.scanListExpanded
        onToggled: root.scanListExpanded = !root.scanListExpanded
    }

    Collapsible {
        expanded: root.scanListExpanded && Net.wifi !== null

        ListView {
            id: netList
            SmoothScroll { flickable: netList }
            width: parent.width
            height: Math.min(contentHeight, 6 * (Config.rowHeight + 1))
            spacing: 1
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Net.available

            delegate: Column {
                id: net
                required property var modelData
                required property int index
                readonly property var n: modelData
                readonly property bool secured: Net.needsPassword(n)
                property bool showInput: false
                property bool failed: false
                width: ListView.view.width

                function join() {
                    failed = false;
                    if (showInput && pass.text !== "") n.connectWithPsk(pass.text);
                    else n.connect();
                }

                Connections {
                    target: net.n
                    function onConnectionFailed(reason) { net.failed = true; net.showInput = true; }
                }

                ListRow {
                    glyph: net.secured ? "󰌾" : "󰤨"
                    label: net.n.name + (net.n.stateChanging ? "  …" : "") + (net.failed ? "  · failed" : "")
                    labelColor: net.failed ? Theme.red : Theme.fg
                    trailing: Math.round(net.n.signalStrength * 100) + "%"
                    selected: net.showInput
                    onClicked: {
                        if (net.secured) { net.showInput = !net.showInput; if (net.showInput) pass.forceActiveFocus(); }
                        else net.join();
                    }
                }

                // Password row
                Item {
                    width: parent.width
                    height: net.showInput ? Config.rowHeight + Config.gapTight : 0
                    clip: true
                    Behavior on height { Anim {} }

                    Rectangle {
                        anchors.left: parent.left; anchors.right: joinBtn.left; anchors.rightMargin: Config.gapItem
                        anchors.bottom: parent.bottom
                        height: Config.rowHeight; radius: Config.radiusControl
                        color: Theme.cardBg
                        border.width: 1
                        border.color: pass.activeFocus ? Theme.accent : Theme.borderColor
                        TextInput {
                            id: pass
                            anchors.fill: parent; anchors.leftMargin: Config.rowPadding; anchors.rightMargin: Config.rowPadding
                            color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: Config.textBody
                            verticalAlignment: TextInput.AlignVCenter; echoMode: TextInput.Password; clip: true
                            Keys.onReturnPressed: net.join()
                            Keys.onEscapePressed: net.showInput = false
                        }
                    }
                    ActionButton {
                        id: joinBtn
                        anchors.right: parent.right; anchors.bottom: parent.bottom
                        text: "Join"
                        active: true
                        onClicked: net.join()
                    }
                }
            }
        }
    }
}
