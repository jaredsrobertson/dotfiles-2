import QtQuick
import Quickshell
import "../../globals"
import "../controls"

// Keybind help (SUPER+/): the compositor's live binds (Binds) in columns,
// filter in the footer. Read again on every open.
ShellOverlay {
    id: root

    onDismissed: ShellBus.call("closeKeybinds", "")

    readonly property int columnCount: 3
    readonly property var _entries: Binds.entries
    on_EntriesChanged: layout()
    property var _columns: []          // columnCount arrays of entries
    property string query: ""
    property string openWith: ""       // filter it opens with; consumed on open

    onShownChanged: {
        if (!shown) return;
        Binds.refresh();
        search.setText(openWith);
        query = openWith;
        openWith = "";
        search.focusInput();
    }

    onQueryChanged: layout()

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
    // Panel content: columns fill the top, the filter sits below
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
}
