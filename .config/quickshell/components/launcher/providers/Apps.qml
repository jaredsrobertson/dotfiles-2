import QtQuick
import Quickshell
import Quickshell.Io
import "../../../globals"

// Launcher provider: installed applications, recently launched first.
//
// Apps come from Quickshell's desktop-entry index (follows installs and
// removals live; Hidden / NoDisplay entries are already left out).
// Launch argv: a GUI app by desktop id through uwsm when the session runs
// under it (hypr/session.lua exports DOTFILES_UWSM), else its Exec line with
// field codes stripped; Terminal=true apps in kitty. DesktopEntry.execute()
// is not used: it ignores Terminal=true.
Item {
    id: root

    property var results: []
    readonly property bool busy: false
    readonly property int limit: 50
    readonly property int historySize: 200

    readonly property bool uwsm: (Quickshell.env("DOTFILES_UWSM") || "") !== ""

    property var _apps: []             // launcher items, sorted by name
    property var _launched: []         // labels, oldest first (the history file)
    property string _query: ""

    function search(query) {
        _query = query;
        let q = query.toLowerCase(), out;
        if (q === "") {
            // Most recent first, once each, then the rest by name.
            let byLabel = {}, seen = {}, recent = [];
            for (let a of _apps) if (!byLabel[a.label]) byLabel[a.label] = a;
            for (let i = _launched.length - 1; i >= 0; i--) {
                let a = byLabel[_launched[i]];
                if (a && !seen[a.label]) { seen[a.label] = true; recent.push(a); }
            }
            out = recent.concat(_apps.filter(a => !seen[a.label]));
        } else {
            // Name starts with the query first, then contains it.
            let starts = a => a.label.toLowerCase().startsWith(q);
            out = _apps.filter(a => a.label.toLowerCase().includes(q))
                       .sort((a, b) => (starts(b) - starts(a)) || a.label.localeCompare(b.label));
        }
        results = out.slice(0, limit);
    }

    // Opening the launcher: pick up history written by another instance.
    function refresh() { history.reload() }

    function record(label) {
        _launched = _launched.concat([label]).slice(-historySize);
        history.setText(_launched.join("\n") + "\n");
    }

    function _argv(entry) {
        let exec = (entry.execString || "").replace(/ %[fFuUdDnNickvm]/g, "");
        if (entry.runInTerminal) return ["kitty", "-e", "bash", "-c", exec];
        if (uwsm && entry.id) return [entry.id.endsWith(".desktop") ? entry.id : entry.id + ".desktop"];
        return ["bash", "-c", exec];
    }

    function _index() {
        let apps = [];
        let entries = DesktopEntries.applications.values;
        for (let i = 0; i < entries.length; i++) {
            let e = entries[i];
            if (!e || !e.name) continue;
            apps.push({ label: e.name, sublabel: "", glyph: "", argv: _argv(e),
                        app: true, record: true, confirm: "" });
        }
        apps.sort((a, b) => a.label.toLowerCase().localeCompare(b.label.toLowerCase()));
        _apps = apps;
        search(_query);
    }

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { root._index() }
    }
    Component.onCompleted: _index()

    FileView {
        id: history
        path: Config.stateDir + "/launcher-history"
        blockLoading: true
        printErrors: false
        onLoaded: {
            root._launched = text().split("\n").filter(l => l !== "").slice(-root.historySize);
            if (root._query === "") root.search("");
        }
    }
}
