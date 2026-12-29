import QtQuick
import "../../globals"

// Bar clock. Opens the control center; right-click = calendar.
BarButton {
    text: Qt.formatTime(SystemState.clock.date, "HH:mm")
    bold: true
    glyphColor: Theme.fg
    menuPage: "all"
    onRightClicked: ShellBus.call("openMenu", "calendar")
}
