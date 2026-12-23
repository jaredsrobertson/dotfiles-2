pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "util.js" as Util

// Power modes, Gaming, Stay awake, GPU restart — front end to
// scripts/power-mode.sh (owns the state and the root steps) and
// scripts/idle-gate.sh (idle profile).
//
//   Power.setMode("low" | "balanced" | "max")
//   Power.setGaming(true | false)
//   Power.stayAwake = true          (IdleInhibitor in Bar.qml)
//   Power.restartGpu()              reboot into the other MUX mode
//   Power.toggleTrust()             trust / untrust the current Wi-Fi (Home idle)
//
// Unplug rule: Stay awake off; Gaming off; Max Power -> Balanced.
// Plug-in rule: Low Power -> Balanced.
Singleton {
    id: root

    property string mode: "balanced"     // low | balanced | max
    // Battery percent for the warning and the critical alert, and for red in the
    // bar and menu: earlier in the modes that drain faster.
    readonly property int batteryLow: ({ max: 35, balanced: 25 })[mode] || 20
    readonly property int batteryCritical: ({ max: 20, balanced: 15 })[mode] || 10
    property bool gaming: false
    property bool stayAwake: false       // session only, not persisted
    property string mux: ""              // hybrid | discrete
    property bool muxSwitchable: false   // LenovoLegionLinux loaded
    property bool busy: false

    // Idle profile (scripts/idle-gate.sh): "home" = AC + trusted Wi-Fi
    property string idleProfile: "away"
    property bool wifiTrusted: false
    property bool onWifi: false
    // Idle times of the current profile, seconds (from hypridle.conf); 0 = unknown
    property int idleLock: 0
    property int idleSuspend: 0

    readonly property string script: Config.scriptsDir + "/power-mode.sh"

    function setMode(m) {
        if (busy || (m === mode && !gaming)) return;
        mode = m; gaming = false;            // optimistic; status re-read after
        run([script, m]);
    }

    function setGaming(on) {
        if (busy || on === gaming) return;
        gaming = on;
        if (on) mode = "max";
        run([script, on ? "gaming-on" : "gaming-off"]);
    }

    function restartGpu() {
        if (!muxSwitchable) return;
        run([script, "mux", mux === "hybrid" ? "discrete" : "hybrid"]);
    }

    function toggleTrust() {
        if (!onWifi) return;
        wifiTrusted = !wifiTrusted;
        trustProc.running = true;
    }

    function refresh() { readStatus.running = true; readIdle.running = true; }

    function run(cmd) {
        busy = true;
        runner.command = cmd;
        runner.running = true;
    }

    Process {
        id: runner
        onExited: { root.busy = false; root.refresh(); }
    }

    Process {
        id: readStatus
        command: [root.script, "status"]
        stdout: SplitParser {
            onRead: line => {
                let p = Util.kv(line);
                if (!p) return;
                let k = p[0], v = p[1];
                if (k === "mode") root.mode = v;
                else if (k === "gaming") root.gaming = v === "1";
                else if (k === "mux") root.mux = v;
                else if (k === "mux_switchable") root.muxSwitchable = v === "1";
            }
        }
    }

    Process {
        id: readIdle
        command: [Config.scriptsDir + "/idle-gate.sh", "status"]
        stdout: SplitParser {
            onRead: line => {
                let p = Util.kv(line);
                if (!p) return;
                let k = p[0], v = p[1];
                if (k === "profile") root.idleProfile = v;
                else if (k === "trusted") root.wifiTrusted = v === "1";
                else if (k === "wifi") root.onWifi = v === "1";
                else if (k === "lock") root.idleLock = parseInt(v) || 0;
                else if (k === "suspend") root.idleSuspend = parseInt(v) || 0;
            }
        }
    }

    Process {
        id: trustProc
        command: [Config.scriptsDir + "/idle-gate.sh", "trust"]
        onExited: readIdle.running = true
    }

    Connections {
        target: UPower
        function onOnBatteryChanged() {
            if (UPower.onBattery) {
                root.stayAwake = false;
                if (root.gaming || root.mode === "max") {
                    root.gaming = false;
                    root.run([root.script, "unplugged"]);
                }
            } else if (root.mode === "low") {
                root.setMode("balanced");
            }
            readIdle.running = true;
        }
    }

    // Network changes move Home <-> Away.
    Connections {
        target: Net
        function onSsidChanged() { readIdle.running = true }
        function onWifiUpChanged() { readIdle.running = true }
    }

    Component.onCompleted: refresh()
}
