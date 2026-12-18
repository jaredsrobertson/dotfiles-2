import QtQuick
import "../../globals"

// Stay Awake toggle (Power.stayAwake): no idle dim, lock or suspend until
// switched off or, on a laptop, unplugged.
ToggleChip {
    active: Power.stayAwake
    icon: active ? "󰅶" : "󰾪"
    label: "Stay Awake"
    sublabel: active ? (SystemState.hasBattery ? "Until unplugged" : "On") : "Off"
    onClicked: Power.stayAwake = !Power.stayAwake
}
