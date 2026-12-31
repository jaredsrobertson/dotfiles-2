import QtQuick
import "../../globals"

// Sound page; right-click = mute. Desktop only: a laptop has the volume in the
// control center, and shows an icon only while muted (Bar.qml).
BarButton {
    visible: !SystemState.isLaptop
    glyph: Sound.muted ? "󰝟" : "󰕾"
    glyphColor: Sound.muted ? Theme.red : Theme.fgAlpha(Config.alphaBarIcon)
    menuPage: "sound"
    onRightClicked: Sound.toggleMute()
}
