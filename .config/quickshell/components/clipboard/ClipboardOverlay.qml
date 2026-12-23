import QtQuick
import Quickshell
import Quickshell.Io
import "../../globals"
import "../controls"

// Clipboard history (SUPER+Shift+V): text entries left (TextPane), image
// thumbnails right (ImagePane), filter in the footer.
//
// An entry's `line` is its cliphist list line ("<id>\t<preview>"): what
// cliphist-action.sh takes, and what identifies the entry here.
ShellOverlay {
    id: root

    onDismissed: close()

    property var texts: []             // [{ line, label }], newest first
    property var images: []            // [{ line, path, size }]
    property string query: ""
    property int selectedIndex: 0
    property real loadedAt: 0          // ms; also busts the thumbnail cache

    readonly property int maxTexts: 80
    readonly property int previewChars: 200
    readonly property string action: Config.scriptsDir + "/cliphist-action.sh"

    readonly property var shownTexts: {
        let q = query.toLowerCase();
        return q === "" ? texts : texts.filter(t => t.label.toLowerCase().includes(q));
    }

    function close() { ShellBus.call("closeClipboard", "") }

    onShownChanged: {
        clearLabel.armed = false;
        if (!shown) return;
        search.setText("");
        query = "";
        selectedIndex = 0;
        search.focusInput();
        // Reopened within 2 s: keep the lists.
        if (Date.now() - loadedAt > 2000) {
            loadedAt = Date.now();
            loadTexts.running = true;
            loadImages.running = true;
        }
    }

    onQueryChanged: selectedIndex = 0

    function paste(entry) {
        if (!entry) return;
        Quickshell.execDetached([action, "paste", entry.line]);
        close();
    }

    function removeText(entry) {
        if (!entry) return;
        Quickshell.execDetached([action, "delete", entry.line]);
        texts = texts.filter(t => t.line !== entry.line);
        selectedIndex = Math.max(0, Math.min(selectedIndex, shownTexts.length - 1));
    }

    function removeImage(entry) {
        if (!entry) return;
        Quickshell.execDetached([action, "delete-image", entry.line, entry.path]);
        images = images.filter(i => i.line !== entry.line);
    }

    function clearAll() {
        Quickshell.execDetached(["cliphist", "wipe"]);
        texts = [];
        images = [];
    }

    Process {
        id: loadTexts
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = [];
                for (let line of text.split("\n")) {
                    if (line === "") continue;
                    let tab = line.indexOf("\t");
                    let preview = tab >= 0 ? line.substring(tab + 1) : line;
                    if (preview.startsWith("[[ binary data")) continue;
                    out.push({ line: line, label: preview.substring(0, root.previewChars) });
                    if (out.length === root.maxTexts) break;
                }
                root.texts = out;
            }
        }
    }

    // cliphist-images.py decodes image entries to files; one line per image:
    // <cliphist line>\t<file>\t<size label>
    Process {
        id: loadImages
        command: [Config.scriptsDir + "/cliphist-images.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = [];
                for (let row of text.split("\n")) {
                    let f = row.trim().split("\t");
                    if (f.length < 3) continue;
                    out.push({ size: f.pop(), path: f.pop(), line: f.join("\t") });
                }
                root.images = out;
            }
        }
    }

    // =========================================================================
    // Footer row: filter (left), hints (centered), "Clear all" (right)
    // =========================================================================

    SearchField {
        id: search
        anchors.bottom: parent.bottom; anchors.bottomMargin: Config.panelBottom
        anchors.left: parent.left; anchors.leftMargin: Config.overlayPadding
        width: Config.footerFilterWidth
        placeholder: "Filter..."
        onTextEdited: function(text) { root.query = text }
        onUpPressed: if (root.selectedIndex > 0) root.selectedIndex--
        onDownPressed: if (root.selectedIndex < root.shownTexts.length - 1) root.selectedIndex++
        onAccepted: root.paste(root.shownTexts[root.selectedIndex])
        onEscapePressed: root.close()
    }

    PanelFooter {
        text: "↵ copy  ·  right-click delete  ·  Esc close"
        anchors.bottom: undefined
        anchors.verticalCenter: search.verticalCenter
    }

    Label {
        id: clearLabel
        anchors.right: parent.right; anchors.rightMargin: Config.overlayPadding
        anchors.verticalCenter: search.verticalCenter
        visible: root.texts.length > 0 || root.images.length > 0
        property bool armed: false       // first click asks, second within 4 s clears
        text: armed ? "Click again to clear all" : "Clear all"
        size: Config.textSmall
        color: armed || clearMa.containsMouse ? Theme.red : Theme.fgAlpha(Config.alphaMuted)
        Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

        MouseArea {
            id: clearMa
            anchors.fill: parent; anchors.margins: -Config.gapTight
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                clearLabel.armed = !clearLabel.armed;
                if (clearLabel.armed) disarm.restart(); else root.clearAll();
            }
        }
        Timer { id: disarm; interval: 4000; onTriggered: clearLabel.armed = false }
    }

    // =========================================================================
    // Panes: text 40 %, divider, images
    // =========================================================================

    Item {
        anchors.top: parent.top; anchors.topMargin: Config.overlayPadding
        anchors.left: parent.left; anchors.right: parent.right
        anchors.bottom: search.top; anchors.bottomMargin: Config.gapBlock
        anchors.leftMargin: Config.overlayPadding; anchors.rightMargin: Config.overlayPadding

        TextPane {
            id: textPane
            anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
            width: parent.width * 0.40
            entries: root.shownTexts
            emptyText: root.query === "" ? "No text entries" : "No matches"
            selectedIndex: root.selectedIndex
            onSelected: function(index) { root.selectedIndex = index }
            onPaste: function(entry) { root.paste(entry) }
            onRemove: function(entry) { root.removeText(entry) }
        }

        Rectangle {
            id: divider
            anchors.top: parent.top; anchors.topMargin: Config.overlayPadding
            anchors.bottom: parent.bottom; anchors.bottomMargin: Config.gapItem
            anchors.left: textPane.right; anchors.leftMargin: Config.gapTight
            width: 1
            color: Theme.separatorColor
        }

        ImagePane {
            anchors.top: parent.top; anchors.bottom: parent.bottom
            anchors.left: divider.right; anchors.leftMargin: Config.gapItem
            anchors.right: parent.right
            entries: root.images
            cacheKey: root.loadedAt
            onPaste: function(entry) { root.paste(entry) }
            onRemove: function(entry) { root.removeImage(entry) }
        }
    }
}
