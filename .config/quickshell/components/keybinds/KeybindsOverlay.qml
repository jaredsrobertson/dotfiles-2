import QtQuick
import Quickshell
import Quickshell.Io
import "../../globals"
import "../controls"

// Keybind help (SUPER+/): the compositor's live binds in columns, filter in
// the footer. Read on every open, so edited binds show without a restart.
//
// hypr/keybinds.lua tags each listed bind with  desc = "Section|Label"  or
// "Section|Label|Shown combo". Binds without a desc and submap binds are not
// listed. Order = order in keybinds.lua.
ShellOverlay {
    id: root

    onDismissed: ShellBus.call("closeKeybinds", "")

    readonly property int columnCount: 3
    property var _entries: []          // [{ kind: "section" | "keybind", action, combo }]
    property var _columns: []          // columnCount arrays of entries
    property string query: ""

    onShownChanged: {
        if (!shown) return;
        load.running = true;
        search.setText("");
        query = "";
        search.focusInput();
    }

    onQueryChanged: layout()

    // =========================================================================
    // Binds -> entries
    // =========================================================================

    // xkb modmask bits, in display order
    readonly property var mods: [[64, "Super"], [4, "Ctrl"], [8, "Alt"], [1, "Shift"]]
    readonly property var keyNames: ({
        "mouse:272": "LMB", "mouse:273": "RMB", "grave": "`", "slash": "/",
        "bracketleft": "[", "bracketright": "]", "backspace": "Backspace",
        "escape": "Esc", "space": "Space", "tab": "Tab", "print": "Print"
    })

    function keyName(key) {
        let name = keyNames[key.toLowerCase()];
        if (name) return name;
        return key.length === 1 ? key.toUpperCase() : key[0].toUpperCase() + key.slice(1).toLowerCase();
    }

    function combo(bind) {
        let key = bind.key || (bind.keycode ? "code:" + bind.keycode : "?");
        let parts = mods.filter(m => (bind.modmask || 0) & m[0]).map(m => m[1]);
        return parts.concat([keyName(key)]).join(" + ");
    }

    function parse(binds) {
        let entries = [], section = null;
        for (let b of binds) {
            if (!b.description || b.submap) continue;
            let p = b.description.split("|").map(s => s.trim());
            let sec = p.length > 1 ? p[0] : "Other";
            let label = p.length > 1 ? p[1] : p[0];
            if (sec !== section) { section = sec; entries.push({ kind: "section", action: sec, combo: "" }); }
            entries.push({ kind: "keybind", action: label, combo: p[2] || combo(b) });
        }
        return entries;
    }

    Process {
        id: load
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root._entries = root.parse(JSON.parse(text)); }
                catch (e) { console.warn("keybinds: cannot read hyprctl binds:", e); return; }
                root.layout();
            }
        }
    }

    // =========================================================================
    // Entries -> columns
    // =========================================================================

    // Row heights: same as KeybindColumn (sectionHeight / rowHeight).
    function _h(e) { return e.kind === "section" ? Config.rowHeight : Config.rowHeight - Config.gapTight }

    function split(list, bounds) {
        let cols = [];
        for (let c = 0; c < columnCount; c++) cols.push(list.slice(bounds[c], bounds[c + 1]));
        return cols;
    }
    function even(count) {
        let per = Math.ceil(count / columnCount), bounds = [];
        for (let c = 0; c <= columnCount; c++) bounds.push(Math.min(c * per, count));
        return bounds;
    }

    function layout() {
        let n = columnCount;
        let q = query.toLowerCase();

        // Filtering: flat list of matches, split evenly.
        if (q !== "") {
            let hits = _entries.filter(e => e.kind === "keybind"
                && (e.action.toLowerCase().includes(q) || e.combo.toLowerCase().includes(q)));
            _columns = split(hits, even(hits.length));
            return;
        }

        // Unfiltered: never split a section across columns. Try every way to
        // cut at section boundaries into n columns and keep the one whose
        // tallest column is shortest (few sections, so brute force is cheap).
        let starts = [];               // entry index where each section starts
        let offset = [0];              // offset[i] = height of entries [0, i)
        for (let i = 0; i < _entries.length; i++) {
            if (_entries[i].kind === "section" && i > 0) starts.push(i);
            offset.push(offset[i] + _h(_entries[i]));
        }
        let end = _entries.length;
        let best = null, bestMax = Infinity;
        function tryCuts(from, picked) {
            if (picked.length === n - 1) {
                let cuts = [0].concat(picked, [end]);
                let tallest = 0;
                for (let c = 0; c < n; c++)
                    tallest = Math.max(tallest, offset[cuts[c + 1]] - offset[cuts[c]]);
                if (tallest < bestMax) { bestMax = tallest; best = cuts; }
                return;
            }
            for (let k = from; k < starts.length; k++)
                tryCuts(k + 1, picked.concat([starts[k]]));
        }
        tryCuts(0, []);
        _columns = split(_entries, best || even(end));     // no cut: fewer sections than columns
    }

    // =========================================================================
    // Panel content: columns fill the top; footer row = filter (left) + hints
    // =========================================================================

    SearchField {
        id: search
        anchors.bottom: parent.bottom; anchors.bottomMargin: Config.panelBottom
        anchors.left: parent.left; anchors.leftMargin: Config.overlayPadding
        width: Config.footerFilterWidth
        placeholder: "Filter..."
        onTextEdited: function(text) { root.query = text }
        onEscapePressed: ShellBus.call("closeKeybinds", "")
    }

    Flickable {
        id: flick
        SmoothScroll { flickable: flick }
        anchors.top: parent.top; anchors.topMargin: Config.overlayPadding
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: search.top
        anchors.leftMargin: Config.overlayPadding; anchors.rightMargin: Config.overlayPadding; anchors.bottomMargin: Config.gapBlock
        contentHeight: colRow.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Row {
            id: colRow
            width: parent.width
            spacing: Config.columnGap

            Repeater {
                model: root._columns.length

                KeybindColumn {
                    required property int index
                    width: (colRow.width - Config.columnGap * (root.columnCount - 1)) / root.columnCount
                    entries: root._columns[index]
                }
            }
        }
    }

    ScrollFade { target: flick }

    PanelFooter {
        text: "Esc close"
        anchors.bottom: undefined
        anchors.verticalCenter: search.verticalCenter
    }
}
