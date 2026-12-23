import QtQuick
import "../../globals"
import "../controls"

// Collapses a column of the music panel; hidden when it is the last one open.
IconButton {
    height: Config.inputHeight; radius: Config.radiusControl
    visible: (MusicView.colNow + MusicView.colBrowse + MusicView.colSide) > 1
    glyph: "󰅁"
    tip: "Collapse"; tipAlign: "end"
}
