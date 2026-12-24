import QtQuick
import "../../globals"

// Voice agent page; right-click = talk. Shown on a machine that has the voice
// loop, or while one started by hand is at work.
BarButton {
    visible: Agent.available || Agent.state !== "idle"
    glyph: Agent.glyph
    glyphColor: Agent.state === "recording" ? Theme.red
              : Agent.busy ? Theme.accent
              : Theme.fgAlpha(Agent.enabled && !Agent.paused ? Config.alphaBarIcon : Config.alphaMuted)
    animateColor: true
    menuPage: "agent"
    onRightClicked: if (Agent.enabled) Agent.talk()
}
