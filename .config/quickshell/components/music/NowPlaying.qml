import QtQuick
import Quickshell.Widgets
import "../../globals"
import "../controls"

// Now playing: header buttons, cover, visualizer, track + like, seek bar,
// transport, music volume, output device. Grows with its column: when wide
// (other columns collapsed, focus mode) the cover scales up and the
// visualizer and seek bar span the full width.
Item {
    id: root

    property string resumeHint: ""            // last played track, shown when idle
    property bool active: false               // panel shown: run the visualizer
    property bool detached: false             // inside the real window
    property bool canCollapse: true

    signal collapse()
    signal toggleFocus()
    signal toggleDetach()

    readonly property bool wide: width > 460
    readonly property real visHeight: wide ? 84 : 28
    readonly property bool visRunning: active && Music.playback === "playing" && !Music.loading
    readonly property real ctrlWidth: wide ? Math.min(width, 560) : width
    // Everything but the cover, top to bottom (header, gaps, rows, device button).
    readonly property real fixedHeight: header.height + Config.gapBlock
        + Config.gapItem + visHeight + Config.gapBlock + info.height + Config.gapBlock
        + seek.height + Config.gapItem + transport.height + Config.gapBlock + volRow.height
        + Config.gapBlock + deviceBtn.height
    readonly property real artSize: Math.max(96, Math.min(wide ? width * 0.62 : width,
                                                          height - fixedHeight))

    readonly property bool idle: Music.playback === "stopped" && !Music.loading

    function openDevices() { devicePicker.open() }

    // Player block (cover -> volume) sits centered between header and device button.
    readonly property real blockHeight: art.height + Config.gapItem + visHeight + Config.gapBlock
        + info.height + Config.gapBlock + seek.height + Config.gapItem + transport.height
        + Config.gapBlock + volRow.height

    // --- Header: focus, window, collapse ---
    Item {
        id: header
        anchors.top: parent.top
        width: parent.width; height: Config.buttonRound
        Row {
            spacing: Config.gapTight
            IconButton {
                glyph: MusicView.focusMode ? "󰊔" : "󰊓"
                tipAlign: "start"
                tip: MusicView.focusMode ? "Exit focus  (Ctrl F)" : "Focus  (Ctrl F)"
                lit: MusicView.focusMode
                onClicked: root.toggleFocus()
            }
            IconButton {
                glyph: root.detached ? "󰘕" : "󰏌"
                tipAlign: "start"
                tip: root.detached ? "Back to overlay" : "Open as window"
                onClicked: root.toggleDetach()
            }
        }
        IconButton {
            anchors.right: parent.right
            visible: root.canCollapse && !MusicView.focusMode
            glyph: "󰅁"; tip: "Collapse"; tipAlign: "end"
            onClicked: root.collapse()
        }
    }

    // --- Cover ---
    Item {
        id: art
        anchors.top: header.bottom
        anchors.topMargin: Config.gapBlock + Math.max(0,
            (root.height - header.height - Config.gapBlock - deviceBtn.height - Config.gapBlock - root.blockHeight) / 2)
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.artSize; height: width

        // ClippingRectangle: clips the image to the rounded corners
        ClippingRectangle {
            id: cover
            anchors.fill: parent
            radius: Config.radiusCard
            color: Theme.cardBg

            Image {
                id: albumArt; anchors.fill: parent
                source: Music.artUrl || ""
                sourceSize.width: 640; sourceSize.height: 640
                fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { Anim {} }
            }

            Column {
                anchors.centerIn: parent; spacing: Config.gapTight
                visible: albumArt.status !== Image.Ready && !Music.loading
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Music.source === "yt" ? "󰗃" : "󰎈"
                    color: Theme.fgAlpha(Config.alphaMuted)
                    size: Config.displayLg
                }
            }

            // Loading veil
            Rectangle {
                anchors.fill: parent; radius: cover.radius
                visible: Music.loading
                color: Theme.bgAlpha(0.6)
                Label {
                    anchors.centerIn: parent
                    text: "Loading…"; color: Theme.accent
                    size: Config.textHeader; bold: true
                    SequentialAnimation on opacity {
                        running: Music.loading; loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 0.35; duration: Config.animPulse; easing.type: Easing.InOutQuad }
                        NumberAnimation { from: 0.35; to: 1.0; duration: Config.animPulse; easing.type: Easing.InOutQuad }
                    }
                }
            }

            // Source badge
            Rectangle {
                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: Config.gapItem
                visible: Music.source !== "" && !Music.loading
                width: srcText.implicitWidth + 2 * Config.gapItem; height: Config.controlSm - Config.gapTight; radius: height / 2
                color: Theme.bgAlpha(0.75)
                Label {
                    id: srcText; anchors.centerIn: parent
                    text: Music.source === "yt" ? "󰗃 YouTube" : "󰓇 Spotify"
                    color: Music.source === "yt" ? Theme.red : Theme.green
                    size: Config.textBadge; bold: true
                }
            }
        }
    }

    // --- Visualizer ---
    Visualizer {
        id: vis
        anchors.top: art.bottom; anchors.topMargin: Config.gapItem
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.wide ? parent.width : root.artSize
        height: root.visHeight
        spacing: root.wide ? 3 : 2
        running: root.visRunning
    }

    // --- Track info + like ---
    Column {
        id: info
        anchors.top: vis.bottom; anchors.topMargin: Config.gapBlock
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.ctrlWidth; spacing: 2

        // Title + heart: heart right after the title (centered row when wide)
        Item {
            width: parent.width; height: titleText.implicitHeight
            Row {
                id: titleRow
                x: root.wide ? (parent.width - width) / 2 : 0
                spacing: Config.gapItem
                Label {
                    id: titleText
                    width: root.wide ? Math.min(implicitWidth, info.width - 32)
                                     : info.width - (likeBtn.visible ? 32 : 0)
                    maximumLineCount: 1
                    text: root.idle ? "Nothing playing" : Music.title
                    color: root.idle ? Theme.fgAlpha(Config.alphaSecondary) : Theme.fg
                    size: root.wide ? Config.iconLg : Config.textHeader; bold: true
                }
                // Like / unlike (Spotify tracks)
                Glyph {
                    id: likeBtn
                    anchors.verticalCenter: titleText.verticalCenter
                    visible: !root.idle && Music.source === "spotify"
                    width: 24; horizontalAlignment: Text.AlignHCenter
                    text: Music.liked === true ? "󰋑" : "󰋕"
                    color: Music.liked === true ? Theme.accent
                         : likeMa.containsMouse ? Theme.fg : Theme.fgAlpha(Config.alphaSecondary)
                    size: Config.iconLg
                    scale: likeMa.pressed ? 0.85 : 1
                    Behavior on scale { Anim { duration: Config.animFast } }
                    MouseArea {
                        id: likeMa; anchors.fill: parent; anchors.margins: -Config.gapTight
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: Music.toggleLike()
                    }
                }
            }
        }
        // Artists and album: links to their pages when known (Spotify)
        LinkLine {
            id: subLine
            width: parent.width
            center: root.wide
            color: Theme.fgAlpha(root.idle ? Config.alphaMuted : Config.alphaSecondary)
            parts: {
                if (root.idle) return [{ text: root.resumeHint ? "󰐊 resumes " + root.resumeHint : "Pick something on the right" }];
                let L = Music.links, out = [];
                if (L && L.artists && L.artists.length) {
                    L.artists.forEach((a, i) => {
                        if (i) out.push({ text: ", " });
                        out.push({ text: a.name, href: "artist|" + a.uri + "|" + a.name });
                    });
                    if (L.album && L.album.uri) {
                        out.push({ text: " — " });
                        out.push({ text: L.album.name, href: "album|" + L.album.uri + "|" + L.album.name });
                    }
                    return out;
                }
                let p = [];
                if (Music.artist) p.push(Music.artist);
                if (Music.album) p.push(Music.album);
                return [{ text: p.join(" — ") }];
            }
            onActivated: function(href) {
                let f = href.split("|");
                MusicView.openPage(f[0], f[1], f.slice(2).join("|"));
            }
        }
    }

    // --- Seek bar ---
    SeekBar {
        id: seek
        anchors.top: info.bottom; anchors.topMargin: Config.gapBlock
        width: parent.width
        opacity: root.idle ? 0.4 : 1
    }

    Transport {
        id: transport
        anchors.top: seek.bottom; anchors.topMargin: Config.gapItem
        anchors.horizontalCenter: parent.horizontalCenter
    }

    VolumeRow {
        id: volRow
        anchors.top: transport.bottom; anchors.topMargin: Config.gapBlock
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.ctrlWidth
    }

    // --- Output device (Spotify Connect) ---
    Rectangle {
        id: deviceBtn
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.ctrlWidth; height: Config.inputHeight; radius: height / 2
        color: devMa.containsMouse || devicePicker.visible ? Theme.hoverBg : Theme.cardBg
        border.color: Music.deviceRemote ? Theme.green : "transparent"; border.width: 1
        Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

        Row {
            anchors.left: parent.left; anchors.leftMargin: Config.gapBlock
            anchors.right: parent.right; anchors.rightMargin: Config.gapBlock
            anchors.verticalCenter: parent.verticalCenter; spacing: Config.gapItem
            Glyph {
                text: Music.deviceRemote ? "󰓃" : "󰌢"
                color: Music.deviceRemote ? Theme.green : Theme.fgAlpha(Config.alphaSecondary)
                size: Config.iconSm
                anchors.verticalCenter: parent.verticalCenter
            }
            Label {
                width: parent.width - 50
                text: (Music.deviceRemote ? "Playing on " : "") + Music.deviceName
                color: Music.deviceRemote ? Theme.green : Theme.fg
                size: Config.textSmall
                anchors.verticalCenter: parent.verticalCenter
            }
            Glyph {
                text: devicePicker.visible ? "󰅃" : "󰅀"
                color: Theme.fgAlpha(Config.alphaMeta)
                size: Config.iconSm
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        MouseArea {
            id: devMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: devicePicker.visible ? devicePicker.close() : devicePicker.open()
        }
    }

    DevicePicker {
        id: devicePicker
        anchors.bottom: deviceBtn.top; anchors.bottomMargin: Config.gapItem
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(root.ctrlWidth, 360)
        z: 20
    }
}
