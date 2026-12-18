pragma Singleton
import QtQuick
import Quickshell

// How the music panel is laid out, shared by the overlay and the detached
// window: which columns are open, focus mode, visualizer style.
Singleton {
    id: root

    // At least one column stays open; focus = now playing fills the panel.
    property bool colNow: true
    property bool colBrowse: true
    property bool colSide: true
    property bool focusMode: false

    function toggleColumn(name) {
        let open = { now: colNow, browse: colBrowse, side: colSide };
        if (open[name] && (colNow + colBrowse + colSide) === 1) return;   // keep one open
        if (name === "now") colNow = !colNow;
        else if (name === "browse") colBrowse = !colBrowse;
        else colSide = !colSide;
    }

    // Visualizer style, kept by the daemon (prefs.json); click a visualizer to cycle.
    readonly property var visStyles: ["bars", "mirror", "wave", "ring"]
    property string visStyle: "bars"
    function cycleVis() {
        visStyle = visStyles[(visStyles.indexOf(visStyle) + 1) % visStyles.length];
        MusicDaemon.request("set_pref", { key: "vis_style", value: visStyle });
    }
    Component.onCompleted: MusicDaemon.request("prefs", {}, function(p) {
        if (p && root.visStyles.indexOf(p.vis_style) >= 0) root.visStyle = p.vis_style;
    })

    // Artist / album pages: the player (overlay or window) opens them in its browse column.
    signal openPage(string kind, string uri, string name)
}
