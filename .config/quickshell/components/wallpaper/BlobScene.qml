import QtQuick
import "../../globals"

// The moving design, plus the way in and out of it. Opaque, and at rest always
// pixel-equal to the still wallpaper underneath (awww), so mapping and
// unmapping the window around it never shows:
//   in    starts at t = 0, which is the still picture
//   out   the moving view fades to the still picture (new design, or the same
//         one when animation is switched off) or to the flat color, then ends
Item {
    id: root

    property var design: null           // design to show
    property string mode: "solid"       // solid | generated | animated
    property bool running: false        // false = hold the current frame
    property real pixelRatio: 1
    readonly property bool shown: _front !== null

    property var _front: null           // design in the moving view
    property real _t: 0
    readonly property bool _wanted: mode === "animated" && design !== null

    on_WantedChanged: _sync()
    onDesignChanged: _sync()
    Component.onCompleted: _sync()

    function _sync() {
        if (fade.running) return;                       // its end picks up the latest state
        if (!shown) _start();
        else if (!_wanted || design !== _front) fade.start();
    }

    function _start() {
        _t = 0;
        moving.opacity = 1;
        _front = _wanted ? design : null;
    }

    // Fixed-rate clock. An Animation would redraw at the panel's refresh rate.
    Timer {
        interval: Math.round(1000 / Config.wallpaperFps)
        running: root.running && root.shown && !fade.running
        repeat: true
        onTriggered: root._t += interval / 1000
    }

    Rectangle { anchors.fill: parent; color: Theme.desktop }

    BlobView {
        anchors.fill: parent
        visible: fade.running && root.mode !== "solid"
        design: root.design
        pixelRatio: root.pixelRatio
        bg: Theme.desktop
        accent: Theme.accent
    }

    BlobView {
        id: moving
        anchors.fill: parent
        design: root._front
        t: root._t
        pixelRatio: root.pixelRatio
        bg: Theme.desktop
        accent: Theme.accent
        // Theme switch: same length as awww's cross-fade
        Behavior on bg { ColorAnimation { duration: Config.wallpaperRecolor } }
        Behavior on accent { ColorAnimation { duration: Config.wallpaperRecolor } }

        NumberAnimation on opacity {
            id: fade
            running: false
            from: 1; to: 0
            duration: Config.wallpaperFade
            onFinished: root._start()
        }
    }
}
