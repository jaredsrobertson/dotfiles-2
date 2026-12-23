import QtQuick
import "../../globals"
import "../controls"

// Music volume (this player only, not the system output): mute toggle,
// slider, level.
Row {
    id: root
    spacing: Config.gapItem

    Glyph {
        anchors.verticalCenter: parent.verticalCenter
        text: Music.volume === 0 ? "󰝟" : Music.volume < 50 ? "󰖀" : "󰕾"
        color: Theme.fgAlpha(Config.alphaSecondary)
        size: Config.iconMd
        MouseArea {
            anchors.fill: parent; anchors.margins: -Config.gapTight; cursorShape: Qt.PointingHandCursor
            property int _before: 80
            onClicked: {
                if (Music.volume > 0) { _before = Music.volume; Music.setVolume(0); }
                else Music.setVolume(_before || 80);
            }
        }
    }
    Slider {
        width: parent.width - Config.iconMd - Config.rowHeight - 2 * root.spacing
        anchors.verticalCenter: parent.verticalCenter
        value: Music.volume
        commitMs: 60
        onMoved: function(v) { Music.volume = v }
        onCommitted: function(v) { Music.setVolume(v) }
    }
    Label {
        anchors.verticalCenter: parent.verticalCenter
        width: Config.rowHeight; horizontalAlignment: Text.AlignRight
        text: Music.volume; color: Theme.fgAlpha(Config.alphaMeta)
        size: Config.textMeta
    }
}
