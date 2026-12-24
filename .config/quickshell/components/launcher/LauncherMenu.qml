import QtQuick
import Quickshell
import "../../globals"
import "../controls"
import "providers"

// Launcher (SUPER+Space): one search line over apps, commands, settings,
// themes and keybinds. Drops from the bar, centered.
//
//   empty        recent apps and a few settings
//   text         everything that matches, grouped
//   ":" prefix   all commands (SUPER+Escape)
//   "/", "~/"    files
//   page         "themes": themes only (SUPER+Shift+T); Backspace leads back
//
// A result: { group, label }, and optionally
//   sublabel, glyph, meta (right side), on (meta in accent), dots (colors),
//   bind (label of a keybind, its keys become the meta)
//   argv     program to start; app: as its own unit; record: launch history
//   call,arg ShellBus call         run    function
//   page     opens that page       stay   the launcher stays open
//   confirm  text shown after the first Enter; the second Enter runs it
// A setting with `run` stays open too, so its new state shows.
ShellOverlay {
    id: root

    placement: "bar"
    animateHeight: true
    panel.width: Config.paletteWidth
    panel.height: content.implicitHeight
    onDismissed: close()

    property string query: ""
    property string page: ""
    // Text and page it opens with. Set before showing; consumed on open.
    property string openWith: ""
    property string openPage: ""
    property int selectedIndex: 0
    property int armedIndex: -1        // row waiting for its confirming Enter

    readonly property bool inFiles: page === "" && (query.startsWith("/") || query.startsWith("~/"))
    readonly property bool inCommands: page === "" && query.startsWith(":")

    readonly property var results: {
        if (page === "themes") return themes.match(query);
        if (inFiles) return files.results;
        if (inCommands) return commands.match(query.substring(1).trim());
        let q = query.trim();
        if (q === "") return apps.recent.slice(0, 5).map(a => Object.assign({}, a, { group: "Recent" })).concat(commands.home);
        return apps.match(q).slice(0, 8)
            .concat(commands.match(q))
            .concat(themes.match(q))
            .concat(keyMatches(q));
    }

    Apps { id: apps }
    Commands { id: commands }
    Themes { id: themes }
    Files { id: files }

    // Keybinds nothing above stands for; Enter shows them in the keybind help.
    function keyMatches(q) {
        q = q.toLowerCase();
        return Binds.entries.filter(e => e.kind === "keybind" && e.action.toLowerCase().includes(q))
            .slice(0, 5)
            .map(e => ({ group: "Keys", label: e.action, meta: e.combo, call: "showKeybind", arg: e.action }));
    }

    function close() { ShellBus.call("closeLauncher", "") }

    // Also while open: ":" or the theme page replace what is there.
    function open(text, toPage) {
        page = toPage;
        search.setText(text);
        query = text;
        reset();
        search.focusInput();
    }
    function reset() {
        armedIndex = -1;
        selectedIndex = page === "themes" && query === ""
            ? Math.max(0, results.findIndex(r => r.on)) : 0;
        Qt.callLater(showSelected);
    }
    function showSelected() { list.positionViewAtIndex(selectedIndex, ListView.Contain) }

    onShownChanged: {
        if (!shown) return;
        apps.refresh();
        Binds.refresh();
        open(openWith, openPage);
        openWith = ""; openPage = "";
    }
    onQueryChanged: { if (inFiles) files.search(query); reset(); }
    onSelectedIndexChanged: { armedIndex = -1; showSelected(); }
    // A new model starts at the top: go back to the row in use
    onResultsChanged: {
        if (selectedIndex >= results.length) selectedIndex = Math.max(0, results.length - 1);
        Qt.callLater(showSelected);
    }

    function activate(index) {
        let item = results[index];
        if (!item) return;
        if (item.confirm && armedIndex !== index) { selectedIndex = index; armedIndex = index; return; }
        if (item.page) { open("", item.page); return; }
        if (item.record) apps.record(item.label);
        if (!item.run && !item.stay) close();
        if (item.run) item.run();
        else if (item.call) ShellBus.call(item.call, item.arg);
        else if (item.app) Config.launchApp(item.argv);
        else Quickshell.execDetached(item.argv);
    }

    // =========================================================================
    // UI
    // =========================================================================

    Column {
        id: content
        width: parent.width

        SearchField {
            id: search
            plain: true
            width: parent.width
            height: Config.paletteInput
            glyph: root.page === "themes" ? "󰏘" : root.inCommands ? "⏻" : root.inFiles ? "󰉋" : "󰍉"
            placeholder: root.page === "themes" ? "Theme" : "Apps, settings, keys, / files"
            onTextEdited: function(text) { root.query = text }
            onUpPressed: if (root.selectedIndex > 0) root.selectedIndex--
            onDownPressed: if (root.selectedIndex < root.results.length - 1) root.selectedIndex++
            onAccepted: root.activate(root.selectedIndex)
            onClearedPressed: if (root.page !== "") root.open("", "")
            onEscapePressed: root.close()
        }

        Rectangle { width: parent.width; height: 1; color: Theme.separatorColor }

        Item {
            width: parent.width
            height: list.height + 2 * Config.gapItem
            visible: root.results.length > 0

            ListView {
                id: list
                SmoothScroll { flickable: list }
                x: Config.gapItem; y: Config.gapItem
                width: parent.width - 2 * Config.gapItem
                height: Math.min(contentHeight, 10.5 * Config.rowHeight)
                model: root.results
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                delegate: Column {
                    id: entry
                    required property int index
                    required property var modelData
                    readonly property bool armed: index === root.armedIndex
                    readonly property bool first: index === 0 || root.results[index - 1]?.group !== modelData.group
                    width: ListView.view.width

                    Label {
                        visible: entry.first && root.page === ""
                        text: entry.modelData.group
                        size: Config.textMeta
                        color: Theme.fgAlpha(Config.alphaMuted)
                        leftPadding: Config.rowPadding
                        topPadding: entry.index === 0 ? 0 : Config.gapItem
                        bottomPadding: Config.gapTight
                    }
                    ListRow {
                        readonly property var item: entry.modelData
                        glyph: item.glyph || ""
                        label: entry.armed ? item.confirm : item.label
                        labelColor: entry.armed ? Theme.red : Theme.fg
                        sublabel: item.sublabel || ""
                        trailing: entry.armed ? "" : item.meta || (item.bind ? Binds.comboFor(item.bind) : "")
                        trailingColor: item.on ? Theme.accent : Theme.fgAlpha(Config.alphaSecondary)
                        selected: entry.index === root.selectedIndex
                        onClicked: root.activate(entry.index)
                        onHoveredChanged: if (hovered && !entry.armed) root.selectedIndex = entry.index

                        Repeater {
                            model: entry.modelData.dots || []
                            Rectangle {
                                required property string modelData
                                width: Config.swatchSize; height: width; radius: width / 2
                                color: modelData
                                border.width: 1; border.color: Theme.borderColor
                            }
                        }
                    }
                }
            }

            ScrollFade { target: list }
        }

        Label {
            visible: root.results.length === 0
            text: root.inFiles && files.busy ? "Searching…"
                : root.inFiles && root.query.length < 3 ? "Type a file name" : "No results"
            color: Theme.fgAlpha(Config.alphaMuted)
            leftPadding: Config.menuPadding + Config.gapTight
            topPadding: Config.gapBlock; bottomPadding: Config.gapBlock
        }
    }
}
