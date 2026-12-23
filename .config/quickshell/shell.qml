import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "globals"
import "components/bar"
import "components/menus"
import "components/osd"
import "components/launcher"
import "components/keybinds"
import "components/clipboard"
import "components/themes"
import "components/music"
import "components/notifications"
import "components/wallpaper"

ShellRoot {
    id: root
    property bool barVisible: true
    property bool musicUsed: false           // the panel is built on first use, then kept

    // What is open. Survives hot reloads.
    PersistentProperties {
        id: ui
        reloadableId: "shellState"
        property bool menuVisible: false
        property string menuPage: "all"
        property bool launcherVisible: false
        property bool keybindsVisible: false
        property bool clipboardVisible: false
        property bool themesVisible: false
        property bool musicVisible: false
        property bool musicDetached: false   // music panel lives in a real window
        onMusicVisibleChanged: if (musicVisible) root.musicUsed = true
    }

    // The bar marks the open page
    Binding { target: ShellBus; property: "menuOpen"; value: ui.menuVisible }
    Binding { target: ShellBus; property: "menuPage"; value: ui.menuPage }

    Component.onCompleted: {
        menu.currentPage = ui.menuPage;
        monitors.start();
        Music.refresh();                 // first use starts the music daemon
    }

    // =========================================================================
    // Components
    // =========================================================================

    // Blob wallpaper, one per monitor (not mapped while solid)
    Variants {
        model: Quickshell.screens
        Wallpaper {
            required property var modelData
            screen: modelData
        }
    }

    // One bar per monitor (desktop, external display on the laptop)
    Variants {
        model: Quickshell.screens
        Bar {
            required property var modelData
            screen: modelData
            visible: root.barVisible
        }
    }
    UnifiedMenu { id: menu; shown: ui.menuVisible }
    LauncherMenu { id: launcher; shown: ui.launcherVisible }
    KeybindsOverlay { shown: ui.keybindsVisible }
    ClipboardOverlay { shown: ui.clipboardVisible }
    ThemeOverlay { shown: ui.themesVisible }
    LazyLoader {
        active: root.musicUsed
        MusicMenu {
            // One turn later, or the first opening would skip its animation
            property bool ready: false
            Component.onCompleted: Qt.callLater(() => ready = true)
            shown: ready && ui.musicVisible && !ui.musicDetached
        }
    }
    LazyLoader {
        active: ui.musicDetached
        MusicWindow {}
    }
    Osd { id: osd; suppressed: ui.menuVisible }
    NotificationPopups {}

    // =========================================================================
    // System monitors (polling; see SystemMonitors.qml)
    // =========================================================================

    SystemMonitors {
        id: monitors
        menuActive: ui.menuVisible
        gpuActive: ui.menuVisible && ui.menuPage === "pcinfo"
    }

    // =========================================================================
    // Persistent State — bar position
    // =========================================================================

    // Read once at startup (before the first frame), written on flip.
    // The state dir is created by the quickshell unit (ExecStartPre).
    FileView {
        id: barPositionFile
        path: Config.stateDir + "/bar-position"
        blockLoading: true
        printErrors: false
        onLoaded: { let pos = text().trim(); if (pos === "top" || pos === "bottom") Config.barPosition = pos; }
    }

    // =========================================================================
    // Keybinds: Hyprland global shortcuts (hypr/keybinds.lua binds
    // hl.dsp.global("shell:<name>")). In-process: no `quickshell ipc` client
    // started per key press.
    // =========================================================================

    component Shortcut: GlobalShortcut { appid: "shell" }

    Shortcut { name: "launcher";         onPressed: ipc.toggleLauncher() }
    Shortcut { name: "launcherCommands"; onPressed: ipc.openLauncherCommands() }
    Shortcut { name: "menu";             onPressed: ipc.toggleMenu() }
    Shortcut { name: "clipboard";        onPressed: ipc.toggleClipboard() }
    Shortcut { name: "keybinds";         onPressed: ipc.toggleKeybinds() }
    Shortcut { name: "themes";           onPressed: ipc.toggleThemes() }
    Shortcut { name: "music";            onPressed: ipc.toggleMusic() }
    Shortcut { name: "barPosition";      onPressed: ipc.toggleBarPosition() }
    Shortcut { name: "wallpaperCycle";   onPressed: ipc.cycleWallpaper() }
    Shortcut { name: "wallpaperToggle";  onPressed: ipc.toggleWallpaper() }
    Shortcut { name: "mediaToggle";      onPressed: Music.toggle() }
    Shortcut { name: "mediaNext";        onPressed: Music.next() }
    Shortcut { name: "mediaPrev";        onPressed: Music.prev() }

    // =========================================================================
    // In-process calls from components (see globals/ShellBus.qml). Deferred one
    // event-loop turn so e.g. closeMenu never unloads the page mid-handler.
    // =========================================================================

    Connections {
        target: ShellBus
        function onCall(fn, arg) {
            Qt.callLater(function() {
                let f = ipc[fn];
                if (typeof f === "function") f(arg);
                else console.warn("ShellBus: unknown call", fn);
            });
        }
    }

    // =========================================================================
    // IPC (`quickshell ipc call shell <fn>`): scripts and computer-agent
    // =========================================================================

    IpcHandler {
        id: ipc
        target: "shell"

        function toggleBar(): void { root.barVisible = !root.barVisible }
        function toggleBarPosition(): void {
            root.barVisible = false;
            Config.toggleBarPosition();
            barPositionFile.setText(Config.barPosition + "\n");
            barRepositionTimer.start();
        }
        function toggleWallpaper(): void {
            Appearance.toggleWallpaper();
            notifyWallpaper();
        }
        function cycleWallpaper(): void {
            Appearance.cycleWallpaper();
            notifyWallpaper();
        }
        // The hotkeys' feedback: still and just started look the same
        function notifyWallpaper(): void {
            osd.showText("󰸉", "Wallpaper: " + Appearance.wallpaperLabel);
        }
        // Hotkey feedback from scripts, in the volume / brightness OSD
        function osdText(icon: string, text: string): void { osd.showText(icon, text) }
        function cycleTheme(): void { switchTheme("next") }
        function switchTheme(themeId: string): void { Quickshell.execDetached([Config.binDir + "/theme-switch", themeId]) }

        // Same page while open = close; other page = morph in place.
        function openMenu(page: string): void {
            if (ui.menuVisible && menu.currentPage === page) { ui.menuVisible = false; return; }
            ui.menuPage = page;
            if (ui.menuVisible) { menu.setPage(page); return; }
            menu.currentPage = page;
            if (page === "tray") menu.resetTrayPage();
            ui.menuVisible = true;
        }
        function closeMenu(): void { ui.menuVisible = false; }
        function toggleMenu(): void {
            if (ui.menuVisible) ui.menuVisible = false;
            else { menu.currentPage = "all"; ui.menuPage = "all"; ui.menuVisible = true; }
        }

        // Open the menu's tray page straight to one SNI item's menu (used by
        // the bar-pinned update icon).
        function openTrayItem(itemId: string): void {
            ui.menuPage = "tray";
            if (!ui.menuVisible) { menu.currentPage = "tray"; ui.menuVisible = true; }
            menu.openTrayItemMenu(itemId);
        }

        function toggleLauncher(): void { ui.launcherVisible = !ui.launcherVisible; }
        function openLauncherCommands(): void {
            if (ui.launcherVisible) launcher.prefill(":");
            else { launcher.openWith = ":"; ui.launcherVisible = true; }
        }
        function closeLauncher(): void { ui.launcherVisible = false; }

        function toggleKeybinds(): void  { ui.keybindsVisible = !ui.keybindsVisible; }
        function closeKeybinds(): void   { ui.keybindsVisible = false; }
        function toggleClipboard(): void { ui.clipboardVisible = !ui.clipboardVisible; }
        function closeClipboard(): void  { ui.clipboardVisible = false; }
        function toggleThemes(): void    { ui.themesVisible = !ui.themesVisible; }
        function closeThemes(): void     { ui.themesVisible = false; }
        function toggleMusic(): void {
            // Detached: the window stays where it is; SUPER+M brings focus to it.
            if (ui.musicDetached)
                Hyprland.dispatch("hl.dsp.focus({ window = \"title:^(Music - Quickshell)$\" })");
            else ui.musicVisible = !ui.musicVisible;
        }
        function closeMusic(): void      { ui.musicVisible = false; }
        function detachMusic(): void     { ui.musicVisible = false; ui.musicDetached = true; }
        function attachMusic(): void     { ui.musicDetached = false; ui.musicVisible = true; }
        function musicWindowClosed(): void { ui.musicDetached = false; }

        function mediaToggle(): void  { Music.toggle() }
        function mediaNext(): void    { Music.next() }
        function mediaPrev(): void    { Music.prev() }

        // Agent / scripts: open (never toggles closed), play by name, volume.
        function openMusic(): void {
            if (ui.musicDetached)
                Hyprland.dispatch("hl.dsp.focus({ window = \"title:^(Music - Quickshell)$\" })");
            else ui.musicVisible = true;
        }
        function musicPlay(query: string): void { Music.playQuery(query) }
        function musicStatus(): string          { return Music.queryStatus }
        function musicVolume(v: int): void      { Music.setVolume(Math.max(0, Math.min(100, v))) }

        // Local agent (computer-agent) status for the bar indicator.
        function agentState(state: string): void { ShellBus.agentState = state }

        function refreshBrightness(): void   { monitors.refreshBrightness() }
        function refreshPowerProfile(): void { Power.refresh() }
        function refreshPcInfo(): void       { monitors.refreshPcInfo() }
        function refreshAll(): void          { monitors.refreshAll() }
    }

    Timer { id: barRepositionTimer; interval: 50; repeat: false; onTriggered: root.barVisible = true }
}
