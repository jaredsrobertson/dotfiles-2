pragma Singleton
import QtQuick
import Quickshell.Services.UPower
import "util.js" as Util

// Hardware state read by the bar and the menu pages. Battery comes from UPower
// directly; the rest is written by SystemMonitors.qml.
QtObject {
    id: root

    // --- Hardware capabilities: gate `visible:` so one config fits each machine ---
    readonly property bool hasBattery: battery !== null
    property bool hasBacklight: false        // SystemMonitors (brightness.sh has)

    // --- Theme switch in progress (~300 ms) ---
    // Set by SystemMonitors when resolved-colors.json changes. Every color
    // Behavior is gated on it, so a theme switch snaps instead of easing.
    property bool themeSwitching: false

    // --- Brightness ---
    property int brightness: 50

    // --- Network speed of the primary link (Net.device, via sysinfo.sh) ---
    property real netDownSpeed: 0     // bytes/sec (calculated from delta)
    property real netUpSpeed: 0       // bytes/sec (calculated from delta)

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
    readonly property bool isBattLow: battPercent <= 30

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

    // --- Power Profile ---
    property string powerProfile: "balanced"

    // --- PC info (sysinfo.sh) ---
    property int cpuUsage: 0
    property int cpuTemp: 0
    property bool gpuAsleep: false  // NVIDIA runtime-suspended (Hybrid); stats not polled
    property int gpuUsage: 0
    property int gpuTemp: 0
    property int gpuMemUsed: 0    // MiB
    property int gpuMemTotal: 0   // MiB
    property int ramUsed: 0       // MiB
    property int ramTotal: 0      // MiB
    property int diskUsed: 0      // GiB
    property int diskTotal: 0     // GiB
    property string uptime: ""
    property string kernel: ""
    property string hostname: ""
    property string bootSpeed: ""
    property string cpuModel: ""
    property string gpuModel: ""

    // --- Calendar (live date tracking) ---
    property int todayDate: new Date().getDate()
    property int todayMonth: new Date().getMonth() + 1
    property int todayYear: new Date().getFullYear()

    function refreshToday() {
        let now = new Date();
        todayDate = now.getDate();
        todayMonth = now.getMonth() + 1;
        todayYear = now.getFullYear();
    }

    // --- Media (pushed by the music daemon through globals/Music.qml) ---
    property string mediaState: "stopped"    // "playing" / "paused" / "stopped"
    property bool mediaActive: mediaState === "playing" || mediaState === "paused"
    // True from the moment a track is requested until audio is really running
    // (YouTube needs several seconds to resolve a stream). Drives the player's
    // loading indicator.
    property bool mediaLoading: false
    property string mediaTitle: ""
    property string mediaArtist: ""
    property string mediaAlbum: ""
    property string mediaArtUrl: ""
    property string mediaUri: ""
    property int mediaPosition: 0            // seconds
    property int mediaDuration: 0            // seconds
    property bool mediaShuffle: false
    property bool mediaRepeat: false
    property bool mediaSingle: false

    // --- Helper: format bytes/sec to human-readable speed ---
    function formatSpeed(bytesPerSec) {
        if (bytesPerSec < 1024)
            return bytesPerSec.toFixed(0) + " B/s";
        if (bytesPerSec < 1024 * 1024)
            return (bytesPerSec / 1024).toFixed(1) + " KB/s";
        if (bytesPerSec < 1024 * 1024 * 1024)
            return (bytesPerSec / (1024 * 1024)).toFixed(1) + " MB/s";
        return (bytesPerSec / (1024 * 1024 * 1024)).toFixed(2) + " GB/s";
    }

    // --- Helper: format seconds to m:ss ---
    function formatTime(seconds) {
        if (seconds < 0) return "0:00";
        let m = Math.floor(seconds / 60);
        let s = Math.floor(seconds % 60);
        return m + ":" + s.toString().padStart(2, "0");
    }
}
