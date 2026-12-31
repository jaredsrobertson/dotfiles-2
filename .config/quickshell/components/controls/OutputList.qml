import QtQuick
import "../../globals"

// Sound outputs, the default one marked; click = make it the default.
Column {
    width: parent ? parent.width : 0
    spacing: Config.gapHair

    Repeater {
        model: Sound.sinks
        ListRow {
            required property var modelData
            glyph: "󰓃"
            label: Sound.label(modelData)
            current: modelData === Sound.sink
            onClicked: Sound.setDefaultSink(modelData)
        }
    }
}
