pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "util.js" as Util

// Network state from NetworkManager over D-Bus (Quickshell.Networking):
// devices, connection state, Wi-Fi networks, radio switch, connect/forget.
// Only the IPv4 address comes from `ip` (the service doesn't expose it),
// re-read when the primary device or its connection changes. Speeds are byte
// counters read from sysfs, only while `measuring` (the Wi-Fi page is shown).
//
// Primary link: connected ethernet wins, else Wi-Fi (if the machine has it).
Singleton {
    id: root

    readonly property var devices: Util.arr(Networking.devices.values)
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired) || null

    readonly property bool wifiUp: !!(wifi && wifi.connected)
    readonly property bool ethUp: !!(wired && wired.connected)
    readonly property bool online: wifiUp || ethUp
    readonly property string primary: ethUp ? "eth" : (wifi ? "wifi" : "none")
    readonly property string device: ethUp ? wired.name : (wifi ? wifi.name : "")

    // Wi-Fi
    readonly property bool radioOn: Networking.wifiEnabled
    function setRadio(on) { Networking.wifiEnabled = on }

    readonly property var networks: wifi ? Util.arr(wifi.networks.values) : []
    readonly property var active: networks.find(n => n.connected) || null
    readonly property string ssid: active ? active.name : ""
    readonly property int signal: active ? Math.round(active.signalStrength * 100) : 0

    // Other visible networks, strongest first, one row per SSID.
    readonly property var available: {
        let seen = {}, out = [];
        let sorted = networks.filter(n => !n.connected && n.name !== "")
                             .sort((a, b) => b.signalStrength - a.signalStrength);
        for (let n of sorted) { if (!seen[n.name]) { seen[n.name] = true; out.push(n); } }
        return out;
    }

    // Open (or OWE) networks connect without a password.
    function needsPassword(n) {
        return !n.known && n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe
    }

    // Scanning is on only while someone looks at the list (WifiSection).
    function setScanning(on) { if (wifi) wifi.scannerEnabled = on }

    // IPv4 of the primary device
    property string ip: ""
    onDeviceChanged: ipDebounce.restart()
    onOnlineChanged: ipDebounce.restart()
    onActiveChanged: ipDebounce.restart()
    Timer {
        id: ipDebounce
        interval: 800            // DHCP lands a moment after "connected"
        onTriggered: {
            if (!root.online || root.device === "") { root.ip = ""; return; }
            ipProc.running = true;
        }
    }
    Process {
        id: ipProc
        command: ["ip", "-4", "-o", "addr", "show", "dev", root.device]
        stdout: StdioCollector {
            onStreamFinished: { let m = text.match(/inet (\d+\.\d+\.\d+\.\d+)/); root.ip = m ? m[1] : ""; }
        }
    }
    Component.onCompleted: ipDebounce.restart()

    // Speed of the primary device, bytes per second
    property bool measuring: false
    property real downSpeed: 0
    property real upSpeed: 0
    property var _last: null             // { rx, tx, at } of the reading before

    function _counter(file) { file.reload(); file.waitForJob(); return parseFloat(file.text()); }
    function _measure() {
        let now = { rx: _counter(rxFile), tx: _counter(txFile), at: Date.now() / 1000 };
        if (isNaN(now.rx) || isNaN(now.tx)) { _last = null; return; }
        if (_last && now.at > _last.at && now.rx >= _last.rx && now.tx >= _last.tx) {
            downSpeed = (now.rx - _last.rx) / (now.at - _last.at);
            upSpeed = (now.tx - _last.tx) / (now.at - _last.at);
        }
        _last = now;
    }
    function _resetSpeed() { _last = null; downSpeed = 0; upSpeed = 0; }

    readonly property string _counters: measuring && device !== "" ? "/sys/class/net/" + device + "/statistics/" : ""
    on_CountersChanged: _resetSpeed()
    FileView { id: rxFile; path: root._counters !== "" ? root._counters + "rx_bytes" : ""; printErrors: false }
    FileView { id: txFile; path: root._counters !== "" ? root._counters + "tx_bytes" : ""; printErrors: false }
    Timer {
        interval: 2000
        running: root._counters !== ""
        repeat: true; triggeredOnStart: true
        onTriggered: root._measure()
    }
}
