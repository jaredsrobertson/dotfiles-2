import QtQuick
import "../../globals"

// Microphone: on = full level, off = muted
ListRow {
    glyph: Sound.micOn ? "󰍬" : "󰍭"
    label: "Microphone"
    onClicked: Sound.setMic(!Sound.micOn)
    ToggleSwitch { checked: Sound.micOn; onToggled: Sound.setMic(!Sound.micOn) }
}
