import QtQuick
import "../../globals"

// Round button with one glyph. lit = on (accent); hover is fg; tip = tooltip.
//   IconButton { glyph: "󰅁"; tip: "Back  (Esc)"; onClicked: back() }
Rectangle {
    id: root
    property string glyph: ""
    property int size: Config.iconSm
    property int diameter: Config.buttonRound
    property bool lit: false
    property color glyphColor: Theme.fgAlpha(Config.alphaSecondary)
    property color hoverColor: Theme.fg
    property string tip: ""
    property string tipSide: "below"
    property string tipAlign: "center"
    readonly property bool hovered: ma.containsMouse
    signal clicked()

    width: diameter; height: diameter; radius: height / 2
    color: hovered ? Theme.hoverBg : "transparent"
    Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

    Glyph {
        anchors.centerIn: parent
        text: root.glyph; size: root.size
        color: root.lit ? Theme.accent : (root.hovered ? root.hoverColor : root.glyphColor)
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
    Tooltip { text: root.tip; shown: root.tip !== "" && ma.containsMouse; side: root.tipSide; align: root.tipAlign }
}
