import QtQuick
import "../../globals"
import "../controls"

// Spotify Connect: pick where Spotify plays. This computer is always listed
// (its client starts on demand); others appear while their Spotify app is open.
// Last row: look again (also shows progress and errors).
ShellPanel {
    id: root
    visible: present
    fromY: Config.gapItem
    height: Math.min(list.contentHeight, 7 * Config.trackRow) + 2 * Config.gapItem

    property bool loading: false
    property string error: ""
    property string busyId: ""

    ListModel { id: devModel }

    function open() {
        shown = true;
        refresh();
    }
    function close() { shown = false; }

    function refresh() {
        loading = true; error = "";
        MusicDaemon.request("devices", {}, function(d, err) {
            root.loading = false;
            if (err) { root.error = err; return; }
            devModel.clear();
            for (let i = 0; i < d.length; i++)
                devModel.append({ devId: d[i].id, name: d[i].name, type: d[i].type,
                                  current: !!d[i].current, local: !!d[i].local });
        });
    }

    function pick(devId, name, isLocal) {
        busyId = devId;
        Music.transfer(devId, name, isLocal, function(d, err) {
            root.busyId = "";
            if (err) { root.error = err; return; }
        });
        close();                                 // button already shows the new device
    }

    function icon(type) {
        switch (type) {
            case "Computer": return "󰌢";
            case "Smartphone": return "󰄜";
            case "Tablet": return "󰓶";
            case "Speaker": return "󰓃";
            case "TV": return "󰔂";
            case "CastAudio": case "CastVideo": return "󰄙";
            case "Automobile": return "󰄋";
        }
        return "󰓃";
    }

    ListView {
        id: list
        SmoothScroll { flickable: list }
        anchors.fill: parent; anchors.margins: Config.gapItem
        model: devModel; clip: true; spacing: Config.gapHair
        boundsBehavior: Flickable.StopAtBounds

        delegate: ListRow {
            required property string devId
            required property string name
            required property string type
            required property bool local
            required property var model              // role "current" is a ListRow property too
            width: ListView.view.width
            glyph: root.icon(type)
            label: local ? "This computer" : name
            sublabel: local ? name : ""
            current: model.current
            busy: root.busyId === devId
            interactive: !current && root.busyId === ""
            onClicked: root.pick(devId, name, local)
        }

        footer: ListRow {
            width: list.width
            glyph: "󰑐"
            label: root.error || (root.loading ? "Looking for devices…" : "Look again")
            labelColor: root.error ? Theme.red : Theme.fgAlpha(Config.alphaSecondary)
            interactive: !root.loading
            onClicked: root.refresh()
        }
    }
}
