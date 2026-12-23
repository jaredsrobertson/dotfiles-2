import QtQuick
import "../../globals"
import "../controls"

// Image entries of the clipboard overlay: thumbnail grid. Click = paste,
// right-click or × = delete.
Item {
    id: root

    property var entries: []           // [{ line, path, size }]
    property real cacheKey: 0          // changes per load: the files are rewritten in place

    readonly property int columns: 3

    signal paste(var entry)
    signal remove(var entry)

    Label {
        id: header
        text: "Images"
        size: Config.textMeta
        color: Theme.fgAlpha(Config.alphaMuted)
    }

    Label {
        visible: root.entries.length === 0
        anchors.top: header.bottom; anchors.topMargin: Config.gapBlock
        text: "No image entries"
        color: Theme.fgAlpha(Config.alphaMuted)
    }

    Flickable {
        id: flick
        SmoothScroll { flickable: flick }
        anchors.top: header.bottom; anchors.topMargin: Config.gapItem
        anchors.left: parent.left; anchors.right: parent.right
        anchors.bottom: parent.bottom
        contentHeight: grid.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Grid {
            id: grid
            width: parent.width
            columns: root.columns
            spacing: Config.gapItem
            readonly property real cell: (width - spacing * (columns - 1)) / columns

            Repeater {
                model: root.entries

                Rectangle {
                    id: card
                    required property var modelData
                    readonly property bool hovered: ma.containsMouse || del.containsMouse

                    width: grid.cell
                    height: grid.cell + Config.controlSm
                    radius: Config.radiusCard
                    color: hovered ? Theme.hoverBg : Theme.cardBg
                    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

                    MouseArea {
                        id: ma
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) root.remove(card.modelData);
                            else root.paste(card.modelData);
                        }
                    }

                    Image {
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                        anchors.margins: Config.gapTight
                        height: grid.cell - 2 * Config.gapTight
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                        // Decode at thumbnail size: 20 screenshots at full size held ~330 MB
                        sourceSize: Qt.size(2 * Math.ceil(grid.cell), 2 * Math.ceil(grid.cell))
                        source: "file://" + card.modelData.path + "?t=" + root.cacheKey
                    }

                    Label {
                        anchors.bottom: parent.bottom; anchors.bottomMargin: Config.gapTight
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 2 * Config.gapItem
                        horizontalAlignment: Text.AlignHCenter
                        text: card.modelData.size
                        size: Config.textBadge
                        color: Theme.fgAlpha(Config.alphaMeta)
                    }

                    Glyph {
                        anchors.top: parent.top; anchors.right: parent.right
                        anchors.margins: Config.gapTight
                        visible: card.hovered
                        text: "󰅖"
                        size: Config.textMeta
                        color: del.containsMouse ? Theme.red : Theme.fgAlpha(Config.alphaMuted)
                        MouseArea {
                            id: del
                            anchors.fill: parent; anchors.margins: -Config.gapTight
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.remove(card.modelData)
                        }
                    }
                }
            }
        }
    }

    ScrollFade { target: flick }
}
