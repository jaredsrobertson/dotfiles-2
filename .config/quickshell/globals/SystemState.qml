pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "util.js" as Util

// Hardware state read by the bar and the menu pages. Battery comes from UPower
// directly; the rest is written by SystemMonitors.qml.
QtObject {
    id: root

    // --- Hardware capabilities: gate `visible:` so one config fits each machine ---
    readonly property bool hasBattery: battery !== null
    property bool hasBacklight: false        // SystemMonitors (brightness.sh has)
    // Same rule as hypr/hw.lua. The chassis type is known at once; UPower's
    // devices come later, so hasBattery alone is briefly false on a laptop.
    readonly property bool isLaptop: hasBattery
        || [8, 9, 10, 11, 14, 30, 31, 32].includes(parseInt(_chassis.text()))
    readonly property FileView _chassis: FileView {
        path: "/sys/class/dmi/id/chassis_type"
        blockLoading: true
        printErrors: false
    }

    // --- Theme switch in progress (~300 ms) ---
    // Set by SystemMonitors when resolved-colors.json changes. Every color
    // Behavior is gated on it, so a theme switch snaps instead of easing.
    property bool themeSwitching: false

    // --- Brightness ---
    property int brightness: 50

    // --- Battery (UPower, live) ---
    // Level and state: the display device (UPower's summary of all batteries).
    // Health and capacity: the laptop battery itself (the summary has none).
    // Peripheral batteries (mouse, headset) are not laptop batteries.
    readonly property var battery: Util.arr(UPower.devices.values).find(d => d.isLaptopBattery) || null
    readonly property var battDevice: UPower.displayDevice
    readonly property int battState: battDevice ? battDevice.state : UPowerDeviceState.Unknown
    readonly property int battPercent: !battDevice ? 0
        : (battState === UPowerDeviceState.FullyCharged ? 100 : Math.round(battDevice.percentage * 100))
    readonly property bool isCharging: battState === UPowerDeviceState.Charging || battState === UPowerDeviceState.FullyCharged
    readonly property bool isBattLow: battPercent <= Power.batteryLow

    readonly property string battTimeRemaining: {
        if (!battDevice) return "";
        let s = isCharging ? battDevice.timeToFull : battDevice.timeToEmpty;
        return s > 0 ? Util.duration(s) : "";
    }
    readonly property string battPowerDraw: {
        let w = battDevice ? Math.abs(battDevice.changeRate) : 0;
        return w > 0.05 ? w.toFixed(1) + " W" : "";
    }
    // Share of the design capacity the battery still holds, percent; -1 = unknown.
    readonly property int battHealthPercent: {
        if (!battery || !battery.healthSupported) return -1;
        let h = battery.healthPercentage;
        return Math.round(h <= 1 ? h * 100 : h);
    }
    readonly property real battEnergyFull: battery ? battery.energyCapacity : 0           // Wh
    readonly property real battEnergyDesign: battHealthPercent > 0 ? battEnergyFull * 100 / battHealthPercent : 0

    // --- PC info (sysinfo.sh) ---
    property int cpuUsage: 0
    property int cpuTemp: 0
    property bool gpuSuspended: false  // NVIDIA runtime-suspended (Hybrid); stats not polled
    property int gpuUsage: 0
    property int gpuTemp: 0
    property int gpuMemUsed: 0    // MiB
    property int gpuMemTotal: 0   // MiB
    property int ramUsed: 0       // MiB
    property int ramTotal: 0      // MiB
    property int diskUsed: 0      // GiB
    property int diskTotal: 0     // GiB
    property var failedUnits: []    // names, system and user
    property bool rebootNeeded: false
    property string uptime: ""
    property string bootSpeed: ""   // power-on until systemd is done
    property string cpuModel: ""    // "Intel i7-13700HX"
    property string gpuModel: ""    // "RTX 4070 8GB"

    // --- Session lock (hypridle.conf reports it over IPC) ---
    property bool sessionLocked: false
    // A suspend locks the session. The clock below does not count while asleep and
    // would show the old time for up to a minute: start it again.
    onSessionLockedChanged: if (!sessionLocked) { clock.enabled = false; clock.enabled = true; }

    // --- Time and date, once a minute (default: every second) ---
    readonly property SystemClock clock: SystemClock { precision: SystemClock.Minutes }
    readonly property int todayDate: clock.date.getDate()
    readonly property int todayMonth: clock.date.getMonth() + 1
    readonly property int todayYear: clock.date.getFullYear()
}
