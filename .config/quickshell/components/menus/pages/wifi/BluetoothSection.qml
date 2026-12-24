import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../../../../globals"
import "../../../controls"

// Bluetooth (Bt = BlueZ via Quickshell.Bluetooth): power, connected devices
// with battery, paired devices (click = connect), discovery (click = pair,
// then trust + connect). Pairing has no PIN/confirmation agent: works for
// "just works" devices (mice, headsets, controllers); a device that asks for
// a PIN needs `bluetoothctl` once.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: Config.gapTight

    property bool active: true           // page current + shown; discovery stops otherwise
    property bool devicesExpanded: false
    property bool showNameless: false    // reveal address-only (unnamed) discovered devices

    readonly property var discovered: Bt.discovered.filter(d => root.showNameless || !Bt.nameless(d))

    onActiveChanged: if (!active) { scanStop.stop(); Bt.setScanning(false); }
    Component.onDestruction: Bt.setScanning(false)

    // Discovery runs for 15 s per click.
    Timer { id: scanStop; interval: 15000; onTriggered: Bt.setScanning(false) }

    // Power (parallel to the Wi-Fi row)
    ListRow {
        visible: Bt.available
        interactive: false
        glyph: Bt.powered ? "󰂯" : "󰂲"
        glyphColor: Bt.powered ? Theme.accent : Theme.fgAlpha(Config.alphaMuted)
        label: "Bluetooth"
        ToggleSwitch { checked: Bt.powered; onToggled: Bt.setPowered(!Bt.powered) }
    }

    // Connected devices — always visible
    Repeater {
        model: Bt.powered ? Bt.connected : []

        ListRow {
            id: conn
            required property var modelData
            readonly property int batt: Bt.battery(modelData)
            glyph: Bt.glyph(modelData)
            label: Bt.label(modelData)
            trailing: batt >= 0 ? batt + "%" : ""
            trailingColor: batt >= 0 && batt <= 20 ? Theme.red : Theme.fgAlpha(Config.alphaSecondary)
            interactive: false

            Glyph {
                visible: conn.hovered || disMa.containsMouse
                text: "󰂲"
                size: Config.iconSm
                color: disMa.containsMouse ? Theme.red : Theme.fgAlpha(Config.alphaMuted)
                MouseArea {
                    id: disMa
                    anchors.fill: parent; anchors.margins: -Config.gapTight
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: conn.modelData.disconnect()
                }
            }
        }
    }

    // Devices (collapsible) — paired + discovered + scan, like "Networks"
    CollapsibleHeader {
        visible: Bt.powered
        label: "Other devices"
        expanded: root.devicesExpanded
        onToggled: root.devicesExpanded = !root.devicesExpanded
    }

    Collapsible {
        expanded: Bt.powered && root.devicesExpanded
        spacing: Config.gapHair

        // Paired (not connected): click connects
        Repeater {
            model: Bt.paired
            ListRow {
                required property var modelData
                busy: modelData.state === BluetoothDeviceState.Connecting
                glyph: Bt.glyph(modelData)
                label: Bt.label(modelData) + (busy ? "  …" : "")
                labelColor: Theme.fgAlpha(Config.alphaSecondary)
                onClicked: if (!busy) modelData.connect()
            }
        }

        Label {
            visible: Bt.scanning || root.discovered.length > 0
            text: "Discovered"
            size: Config.textSmall
            color: Theme.fgAlpha(Config.alphaSecondary)
            leftPadding: Config.rowPadding
            topPadding: Config.gapTight
            bottomPadding: Config.gapTight
        }

        // Discovered (unpaired) — capped height. Click = pair, trust, connect.
        ListView {
            id: discoveredList
            SmoothScroll { flickable: discoveredList }
            width: parent.width
            height: Math.min(contentHeight, 5 * (Config.rowHeight + 1))
            visible: count > 0
            model: root.discovered
            spacing: 1
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            delegate: ListRow {
                id: disc
                required property var modelData
                property bool failed: false
                width: ListView.view.width
                busy: modelData.pairing
                glyph: Bt.glyph(modelData)
                label: Bt.label(modelData)
                trailing: busy ? "Pairing…" : (failed ? "Failed" : "Pair")
                trailingColor: failed ? Theme.red : Theme.fgAlpha(Config.alphaMuted)
                onClicked: {
                    if (busy) return;
                    failed = false;
                    modelData.pair();
                }

                // Paired -> trust (auto-reconnect) + connect
                Connections {
                    target: disc.modelData
                    function onPairedChanged() {
                        if (!disc.modelData.paired) return;
                        disc.modelData.trusted = true;
                        disc.modelData.connect();
                    }
                    function onPairingChanged() {
                        if (!disc.modelData.pairing && !disc.modelData.paired) disc.failed = true;
                    }
                }
            }
        }

        Row {
            spacing: Config.menuPadding
            leftPadding: Config.rowPadding
            topPadding: Config.gapItem
            bottomPadding: Config.gapItem

            TextLink {
                text: Bt.scanning ? "Scanning…" : "Scan"
                onClicked: { Bt.setScanning(true); scanStop.restart(); }
            }
            TextLink {
                text: root.showNameless ? "Hide unnamed" : "Show unnamed"
                onClicked: root.showNameless = !root.showNameless
            }
        }
    }
}
