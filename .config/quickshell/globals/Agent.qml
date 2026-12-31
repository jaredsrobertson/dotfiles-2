pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// computer-agent (optional) and its voice loop (systemd user unit agent-voice).
//
//   available   the agent is set up here: it has a local.toml, or voice
//   voice       this machine opted in to voice: the marker file exists (the agent's
//               install.sh --enable-voice)
//   enabled     the user's switch. Kept in the marker ("off"), so it holds
//               over a reboot: hypr/autostart.lua reads it too
//   state       idle | listening | recording | thinking | speaking |
//               paused-audio | paused-call (wake word off while something
//               plays or uses the microphone; talk() still works), reported
//               by the agent over IPC (agentState)
Singleton {
    id: root

    readonly property bool available: configured || voice
    property bool configured: false
    property bool voice: false
    property bool enabled: false
    property bool running: false
    property string state: "idle"

    readonly property bool busy: state === "recording" || state === "thinking" || state === "speaking"
    readonly property bool paused: state.startsWith("paused")
    // Robot; a microphone only while it records what you say
    readonly property string glyph: state === "recording" ? "󰍬"
        : voice && !enabled || paused ? "󱚧" : "󰚩"
    readonly property string label: !enabled ? "Off"
        : !running ? "Not running"
        : ({ listening: "Listening", recording: "Recording", thinking: "Thinking", speaking: "Speaking",
             "paused-audio": "Paused: audio playing", "paused-call": "Paused: microphone in use" })[state] || "On"

    function setEnabled(on) {
        enabled = on;                       // shown at once
        marker.setText(on ? "on\n" : "off\n");
        if (!on) state = "idle";            // a stopped agent reports nothing
        unit.command = ["systemctl", "--user", on ? "start" : "stop", "agent-voice"];
        unit.running = true;
    }

    function talk() { Quickshell.execDetached([Config.binDir + "/agent", "--ptt"]) }

    // What it heard, which tools it used, what it answered. Title: rules.lua.
    function showActivity() {
        Config.launchApp(["kitty", "--title", "agent-activity", "-e",
            "journalctl", "--user", "-u", "agent-voice", "-f", "-o", "cat", "-n", "100"]);
    }

    // llama-swap's chat page, in the browser of SUPER+B
    function openChat() {
        Config.launchApp(["env", "MOZ_APP_REMOTINGNAME=zen-default", "zen-browser",
            "http://127.0.0.1:9292/ui/#/playground"]);
    }

    function refresh() { if (voice) check.running = true }
    onVoiceChanged: refresh()

    FileView {
        path: Config.configDir + "/computer-agent/local.toml"
        blockLoading: true
        printErrors: false
        onLoaded: root.configured = true
    }

    FileView {
        id: marker
        path: Config.homeDir + "/.local/state/computer-agent/voice-autostart"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { root.enabled = text().trim() !== "off"; root.voice = true }
        onLoadFailed: root.voice = false
    }

    Process { id: unit; onExited: root.refresh() }

    Process {
        id: check
        command: ["systemctl", "--user", "is-active", "--quiet", "agent-voice"]
        onExited: code => {
            root.running = code === 0;
            if (!root.running) root.state = "idle";
        }
    }
}
