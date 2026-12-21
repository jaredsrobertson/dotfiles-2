pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Window transparency and wallpaper mode. The scripts own the state files
// (keybinds use them too); this follows the files and runs the scripts.
//
//   Appearance.transparency         solid | blur | glass
//   Appearance.wallpaper            solid | generated
//   Appearance.cycleTransparency()  solid -> blur -> glass -> solid
//   Appearance.toggleWallpaper()
Singleton {
    id: root

    property string transparency: "solid"
    property string wallpaper: "solid"

    readonly property var _next: ({ solid: "blur", blur: "glass", glass: "solid" })

    function cycleTransparency() {
        transparency = _next[transparency] || "blur";      // shown at once
        transparencyProc.command = [Config.scriptsDir + "/transparency-toggle.sh", "global", transparency];
        transparencyProc.running = true;
    }

    function toggleWallpaper() {
        wallpaper = wallpaper === "solid" ? "generated" : "solid";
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
        onLoaded: { let v = text().trim(); if (v) root.wallpaper = v; }
    }
    Process {
        id: wallpaperProc
        command: [Config.scriptsDir + "/wallpaper.sh", "toggle"]
        onExited: wallpaperFile.reload()
    }
}
