import QtQuick
import "../../globals/util.js" as Util
import "../../globals"
import "../controls"

// Mixed list of songs, artists, albums/singles/EPs and playlists: Spotify
// search results (one ranked list) and the artist and album pages.
// Rows: { kind, name, uri, tag, subtitle, image, artist, duration, total,
//         position, section? }.
// Clicking a song plays it; clicking anything else opens it. Hovering an
// artist / album / playlist row shows a play button that plays it directly.
ListView {
    SmoothScroll { flickable: root }
    id: root

    property bool selectionVisible: false
    property bool sectioned: false             // group by the "section" role
    property bool showTags: true               // type tag on non-song rows
    property bool numbered: false              // album page: track numbers

    signal playRow(int index)                  // song: play; other: play it directly
    signal openRow(int index)                  // artist / album / playlist page
    signal queueRow(int index)

    function activateCurrent(queue) {
        if (currentIndex < 0 || currentIndex >= count) return;
        let row = model.get(currentIndex);
        if (queue) { if (row.kind === "track") queueRow(currentIndex); }
        else if (row.kind === "track") playRow(currentIndex);
        else openRow(currentIndex);
    }

    spacing: 1; clip: true; interactive: false
    boundsBehavior: Flickable.StopAtBounds

    section.property: sectioned ? "section" : ""
    section.delegate: Item {
        required property string section
        width: ListView.view.width; height: Config.rowHeight
        Label {
            anchors.left: parent.left; anchors.leftMargin: Config.gapItem
            anchors.bottom: parent.bottom; anchors.bottomMargin: Config.gapTight
            text: parent.section
            color: Theme.fgAlpha(Config.alphaSecondary)
            size: Config.textMeta; bold: true
        }
    }

    delegate: Item {
        id: res
        required property int index
        required property var model
        width: ListView.view.width
        height: Config.trackRow
        property bool selected: root.selectionVisible && ListView.isCurrentItem
        property bool isTrack: model.kind === "track"

        TrackDelegate {
            anchors.fill: parent
            visible: res.isTrack
            trackName: (root.numbered ? (res.model.position + 1) + ".  " : "") + res.model.name
            trackArtist: res.model.artist; trackUri: res.model.uri; image: res.model.image || ""
            meta: res.model.duration > 0 ? Util.clock(res.model.duration) : ""
            selected: res.selected
            onPlayTrack: { res.ListView.view.currentIndex = res.index; root.playRow(res.index) }
            onQueueTrack: root.queueRow(res.index)
        }

        // Artist / album / playlist
        Item {
            anchors.fill: parent
            visible: !res.isTrack
            RowBackground { selected: res.selected; hovered: rMa.containsMouse || playBtn.hovered }
            Cover {
                id: rCover
                anchors.left: parent.left; anchors.leftMargin: Config.rowPadding
                anchors.verticalCenter: parent.verticalCenter
                source: res.model.image || ""
                round: res.model.kind === "artist"
                glyph: res.model.kind === "artist" ? "󰠃" : res.model.kind === "album" ? "󰀥" : "󰲸"
            }
            Column {
                anchors.left: rCover.right; anchors.leftMargin: Config.gapItem
                anchors.right: playBtn.left; anchors.rightMargin: Config.gapItem
                anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Label {
                    width: parent.width
                    text: res.model.name
                    color: rMa.containsMouse || res.selected ? Theme.accent : Theme.fg
                    size: Config.textBody
                }
                Row {
                    width: parent.width; spacing: Config.gapItem
                    Rectangle {
                        visible: root.showTags && (res.model.tag || "") !== ""
                        width: tagText.implicitWidth + 2 * Config.gapTight; height: Config.iconMd; radius: Config.radiusSmall
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.cardBg
                        border.color: Theme.borderColor; border.width: 1
                        Label {
                            id: tagText; anchors.centerIn: parent
                            text: res.model.tag || ""
                            color: Theme.fgAlpha(Config.alphaSecondary)
                            size: Config.textBadge
                        }
                    }
                    Label {
                        width: parent.width - (tagText.parent.visible ? tagText.parent.width + Config.gapItem : 0)
                        text: res.model.subtitle || ""
                        color: Theme.fgAlpha(Config.alphaSecondary)
                        size: Config.textSmall
                    }
                }
            }
            MouseArea {
                id: rMa; anchors.fill: parent; hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { res.ListView.view.currentIndex = res.index; root.openRow(res.index) }
            }
            // Play directly
            IconButton {
                id: playBtn
                anchors.right: parent.right; anchors.rightMargin: Config.rowPadding
                anchors.verticalCenter: parent.verticalCenter
                z: 2
                visible: rMa.containsMouse || hovered || res.selected
                glyph: "󰐊"; glyphColor: Theme.accent
                tip: "Play"; tipSide: "left"
                onClicked: root.playRow(res.index)
            }
        }
    }
}
