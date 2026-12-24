import QtQuick
import Quickshell
import Quickshell.Io
import "../../../globals"

// Launcher provider: installed applications.
//   match(query)   name starts with the query first, then contains it
//   recent         last launched first; the rest by name fill it up
//
// Apps come from Quickshell's desktop-entry index (follows installs and
// removals live; Hidden / NoDisplay entries are already left out).
// Launch argv: a GUI app by desktop id through uwsm when the session runs
// under it (hypr/session.lua exports DOTFILES_UWSM), else its Exec line with
// field codes stripped; Terminal=true apps in kitty. DesktopEntry.execute()
// is not used: it ignores Terminal=true.
Item {
    id: root

    readonly property int historySize: 200

    property var _apps: []             // launcher items, sorted by name
    property var _launched: []         // labels, oldest first (the history file)

    readonly property var recent: {
        let byLabel = {}, seen = {}, out = [];
        for (let a of _apps) if (!byLabel[a.label]) byLabel[a.label] = a;
        for (let i = _launched.length - 1; i >= 0; i--) {
            let a = byLabel[_launched[i]];
            if (a && !seen[a.label]) { seen[a.label] = true; out.push(a); }
        }
        return out.concat(_apps.filter(a => !seen[a.label]));
    }

    function match(query) {
        let q = query.toLowerCase();
        let starts = a => a.label.toLowerCase().startsWith(q);
        return _apps.filter(a => a.label.toLowerCase().includes(q))
                    .sort((a, b) => (starts(b) - starts(a)) || a.label.localeCompare(b.label));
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
        if (Config.uwsm && entry.id) return [entry.id.endsWith(".desktop") ? entry.id : entry.id + ".desktop"];
        return ["bash", "-c", exec];
    }

    function _index() {
        let apps = [];
        let entries = DesktopEntries.applications.values;
        for (let i = 0; i < entries.length; i++) {
            let e = entries[i];
            if (!e || !e.name) continue;
            apps.push({ group: "Apps", label: e.name, argv: _argv(e), app: true, record: true });
        }
        apps.sort((a, b) => a.label.toLowerCase().localeCompare(b.label.toLowerCase()));
        _apps = apps;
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
        onLoaded: root._launched = text().split("\n").filter(l => l !== "").slice(-root.historySize)
    }
}
