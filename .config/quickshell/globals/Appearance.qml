pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Window transparency (hypr/transparency.lua) and wallpaper mode (wallpaper.sh).
// Those own the state files, and the keybinds use them too; this follows the files.
//
//   Appearance.transparency         solid | blur | glass
//   Appearance.wallpaper            solid | generated (still frame) | animated
//   Appearance.cycleTransparency()  solid -> blur -> glass -> solid
//   Appearance.cycleWallpaper()     solid -> generated -> animated -> solid
//   Appearance.wallpaperHold        why it is not moving, "" = moving
//   Appearance.wallpaperLabel       mode, or the hold reason, for the user
//   Appearance.design               current design, for the animation
Singleton {
    id: root

    property string transparency: "solid"
    property string wallpaper: ""        // "" until the state file is read

    property var design: null
    // Laptop: moves in Max Power only, plugged in or not. The desktop has no modes.
    readonly property string wallpaperHold: Power.gaming ? "Paused: gaming"
        : SystemState.hasBattery && Power.mode !== "max" ? "Paused: not in Max Power"
        : ""
    readonly property string wallpaperLabel: wallpaper === "animated" ? (wallpaperHold || "Live")
        : wallpaper === "generated" ? "Still" : "Plain"

    readonly property var _next: ({ solid: "blur", blur: "glass", glass: "solid" })
    readonly property var _nextWallpaper: ({ "": "generated", solid: "generated", generated: "animated", animated: "solid" })

    function cycleTransparency() {
        transparency = _next[transparency] || "blur";      // shown at once
        Hyprland.dispatch("function() require('transparency').set('" + transparency + "') end");
    }

    function cycleWallpaper() { _setWallpaper(_nextWallpaper[wallpaper]) }

    function _setWallpaper(mode) {
        wallpaper = mode;                                  // shown at once
        _applyWallpaper();
    }

    // One script run at a time. Steps made meanwhile are picked up when it
    // ends: only the last mode chosen is applied.
    function _applyWallpaper() {
        if (wallpaperProc.running) return;
        wallpaperProc.mode = wallpaper;
        wallpaperProc.running = true;
    }

    // Watched, so hotkeys and theme-switch show up here. Empty text (file
    // mid-write) keeps the previous value. The reload after each script run
    // covers a file that did not exist when the watch was set up.
    FileView {
        path: Config.stateDir + "/transparency-mode"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { let v = text().trim(); if (v) root.transparency = v; }
    }

    FileView {
        id: wallpaperFile
        path: Config.stateDir + "/wallpaper-mode"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (wallpaperProc.running) return;      // may still hold the mode before the click
            let v = text().trim();
            if (!v) return;
            // Design first, or a new one would start with the old one on screen
            designFile.reload();
            designFile.waitForJob();
            root.wallpaper = v;
        }
    }
    Process {
        id: wallpaperProc
        property string mode
        command: [Config.scriptsDir + "/wallpaper.sh", mode]
        onExited: {
            if (mode !== root.wallpaper) root._applyWallpaper();
            else wallpaperFile.reload();
        }
    }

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
