pragma Singleton
import QtQuick
import Quickshell

// Design tokens + user preferences (not touched by theme-switch). Every
// component takes sizes, radii, spacing, motion and alpha from here: no
// literals in components, so the shell reads as one family.
QtObject {
    id: root

    // Bar position: "top" or "bottom" — toggled via IPC, persisted to disk
    property string barPosition: "top"
    readonly property bool barTop: barPosition === "top"

    // =========================================================================
    // Geometry
    // =========================================================================

    // One edge gap everywhere = Hyprland general:gaps_out (appearance.lua), so
    // the bar, panels, popups and windows share their outer edges.
    readonly property int edge: 5

    readonly property int barHeight: 22
    readonly property int barMargin: edge
    // Distance from the screen edge (bar side) to a panel under the bar.
    readonly property int belowBar: barHeight + 2 * edge

    // Panel widths
    readonly property int menuWidth: 380          // control center menu
    readonly property int paletteWidth: 560       // launcher
    readonly property int notifWidth: 360
    readonly property int osdWidth: 200
    // Large overlays (keybinds, clipboard, music): a share of the screen, the
    // same box as overlay-sized windows (hypr/rules.lua LARGE), capped so they
    // stay readable on very large monitors.
    readonly property real overlayFraction: 0.75
    readonly property int overlayMaxWidth: 1920
    readonly property int overlayMaxHeight: 1200
    readonly property int columnGap: 32           // between overlay columns
    readonly property int swatchSize: 12          // theme color dots
    readonly property int notifIcon: 40
    readonly property int barTitleWidth: 220      // bar media title, widest
    readonly property int musicRail: 36           // music panel: collapsed column
    readonly property int musicNowWidth: 288      //   now-playing column
    readonly property int musicSideWidth: 320     //   queue / lyrics column
    readonly property int musicColumnMin: 160     //   browse column, narrowest
    readonly property int trackRow: 48            //   track, album, artist rows
    readonly property int trackCover: 36
    readonly property int transportButton: 40     //   previous / next ...
    readonly property int playButton: 56          //   ... and play / pause
    readonly property int dotSize: 8              // workspace dots
    readonly property int dotActiveSize: 12

    // =========================================================================
    // Type scale (text) and icon scale (Nerd Font glyphs)
    // =========================================================================

    readonly property int textHeader: 16       // page / card headers
    readonly property int textBody: 14         // body
    readonly property int textSmall: 12        // secondary lines
    readonly property int textMeta: 11         // meta, hints, footers
    readonly property int textBadge: 10        // badges, key caps

    readonly property int iconSm: 14           // inline, list rows
    readonly property int iconMd: 16           // bar, control headers
    readonly property int iconLg: 20           // transport, emphasis
    readonly property int iconXl: 24           // OSD
    readonly property int displaySm: 28        // empty states, big buttons
    readonly property int displayLg: 64        // cover placeholder

    // =========================================================================
    // Radii — pills (radius = height / 2) are shapes, not tokens
    // =========================================================================

    readonly property int radiusPanel: 12      // panels, overlays, OSD, popups (= Hyprland rounding)
    readonly property int radiusCard: 8        // cards, chips, thumbnails, art
    readonly property int radiusControl: 6     // inputs, buttons, list rows
    readonly property int radiusSmall: 4       // badges, key caps

    // =========================================================================
    // Spacing — 4 px grid
    // =========================================================================

    readonly property int gapHair: 2           // stacked text lines, rows of a list
    readonly property int gapTight: 4          // icon to text, inside a control
    readonly property int gapItem: 8           // between items in a block
    readonly property int gapBlock: 12         // between blocks
    readonly property int menuPadding: 12      // menu / launcher panels
    readonly property int overlayPadding: 24   // centered overlays
    readonly property int panelBottom: 16      // footer distance from panel bottom
    readonly property int rowPadding: 8        // row content inset
    readonly property int rowTextInset: rowPadding + iconMd + 2 * gapTight   // ListRow label after its glyph

    // =========================================================================
    // Control heights
    // =========================================================================

    readonly property int controlSm: 24        // section headers, small buttons, inputs in rows
    readonly property int rowHeight: 32        // list rows, buttons
    readonly property int inputHeight: 36      // search fields
    readonly property int levelHeight: 36      // LevelBar (volume, brightness, OSD)
    readonly property int tileSize: 40         // round-cornered icon tiles, device rows
    readonly property int tileHeight: 56       // toggle tiles (glyph over label)
    readonly property int paletteInput: 48     // launcher search line
    readonly property int trackHeight: 4       // meter / seek tracks
    readonly property int sliderHeight: 16     // seek bar hit area
    readonly property int buttonRound: 28      // IconButton
    readonly property int switchWidth: 36
    readonly property int switchHeight: 20
    readonly property int switchWidthSm: 26    // switch of a sub-setting
    readonly property int switchHeightSm: 14
    readonly property int footerFilterWidth: 260

    // =========================================================================
    // Motion — one curve family, shared with Hyprland (appearance.lua curves
    // "std" and "exit"). Enter/expand: std. Dismiss: exit, shorter.
    // No overshoot anywhere.
    // =========================================================================

    readonly property int animFast: 120        // hover, color, press
    readonly property int animNormal: 200      // expand, morph, slide
    readonly property int animEnter: 220       // panel open
    readonly property int animExit: 140        // panel close
    readonly property int animPulse: 600       // loading pulse half-cycle
    readonly property int pageShift: 16        // menu page slide distance
    readonly property real enterScale: 0.97    // centered overlays grow from

    readonly property var curveStd: [0.16, 1, 0.3, 1, 1, 1]
    readonly property var curveExit: [0.3, 0, 0.8, 0.15, 1, 1]

    // Animated wallpaper
    readonly property int wallpaperFps: 30
    readonly property int wallpaperFade: 400   // outlasts wallpaper.sh
    readonly property int wallpaperRamp: 1000  // clock easing in / out on resume, pause
    readonly property int wallpaperRecolor: 150 // theme switch: blobs ease to the new colors

    // OSD
    readonly property int osdTimeout: 2000
    readonly property int toastMs: 3500        // toast messages
    readonly property int osdOffset: 48        // from the screen edge opposite the bar

    // =========================================================================
    // Alpha scale (text and strokes on solid surfaces). Text to be read is fg
    // or alphaSecondary (4.5:1 on cards in every theme); alphaMuted is for
    // placeholders, hints and glyphs.
    // =========================================================================

    readonly property real alphaBarIcon: 0.8
    readonly property real alphaOccupied: 0.6  // occupied workspace dot
    readonly property real alphaSecondary: 0.75
    readonly property real alphaMuted: 0.6
    readonly property real alphaIdle: 0.3      // empty workspace dot, empty tray: marks, never text
    readonly property real alphaTrack: 0.12
    readonly property real alphaSeparator: 0.08
    readonly property real alphaBorder: 0.15
    // Surface steps: share of fg mixed into bg, so every theme gets the same
    // visible steps whatever its own surface colors are
    readonly property real mixCard: 0.05
    readonly property real mixHover: 0.10
    readonly property real mixActive: 0.20     // tint in bg: on, selected
    readonly property real mixFill: 0.30       // tint in bg: level fill under text
    readonly property real alphaDisabled: 0.5

    // =========================================================================
    // Paths — HOME resolved synchronously so they are right from frame one
    // =========================================================================

    property string homeDir: {
        let h = Quickshell.env("HOME");
        return (h && h.length > 0) ? h : "/tmp";
    }
    readonly property string configDir: homeDir + "/.config"
    readonly property string binDir: homeDir + "/.local/bin"
    readonly property string scriptsDir: configDir + "/scripts"
    readonly property string stateDir: homeDir + "/.local/state/quickshell"
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"

    // Start an app outside the shell's unit: its own unit under uwsm
    // (hypr/session.lua exports DOTFILES_UWSM), else a scope. A plain child
    // is killed when the quickshell unit restarts or crashes.
    readonly property bool uwsm: (Quickshell.env("DOTFILES_UWSM") || "") !== ""
    function launchApp(argv) {
        Quickshell.execDetached((uwsm ? ["uwsm", "app", "--"]
            : ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--"]).concat(argv));
    }

    function toggleBarPosition() {
        barPosition = (barPosition === "top") ? "bottom" : "top"
    }
}
