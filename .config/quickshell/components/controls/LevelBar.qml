import QtQuick
import "../../globals"

// A level as one filled bar with its glyph and value inside: volume,
// brightness, music volume and the OSD (interactive: false).
//   LevelBar { glyph: "󰃠"; value: x; onMoved: v => x = v; onCommitted: v => write(v) }
//
// The PARENT owns the value binding; this reports the drag:
//   moved(v)      on every drag pixel, for instant feedback
//   committed(v)  after `commitMs` of stillness (0 = on every move)
// Glyph click = glyphClicked (mute). muted dims the fill.
Rectangle {
    id: root

    property string glyph: ""
    property real value: 0             // 0-100
    property bool muted: false
    property bool interactive: true
    property int commitMs: 0
    property int minPct: 0

    signal moved(int v)
    signal committed(int v)
    signal glyphClicked()

    property int _pending: -1

    width: parent ? parent.width : 0
    height: Config.levelHeight
    radius: Config.radiusCard
    color: ma.containsMouse ? Theme.hoverBg : Theme.cardBg
    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

    Rectangle {
        // Never narrower than its own corners, or it would leave the bar's shape
        width: root.value > 0 ? Math.max(2 * radius, root.width * Math.min(root.value, 100) / 100) : 0
        height: parent.height
        radius: root.radius
        color: root.muted ? Theme.hoverBg : Theme.fillBg
        // Follows the pointer 1:1 while dragging; eases otherwise.
        Behavior on width { enabled: !ma.pressed; Anim { duration: Config.animFast } }
        Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
    }

    Timer {
        id: commitTimer
        interval: root.commitMs
        onTriggered: if (root._pending >= 0) { root.committed(root._pending); root._pending = -1; }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        preventStealing: true          // a drag here never scrolls the panel
        cursorShape: Qt.PointingHandCursor
        function apply(mx) {
            let v = Math.max(root.minPct, Math.min(100, Math.round(mx / width * 100)));
            root.moved(v);
            if (root.commitMs <= 0) root.committed(v);
            else { root._pending = v; commitTimer.restart(); }
        }
        onPressed: function(mouse) { apply(mouse.x) }
        onPositionChanged: function(mouse) { if (pressed) apply(mouse.x) }
    }

    Glyph {
        anchors.left: parent.left; anchors.leftMargin: Config.gapBlock
        anchors.verticalCenter: parent.verticalCenter
        text: root.glyph
        color: root.muted ? Theme.fgAlpha(Config.alphaMuted) : Theme.fg
        MouseArea {
            anchors.fill: parent; anchors.margins: -Config.gapItem
            enabled: root.interactive
            cursorShape: Qt.PointingHandCursor
            onClicked: root.glyphClicked()
        }
    }
    Label {
        anchors.right: parent.right; anchors.rightMargin: Config.gapBlock
        anchors.verticalCenter: parent.verticalCenter
        text: root.muted ? "Muted" : Math.round(root.value)
        size: Config.textSmall
    }
}
