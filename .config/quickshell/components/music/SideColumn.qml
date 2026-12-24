import QtQuick
import "../../globals"
import "../controls"

// Right column of the music panel: Up next (the queue) or Lyrics.
Item {
    id: root

    property MusicBrowse browse
    property string tab: "queue"                // "queue" | "lyrics"
    property bool active: false                 // panel shown

    signal collapse()

    function scrollToCurrent() { queue.scrollToCurrent() }

    readonly property var tabs: [{ label: "Up next", value: "queue", icon: "󰲸" },
                                 { label: "Lyrics", value: "lyrics", icon: "󰍬" }]

    CollapseButton {
        id: collapseBtn
        anchors.right: parent.right; anchors.top: parent.top
        glyph: "󰅂"
        onClicked: root.collapse()
    }

    Row {
        id: tabRow
        anchors.top: parent.top; anchors.left: parent.left
        anchors.right: collapseBtn.left; anchors.rightMargin: Config.gapTight
        spacing: Config.gapTight
        Repeater {
            model: root.tabs
            ActionButton {
                required property var modelData
                height: Config.inputHeight
                width: (tabRow.width - tabRow.spacing) / 2
                glyph: modelData.icon; text: modelData.label
                active: root.tab === modelData.value
                onClicked: root.tab = modelData.value
            }
        }
    }

    QueuePanel {
        id: queue
        anchors.top: tabRow.bottom; anchors.topMargin: Config.gapBlock
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        visible: root.tab === "queue"
        model: root.browse.queueModel
        reorderable: root.browse.queueReorder
        loading: root.browse.queueLoading
        onPlayPosition: function(position, uri) { root.browse.queuePlay(position, uri) }
        onMoveEntry: function(from, to) { root.browse.queueMove(from, to) }
    }

    LyricsView {
        anchors.top: tabRow.bottom; anchors.topMargin: Config.gapBlock
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        visible: root.tab === "lyrics"
        active: root.active && root.visible && visible
    }
}
