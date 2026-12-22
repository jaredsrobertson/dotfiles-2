pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Window transparency and wallpaper mode. The scripts own the state files
// (keybinds use them too); this follows the files and runs the scripts.
//
//   Appearance.transparency         solid | blur | glass
//   Appearance.wallpaper            solid | generated (still) | animated
//   Appearance.cycleTransparency()  solid -> blur -> glass -> solid
//   Appearance.cycleWallpaper()     solid -> generated -> animated -> solid
//   Appearance.wallpaperPaused      hold the animation (session only)
//   Appearance.wallpaperHold        why it is not moving, "" = moving
//   Appearance.design               current design, for the animation
Singleton {
    id: root

    property string transparency: "solid"
    property string wallpaper: "solid"

    property var design: null
    property bool wallpaperPaused: false
    readonly property string wallpaperHold: wallpaperPaused ? "Paused"
        : Power.gaming ? "Paused: gaming"
        : UPower.onBattery ? "Paused: on battery"
        : Power.mode === "low" ? "Paused: Low Power"
        : ""

    readonly property var _next: ({ solid: "blur", blur: "glass", glass: "solid" })
    readonly property var _nextWallpaper: ({ solid: "generated", generated: "animated", animated: "solid" })

    function cycleTransparency() {
        transparency = _next[transparency] || "blur";      // shown at once
        transparencyProc.command = [Config.scriptsDir + "/transparency-toggle.sh", "global", transparency];
        transparencyProc.running = true;
    }

    function cycleWallpaper() {
        wallpaper = _nextWallpaper[wallpaper] || "generated";
        wallpaperProc.command = [Config.scriptsDir + "/wallpaper.sh", wallpaper];
        wallpaperProc.running = true;
    }

    // Watched, so hotkeys and theme-switch show up here. Empty text (file
    // mid-write) keeps the previous value. The reload after each script run
    // covers a file that did not exist when the watch was set up.
    FileView {
        id: transparencyFile
        path: Config.stateDir + "/transparency-mode"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { let v = text().trim(); if (v) root.transparency = v; }
    }
    Process { id: transparencyProc; onExited: transparencyFile.reload() }

    FileView {
        id: wallpaperFile
        path: Config.stateDir + "/wallpaper-mode"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { let v = text().trim(); if (v) { designFile.reload(); root.wallpaper = v; } }
    }
    Process { id: wallpaperProc; onExited: wallpaperFile.reload() }

    // Rewritten by wallpaper.sh only when the design changes.
    FileView {
        id: designFile
        path: Config.stateDir + "/wallpaper-design.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let v = text();
            if (v === root._designText) return;
            try { root.design = JSON.parse(v); root._designText = v; } catch (e) {}
        }
    }
    property string _designText: ""
}
