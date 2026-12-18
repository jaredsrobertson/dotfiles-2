import QtQuick
import Quickshell
import "../../globals"
import "../controls"
import "providers"

// Launcher (SUPER+Space): apps, session commands (":" prefix), files ("/" or
// "~/" prefix). Drops from the bar, centered.
//
// The prefix picks a provider (providers/). Each one has `search(query)`,
// `results` and `busy`; a result is
//   { label, sublabel, glyph, argv, app, record, confirm }
//     app      start as its own app unit (not as a child of the shell)
//     record   add to the launch history
//     confirm  text shown after the first Enter; the second Enter runs it
ShellOverlay {
    id: root

    placement: "bar"
    animateHeight: true
    panel.width: Config.menuWidthNarrow
    panel.height: contentCol.implicitHeight + 2 * Config.menuPadding
    onDismissed: close()

    property string query: ""
    // Text the field opens with (":" for the command palette). Set before
    // showing; consumed by onShownChanged.
    property string openWith: ""
    property int selectedIndex: 0
    property int armedIndex: -1        // row waiting for its confirming Enter

    function providerFor(q) {
        return q.startsWith(":") ? commands : (q.startsWith("/") || q.startsWith("~/")) ? files : apps;
    }
    readonly property Item provider: providerFor(query)
    readonly property var results: provider.results

    Apps { id: apps }
    Commands { id: commands }
    Files { id: files }

    function close() { ShellBus.call("closeLauncher", "") }

    function prefill(text) {
        search.setText(text);
        query = text;
    }

    onShownChanged: {
        if (!shown) return;
        let t = openWith;
        openWith = "";
        prefill(t);
        apps.refresh();
        find();                        // query may equal its previous value: no change signal
        search.focusInput();
    }

    onQueryChanged: find()
    onSelectedIndexChanged: armedIndex = -1

    function find() {
        selectedIndex = 0;
        armedIndex = -1;
        providerFor(query).search(query);
    }

    // =========================================================================
    // Activate
    // =========================================================================

    // Apps leave the shell's unit: their own unit under uwsm, else a scope.
    // Anything started as a plain child would die with a shell restart.
    function launch(item) {
        let scope = apps.uwsm ? ["uwsm", "app", "--"]
                              : ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--"];
        Quickshell.execDetached(item.app ? scope.concat(item.argv) : item.argv);
    }

    function activate(index) {
        let item = results[index];
        if (!item) return;
        if (item.confirm !== "" && armedIndex !== index) { selectedIndex = index; armedIndex = index; return; }
        if (item.record) apps.record(item.label);
        close();
        launch(item);
    }

    // =========================================================================
    // UI
    // =========================================================================

    Column {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Config.menuPadding
        spacing: Config.gapItem

        SearchField {
            id: search
            width: parent.width
            glyph: root.provider === commands ? "⏻" : (root.provider === files ? "󰉋" : "󰍉")
            placeholder: "Search apps..."
            onTextEdited: function(text) { root.query = text }
            onUpPressed: if (root.selectedIndex > 0) root.selectedIndex--
            onDownPressed: if (root.selectedIndex < root.results.length - 1) root.selectedIndex++
            onAccepted: root.activate(root.selectedIndex)
            onEscapePressed: root.close()
        }

        Item {
            width: parent.width
            // five and a half rows: the cut row shows there is more
            height: Math.min(list.contentHeight, 5.5 * Config.rowHeight + 5 * list.spacing)
            visible: root.results.length > 0

            ListView {
                id: list
                SmoothScroll { flickable: list }
                anchors.fill: parent
                model: root.results
                spacing: 1
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                currentIndex: root.selectedIndex
                highlightMoveDuration: 0

                onCurrentIndexChanged: {
                    if (currentIndex >= 0 && currentIndex < count)
                        positionViewAtIndex(currentIndex, ListView.Contain);
                }

                delegate: ListRow {
                    required property int index
                    required property var modelData
                    readonly property bool armed: index === root.armedIndex
                    width: ListView.view.width
                    glyph: modelData.glyph
                    label: modelData.label
                    sublabel: armed ? modelData.confirm : modelData.sublabel
                    current: index === root.selectedIndex
                    onClicked: root.activate(index)
                    onHoveredChanged: if (hovered && !armed) root.selectedIndex = index
                }
            }

            ScrollFade { target: list }
        }

        Label {
            visible: root.results.length === 0 && root.query !== ""
            text: root.provider.busy ? "Searching..." : "No results"
            color: Theme.fgAlpha(Config.alphaMuted)
        }

        // Footer: same style as the overlays' PanelFooter (in flow here)
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: Config.gapTight
            text: ": commands  ·  / files  ·  Esc close"
            size: Config.textMeta
            color: Theme.fgAlpha(Config.alphaMuted)
        }
    }
}
