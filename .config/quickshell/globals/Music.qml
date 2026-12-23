pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// What is playing, and the controls for it. The daemon (MusicDaemon) pushes a
// status on every player change; the bar and the music panel read it here.
//
//   Music.toggle(), Music.play(uri), Music.seek(42), Music.setVolume(60), ...
//
// Volume: on this computer it is the "Music" output's onward stream
// (pipewire.conf.d/50-music-sink.conf), set here through PipeWire; the players
// stay at 100 %. On a remote Spotify device it is that device's volume, set
// through the daemon.
Singleton {
    id: root

    // --- Track ---
    property string playback: "stopped"        // "playing" | "paused" | "stopped"
    readonly property bool active: playback !== "stopped"
    // From the moment a track is requested until audio really runs (YouTube
    // needs several seconds to resolve a stream).
    property bool loading: false
    property string title: ""
    property string artist: ""
    property string album: ""
    property string artUrl: ""
    property string uri: ""
    property string source: ""                  // "spotify" | "yt" | ""
    property int duration: 0                    // seconds
    property real positionMs: 0                 // clock for seek bar + lyrics; ticks while clockWanted
    property bool clockWanted: false            // set by the music panel while it is shown
    property bool shuffled: false
    property bool repeating: false
    property bool single: false
    property bool canReorder: false             // YouTube queue (mpv) only
    property var liked: null                    // true / false / null (unknown, YouTube)
    property var links: null                    // { artists: [{name, uri}], album: {name, uri} }

    // --- Device ---
    property string deviceName: "This computer"
    property bool deviceRemote: false
    property int volume: 80                     // 0-100, of the device in use

    // --- Changes elsewhere ---
    property int recentRevision: 0              // bumps when the history changes
    property int libraryRevision: 0             // bumps when a track is liked / unliked
    property string lastError: ""               // last failed command
    property int errorRevision: 0

    function fail(error) { lastError = error; errorRevision++; }

    // =========================================================================
    // Commands
    // =========================================================================

    function refresh() { MusicDaemon.request("status", {}, function(d) { if (d) root._apply(d) }) }
    function toggle()  { MusicDaemon.request("toggle") }
    function next()    { MusicDaemon.request("next") }
    function prev()    { MusicDaemon.request("prev") }
    function shuffle() { MusicDaemon.request("shuffle") }
    function repeat()  { MusicDaemon.request("repeat") }

    function seek(seconds) {
        _setPosition(seconds * 1000);
        MusicDaemon.request("seek", { seconds: seconds });
    }

    function toggleLike() {
        if (source !== "spotify" || !uri.startsWith("spotify:track:")) return;
        liked = liked !== true;                         // shown at once; status confirms
        MusicDaemon.request("like", { uri: uri, on: liked });
    }

    function _start(cmd, args) {
        loading = true;                                 // shown at once; status clears it
        MusicDaemon.request(cmd, args);
    }
    function play(uri) { _start("play", { uri: uri }) }
    function playUris(uris, index) { _start("play_uris", { uris: uris, index: index || 0 }) }
    function playContext(context, trackUri, index, shuffle, total) {
        _start("play_context", { context: context, track_uri: trackUri || null,
                                 index: index || 0, shuffle: !!shuffle, total: total || 0 });
    }

    // Spotify Connect switch. The button changes at once; the daemon keeps
    // showing the picked device until Spotify's API agrees.
    function transfer(deviceId, name, isLocal, cb) {
        let before = { name: deviceName, remote: deviceRemote };
        deviceName = isLocal ? "This computer" : name;
        deviceRemote = !isLocal;
        MusicDaemon.request("transfer", { device_id: deviceId }, function(d, err) {
            if (err) { deviceName = before.name; deviceRemote = before.remote; root.fail(err); }
            if (cb) cb(d, err);
        });
    }

    // Play by name (computer-agent: "play feliz navidad"). Spotify search, best
    // result first (track, album, playlist or artist); YouTube when Spotify
    // finds nothing or fails. Progress in queryStatus, read over IPC.
    property string queryStatus: ""
    function playQuery(query) {
        queryStatus = "searching: " + query;
        loading = true;
        MusicDaemon.request("search", { query: query }, function(rows, err) {
            if (rows && rows.length) { _playRow(rows[0], "Spotify"); return; }
            MusicDaemon.request("yt_search", { query: query }, function(yrows, yerr) {
                if (yrows && yrows.length) { _playRow(yrows[0], "YouTube"); return; }
                loading = false;
                queryStatus = "error: nothing found for '" + query + "'"
                    + (err ? " (Spotify: " + err + ")" : "") + (yerr ? " (YouTube: " + yerr + ")" : "");
            });
        });
    }
    function _playRow(r, via) {
        if (!r.kind || r.kind === "track") play(r.uri);
        else playContext(r.uri, "", 0, false, 0);
        queryStatus = "playing " + (r.kind || "track") + ": " + r.name
            + (r.artist ? " by " + r.artist : "") + " (" + via + ")";
    }

    // =========================================================================
    // Volume
    // =========================================================================

    readonly property PwNode output: Pipewire.nodes.values.find(n => n.name === "music.output") || null
    PwObjectTracker { objects: root.output ? [root.output] : [] }     // audio.* needs a bound node
    readonly property int outputVolume: output && output.audio ? Math.round(output.audio.volume * 100) : -1

    property real _volumeHoldUntil: 0           // ignore reported volume while dragging
    function _holding() { return Date.now() < _volumeHoldUntil }

    function setVolume(v) {
        v = Math.max(0, Math.min(100, Math.round(v)));
        volume = v;
        _volumeHoldUntil = Date.now() + 1000;
        if (deviceRemote) { MusicDaemon.request("set_volume", { v: v }); return; }
        if (output && output.audio) { output.audio.muted = false; output.audio.volume = v / 100; }
        saved.level = v;
        save.restart();
    }

    // The level outlives PipeWire and session restarts: kept in a file and put
    // back on the output when it (re)appears.
    FileView {
        id: saved
        property int level: -1
        path: Config.homeDir + "/.local/state/music/volume"
        blockLoading: true
        printErrors: false
        onLoaded: { let v = parseInt(text()); if (!isNaN(v)) level = Math.max(0, Math.min(100, v)); }
    }
    Timer { id: save; interval: 500; onTriggered: saved.setText(saved.level + "\n") }

    property bool _restored: false
    onOutputVolumeChanged: {
        if (outputVolume < 0) { _restored = false; return; }            // output gone
        if (!_restored) {
            _restored = true;
            output.audio.muted = false;         // nothing here shows or clears a mute on it
            if (saved.level >= 0 && saved.level !== outputVolume) { output.audio.volume = saved.level / 100; return; }
        }
        if (!deviceRemote && !_holding()) volume = outputVolume;        // changed elsewhere (mixer)
    }
    onDeviceRemoteChanged: if (!deviceRemote && outputVolume >= 0) volume = outputVolume

    // =========================================================================
    // Status
    // =========================================================================

    property real _posBase: 0
    property real _posAt: 0

    function _setPosition(ms) {
        _posBase = ms; _posAt = Date.now(); positionMs = ms;
    }

    function _apply(d) {
        playback = d.state || "stopped";
        title = d.title || "";
        artist = d.artist || "";
        album = d.album || "";
        artUrl = d.art_url || "";
        uri = d.uri || "";
        duration = Math.round(d.duration || 0);
        shuffled = !!d.shuffle;
        repeating = !!d.repeat;
        single = !!d.single;
        loading = !!d.loading;
        source = d.source || "";
        deviceName = d.device ? d.device.name : "This computer";
        deviceRemote = d.device ? !!d.device.remote : false;
        canReorder = !!d.can_reorder;
        liked = d.liked === undefined ? null : d.liked;
        links = d.links || null;
        if (deviceRemote && !_holding() && d.volume !== undefined && d.volume !== null)
            volume = d.volume;
        _setPosition((d.position || 0) * 1000);
    }

    Connections {
        target: MusicDaemon
        function onEvent(name, data) {
            if (name === "status") root._apply(data);
            else if (name === "recent") root.recentRevision++;
            else if (name === "library") root.libraryRevision++;
        }
        function onFailed(error) { root.fail(error) }
        function onStarted() { root.refresh() }
        function onStopped() { root.loading = false }
    }

    // Position clock between pushes (status only arrives on changes).
    Timer {
        interval: 250; repeat: true; triggeredOnStart: true
        running: root.clockWanted && root.playback === "playing" && !root.loading
        onTriggered: {
            let ms = root._posBase + (Date.now() - root._posAt);
            if (root.duration > 0) ms = Math.min(ms, root.duration * 1000);
            root.positionMs = ms;
        }
    }
}
