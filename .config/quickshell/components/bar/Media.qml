import QtQuick
import "../../globals"
import "../controls"

// Bar media: the track title; previous / play / next slide out on hover.
// Scroll = music volume, click the title or right-click = music panel.
Item {
    id: root
    width: Music.active ? layout.implicitWidth : 0
    height: parent.height
    visible: width > 0
    clip: true
    Behavior on width { Anim {} }

    readonly property bool playing: Music.playback === "playing"
    // No title yet: the controls are all there is to show
    readonly property bool showControls: hover.hovered || Music.title === ""

    HoverHandler { id: hover }
    WheelHandler {
        onWheel: function(event) {
            let step = event.angleDelta.y > 0 ? 5 : -5;
            Music.setVolume(Math.max(0, Math.min(100, Music.volume + step)));
        }
    }

    Row {
        id: layout
        height: parent.height

        Item {
            visible: Music.title !== ""
            width: title.width + 2 * Config.gapItem
            height: parent.height
            Label {
                id: title
                anchors.verticalCenter: parent.verticalCenter
                x: Config.gapItem
                width: Math.min(implicitWidth, Config.barTitleWidth)
                text: Music.title
                color: root.playing ? Theme.fg : Theme.fgAlpha(Config.alphaMuted)
                // Loading: pulse until audio really runs
                SequentialAnimation on opacity {
                    running: Music.loading; loops: Animation.Infinite
                    onRunningChanged: if (!running) title.opacity = 1
                    NumberAnimation { to: 0.3; duration: Config.animPulse; easing.type: Easing.InOutQuad }
                    NumberAnimation { to: 1.0; duration: Config.animPulse; easing.type: Easing.InOutQuad }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: ShellBus.call("toggleMusic", "")
            }
        }

        Item {
            width: root.showControls ? controls.width : 0
            height: parent.height
            clip: true
            Behavior on width { Anim {} }
            Row {
                id: controls
                height: parent.height
                BarButton { glyph: "󰒮"; onClicked: Music.prev(); onRightClicked: ShellBus.call("toggleMusic", "") }
                BarButton { glyph: root.playing ? "󰏤" : "󰐊"; onClicked: Music.toggle(); onRightClicked: ShellBus.call("toggleMusic", "") }
                BarButton { glyph: "󰒭"; onClicked: Music.next(); onRightClicked: ShellBus.call("toggleMusic", "") }
            }
        }
    }
}
