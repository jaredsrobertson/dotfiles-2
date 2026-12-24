import QtQuick
import Quickshell
import Quickshell.Io
import "../../../../globals"
import "../../../../globals/util.js" as Util
import "../../../controls"

// DNS provider of the system: one choice for every network (scripts/dns.sh).
// The script owns the list of providers; this shows what it reports and
// passes the choice back. "Auto" hands DNS back to each network, which some
// public Wi-Fi login pages need. Looked up when the page becomes active.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 0

    property bool active: true
    onActiveChanged: if (active) read.running = true
    Component.onCompleted: if (active) read.running = true

    property string current: "auto"
    property var options: []            // [{ id, label, detail }]
    property bool changing: false
    property bool expanded: false

    readonly property string script: Config.scriptsDir + "/dns.sh"
    readonly property string currentLabel: {
        let o = options.find(o => o.id === current);
        return o ? o.label : "";
    }

    function choose(id) {
        if (changing || id === current) return;
        changing = true;
        current = id;                   // shown at once; re-read after the switch
        write.command = [script, "set", id];
        write.running = true;
    }

    CollapsibleHeader {
        label: "DNS"
        trailing: root.currentLabel
        trailingColor: root.changing ? Theme.accent : Theme.fgAlpha(Config.alphaSecondary)
        expanded: root.expanded
        onToggled: root.expanded = !root.expanded
    }

    Collapsible {
        expanded: root.expanded
        spacing: Config.gapHair

        Repeater {
            model: root.options

            ListRow {
                required property var modelData
                glyph: current ? "󰄬" : " "
                label: modelData.label
                trailing: modelData.detail
                current: root.current === modelData.id
                busy: root.changing
                onClicked: { root.choose(modelData.id); root.expanded = false; }
            }
        }
    }

    Process {
        id: read
        command: [root.script, "get"]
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

    // Shows what really applies afterwards (also when the switch failed).
    Process {
        id: write
        onExited: { root.changing = false; read.running = true; }
    }
}
