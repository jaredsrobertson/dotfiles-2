import QtQuick
import "../../globals"

// What the music panel browses, without any of how it looks: the source tab,
// search and filter text, the lists (playlists, tracks, search results, artist
// and album pages with their back stack, queue, recently played) and the
// requests that fill them. MusicPlayer lays it out.
//
// The search box belongs to the view: it reports its text in `searchText` and
// through searchEdited(), and shows what setSearchText() gives it (each tab
// and each open playlist or page has its own text).
Item {
    id: root
    visible: false

    property bool active: false                 // panel shown: load, keep fresh
    property string searchText: ""              // what the search box holds now

    signal setSearchText(string text)
    signal notify(string message, bool good)    // toast: error, or confirmation
    signal queueLoaded()

    property string tab: "spotify"              // "spotify" | "youtube" | "recent"

    // Search text per tab (the box shows the active tab's)
    property string spotifySearch: ""
    property string ytSearch: ""
    property string recentFilter: ""

    // Spotify browse state
    property string playlistView: "list"
    property string selectedUri: ""
    property string selectedName: ""
    property int trackTotal: 0
    property int trackOffset: 0
    property bool hasMore: false
    property bool loadingTracks: false
    property bool loadingPlaylists: false
    property bool spotifySearching: false
    property string spotifyError: ""

    property bool ytSearching: false
    property string ytError: ""
    property bool queueLoading: false
    property bool queueReorder: false
    property string resumeHint: ""

    property int _spotifyGen: 0
    property int _ytGen: 0
    property int _queueGen: 0

    // Open playlist filter
    property string playlistFilter: ""
    property bool filtering: false
    property int _filterGen: 0

    readonly property var tabs: [
        { label: "Spotify", value: "spotify", icon: "󰓇" },
        { label: "YouTube", value: "youtube", icon: "󰗃" },
        { label: "Recent", value: "recent", icon: "󰋚" }
    ]

    // =========================================================================
    // Models
    // =========================================================================

    readonly property ListModel playlistModel: ListModel {}
    readonly property ListModel trackModel: ListModel {}
    readonly property ListModel spotifySearchModel: ListModel {}
    readonly property ListModel filterModel: ListModel {}
    readonly property ListModel pageModel: ListModel {}

    // Artist / album page + back stack (playlist -> artist -> album -> back -> back)
    property var navStack: []
    property string pageUri: ""
    property var pageInfo: ({})
    property var pageRows: []
    property bool pageLoading: false
    property string pageFilter: ""
    property int _pageGen: 0
    readonly property ListModel ytSearchModel: ListModel {}
    readonly property ListModel ytRecentModel: ListModel {}
    readonly property ListModel recentModel: ListModel {}
    readonly property ListModel queueModel: ListModel {}

    function fill(model, rows) {
        model.clear();
        rows = rows || [];
        for (let i = 0; i < rows.length; i++) model.append(rows[i]);
    }

    // =========================================================================
    // Loading
    // =========================================================================

    // shell.qml restores the panel after a QuickShell restart, so it can be
    // created already active: load from onCompleted too.
    property bool _complete: false
    onActiveChanged: if (_complete && active) shown()
    Component.onCompleted: { _complete = true; if (active) shown(); }

    function shown() {
        if (playlistModel.count === 0) loadPlaylists();
        loadQueue();
        loadRecent();
        Music.refresh();
    }

    Connections {
        target: Music
        function onUriChanged() { if (root.active) queueRefresh.restart() }
        function onRecentRevisionChanged() { if (root.active) root.loadRecent() }
        function onLibraryRevisionChanged() {
            // Liked Songs changed: refresh its count, and its list if open
            if (!root.active) return;
            root.loadPlaylists();
            if (root.selectedUri === "spotify:liked" && root.playlistView === "tracks") root.openPlaylist(root.selectedUri, root.selectedName, root.trackTotal, false);
        }
        function onErrorRevisionChanged() { root.notify(Music.lastError, false) }
    }
    Timer { id: queueRefresh; interval: 400; onTriggered: root.loadQueue() }

    function loadPlaylists() {
        loadingPlaylists = true; spotifyError = "";
        MusicDaemon.request("playlists", {}, function(d, err) {
            root.loadingPlaylists = false;
            if (err) { root.spotifyError = err; return; }
            root.fill(playlistModel, d);
        });
    }

    function _snapshot() {
        return playlistView === "tracks"
            ? { view: "tracks", uri: selectedUri, name: selectedName, total: trackTotal }
            : { view: playlistView, uri: pageUri, name: pageInfo.name || "", total: 0 };
    }
    function _push(push) {
        if (push && playlistView !== "list") navStack = navStack.concat([_snapshot()]);
    }

    function openPlaylist(uri, name, total, push) {
        _push(push !== false);
        selectedUri = uri; selectedName = name; trackTotal = total;
        playlistView = "tracks";
        trackOffset = 0; hasMore = false;
        trackModel.clear();
        playlistFilter = ""; filterModel.clear();
        setSearchText("");                      // the box now filters this playlist
        loadTracks();
    }

    // Back one level: previous page, else your playlists (search text comes back)
    function backToList() {
        if (navStack.length) {
            let snap = navStack[navStack.length - 1];
            navStack = navStack.slice(0, -1);
            if (snap.view === "tracks") openPlaylist(snap.uri, snap.name, snap.total, false);
            else openPage(snap.view, snap.uri, snap.name, false);
            return;
        }
        playlistView = "list";
        playlistFilter = ""; filterModel.clear();
        setSearchText(spotifySearch);           // global search comes back
    }

    function openPage(kind, uri, name, push) {
        _push(push !== false);
        let gen = ++_pageGen;
        playlistView = kind; pageUri = uri;
        pageInfo = { name: name || "", image: "", subtitle: "" };
        pageRows = []; pageModel.clear(); pageFilter = ""; pageLoading = true;
        setSearchText("");                      // the box now filters this page
        let row = (r, section) => ({
            kind: r.kind || "track", name: r.name || "", uri: r.uri || "", tag: r.tag || "",
            subtitle: r.subtitle || "", image: r.image || "", artist: r.artist || "",
            album: r.album || "", duration: r.duration || 0, source: "spotify",
            total: r.total || 0, position: r.position || 0, section: section });
        if (kind === "artist") {
            MusicDaemon.request("artist_page", { uri: uri }, function(d, err) {
                if (gen !== root._pageGen) return;
                root.pageLoading = false;
                if (err) { root.notify(err, false); return; }
                root.pageInfo = { name: d.artist.name, image: d.artist.image, subtitle: "Artist" };
                root.pageRows = d.tracks.map(t => row(t, "Popular"))
                    .concat(d.releases.map(r => row(r, "Albums, singles & EPs")));
                root.applyPageFilter();
            });
        } else {
            MusicDaemon.request("album_page", { uri: uri }, function(d, err) {
                if (gen !== root._pageGen) return;
                root.pageLoading = false;
                if (err) { root.notify(err, false); return; }
                let a = d.album;
                root.pageInfo = { name: a.name, image: a.image, artistUri: a.artist_uri, artistName: a.artist,
                    subtitle: [a.tag, a.artist_uri ? "%ARTIST%" : a.artist, a.year]
                              .filter(x => x).join(" · ") };
                root.pageRows = d.tracks.map(t => row(t, ""));
                root.applyPageFilter();
            });
        }
    }

    function applyPageFilter() {
        let words = pageFilter.toLowerCase().split(/\s+/).filter(w => w);
        let rows = pageRows.filter(r => {
            let hay = (r.name + " " + r.artist + " " + r.subtitle).toLowerCase();
            return words.every(w => hay.includes(w));
        });
        fill(pageModel, rows);
    }

    // Artist page: songs play as a list (the top 20 from the one clicked)
    function playFromPage(i) {
        let r = pageModel.get(i);
        if (r.kind !== "track") { Music.playContext(r.uri, "", 0, false, 0); return; }
        if (playlistView === "album") { Music.playContext(pageUri, r.uri, r.position, false, 0); return; }
        let uris = pageRows.filter(x => x.kind === "track").map(x => x.uri);
        Music.playUris(uris, Math.max(0, uris.indexOf(r.uri)));
    }

    function playResult(i) {
        let r = spotifySearchModel.get(i);
        if (r.kind === "track") Music.play(r.uri);
        else Music.playContext(r.uri, "", 0, false, 0);
    }

    function openResult(row) {
        if (row.kind === "playlist") openPlaylist(row.uri, row.name, row.total || 0);
        else if (row.kind === "artist" || row.kind === "album") openPage(row.kind, row.uri, row.name);
    }

    Connections {
        target: MusicView
        // Artist / album names under the cover
        function onOpenPage(kind, uri, name) {
            if (!root.active) return;
            MusicView.focusMode = false;
            if (!MusicView.colBrowse) MusicView.toggleColumn("browse");
            root.tab = "spotify";
            root.openPage(kind, uri, name);
        }
    }

    function loadTracks() {
        if (loadingTracks && trackOffset > 0) return;
        let uri = selectedUri, offset = trackOffset;
        loadingTracks = true;
        MusicDaemon.request("playlist_tracks", { uri: uri, offset: offset, limit: 50 }, function(d, err) {
            if (root.selectedUri !== uri) return;            // another playlist opened meanwhile
            root.loadingTracks = false;
            if (err) { root.notify(err, false); return; }
            if (offset === 0) trackModel.clear();
            for (let i = 0; i < d.tracks.length; i++) trackModel.append(d.tracks[i]);
            root.trackTotal = d.total;
            root.trackOffset = offset + 50;
            root.hasMore = d.has_more;
        });
    }

    function loadMore() { if (hasMore && !loadingTracks) loadTracks() }

    function loadQueue() {
        let gen = ++_queueGen;
        queueLoading = true;
        MusicDaemon.request("queue", { limit: 50 }, function(d, err) {
            if (gen !== root._queueGen) return;
            root.queueLoading = false;
            if (err || !d) return;
            root.fill(queueModel, d.tracks);
            root.queueReorder = !!d.reorder;
            root.queueLoaded();
        });
    }

    function loadRecent() {
        MusicDaemon.request("recent", { limit: 200 }, function(d, err) {
            if (err || !d) return;
            let all = [], yt = [];
            let q = root.recentFilter.toLowerCase();
            for (let i = 0; i < d.length; i++) {
                let r = { name: d[i].name || "", artist: d[i].artist || "", uri: d[i].uri || "",
                          image: d[i].image || "", ts: d[i].ts || 0 };
                if (r.uri.startsWith("yt:")) yt.push(r);
                if (!q || r.name.toLowerCase().includes(q) || r.artist.toLowerCase().includes(q)) all.push(r);
            }
            root.fill(recentModel, all);
            root.fill(ytRecentModel, yt.slice(0, 50));
            root.resumeHint = d.length ? d[0].name : "";
        });
    }

    // --- Search (debounced; generation guards drop stale answers) ---
    Timer {
        id: spotifyDebounce; interval: 400
        onTriggered: {
            let gen = ++root._spotifyGen, q = root.spotifySearch;
            root.spotifySearching = true;
            MusicDaemon.request("search", { query: q }, function(d, err) {
                if (gen !== root._spotifyGen) return;
                root.spotifySearching = false;
                root.spotifyError = err || "";
                root.fill(spotifySearchModel, err ? [] : d);
            });
        }
    }
    Timer {
        id: filterDebounce; interval: 150
        onTriggered: {
            let gen = ++root._filterGen, q = root.playlistFilter, uri = root.selectedUri;
            root.filtering = true;
            MusicDaemon.request("playlist_filter", { uri: uri, query: q }, function(d, err) {
                if (gen !== root._filterGen) return;
                root.filtering = false;
                if (err) { root.notify(err, false); return; }
                root.fill(filterModel, d);
            });
        }
    }
    Timer {
        id: ytDebounce; interval: 500
        onTriggered: {
            let gen = ++root._ytGen, q = root.ytSearch;
            root.ytSearching = true;
            MusicDaemon.request("yt_search", { query: q }, function(d, err) {
                if (gen !== root._ytGen) return;
                root.ytSearching = false;
                root.ytError = err || "";
                root.fill(ytSearchModel, err ? [] : d);
            });
        }
    }

    function searchEdited(text) {
        if (tab === "spotify" && (playlistView === "artist" || playlistView === "album")) {
            pageFilter = text;
            applyPageFilter();
        } else if (tab === "spotify" && playlistView === "tracks") {
            playlistFilter = text; _filterGen++;
            if (text === "") { filterDebounce.stop(); filterModel.clear(); filtering = false; }
            else { filtering = true; filterDebounce.restart(); }
        } else if (tab === "spotify") {
            if (text === spotifySearch && spotifySearchModel.count > 0) return;   // restored text
            spotifySearch = text; _spotifyGen++;
            if (text.length < 2) { spotifyDebounce.stop(); spotifySearchModel.clear(); spotifySearching = false; }
            else { spotifySearching = true; spotifyDebounce.restart(); }
        } else if (tab === "youtube") {
            ytSearch = text; _ytGen++;
            if (text.length < 2) { ytDebounce.stop(); ytSearchModel.clear(); ytSearching = false; }
            else { ytSearching = true; ytDebounce.restart(); }
        } else {
            recentFilter = text;
            loadRecent();
        }
    }

    onTabChanged: {
        setSearchText(tab === "spotify" ? (playlistView === "tracks" ? playlistFilter
                                           : playlistView === "list" ? spotifySearch : pageFilter)
                      : tab === "youtube" ? ytSearch : recentFilter);
    }

    // =========================================================================
    // Actions
    // =========================================================================

    function queueTrack(uri) {
        MusicDaemon.request("queue_add", { uri: uri }, function(d, err) {
            if (err) { root.notify(err, false); return; }
            root.notify("Added to queue", true);
            root.loadQueue();
        });
    }

    // Play from the open view (rows of SpotifyBrowser)
    function playInPlaylist(uri, position) { Music.playContext(selectedUri, uri, position, false, 0) }

    function playAll(shuffle) {
        if (playlistView === "tracks") Music.playContext(selectedUri, "", 0, shuffle, trackTotal);
        else if (playlistView === "album") Music.playContext(pageUri, "", 0, shuffle, pageRows.length);
        else if (shuffle) Music.playContext(pageUri, "", 0, true, 0);      // artist: Spotify shuffles them
        else Music.playUris(pageRows.filter(x => x.kind === "track").map(x => x.uri), 0);
    }

    function queuePlay(position, uri) {
        MusicDaemon.request("queue_play", { position: position, uri: uri }, function(d, err) {
            if (err) root.notify(err, false);
        });
    }
    function queueMove(from, to) {
        MusicDaemon.request("queue_move", { frm: from, to: to }, function(d, err) {
            if (err) root.notify(err, false);
            root.loadQueue();
        });
    }

    // Esc / Backspace: clear the search text, else one level up. False at the top.
    function back() {
        if (searchText !== "") { setSearchText(""); return true; }
        if (tab === "spotify" && playlistView !== "list") { backToList(); return true; }
        return false;
    }

    function cycleTab(delta) {
        let i = tabs.findIndex(t => t.value === tab);
        tab = tabs[(i + delta + tabs.length) % tabs.length].value;
    }

    // Text shown in the empty search box
    readonly property string searchHint:
        tab === "spotify" ? (playlistView === "tracks" ? "Filter " + selectedName + "…"
                             : playlistView === "list" ? "Search Spotify…"
                             : "Filter " + (pageInfo.name || "") + "…")
        : tab === "youtube" ? "Search YouTube or paste a link…" : "Filter recently played…"
}
