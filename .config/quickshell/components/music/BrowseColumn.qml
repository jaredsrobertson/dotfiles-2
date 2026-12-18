import QtQuick
import "../../globals"
import "../controls"

// Middle column of the music panel: source tabs (Spotify / YouTube / Recent),
// the search box, and the list of the chosen source.
Item {
    id: root

    property MusicBrowse browse
    property bool selectionVisible: false       // keyboard selection shown

    signal collapse()
    signal keyPressed(var event)

    // The list of the chosen source: activeListView(), activateCurrent(queue)
    readonly property var list: browse.tab === "spotify" ? spotify : browse.tab === "youtube" ? youtube : recent

    function focusSearch() { search.focusInput() }

    CollapseButton {
        id: collapseBtn
        anchors.right: parent.right; anchors.top: parent.top
        icon: "󰅁"
        onClicked: root.collapse()
    }

    Row {
        id: tabRow
        anchors.top: parent.top; anchors.left: parent.left
        anchors.right: collapseBtn.left; anchors.rightMargin: Config.gapTight
        spacing: Config.gapTight
        Repeater {
            model: root.browse.tabs
            TabButton {
                required property var modelData
                width: (tabRow.width - 2 * tabRow.spacing) / 3
                icon: modelData.icon; label: modelData.label
                selected: root.browse.tab === modelData.value
                // Spotify and YouTube keep their brand color
                iconColor: modelData.value === "spotify" ? Theme.green : modelData.value === "youtube" ? Theme.red
                         : (selected ? Theme.accent : Theme.fgAlpha(Config.alphaSecondary))
                onClicked: root.browse.tab = modelData.value
            }
        }
    }

    SearchBox {
        id: search
        anchors.top: tabRow.bottom; anchors.topMargin: Config.gapItem
        width: parent.width
        hint: root.browse.searchHint
        onEdited: function(text) { root.browse.searchEdited(text) }
        onKeyPressed: function(event) { root.keyPressed(event) }
    }
    Binding { target: root.browse; property: "searchText"; value: search.text }
    Connections {
        target: root.browse
        function onSetSearchText(text) { search.text = text }
    }

    Item {
        anchors.top: search.bottom; anchors.topMargin: Config.gapBlock
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        clip: true

        SpotifyBrowser {
            id: spotify
            anchors.fill: parent
            visible: root.browse.tab === "spotify"
            browse: root.browse
            selectionVisible: root.selectionVisible
        }

        TrackList {
            id: youtube
            readonly property bool searching: root.browse.ytSearch.length >= 2
            anchors.fill: parent
            visible: root.browse.tab === "youtube"
            model: searching ? root.browse.ytSearchModel : root.browse.ytRecentModel
            selectionVisible: root.selectionVisible
            statusIsError: root.browse.ytError !== ""
            statusText: {
                if (root.browse.ytError) return root.browse.ytError;
                if (searching)
                    return root.browse.ytSearching ? "Searching…" : (root.browse.ytSearchModel.count ? "" : "No results");
                return root.browse.ytRecentModel.count ? "Played recently" : "";
            }
            emptyText: searching ? "" : "Search YouTube, or paste a video link"
            onPlayTrack: function(uri) { Music.play(uri) }
            onQueueTrack: function(uri) { root.browse.queueTrack(uri) }
        }

        TrackList {
            id: recent
            anchors.fill: parent
            visible: root.browse.tab === "recent"
            model: root.browse.recentModel
            metaMode: "ago"
            selectionVisible: root.selectionVisible
            statusText: ""
            emptyText: root.browse.recentFilter ? "Nothing matches" : "Tracks you play show up here"
            onPlayTrack: function(uri) { Music.play(uri) }
            onQueueTrack: function(uri) { root.browse.queueTrack(uri) }
        }

        // More below: fade the bottom edge of the shown list
        Rectangle {
            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
            height: Config.controlSm; z: 10
            visible: {
                let lv = root.list.activeListView();
                return lv && lv.visible && lv.contentHeight > lv.height && !lv.atYEnd;
            }
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Theme.panelBg }
            }
        }
    }
}
