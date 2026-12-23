pragma Singleton
import QtQuick
import Quickshell

// How the music panel is laid out, shared by the overlay and the detached
// window: which columns are open, focus mode.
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

    // Artist / album pages: the player (overlay or window) opens them in its browse column.
    signal openPage(string kind, string uri, string name)
}
