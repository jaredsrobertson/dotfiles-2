import QtQuick
import "../../../globals"
import "../../controls"

// Voice agent: on / off, talk, and a terminal with what it hears and does.
Column {
    id: agentRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapItem

    property bool pageActive: false
    onPageActiveChanged: if (pageActive) Agent.refresh()

    ListRow {
        interactive: false
        glyph: Agent.glyph
        glyphColor: Agent.busy ? Theme.accent : Theme.fgAlpha(Config.alphaSecondary)
        label: "Voice agent"
        sublabel: Agent.label

        ToggleSwitch {
            checked: Agent.enabled
            onToggled: Agent.setEnabled(!Agent.enabled)
        }
    }

    ActionButton {
        width: parent.width
        glyph: "󰍬"
        text: "Talk"
        visible: Agent.running && Agent.enabled
        onClicked: { ShellBus.call("closeMenu", ""); Agent.talk(); }
    }

    ActionButton {
        width: parent.width
        glyph: "󰆍"
        text: "Show activity"
        onClicked: { ShellBus.call("closeMenu", ""); Agent.showActivity(); }
    }
}
