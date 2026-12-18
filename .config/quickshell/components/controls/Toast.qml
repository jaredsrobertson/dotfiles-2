import QtQuick
import "../../globals"

// A short message over a panel: an error (red) or a confirmation (accent).
// Fades out after Config.toastMs. Anchor it where it should appear.
//   Toast { id: toast; anchors.horizontalCenter: parent.horizontalCenter; ... }
//   toast.show("Added to queue", true)
Rectangle {
    id: root
    property bool good: false
    property real maxWidth: parent ? parent.width - 2 * Config.overlayPadding : 0

    function show(message, good) {
        if (!message) return;
        label.text = message;
        root.good = !!good;
        opacity = 1;
        hide.restart();
    }

    width: Math.min(label.implicitWidth + 2 * Config.menuPadding, maxWidth)
    height: Config.inputHeight; radius: height / 2
    color: Theme.panelBg
    border.color: good ? Theme.accent : Theme.red; border.width: 1
    opacity: 0; visible: opacity > 0; z: 50
    Behavior on opacity { Anim {} }

    Label {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width - 2 * Config.menuPadding)
        size: Config.textSmall
        color: root.good ? Theme.accent : Theme.red
    }
    Timer { id: hide; interval: Config.toastMs; onTriggered: root.opacity = 0 }
}
