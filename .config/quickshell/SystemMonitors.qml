import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "globals"
import "globals/util.js" as Util

// What has no service to subscribe to: brightness, CPU temperature, system page
// (sysinfo.sh), battery warnings. Writes to SystemState. Audio = Sound,
// network = Net, Bluetooth = Bt, notifications = Notifs, battery = UPower
// (SystemState).
Item {
    id: root

    property bool active: false          // the system page is shown (shell.qml)

    function start() { staticInfo.running = true; }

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

    // --- Once at startup: machine facts, sensor and backlight files ---
    property string cpuTempFile: ""
    property string backlightDir: ""     // "" = no kernel backlight (ddcutil or none)

    Process {
        id: staticInfo
        command: [Config.scriptsDir + "/sysinfo.sh", "static"]
        stdout: StdioCollector {
            onStreamFinished: {
                let rest = root.assign(text, {
                    kernel: ["kernel", "str"],
                    boot_speed: ["bootSpeed", "str"], cpu_model: ["cpuModel", "str"],
                    gpu_model: ["gpuModel", "str"], backlight: ["hasBacklight", "bool"]
                });
                root.cpuTempFile = rest.cpu_temp_file || "";
                root.backlightDir = rest.backlight_dir || "";
                root.refreshBrightness();
            }
        }
    }

    // --- Brightness ---
    // Kernel backlight: the file is followed, whatever changes it (keys, idle dim).
    FileView {
        id: maxBrightness
        path: root.backlightDir !== "" ? root.backlightDir + "/max_brightness" : ""
        blockLoading: true
        printErrors: false
    }
    FileView {
        path: root.backlightDir !== "" ? root.backlightDir + "/brightness" : ""
        watchChanges: true
        printErrors: false
        // Read at once: a reload during a running one is dropped, and quick key
        // repeats would end on an old value
        onFileChanged: { reload(); waitForJob(); }
        onLoaded: {
            let pct = Math.round(100 * parseInt(text()) / parseInt(maxBrightness.text()));
            if (!isNaN(pct)) SystemState.brightness = pct;
        }
    }
    // A monitor over DDC cannot be followed: asked when the menu opens.
    function refreshBrightness() { if (SystemState.hasBacklight && backlightDir === "") brightness.running = true }
    Process {
        id: brightness
        command: [Config.scriptsDir + "/brightness.sh", "get"]
        stdout: SplitParser { onRead: line => { let v = parseInt(line); if (!isNaN(v)) SystemState.brightness = v; } }
    }

    // --- CPU temperature: for the bar's glyph color, and the system page ---
    FileView {
        id: cpuTemp
        path: root.cpuTempFile
        printErrors: false
        onLoaded: { let v = parseInt(text()); if (!isNaN(v)) SystemState.cpuTemp = Math.floor(v / 1000); }
    }
    Timer {
        interval: root.active ? 3000 : 30000
        running: root.cpuTempFile !== ""
        repeat: true
        onTriggered: cpuTemp.reload()
    }

    // --- System page, every 3 s: load, busiest programs; once: failed units, pending restart ---
    onActiveChanged: if (active) { cpuTemp.reload(); health.running = true; }
    Timer {
        interval: 3000; running: root.active; repeat: true; triggeredOnStart: true
        onTriggered: { pcInfo.running = true; apps.running = true; }
    }

    Process {
        id: pcInfo
        command: [Config.scriptsDir + "/sysinfo.sh", "poll"]
        stdout: StdioCollector {
            onStreamFinished: root.assign(text, {
                cpu_usage: ["cpuUsage", "int"],
                gpu_asleep: ["gpuAsleep", "bool"], gpu_usage: ["gpuUsage", "int"],
                gpu_temp: ["gpuTemp", "int"], gpu_mem_used: ["gpuMemUsed", "int"],
                gpu_mem_total: ["gpuMemTotal", "int"], ram_used: ["ramUsed", "int"],
                ram_total: ["ramTotal", "int"], disk_used: ["diskUsed", "int"],
                disk_total: ["diskTotal", "int"], uptime: ["uptime", "str"]
            })
        }
    }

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

    // --- Battery warnings, checked once a minute ---
    // Thresholds: Power.qml. One notification per threshold until the level recovers or the charger is plugged in.
    property int _notified: -1

    function batteryCheck() {
        if (!SystemState.hasBattery || SystemState.battState === UPowerDeviceState.Unknown) return;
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

    Connections {
        target: SystemState.clock
        function onDateChanged() { root.batteryCheck() }
    }
}
