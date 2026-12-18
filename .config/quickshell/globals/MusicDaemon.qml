pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The pipe to scripts/music-daemon.py: one long-running process, JSON lines.
// Started on first use, restarted when it exits.
//
//   MusicDaemon.request("playlists", {}, function(data, error) { ... })
//
// cb(data, error): error is "" on success. A failed request without a
// callback is reported through failed(error). Pushed events arrive as
// event(name, data): "status", "recent", "library".
Singleton {
    id: root

    signal event(string name, var data)
    signal failed(string error)
    signal started()
    signal stopped()

    property var _pending: ({})        // request id -> callback or null
    property int _nextId: 1
    property var _outbox: []           // lines written before the daemon was up
    property bool _ready: false        // daemon started; stdin writable

    function request(cmd, args, cb) {
        let id = _nextId++;
        _pending[id] = cb || null;
        let line = JSON.stringify({ id: id, cmd: cmd, args: args || {} }) + "\n";
        if (_ready) daemon.write(line);
        else { _outbox.push(line); daemon.running = true; }
        return id;
    }

    function _onLine(line) {
        let msg;
        try { msg = JSON.parse(line); } catch (e) { return; }
        if (msg.event !== undefined) { event(msg.event, msg.data); return; }
        if (msg.id === undefined) return;
        let cb = _pending[msg.id];
        delete _pending[msg.id];
        if (cb) cb(msg.ok ? msg.data : null, msg.ok ? "" : (msg.error || "failed"));
        else if (!msg.ok) failed(msg.error || "failed");
    }

    Process {
        id: daemon
        command: ["python3", "-u", Config.scriptsDir + "/music-daemon.py"]
        running: true
        stdinEnabled: true
        stdout: SplitParser { onRead: data => root._onLine(data) }
        stderr: SplitParser { onRead: data => console.warn("music-daemon:", data) }
        onStarted: {
            root._ready = true;
            let queued = root._outbox; root._outbox = [];
            for (let i = 0; i < queued.length; i++) daemon.write(queued[i]);
            root.started();
        }
        onExited: {
            root._ready = false;
            // Fail whatever was in flight, then come back (crash or reload).
            let pending = root._pending; root._pending = ({});
            for (let id in pending) if (pending[id]) pending[id](null, "music daemon restarted");
            root.stopped();
            restart.start();
        }
    }
    Timer { id: restart; interval: 2000; onTriggered: daemon.running = true }
}
