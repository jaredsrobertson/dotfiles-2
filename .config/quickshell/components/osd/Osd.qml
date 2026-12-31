import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../globals"
import "../controls"

// Volume / brightness OSD, on the screen edge opposite the bar: the control
// center's LevelBar on its own.
// Volume: follows Sound (PipeWire) directly, whatever changed it (keys,
// headset buttons, apps). A default-sink switch only re-baselines.
// Brightness: brightness.sh up/down (the brightness keys) write the new value
// to $XDG_RUNTIME_DIR/quickshell-osd-brightness; idle dim/restore and the menu
// slider do not, so only key presses show it.
// Text: showText(icon, text), hotkey feedback without a level.
// No level while the control center is open: its own controls show it. The sound
// page has the volume only.
PanelWindow {
    id: root

    property bool suppressed: false    // levels only, never text
    property bool volumeSuppressed: false

    property bool shown: false
    property string kind: ""           // what the level is: volume, brightness; text = none
    property string icon: ""
    property real value: 0
    property bool muted: false
    property string text: ""           // set = text instead of the level

    anchors.top: !Config.barTop
    anchors.bottom: Config.barTop
    margins.top: Config.osdOffset
    margins.bottom: Config.osdOffset
    implicitWidth: Math.max(Config.osdWidth, message.implicitWidth)
    implicitHeight: Config.levelHeight
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: panel.present
    WlrLayershell.namespace: "qs-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    function show(kind, icon, value, muted) {
        if (suppressed) return;
        // Glides only from its own last value, never from another control's
        level.glide = panel.present && kind === root.kind;
        root.kind = kind; root.icon = icon; root.value = value; root.muted = muted; root.text = "";
        level.glide = true;
        root.present();
    }
    function showText(icon, text) {
        root.kind = ""; root.icon = icon; root.text = text;
        root.present();
    }
    function present() { root.shown = true; hideTimer.restart(); }

    Timer { id: hideTimer; interval: Config.osdTimeout; onTriggered: root.shown = false }

    // --- Volume (PipeWire) ---
    property var _sink: null
    Connections {
        target: Sound
        function onVolumeChanged() { root._volume() }
        function onMutedChanged() { root._volume() }
    }
    function _volume() {
        if (!Sound._sinkOk) return;
        if (Sound.sink !== _sink) { _sink = Sound.sink; return; }   // new device: baseline only
        if (volumeSuppressed) return;
        show("volume", Sound.muted ? "󰝟" : "󰕾", Sound.volume, Sound.muted);
    }
    Component.onCompleted: _sink = Sound._sinkOk ? Sound.sink : null

    // --- Brightness (keys) ---
    FileView {
        path: Config.runtimeDir + "/quickshell-osd-brightness"
        watchChanges: true
        printErrors: false
        // Read at once: a reload during a running one is dropped (held key)
        onFileChanged: { reload(); waitForJob(); }
        onLoaded: {
            let first = !root._brightnessArmed;      // first load = startup state, no OSD
            root._brightnessArmed = true;
            let v = parseInt(text().trim());
            if (isNaN(v)) return;                    // empty (fresh file / mid-write)
            SystemState.brightness = v;
            if (!first) root.show("brightness", "󰃠", v, false);
        }
    }
    property bool _brightnessArmed: false

    ShellPanel {
        id: panel
        anchors.fill: parent
        shown: root.shown
        fromY: Config.barTop ? Config.gapItem : -Config.gapItem

        LevelBar {
            id: level
            anchors.fill: parent; anchors.margins: 1
            radius: Config.radiusPanel - 1
            visible: root.text === ""
            interactive: false
            glyph: root.icon
            value: root.value
            muted: root.muted
        }

        Row {
            id: message
            anchors.centerIn: parent
            visible: root.text !== ""
            spacing: Config.gapItem
            leftPadding: Config.gapBlock; rightPadding: Config.gapBlock
            Glyph { anchors.verticalCenter: parent.verticalCenter; text: root.icon }
            Label { anchors.verticalCenter: parent.verticalCenter; text: root.text }
        }
    }
}
