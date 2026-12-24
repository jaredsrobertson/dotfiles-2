import QtQuick
import Quickshell
import "../../globals"

// Bar clock. Opens the control center; right-click = calendar.
BarButton {
    text: sysClock.hours.toString().padStart(2, '0') + ":" + sysClock.minutes.toString().padStart(2, '0')
    bold: true
    glyphColor: Theme.fg
    menuPage: "all"
    onRightClicked: ShellBus.call("openMenu", "calendar")

    SystemClock { id: sysClock }
}
