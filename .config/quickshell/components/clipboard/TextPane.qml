import QtQuick
import "../../globals"
import "../controls"

// Text entries of the clipboard overlay: up to three lines each, keyboard
// cursor = selectedIndex. Click = paste, right-click or × = delete.
Item {
    id: root

    property var entries: []           // [{ line, label }]
    property string emptyText: ""
    property int selectedIndex: 0

    signal selected(int index)
    signal paste(var entry)
    signal remove(var entry)

    Label {
        id: header
        text: "Text"
        size: Config.textMeta
        color: Theme.fgAlpha(Config.alphaMuted)
    }

    Label {
        visible: root.entries.length === 0
        anchors.top: header.bottom; anchors.topMargin: Config.gapBlock
        text: root.emptyText
        color: Theme.fgAlpha(Config.alphaMuted)
    }

    ListView {
        id: list
        SmoothScroll { flickable: list }
        anchors.top: header.bottom; anchors.topMargin: Config.gapItem
        anchors.left: parent.left
        anchors.right: parent.right; anchors.rightMargin: Config.gapItem
        anchors.bottom: parent.bottom
        model: root.entries
        spacing: Config.gapTight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: root.selectedIndex

        onCurrentIndexChanged: {
            if (currentIndex >= 0 && currentIndex < count)
                positionViewAtIndex(currentIndex, ListView.Contain);
        }

        delegate: ListRow {
            id: row
            required property int index
            required property var modelData
            width: ListView.view.width
            label: modelData.label
            labelLines: 3
            current: index === root.selectedIndex
            onHoveredChanged: if (hovered) root.selected(index)
            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) root.remove(modelData);
                else root.paste(modelData);
            }

            Glyph {
                visible: row.hovered || del.containsMouse || row.current
                text: "󰅖"
                size: Config.textSmall
                color: del.containsMouse ? Theme.red : Theme.fgAlpha(Config.alphaMuted)
                MouseArea {
                    id: del
                    anchors.fill: parent; anchors.margins: -Config.gapTight
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.remove(row.modelData)
                }
            }
        }
    }

    ScrollFade { target: list }
}
