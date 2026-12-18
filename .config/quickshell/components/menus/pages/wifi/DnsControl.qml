import QtQuick
import Quickshell
import Quickshell.Io
import "../../../../globals"
import "../../../../globals/util.js" as Util
import "../../../controls"

// DNS provider of the active connection. scripts/dns-link.sh owns the list of
// providers and their servers; this shows what it reports and passes the
// choice back. Looked up when the page becomes active.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 0

    property bool active: true
    onActiveChanged: if (active) read.running = true
    Component.onCompleted: if (active) read.running = true

    property string current: "default"
    property var options: []            // [{ id, label, detail }]
    property bool changing: false
    property bool expanded: false

    readonly property string script: Config.scriptsDir + "/dns-link.sh"
    readonly property string currentLabel: {
        let o = options.find(o => o.id === current);
        return o ? o.label : "";
    }

    function choose(id) {
        if (changing || id === current || Net.device === "") return;
        changing = true;
        current = id;
        write.command = [script, "set", Net.device, id];
        write.running = true;
    }

    CollapsibleHeader {
        label: "DNS"
        trailing: root.currentLabel
        trailingSmall: false
        trailingColor: root.changing ? Theme.accent : Theme.fg
        expanded: root.expanded
        onToggled: root.expanded = !root.expanded
    }

    Collapsible {
        expanded: root.expanded
        spacing: 2

        Repeater {
            model: root.options

            ListRow {
                required property var modelData
                glyph: current ? "󰄬" : " "
                label: modelData.label
                sublabel: modelData.detail
                current: root.current === modelData.id
                busy: root.changing
                onClicked: { root.choose(modelData.id); root.expanded = false; }
            }
        }
    }

    Process {
        id: read
        command: [root.script, "get", Net.device]
        stdout: StdioCollector {
            onStreamFinished: {
                let options = [];
                for (let line of text.split("\n")) {
                    let p = Util.kv(line);
                    if (!p) continue;
                    if (p[0] === "current") root.current = p[1];
                    else if (p[0] === "option") {
                        let f = p[1].split("\t");
                        options.push({ id: f[0], label: f[1] || f[0], detail: f[2] || "" });
                    }
                }
                root.options = options;
            }
        }
    }

    // The reconnect takes a moment to settle; then show what really applies.
    Process {
        id: write
        onExited: { root.changing = false; settle.restart(); }
    }
    Timer { id: settle; interval: 2000; onTriggered: read.running = true }
}
