import QtQuick
import Quickshell.Widgets
import "../../globals"
import "../controls"

// Small cover with a glyph while there is no picture. round: artists.
//   Cover { source: model.image; glyph: "󰎈" }
ClippingRectangle {
    id: root
    property string source: ""
    property string glyph: "󰎈"
    property color glyphColor: Theme.fgAlpha(Config.alphaMuted)
    property bool round: false
    property int size: Config.trackCover

    width: size; height: size
    radius: round ? size / 2 : Config.radiusCard
    color: Theme.cardBg

    Image {
        id: img
        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(2 * root.size, 2 * root.size)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: status === Image.Ready
    }
    Glyph { anchors.centerIn: parent; visible: !img.visible; text: root.glyph; color: root.glyphColor }
}
