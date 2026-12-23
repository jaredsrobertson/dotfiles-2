import QtQuick
import "../../globals"
import "../controls"

// Music player content, hosted by MusicMenu (overlay) or MusicWindow (a real
// window). Three columns: now playing | browse (Spotify / YouTube / Recent) |
// up next or lyrics. Each column collapses to a rail (one always stays open);
// focus mode lets now playing fill everything.
//
// This file is the layout. What is browsed lives in MusicBrowse, the keys in
// MusicKeys, playback in the Music singleton.
Item {
    id: root

    property bool active: false                 // shown: load data, run visualizer
    property bool detached: false               // hosted by the real window

    signal closeRequested()
    signal detachRequested()
    signal attachRequested()

    onActiveChanged: { if (active) browseColumn.focusSearch(); else keys.selecting = false; }
    Component.onCompleted: if (active) browseColumn.focusSearch()

    Binding { target: Music; property: "clockWanted"; value: true; when: root.active }

    MusicBrowse {
        id: browse
        active: root.active
        onNotify: function(message, good) { if (root.active) toast.show(message, good) }
        onQueueLoaded: sideColumn.scrollToCurrent()
        onTabChanged: browseColumn.focusSearch()
    }

    MusicKeys {
        id: keys
        browse: browse
        list: browseColumn.list
        closable: !root.detached
        onClose: root.closeRequested()
        onOpenDevices: nowPlaying.openDevices()
        onToggleSide: {
            sideColumn.tab = sideColumn.tab === "queue" ? "lyrics" : "queue";
            if (!MusicView.colSide) MusicView.toggleColumn("side");
        }
    }

    // A click on empty space gives the keyboard back to the search box.
    MouseArea { anchors.fill: parent; onClicked: browseColumn.focusSearch() }

    // --- Column geometry: fixed widths, one column takes the rest ---
    readonly property real pad: Config.overlayPadding
    readonly property real sep: pad * 2 + 1               // gap + divider + gap
    readonly property real rail: Config.musicRail
    readonly property real innerW: width - 2 * pad
    readonly property string flexCol: MusicView.colBrowse ? "browse" : (MusicView.colSide ? "side" : "now")
    function _fixed(name) {
        if (name === "now") return MusicView.colNow ? Config.musicNowWidth : rail;
        if (name === "side") return MusicView.colSide ? Config.musicSideWidth : rail;
        return MusicView.colBrowse ? 0 : rail;
    }
    readonly property real flexW: Math.max(Config.musicColumnMin, innerW - 2 * sep
        - (flexCol === "now" ? 0 : _fixed("now"))
        - (flexCol === "browse" ? 0 : _fixed("browse"))
        - (flexCol === "side" ? 0 : _fixed("side")))
    readonly property real wNow: MusicView.focusMode ? innerW : (flexCol === "now" ? flexW : _fixed("now"))
    readonly property real wBrowse: flexCol === "browse" ? flexW : _fixed("browse")
    readonly property real wSide: flexCol === "side" ? flexW : _fixed("side")
    readonly property real xNow: pad
    readonly property real xBrowse: xNow + wNow + sep
    readonly property real xSide: xBrowse + wBrowse + sep

    // Columns: from the panel top to the footer. Widths ease when one opens or closes.
    Item {
        anchors.top: parent.top; anchors.topMargin: Config.overlayPadding
        anchors.bottom: footer.top; anchors.bottomMargin: Config.gapBlock
        anchors.left: parent.left; anchors.right: parent.right

        // Left: now playing
        Item {
            x: root.xNow; width: root.wNow; height: parent.height
            Behavior on width { Anim {} }

            NowPlaying {
                id: nowPlaying
                anchors.fill: parent
                visible: MusicView.colNow || MusicView.focusMode
                resumeHint: browse.resumeHint
                active: root.active && visible
                detached: root.detached
                canCollapse: (MusicView.colNow + MusicView.colBrowse + MusicView.colSide) > 1
                onCollapse: MusicView.toggleColumn("now")
                onToggleFocus: MusicView.focusMode = !MusicView.focusMode
                onToggleDetach: root.detached ? root.attachRequested() : root.detachRequested()
            }
            ColumnRail {
                visible: !MusicView.colNow && !MusicView.focusMode
                icon: "󰎈"; tip: "Now playing"
                onExpand: MusicView.toggleColumn("now")
            }
        }

        Rectangle {
            visible: !MusicView.focusMode
            x: root.xNow + root.wNow + Config.overlayPadding
            width: 1; height: parent.height; color: Theme.separatorColor
        }

        // Middle: browse
        Item {
            visible: !MusicView.focusMode
            x: root.xBrowse; width: root.wBrowse; height: parent.height
            Behavior on width { Anim {} }

            BrowseColumn {
                id: browseColumn
                anchors.fill: parent
                visible: MusicView.colBrowse
                browse: browse
                selectionVisible: keys.selecting
                onCollapse: MusicView.toggleColumn("browse")
                onKeyPressed: function(event) { keys.handle(event) }
            }
            ColumnRail {
                visible: !MusicView.colBrowse
                icon: "󰍉"; tip: "Browse"
                onExpand: MusicView.toggleColumn("browse")
            }
        }

        Rectangle {
            visible: !MusicView.focusMode
            x: root.xSide - Config.overlayPadding - 1
            width: 1; height: parent.height; color: Theme.separatorColor
        }

        // Right: queue / lyrics
        Item {
            visible: !MusicView.focusMode
            x: root.xSide; width: root.wSide; height: parent.height
            Behavior on width { Anim {} }

            SideColumn {
                id: sideColumn
                anchors.fill: parent
                visible: MusicView.colSide
                browse: browse
                active: root.active
                onCollapse: MusicView.toggleColumn("side")
            }
            ColumnRail {
                visible: !MusicView.colSide
                icon: sideColumn.tab === "lyrics" ? "󰍬" : "󰲸"
                tip: sideColumn.tab === "lyrics" ? "Lyrics" : "Up next"
                tipSide: "left"
                onExpand: MusicView.toggleColumn("side")
            }
        }
    }

    PanelFooter {
        id: footer
        width: Math.min(implicitWidth, parent.width - 2 * Config.overlayPadding)
        elide: Text.ElideRight
        text: "↑↓ select  ·  ⏎ play  ·  ⇧⏎ queue  ·  Tab source  ·  Ctrl Space pause  ·  Ctrl ←→ track  ·  "
            + "Ctrl ↑↓ volume  ·  Ctrl L lyrics  ·  Ctrl H like  ·  Ctrl F focus  ·  Esc back"
    }

    // Errors and confirmations
    Toast {
        id: toast
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: footer.top; anchors.bottomMargin: Config.gapBlock
    }
}
