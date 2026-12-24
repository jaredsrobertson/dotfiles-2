pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// computer-agent's voice loop (optional; systemd user unit agent-voice).
//
//   available   this machine opted in: the marker file exists (the agent's
//               install.sh --enable-voice)
//   enabled     the user's switch. Kept in the marker ("off"), so it holds
//               over a reboot: hypr/autostart.lua reads it too
//   state       idle | listening | recording | thinking | speaking |
//               paused-audio | paused-call (wake word off while something
//               plays or uses the microphone; talk() still works), reported
//               by the agent over IPC (agentState)
Singleton {
    id: root

    property bool available: false
    property bool enabled: false
    property bool running: false
    property string state: "idle"

    readonly property bool busy: state === "recording" || state === "thinking" || state === "speaking"
    readonly property bool paused: state.startsWith("paused")
    // Robot; a microphone only while it records what you say
    readonly property string glyph: state === "recording" ? "󰍬"
        : available && !enabled || paused ? "󱚧" : "󰚩"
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

    function refresh() { check.running = true }
    onAvailableChanged: if (available) refresh()

    FileView {
        id: marker
        path: Config.homeDir + "/.local/state/computer-agent/voice-autostart"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { root.enabled = text().trim() !== "off"; root.available = true }
        onLoadFailed: root.available = false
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
