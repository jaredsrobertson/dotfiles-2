import QtQuick
import Quickshell
import Quickshell.Io
import "../../../globals"

// Launcher provider: files under $HOME by name ("/" or "~/" prefix), through
// fd. Plain text matches literally; * and ? work as wildcards. Opens with
// xdg-open.
Item {
    id: root

    property var results: []
    readonly property bool busy: debounce.running || fd.running
    readonly property int limit: 40
    readonly property int minLength: 2

    // First match wins.
    readonly property var glyphs: [
        [/\/$/, "󰉋"],
        [/\.(jpg|jpeg|png|gif|webp|svg|bmp)$/i, "󰋩"],
        [/\.(mp4|mkv|avi|mov|webm)$/i, "󰕧"],
        [/\.(mp3|flac|ogg|wav|m4a)$/i, "󰎈"],
        [/\.(pdf|doc|docx|odt|txt|md)$/i, "󰈙"],
        [/\.(zip|tar|gz|xz|7z|rar)$/i, "󰗄"],
        [/\.(py|js|ts|rs|go|c|cpp|h|sh|qml|json|yaml|toml|conf)$/i, "󰲋"]
    ]
    function glyph(path) {
        let g = glyphs.find(g => g[0].test(path));
        return g ? g[1] : "󰈔";
    }

    // Wildcard pattern -> regex: everything literal except * and ?.
    function wildcard(pattern) {
        return pattern.replace(/([.+^${}()|[\]\\])/g, "\\$1").replace(/\*/g, ".*").replace(/\?/g, ".");
    }

    property string _pattern: ""

    function search(query) {
        _pattern = query.replace(/^~?\//, "").trim();
        if (_pattern.length < minLength) { debounce.stop(); results = []; return; }
        debounce.restart();
    }

    function refresh() {}

    // A search still running when the query changed runs once more after it.
    property bool _again: false
    Timer {
        id: debounce; interval: 200
        onTriggered: { if (fd.running) root._again = true; else fd.running = true; }
    }

    Process {
        id: fd
        readonly property bool wild: /[*?]/.test(root._pattern)
        command: ["fd", "--hidden", "--color", "never", "--max-results", String(root.limit),
                  wild ? "--regex" : "--fixed-strings", "--",
                  wild ? root.wildcard(root._pattern) : root._pattern, Config.homeDir]
        onExited: if (root._again) { root._again = false; Qt.callLater(() => fd.running = true); }
        stdout: StdioCollector {
            onStreamFinished: {
                root.results = text.split("\n").filter(p => p !== "").map(path => ({
                    label: path.replace(/\/$/, "").split("/").pop(),
                    sublabel: path, glyph: root.glyph(path),
                    argv: ["xdg-open", path], app: true, record: false, confirm: ""
                }));
            }
        }
    }
}
