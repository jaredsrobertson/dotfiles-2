pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Audio state from PipeWire directly (Quickshell.Services.Pipewire): default
// output/input volume + mute, output device list, default-device switch.
// Volumes are 0-100 (percent); writes take effect immediately.
// (Named Sound, not Audio: components/bar/Audio.qml is the bar icon.)
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    // audio.volume / audio.muted are only valid on bound nodes.
    PwObjectTracker { objects: [root.sink, root.source].filter(n => n) }

    readonly property bool _sinkOk: !!(sink && sink.audio)
    readonly property bool _sourceOk: !!(source && source.audio)

    readonly property int volume: _sinkOk ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: _sinkOk ? sink.audio.muted : false
    readonly property int micVolume: _sourceOk ? Math.round(source.audio.volume * 100) : 0
    readonly property bool micMuted: _sourceOk ? source.audio.muted : false

    function setVolume(pct) { if (_sinkOk) sink.audio.volume = Math.max(0, Math.min(100, pct)) / 100 }
    function toggleMute() { if (_sinkOk) sink.audio.muted = !sink.audio.muted }
    function setMicVolume(pct) { if (_sourceOk) source.audio.volume = Math.max(0, Math.min(100, pct)) / 100 }
    function toggleMicMute() { if (_sourceOk) source.audio.muted = !source.audio.muted }

    // Outputs for the picker: real devices only. EasyEffects' sink and the music
    // panel's internal one feed those; neither is meant to be the default.
    readonly property var internalSinks: ["easyeffects_sink", "music"]
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream
                                                                   && !internalSinks.includes(n.name))
    function label(node) { return node ? (node.description || node.nickname || node.name) : "—" }
    function setDefaultSink(node) { Pipewire.preferredDefaultAudioSink = node }
}
