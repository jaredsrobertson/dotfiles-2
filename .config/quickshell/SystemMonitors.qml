import QtQuick
import Quickshell
import Quickshell.Io
import "globals"
import "globals/util.js" as Util

// Polling for what has no service to subscribe to: brightness,
// PC info + net speed (sysinfo.sh), CPU temperature, battery warnings and the
// calendar date. Writes to SystemState. Audio = Sound, network = Net,
// Bluetooth = Bt, notifications = Notifs, battery = UPower (SystemState).
Item {
    id: root

    // Set by shell.qml. The full sysinfo poll runs only while the menu is
    // open; the GPU part (nvidia-smi) and the program list only on the system page.
    property bool menuActive: false
    property bool gpuActive: false
    onMenuActiveChanged: if (menuActive) pcInfo.running = true
    onGpuActiveChanged: if (gpuActive) { pcInfo.running = true; apps.running = true; health.running = true; }

    function start() {
        staticInfo.running = true;
        refreshAll();
    }

    function refreshBrightness()   { brightness.running = true }
    function refreshPcInfo()       { pcInfo.running = true }
    function refreshAll() { refreshBrightness(); refreshPcInfo(); }

    // key=value lines -> SystemState properties. `map`: key -> [property, type]
    function assign(text, map) {
        let rest = {};
        for (let line of text.split("\n")) {
            let p = Util.kv(line);
            if (!p) continue;
            let m = map[p[0]];
            if (!m) { rest[p[0]] = p[1]; continue; }
            SystemState[m[0]] = m[1] === "int" ? (parseInt(p[1]) || 0)
                              : m[1] === "bool" ? p[1] === "1" : p[1];
        }
        return rest;
    }

    // --- Once at startup: machine facts + backlight capability ---
    Process {
        id: staticInfo
        command: [Config.scriptsDir + "/sysinfo.sh", "static"]
        stdout: StdioCollector {
            onStreamFinished: root.assign(text, {
                kernel: ["kernel", "str"],
                boot_speed: ["bootSpeed", "str"], cpu_model: ["cpuModel", "str"],
                gpu_model: ["gpuModel", "str"], backlight: ["hasBacklight", "bool"]
            })
        }
    }

    // --- Brightness (brightness.sh picks the backend) ---
    Process {
        id: brightness
        command: [Config.scriptsDir + "/brightness.sh", "get"]
        stdout: SplitParser { onRead: line => { let v = parseInt(line); if (!isNaN(v)) SystemState.brightness = v; } }
    }
    // Follows changes made elsewhere (keys, idle dim): one line per change.
    Process {
        running: SystemState.hasBacklight
        command: [Config.scriptsDir + "/brightness.sh", "watch"]
        stdout: SplitParser { onRead: line => brightness.running = true }
    }

    // --- PC info + net counters (3 s while the menu is open) ---
    property real _rx: -1
    property real _tx: -1
    property real _netTime: 0

    function resetNet() {
        _rx = -1; _tx = -1; _netTime = 0;
        SystemState.netDownSpeed = 0; SystemState.netUpSpeed = 0;
    }
    Connections { target: Net; function onDeviceChanged() { root.resetNet() } }

    // Speed = counter delta between two polls.
    function netSample(rx, tx) {
        if (isNaN(rx) || isNaN(tx)) return;
        let now = Date.now() / 1000, dt = now - _netTime;
        if (_rx >= 0 && dt > 0 && rx >= _rx && tx >= _tx) {
            SystemState.netDownSpeed = (rx - _rx) / dt;
            SystemState.netUpSpeed = (tx - _tx) / dt;
        }
        _rx = rx; _tx = tx; _netTime = now;
    }

    Process {
        id: pcInfo
        command: [Config.scriptsDir + "/sysinfo.sh", "poll", Net.device].concat(root.gpuActive ? ["gpu"] : [])
        stdout: StdioCollector {
            onStreamFinished: {
                let rest = root.assign(text, {
                    cpu_usage: ["cpuUsage", "int"], cpu_temp: ["cpuTemp", "int"],
                    gpu_asleep: ["gpuAsleep", "bool"], gpu_usage: ["gpuUsage", "int"],
                    gpu_temp: ["gpuTemp", "int"], gpu_mem_used: ["gpuMemUsed", "int"],
                    gpu_mem_total: ["gpuMemTotal", "int"], ram_used: ["ramUsed", "int"],
                    ram_total: ["ramTotal", "int"], disk_used: ["diskUsed", "int"],
                    disk_total: ["diskTotal", "int"], uptime: ["uptime", "str"]
                });
                root.netSample(parseFloat(rest.net_rx_bytes), parseFloat(rest.net_tx_bytes));
            }
        }
    }

    // --- System page: busiest programs, failed units, pending restart ---
    Process {
        id: apps
        command: [Config.scriptsDir + "/sysinfo.sh", "apps"]
        stdout: StdioCollector {
            onStreamFinished: SystemState.topApps = text.split("\n").filter(l => l !== "").map(l => {
                let f = l.split("\t");
                return { name: f[0], cpu: parseInt(f[1]) || 0, mem: parseInt(f[2]) || 0 };
            })
        }
    }
    Timer { interval: 3000; running: root.gpuActive; repeat: true; onTriggered: apps.running = true }

    Process {
        id: health
        command: [Config.scriptsDir + "/sysinfo.sh", "health"]
        stdout: StdioCollector {
            onStreamFinished: {
                let failed = [], reboot = false;
                for (let line of text.split("\n")) {
                    let p = Util.kv(line);
                    if (!p) continue;
                    if (p[0] === "failed") failed.push(p[1]);
                    else if (p[0] === "reboot") reboot = p[1] === "1";
                }
                SystemState.failedUnits = failed;
                SystemState.rebootNeeded = reboot;
            }
        }
    }

    Timer { interval: 3000; running: root.menuActive; repeat: true; onTriggered: pcInfo.running = true }

    // CPU temperature alone (one sysfs read) keeps the bar glyph color current
    // while the menu is closed.
    Process {
        id: cpuTemp
        command: [Config.scriptsDir + "/cpu-temp.sh"]
        stdout: SplitParser { onRead: line => { let v = parseInt(line); if (!isNaN(v)) SystemState.cpuTemp = v; } }
    }
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: cpuTemp.running = true }

    // --- Every minute: battery warnings, calendar date ---
    // Thresholds: Power.qml. One notification per threshold until the level recovers or the charger is plugged in.
    property int _notified: -1

    function batteryCheck() {
        if (!SystemState.hasBattery) return;
        let level = SystemState.battPercent, warn = Power.batteryLow, crit = Power.batteryCritical;
        if (SystemState.isCharging || level > warn) { _notified = -1; return; }
        if (level <= 0) return;
        let critical = level <= crit, mark = critical ? crit : warn;
        if (_notified === mark) return;
        _notified = mark;
        Quickshell.execDetached(["notify-send", "--app-name=Battery"]
            .concat(critical ? ["--urgency=critical"] : [])
            .concat([critical ? "Battery Critical" : "Battery Low", level + "% remaining (" + Power.mode + ")"]));
    }

    Timer {
        interval: 60000; running: true; repeat: true
        onTriggered: {
            root.batteryCheck();
            let now = new Date();
            if (now.getDate() !== SystemState.todayDate || now.getMonth() + 1 !== SystemState.todayMonth)
                SystemState.refreshToday();
        }
    }
}
