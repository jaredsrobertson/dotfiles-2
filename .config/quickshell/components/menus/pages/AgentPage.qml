import QtQuick
import "../../../globals"
import "../../controls"

// Local AI: the voice agent (on / off, talk, a terminal with what it hears and
// does; only where voice is set up), the agent's model, the chat page.
Column {
    id: agentRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapBlock

    property bool pageActive: false
    onPageActiveChanged: if (pageActive) Agent.refresh()

    ListRow {
        visible: Agent.voice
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
        readonly property int count: 1 + (Agent.voice ? 1 : 0) + (canTalk ? 1 : 0)
        readonly property real buttonWidth: (width - (count - 1) * spacing) / count

        ActionButton {
            visible: actions.canTalk
            width: actions.buttonWidth
            glyph: "󰍬"
            text: "Talk"
            onClicked: { ShellBus.call("closeMenu", ""); Agent.talk(); }
        }
        ActionButton {
            visible: Agent.voice
            width: actions.buttonWidth
            glyph: "󰆍"
            text: "Activity"
            onClicked: { ShellBus.call("closeMenu", ""); Agent.showActivity(); }
        }
        ActionButton {
            width: actions.buttonWidth
            glyph: "󰭹"
            text: "Chat"
            onClicked: { ShellBus.call("closeMenu", ""); Agent.openChat(); }
        }
    }

    ScriptPicker { label: "Model"; script: "ai-model.sh"; active: agentRoot.pageActive }
}
