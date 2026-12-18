import QtQuick
import "../../globals"

// Keyboard control of the music panel. Focus stays in the search box, which
// passes every key press to handle(): Ctrl + key = playback, Alt + arrows =
// seek, plain keys = move in the shown list, switch source, go back.
Item {
    id: root
    visible: false

    property MusicBrowse browse
    property var list: null                     // the browser shown: activeListView(), activateCurrent(queue)
    property bool closable: true                // Esc at the top level closes the panel
    property bool selecting: false              // show the keyboard selection

    signal close()
    signal openDevices()
    signal toggleSide()                         // Up next <-> Lyrics

    readonly property int seekStep: 10          // seconds
    readonly property int volumeStep: 5
    readonly property int pageStep: 10          // rows

    function move(delta) {
        let lv = list ? list.activeListView() : null;
        if (!lv || lv.count === 0) return;
        // First key press shows the selection on the first row instead of moving it.
        let cur = selecting ? lv.currentIndex : -1;
        selecting = true;
        let i = cur < 0 ? (delta >= 0 ? 0 : lv.count - 1)
              : Math.max(0, Math.min(lv.count - 1, cur + delta));
        lv.currentIndex = i;
        lv.positionViewAtIndex(i, ListView.Contain);
        if (browse.tab === "spotify" && browse.playlistView === "tracks" && !browse.playlistFilter && i > lv.count - 8)
            browse.loadMore();
    }

    function _playback(key) {
        switch (key) {
            case Qt.Key_Space: Music.toggle(); break;
            case Qt.Key_Left: Music.prev(); break;
            case Qt.Key_Right: Music.next(); break;
            case Qt.Key_Up: Music.setVolume(Music.volume + volumeStep); break;
            case Qt.Key_Down: Music.setVolume(Music.volume - volumeStep); break;
            case Qt.Key_L: toggleSide(); break;
            case Qt.Key_F: MusicView.focusMode = !MusicView.focusMode; break;
            case Qt.Key_H: Music.toggleLike(); break;
            case Qt.Key_D: openDevices(); break;
            case Qt.Key_S: Music.shuffle(); break;
            case Qt.Key_R: Music.repeat(); break;
            default: return false;
        }
        return true;
    }

    function _navigate(e) {
        switch (e.key) {
            case Qt.Key_Down: move(1); break;
            case Qt.Key_Up: move(-1); break;
            case Qt.Key_PageDown: move(pageStep); break;
            case Qt.Key_PageUp: move(-pageStep); break;
            case Qt.Key_Return: case Qt.Key_Enter:
                if (!selecting) move(0);                  // Enter right after typing: first row
                list.activateCurrent(e.modifiers & Qt.ShiftModifier);
                break;
            case Qt.Key_Tab: browse.cycleTab(1); break;
            case Qt.Key_Backtab: browse.cycleTab(-1); break;
            case Qt.Key_Escape:
                if (!browse.back() && closable) close();
                break;
            case Qt.Key_Backspace:
                if (browse.searchText !== "" || !browse.back()) return false;   // editing text
                break;
            default: return false;
        }
        return true;
    }

    function handle(e) {
        if (e.modifiers & Qt.ControlModifier) {
            if (_playback(e.key)) e.accepted = true;
            return;
        }
        if ((e.modifiers & Qt.AltModifier) && (e.key === Qt.Key_Left || e.key === Qt.Key_Right)) {
            if (Music.duration > 0)
                Music.seek(Math.max(0, Math.min(Music.duration,
                    Music.positionMs / 1000 + (e.key === Qt.Key_Left ? -seekStep : seekStep))));
            e.accepted = true;
            return;
        }
        if (_navigate(e)) e.accepted = true;
    }
}
