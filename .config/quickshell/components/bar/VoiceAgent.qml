import QtQuick
import "../../globals"

// AI page; right-click = talk. Shown on a machine that has computer-agent, or
// while a voice loop started by hand is at work. Dimmed = voice off or paused.
BarButton {
    visible: Agent.available || Agent.state !== "idle"
    glyph: Agent.glyph
    glyphColor: Agent.busy ? Theme.accent
              : Theme.fgAlpha((Agent.enabled || !Agent.voice) && !Agent.paused ? Config.alphaBarIcon : Config.alphaMuted)
    animateColor: true
    menuPage: "agent"
    onRightClicked: if (Agent.enabled) Agent.talk()
}
