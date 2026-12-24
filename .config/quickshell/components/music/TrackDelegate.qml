import QtQuick
import "../../globals"
import "../controls"

// Track row for every music list: cover, title, artist, meta, queue button.
//   TrackDelegate { trackName: model.name; trackUri: model.uri; image: model.image ... }
Item {
    id: root
    height: Config.trackRow

    property string trackName: ""
    property string trackArtist: ""
    property string trackUri: ""
    property string image: ""
    property string meta: ""              // right-hand text (duration, "2h ago")
    property bool youtube: trackUri.startsWith("yt:")
    property bool selected: false         // keyboard selection
    property bool canQueue: true
    property bool isCurrent: trackUri !== "" && trackUri === Music.uri
    property bool isHovered: mainMa.containsMouse || addBtn.hovered

    signal playTrack()
    signal queueTrack()

    RowBackground { current: root.isCurrent; selected: root.selected; hovered: root.isHovered }

    // --- Cover ---
    Cover {
        id: cover
        anchors.left: parent.left; anchors.leftMargin: Config.rowPadding
        anchors.verticalCenter: parent.verticalCenter
        source: root.image
        glyph: root.youtube ? "󰗃" : "󰎈"

        // Playing marker over the cover
        Rectangle {
            anchors.fill: parent; visible: root.isCurrent
            color: Theme.bgAlpha(0.55)
            Label {
                anchors.centerIn: parent
                text: Music.playback === "playing" ? "󰐊" : "󰏤"
                color: Theme.accent; size: Config.iconMd
            }
        }
    }

    Column {
        anchors.left: cover.right; anchors.leftMargin: Config.gapItem
        anchors.right: addBtn.visible ? addBtn.left : metaText.left; anchors.rightMargin: Config.gapItem
        anchors.verticalCenter: parent.verticalCenter; spacing: Config.gapHair

        Label {
            width: parent.width
            text: root.trackName
            color: root.isCurrent ? Theme.accent : Theme.fg
            size: Config.textBody
            bold: root.isCurrent
        }
        Row {
            width: parent.width; spacing: Config.gapTight
            visible: root.trackArtist !== "" || root.youtube
            Tag { id: tag; visible: root.youtube; anchors.verticalCenter: parent.verticalCenter; text: "YT" }
            Label {
                width: parent.width - (root.youtube ? tag.width + Config.gapTight : 0)
                text: root.trackArtist
                color: Theme.fgAlpha(Config.alphaSecondary)
                size: Config.textSmall
            }
        }
    }

    Label {
        id: metaText
        anchors.right: parent.right; anchors.rightMargin: Config.gapItem
        anchors.verticalCenter: parent.verticalCenter
        text: root.meta
        color: Theme.fgAlpha(Config.alphaSecondary)
        size: Config.textMeta
    }

    MouseArea {
        id: mainMa; anchors.fill: parent; hoverEnabled: true
        cursorShape: Qt.PointingHandCursor; z: 1
        onClicked: root.playTrack()
    }

    // Add to queue (hover or keyboard selection)
    IconButton {
        id: addBtn
        anchors.right: metaText.left; anchors.rightMargin: Config.gapTight
        anchors.verticalCenter: parent.verticalCenter
        z: 10
        visible: root.canQueue && (root.isHovered || root.selected)
        glyph: "󰐕"
        onClicked: root.queueTrack()
    }
}
