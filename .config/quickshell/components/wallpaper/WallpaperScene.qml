import QtQuick
import "../../globals"

// The wallpaper's design, still or moving, and every change between pictures.
//
// Still and animated are the same picture with the clock stopped or running,
// so switching between them reloads nothing. The frame is remembered while the
// wallpaper is solid. A new design starts at t = 0, the picture awww has.
//
//   solid -> design    fade in from the flat color
//   design -> solid    fade out, then `shown` goes false
//   new design         cross-fade
//   QuickShell start   no fade: awww already shows this picture
Item {
    id: root

    property var design: null           // latest design
    property string mode: ""            // "" = not known yet | solid | generated | animated
    property bool running: false        // clock runs; eases in and out
    property real pixelRatio: 1
    property bool shown: false

    property var _front: null           // design in the main view
    property var _next: null            // design fading in under it
    property real _t: 0
    property real _speed: 0             // 0..1
    property bool _started: false       // first mode handled

    onModeChanged: _sync()
    onDesignChanged: _sync()
    Component.onCompleted: _sync()

    // One step towards what is wanted; the end of a fade calls it again.
    function _sync() {
        if (fade.running || mode === "") return;
        const wanted = mode !== "solid";    // not a bound property: may lag behind mode here
        if (wanted && design === null) return;
        const first = !_started;
        _started = true;

        if (!wanted) {
            if (shown) _fadeTo(0);
        } else if (!shown) {
            _show(design);
            front.opacity = first ? 1 : 0;
            shown = true;
            if (!first) _fadeTo(1);
        } else if (_front !== design) {
            _next = design;
            _fadeTo(0);
        }
    }

    function _show(d) {
        if (_front === d) return;
        _t = 0;                         // first: Life counts from the time it is given
        _front = d;
    }

    function _fadeTo(opacity) {
        _speed = 0;
        fade.to = opacity;
        fade.start();
    }

    function _faded() {
        if (_next !== null) {           // cross-fade done: same picture, main view
            _show(_next);
            front.opacity = 1;
            _next = null;
        } else if (front.opacity === 0) {
            shown = false;
        }
        _sync();
    }

    // Fixed-rate clock. An Animation would redraw at the panel's refresh rate.
    Timer {
        interval: Math.round(1000 / Config.wallpaperFps)
        running: root.shown && !fade.running && (root.running || root._speed > 0)
        repeat: true
        onTriggered: {
            const step = interval / Config.wallpaperRamp;
            root._speed = Math.max(0, Math.min(1, root._speed + (root.running ? step : -step)));
            root._t += interval / 1000 * root._speed;
        }
    }

    Rectangle { anchors.fill: parent; color: Theme.desktop }

    DesignView {
        anchors.fill: parent
        visible: root._next !== null
        design: root._next
        pixelRatio: root.pixelRatio
        bg: Theme.desktop
        accent: Theme.accent
        fg: Theme.fg
    }

    DesignView {
        id: front
        anchors.fill: parent
        design: root._front
        t: root._t
        pixelRatio: root.pixelRatio
        bg: Theme.desktop
        accent: Theme.accent
        fg: Theme.fg
        // Theme switch: the one thing that eases, everything else snaps
        Behavior on bg { ColorAnimation { duration: Config.wallpaperRecolor } }
        Behavior on accent { ColorAnimation { duration: Config.wallpaperRecolor } }
        Behavior on fg { ColorAnimation { duration: Config.wallpaperRecolor } }
    }

    NumberAnimation {
        id: fade
        target: front
        property: "opacity"
        duration: Config.wallpaperFade
        onFinished: root._faded()
    }
}
