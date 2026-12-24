import QtQuick
import "../../globals"

// Keyboard-hint footer shared by every overlay: same size, color and distance
// from the panel bottom. Format: "key action  ·  key action".
Label {
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Config.panelBottom
    anchors.horizontalCenter: parent.horizontalCenter
    color: Theme.fgAlpha(Config.alphaMuted)
    size: Config.textMeta
}
