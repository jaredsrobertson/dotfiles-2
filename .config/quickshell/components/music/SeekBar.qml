import QtQuick
import "../../globals"
import "../../globals/util.js" as Util
import "../controls"

// Seek bar of the now-playing column: position, drag to seek, elapsed and
// total time; a sweep while a track loads.
Item {
    id: root
    height: 34

    // Preview while the knob is held: one seek on release, not per pixel.
    property bool _dragging: false
    property real _previewSec: 0
    readonly property real shownSec: _dragging ? _previewSec : Music.positionMs / 1000
    readonly property real fraction: Music.duration > 0
        ? Math.max(0, Math.min(1, shownSec / Music.duration)) : 0

    Item {
        id: track
        anchors.top: parent.top; width: parent.width; height: 16

        Rectangle {
            id: groove
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: seekMa.containsMouse || root._dragging ? 6 : 4; radius: height / 2
            color: Theme.trackColor
            Behavior on height { Anim { duration: Config.animFast } }

            // Indeterminate sweep while loading (no duration yet)
            Rectangle {
                id: sweep
                visible: Music.loading
                width: parent.width * 0.25; height: parent.height; radius: height / 2; color: Theme.accent
                SequentialAnimation on x {
                    running: Music.loading; loops: Animation.Infinite
                    NumberAnimation { from: 0; to: groove.width - sweep.width; duration: Config.animPulse * 1.5; easing.type: Easing.InOutQuad }
                    NumberAnimation { from: groove.width - sweep.width; to: 0; duration: Config.animPulse * 1.5; easing.type: Easing.InOutQuad }
                }
            }
            Rectangle {
                visible: !Music.loading
                width: parent.width * root.fraction; height: parent.height; radius: height / 2
                color: Theme.accent
            }
        }
        Rectangle {
            visible: Music.duration > 0 && !Music.loading
            x: (parent.width - width) * root.fraction
            anchors.verticalCenter: parent.verticalCenter
            width: seekMa.containsMouse || root._dragging ? 14 : 10; height: width; radius: width / 2
            color: root._dragging ? Theme.accent : Theme.fg
            Behavior on width { Anim { duration: Config.animFast } }
        }

        MouseArea {
            id: seekMa
            anchors.fill: parent; anchors.topMargin: -4; anchors.bottomMargin: -4
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            enabled: Music.duration > 0 && !Music.loading
            preventStealing: true
            function secAt(mx) { return Math.max(0, Math.min(1, mx / width)) * Music.duration }
            onPressed: function(mouse) { root._previewSec = secAt(mouse.x); root._dragging = true; }
            onPositionChanged: function(mouse) { if (pressed) root._previewSec = secAt(mouse.x) }
            onReleased: { Music.seek(root._previewSec); root._dragging = false; }
            onCanceled: root._dragging = false
        }
    }

    Text {
        anchors.left: parent.left; anchors.bottom: parent.bottom
        text: Util.clock(root.shownSec)
        color: root._dragging ? Theme.accent : Theme.fgAlpha(Config.alphaMeta)
        font.family: Theme.fontFamily; font.pixelSize: Config.textMeta
    }
    Text {
        anchors.right: parent.right; anchors.bottom: parent.bottom
        text: Music.duration > 0 ? Util.clock(Music.duration) : "–:––"
        color: Theme.fgAlpha(Config.alphaMeta)
        font.family: Theme.fontFamily; font.pixelSize: Config.textMeta
    }
}
