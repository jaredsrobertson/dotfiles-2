import QtQuick
import "../../globals"
import "../controls"

// The music panel's search box. Keeps the keyboard focus of the whole panel:
// every key press goes out through keyPressed() first (MusicKeys), what is
// not handled there edits the text.
Rectangle {
    id: root
    property alias text: input.text
    property string hint: ""
    signal edited(string text)
    signal keyPressed(var event)

    function focusInput() { input.forceActiveFocus() }

    height: Config.inputHeight; radius: Config.radiusControl; clip: true
    color: Theme.cardBg
    border.color: input.activeFocus ? Theme.accent : Theme.borderColor
    border.width: input.activeFocus ? 2 : 1
    Behavior on border.color { enabled: !SystemState.themeSwitching; ColorAnim {} }

    Glyph {
        id: icon
        anchors.left: parent.left; anchors.leftMargin: Config.gapBlock; anchors.verticalCenter: parent.verticalCenter
        size: Config.iconSm
        color: Theme.fgAlpha(Config.alphaSecondary); text: "󰍉"
    }
    TextInput {
        id: input
        anchors.left: icon.right; anchors.leftMargin: Config.gapItem
        anchors.right: clear.left; anchors.rightMargin: Config.gapItem
        anchors.verticalCenter: parent.verticalCenter
        font.family: Theme.fontFamily; font.pixelSize: Config.textBody
        color: Theme.fg; selectionColor: Theme.accent; selectedTextColor: Theme.bg; clip: true
        focus: true
        Label {
            anchors.verticalCenter: parent.verticalCenter; visible: !input.text
            width: parent.width
            color: Theme.fgAlpha(Config.alphaMuted)
            text: root.hint
        }
        onTextChanged: root.edited(text)
        Keys.onPressed: function(event) { root.keyPressed(event) }
    }
    Glyph {
        id: clear
        anchors.right: parent.right; anchors.rightMargin: Config.gapBlock; anchors.verticalCenter: parent.verticalCenter
        visible: input.text !== ""
        size: Config.iconSm
        text: "󰅖"; color: clearMa.containsMouse ? Theme.accent : Theme.fgAlpha(Config.alphaSecondary)
        MouseArea { id: clearMa; anchors.fill: parent; anchors.margins: -Config.gapTight; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: input.text = "" }
    }
}
