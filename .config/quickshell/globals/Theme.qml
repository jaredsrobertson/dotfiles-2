pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Theme colors. Source of truth: ~/.local/state/quickshell/resolved-colors.json,
// written by theme-switch (tmp + rename, in the same commit as kitty, the
// wallpaper and Hyprland). Read synchronously at startup (no default-color
// flash), then followed live. All colors are assigned in one JS block so they
// land on the same frame; SystemState.themeSwitching pauses every color
// Behavior meanwhile so everything snaps together.
// Defaults below (Tokyo Night) only show if the file is missing.
Singleton {
    id: root

    property string themeName: "Tokyo Night"
    property string themeId: "tokyo-night"

    // Core palette
    property color bg:          "#1a1b26"
    property color desktop:     "#1f2030"     // wallpaper background
    property color fg:          "#c0caf5"
    property color cursor:      "#c0caf5"
    property color selectionBg: "#283457"
    property color selectionFg: "#c0caf5"
    property color accent:      "#7aa2f7"
    property color accentAlt:   "#bb9af7"
    property color warn:        yellow        // warnings; a theme may set its own when yellow is close to its accent
    property color tint:        accent        // behind what is on or filled; a theme may set its own

    // Surfaces (layered backgrounds)
    property color surface0:    "#16161e"
    property color surface1:    "#1e2030"
    property color surface2:    "#24283b"

    // Semantic colors
    property color red:         "#f7768e"
    property color green:       "#9ece6a"
    property color yellow:      "#e0af68"
    property color blue:        "#7aa2f7"
    property color magenta:     "#bb9af7"
    property color cyan:        "#7dcfff"
    property color orange:      "#ff9e64"

    readonly property string fontFamily: "JetBrainsMono Nerd Font"

    // Surface roles — solid, mixed from bg and fg (Config.mix*). Components use
    // these, never raw surfaces or bg alpha.
    //
    // Color rule: accent = on, selected, progress. warn / red = a problem.
    // Everything else is fg on these surfaces.
    readonly property color panelBg: bg                        // panels, overlays, popups
    readonly property color cardBg: mix(bg, fg, Config.mixCard) // cards, chips, inputs
    readonly property color hoverBg: mix(bg, fg, Config.mixHover) // hovered row / control
    readonly property color activeBg: mix(bg, tint, Config.mixActive)   // selected / on
    readonly property color fillBg: mix(bg, tint, Config.mixFill)       // level fill
    readonly property color borderColor: fgAlpha(Config.alphaBorder)
    readonly property color separatorColor: fgAlpha(Config.alphaSeparator)
    readonly property color trackColor: fgAlpha(Config.alphaTrack)

    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    // Helpers — semi-transparent variants (text, strokes, scrims over images)
    function fgAlpha(a) { return Qt.rgba(fg.r, fg.g, fg.b, a) }
    function bgAlpha(a) { return Qt.rgba(bg.r, bg.g, bg.b, a) }
    function accentAlpha(a) { return Qt.rgba(accent.r, accent.g, accent.b, a) }

    // JSON key -> property
    readonly property var _keys: ({
        "themeName": "themeName", "themeId": "themeId", "bg": "bg", "desktop": "desktop", "fg": "fg",
        "cursor": "cursor", "selection_bg": "selectionBg", "selection_fg": "selectionFg",
        "accent": "accent", "accent_alt": "accentAlt", "tint": "tint", "warn": "warn",
        "surface0": "surface0", "surface1": "surface1", "surface2": "surface2",
        "red": "red", "green": "green", "yellow": "yellow", "blue": "blue",
        "magenta": "magenta", "cyan": "cyan", "orange": "orange"
    })

    property bool _loaded: false

    FileView {
        id: file
        path: Config.stateDir + "/resolved-colors.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let c;
            try { c = JSON.parse(text()); } catch (e) { return; }
            if (!c || !c.themeId) return;
            if (root._loaded) SystemState.themeSwitching = true;
            for (let k in root._keys) {
                if (c[k] !== undefined) root[root._keys[k]] = c[k];
            }
            if (root._loaded) switchingEnd.restart();
            root._loaded = true;
        }
    }

    // Long enough for the new colors to render before hover easing returns.
    Timer { id: switchingEnd; interval: 300; onTriggered: SystemState.themeSwitching = false }
}
