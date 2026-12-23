import QtQuick
import Quickshell.Widgets
import "../../globals/util.js" as Util
import "../../globals"
import "../controls"

// Spotify tab. Views: "list" (your playlists, or search results while the
// box has text), "tracks" (an open playlist), "artist" (top songs + albums,
// singles, EPs), "album" (tracklist). MusicBrowse owns the view stack and the
// models; this draws them. Keyboard: activeListView() / activateCurrent().
Item {
    id: root
    clip: true

    property MusicBrowse browse
    property bool selectionVisible: false

    // What is drawn, from the browse model
    readonly property ListModel playlistModel: browse.playlistModel
    readonly property ListModel trackModel: browse.trackModel
    readonly property ListModel searchModel: browse.spotifySearchModel   // rows with kind: track | artist | album | playlist
    readonly property ListModel filterModel: browse.filterModel          // open playlist, filtered
    readonly property ListModel pageModel: browse.pageModel              // artist / album page rows (ResultsList)
    readonly property var pageInfo: browse.pageInfo                      // { name, image, subtitle, artistUri, artistName }
    readonly property bool pageLoading: browse.pageLoading
    readonly property string filterQuery: browse.playlistFilter
    readonly property bool filtering: browse.filtering
    readonly property string searchQuery: browse.spotifySearch
    readonly property string playlistView: browse.playlistView           // "list" | "tracks" | "artist" | "album"
    readonly property string selectedName: browse.selectedName
    readonly property int trackTotal: browse.trackTotal
    readonly property bool loadingPlaylists: browse.loadingPlaylists
    readonly property bool loadingTracks: browse.loadingTracks
    readonly property bool searching: browse.spotifySearching
    readonly property bool hasMore: browse.hasMore
    readonly property string error: browse.spotifyError

    // What a row does
    function searchPlay(i)  { browse.playResult(i) }                     // song plays, others play directly
    function searchOpen(i)  { browse.openResult(searchModel.get(i)) }    // artist / album / playlist page
    function searchQueue(i) { browse.queueTrack(searchModel.get(i).uri) }
    function pagePlay(i)    { browse.playFromPage(i) }
    function pageOpen(i)    { let r = pageModel.get(i); browse.openPage(r.kind, r.uri, r.name) }
    function pageQueue(i)   { browse.queueTrack(pageModel.get(i).uri) }
    function openArtist(uri, name) { browse.openPage("artist", uri, name) }      // album header artist link
    function playInPlaylist(uri, position) { browse.playInPlaylist(uri, position) }
    function queueTrack(uri) { browse.queueTrack(uri) }
    function openPlaylist(uri, name, total) { browse.openPlaylist(uri, name, total) }
    function backToList() { browse.backToList() }
    function loadMore() { browse.loadMore() }
    function playAll(shuffle) { browse.playAll(shuffle) }

    readonly property bool inSearch: playlistView === "list" && searchQuery.length >= 2
    readonly property bool inFilter: playlistView === "tracks" && filterQuery.length > 0
    readonly property bool inPage: playlistView === "artist" || playlistView === "album"
    readonly property bool hasHeader: playlistView !== "list"

    function activeListView() {
        if (inSearch) return searchList;
        if (inPage) return pageList;
        if (inFilter) return filterList;
        return playlistView === "tracks" ? trackList : playlistList;
    }

    function activateCurrent(queue) {
        let lv = activeListView();
        if (lv === searchList || lv === pageList) { lv.activateCurrent(queue); return; }
        if (lv.currentIndex < 0 || lv.currentIndex >= lv.count) return;
        let row = lv.model.get(lv.currentIndex);
        if (lv === playlistList) { if (!queue) openPlaylist(row.uri, row.name, row.total); return; }
        if (queue) queueTrack(row.uri);
        else playInPlaylist(row.uri, row.position);
    }

    function scrollToNowPlaying() {
        let lv = inPage ? pageList : trackList;
        for (let i = 0; i < lv.count; i++) {
            if (lv.model.get(i).uri === Music.uri) {
                lv.currentIndex = i;
                lv.positionViewAtIndex(i, ListView.Center);
                return;
            }
        }
    }

    // --- Header: status, or playlist title + actions ---
    Item {
        id: header
        anchors.top: parent.top
        width: parent.width
        height: root.hasHeader ? (root.inPage ? 52 : 40) : (statusLine.text !== "" ? 26 : 0)
        visible: height > 0

        Row {
            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
            anchors.right: chips.left; anchors.rightMargin: 8
            spacing: 8
            visible: root.hasHeader

            Rectangle {
                width: 28; height: 28; radius: height / 2
                anchors.verticalCenter: parent.verticalCenter
                color: backMa.containsMouse ? Theme.hoverBg : "transparent"
                Text { anchors.centerIn: parent; text: "󰅁"; color: Theme.fgAlpha(Config.alphaSecondary); font.family: Theme.fontFamily; font.pixelSize: Config.iconMd }
                // Signal, not assignment: writing playlistView here would break
                // the binding MusicMenu owns.
                MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.backToList() }
                Tooltip { text: "Back  (Esc)"; shown: backMa.containsMouse; side: "below"; align: "start" }
            }
            // Page image: round for artists
            ClippingRectangle {
                visible: root.inPage
                width: 44; height: 44
                anchors.verticalCenter: parent.verticalCenter
                radius: root.playlistView === "artist" ? 22 : Config.radiusCard
                color: Theme.cardBg
                Image {
                    anchors.fill: parent; source: root.pageInfo.image || ""
                    sourceSize.width: 88; sourceSize.height: 88
                    fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 36 - (root.inPage ? 52 : 0)
                Text {
                    text: root.inPage ? (root.pageInfo.name || "") : root.selectedName; textFormat: Text.PlainText; color: Theme.fg
                    font.family: Theme.fontFamily; font.pixelSize: root.inPage ? Config.textHeader : Config.textBody; font.weight: Font.DemiBold
                    width: parent.width; elide: Text.ElideRight
                }
                LinkLine {
                    id: pageSub
                    width: parent.width
                    color: Theme.fgAlpha(Config.alphaMeta); pixelSize: Config.textMeta
                    readonly property string plain: {
                        if (root.inFilter) return root.filtering ? "Filtering…"
                            : (root.filterModel.count === 0 ? "No matches" : "");
                        if (root.inPage) return root.pageLoading ? "Loading…" : (root.pageInfo.subtitle || "");
                        return root.loadingTracks && root.trackModel.count === 0 ? "Loading…" : root.trackTotal + " tracks";
                    }
                    // Album pages: "%ARTIST%" in the subtitle becomes a link to the artist
                    parts: {
                        let i = plain.indexOf("%ARTIST%");
                        if (i < 0 || !root.pageInfo.artistUri) return [{ text: plain }];
                        return [{ text: plain.slice(0, i) },
                                { text: root.pageInfo.artistName || "", href: "artist" },
                                { text: plain.slice(i + 8) }];
                    }
                    visible: plain !== ""
                    onActivated: root.openArtist(root.pageInfo.artistUri, root.pageInfo.artistName)
                }
            }
        }

        // Status only: loading, searching, nothing found, errors (no counts)
        Text {
            id: statusLine
            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
            visible: !root.hasHeader
            text: {
                if (root.error) return root.error;
                if (root.inSearch) return root.searching ? "Searching…"
                    : (root.searchModel.count === 0 ? "No results" : "");
                if (root.loadingPlaylists && root.playlistModel.count === 0) return "Loading playlists…";
                return "";
            }
            color: root.error ? Theme.red : Theme.fgAlpha(Config.alphaMuted)
            font.family: Theme.fontFamily; font.pixelSize: Config.textMeta
            width: root.width; elide: Text.ElideRight
        }

        Row {
            id: chips
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            visible: root.hasHeader

            Repeater {
                model: [
                    { icon: "󰐎", label: "Now", act: "now" },
                    { icon: "󰒝", label: "Shuffle", act: "shuffle" },
                    { icon: "󰐊", label: "Play", act: "play" }
                ]
                Rectangle {
                    required property var modelData
                    visible: modelData.act !== "now" || (Music.uri !== "" && root.playlistView !== "artist")
                    width: chipRow.implicitWidth + 16; height: 26; radius: height / 2
                    color: modelData.act === "play" ? (chipMa.containsMouse ? Theme.accent : Theme.accentAlpha(0.85))
                         : (chipMa.containsMouse ? Theme.hoverBg : Theme.cardBg)
                    Row {
                        id: chipRow; anchors.centerIn: parent; spacing: 4
                        Text { text: modelData.icon; color: modelData.act === "play" ? Theme.bg : Theme.fg; font.family: Theme.fontFamily; font.pixelSize: Config.iconSm; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData.label; color: modelData.act === "play" ? Theme.bg : Theme.fg; font.family: Theme.fontFamily; font.pixelSize: Config.textMeta; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: chipMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.act === "now") root.scrollToNowPlaying();
                            else root.playAll(modelData.act === "shuffle");
                        }
                    }
                    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
                }
            }
        }
    }

    Item {
        id: listArea
        anchors.top: header.bottom; anchors.topMargin: header.visible ? Config.gapItem : 0
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom

        // --- Playlists ---
        ListView {
            id: playlistList
            SmoothScroll { flickable: playlistList }
            anchors.fill: parent
            visible: root.playlistView === "list" && !root.inSearch
            model: root.playlistModel
            spacing: 2; clip: true; interactive: false
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: plDel
                required property int index
                required property string name
                required property string uri
                required property string owner
                required property int total
                required property string image
                width: ListView.view.width; height: 52
                property bool liked: uri === "spotify:liked"
                property bool selected: root.selectionVisible && ListView.isCurrentItem

                Rectangle {
                    anchors.fill: parent; radius: Config.radiusControl
                    color: plDel.selected ? Theme.hoverBg
                         : plMa.containsMouse ? Theme.hoverBg : "transparent"
                    border.color: plDel.selected ? Theme.accentAlpha(0.5) : "transparent"; border.width: 1
                    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
                }

                Rectangle {
                    id: plCover
                    anchors.left: parent.left; anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40; height: 40; radius: Config.radiusCard; clip: true
                    gradient: plDel.liked ? likedGrad : null
                    color: Theme.cardBg
                    Gradient {
                        id: likedGrad
                        GradientStop { position: 0.0; color: Theme.accent }
                        GradientStop { position: 1.0; color: Theme.accentAlpha(0.35) }
                    }
                    Image {
                        id: plImg; anchors.fill: parent
                        source: plDel.image
                        sourceSize.width: 80; sourceSize.height: 80
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true; cache: true; smooth: true
                        visible: status === Image.Ready
                    }
                    Text {
                        anchors.centerIn: parent; visible: !plImg.visible
                        text: plDel.liked ? "󰋑" : "󰲸"
                        color: plDel.liked ? Theme.bg : Theme.fgAlpha(Config.alphaSecondary)
                        font.family: Theme.fontFamily; font.pixelSize: Config.iconLg
                    }
                }

                Column {
                    anchors.left: plCover.right; anchors.leftMargin: 12
                    anchors.right: parent.right; anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: plDel.name; textFormat: Text.PlainText
                        color: plMa.containsMouse || plDel.selected ? Theme.accent : Theme.fg
                        font.family: Theme.fontFamily; font.pixelSize: Config.textBody
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: (plDel.owner ? "by " + plDel.owner + "  ·  " : "") + plDel.total + " tracks"
                        color: Theme.fgAlpha(Config.alphaMeta)
                        font.family: Theme.fontFamily; font.pixelSize: Config.textMeta
                    }
                }

                MouseArea {
                    id: plMa; anchors.fill: parent; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { plDel.ListView.view.currentIndex = plDel.index; root.openPlaylist(plDel.uri, plDel.name, plDel.total); }
                }
            }
        }

        // --- Playlist tracks ---
        ListView {
            id: trackList
            SmoothScroll { flickable: trackList }
            anchors.fill: parent
            visible: root.playlistView === "tracks" && !root.inFilter
            model: root.trackModel
            spacing: 1; clip: true; reuseItems: true; interactive: false
            boundsBehavior: Flickable.StopAtBounds

            onContentYChanged: {
                if (root.hasMore && !root.loadingTracks && contentHeight > height
                        && contentHeight - (contentY + height) < 200)
                    root.loadMore();
            }

            delegate: TrackDelegate {
                required property int index
                required property var model
                width: ListView.view.width
                trackName: model.name; trackArtist: model.artist
                trackUri: model.uri; image: model.image
                meta: model.duration > 0 ? Util.clock(model.duration) : ""
                selected: root.selectionVisible && ListView.isCurrentItem
                onPlayTrack: { ListView.view.currentIndex = index; root.playInPlaylist(model.uri, model.position) }
                onQueueTrack: root.queueTrack(model.uri)
            }

            footer: Item {
                width: ListView.view ? ListView.view.width : 0
                height: root.loadingTracks && root.trackModel.count > 0 ? 32 : 0
                Text {
                    anchors.centerIn: parent; visible: parent.height > 0
                    text: "Loading more…"; color: Theme.fgAlpha(Config.alphaMuted)
                    font.family: Theme.fontFamily; font.pixelSize: Config.textMeta
                }
            }
        }

        // --- Open playlist, filtered ---
        ListView {
            id: filterList
            SmoothScroll { flickable: filterList }
            anchors.fill: parent
            visible: root.inFilter
            model: root.filterModel
            spacing: 1; clip: true; reuseItems: true; interactive: false
            boundsBehavior: Flickable.StopAtBounds

            delegate: TrackDelegate {
                required property int index
                required property var model
                width: ListView.view.width
                trackName: model.name; trackArtist: model.artist
                trackUri: model.uri; image: model.image
                meta: model.duration > 0 ? Util.clock(model.duration) : ""
                selected: root.selectionVisible && ListView.isCurrentItem
                onPlayTrack: { ListView.view.currentIndex = index; root.playInPlaylist(model.uri, model.position) }
                onQueueTrack: root.queueTrack(model.uri)
            }
        }

        // --- Search: one ranked list ---
        ResultsList {
            id: searchList
            anchors.fill: parent
            visible: root.inSearch
            model: root.searchModel
            selectionVisible: root.selectionVisible
            onPlayRow: function(i) { root.searchPlay(i) }
            onOpenRow: function(i) { root.searchOpen(i) }
            onQueueRow: function(i) { root.searchQueue(i) }
        }

        // --- Artist page (Popular / Albums, singles & EPs) and album page ---
        ResultsList {
            id: pageList
            anchors.fill: parent
            visible: root.inPage
            model: root.pageModel
            sectioned: root.playlistView === "artist"
            numbered: root.playlistView === "album"
            selectionVisible: root.selectionVisible
            onPlayRow: function(i) { root.pagePlay(i) }
            onOpenRow: function(i) { root.pageOpen(i) }
            onQueueRow: function(i) { root.pageQueue(i) }
        }
    }
}
