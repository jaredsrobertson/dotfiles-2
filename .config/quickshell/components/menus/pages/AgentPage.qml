import QtQuick
import "../../../globals"
import "../../controls"

// Voice agent: on / off, talk, and a terminal with what it hears and does.
Column {
    id: agentRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapBlock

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

    Row {
        id: actions
        width: parent.width
        spacing: Config.gapItem
        readonly property bool canTalk: Agent.running && Agent.enabled

        ActionButton {
            visible: actions.canTalk
            width: (actions.width - actions.spacing) / 2
            glyph: "󰍬"
            text: "Talk"
            onClicked: { ShellBus.call("closeMenu", ""); Agent.talk(); }
        }
        ActionButton {
            width: actions.canTalk ? (actions.width - actions.spacing) / 2 : actions.width
            glyph: "󰆍"
            text: "Activity"
            onClicked: { ShellBus.call("closeMenu", ""); Agent.showActivity(); }
        }
    }
}
