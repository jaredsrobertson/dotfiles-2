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
            TabButton {
                required property var modelData
                width: (tabRow.width - tabRow.spacing) / 2
                icon: modelData.icon; label: modelData.label
                selected: root.tab === modelData.value
                onClicked: root.tab = modelData.value
            }
        }
    }

    Label {
        id: reorderHint
        anchors.top: tabRow.bottom; anchors.topMargin: Config.gapBlock
        visible: root.tab === "queue" && root.browse.queueModel.count > 0 && root.browse.queueReorder
        text: "Drag 󰇙 to reorder"
        size: Config.textMeta
        color: Theme.fgAlpha(Config.alphaMuted)
    }

    QueuePanel {
        id: queue
        anchors.top: reorderHint.visible ? reorderHint.bottom : tabRow.bottom
        anchors.topMargin: reorderHint.visible ? Config.gapItem : Config.gapBlock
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
