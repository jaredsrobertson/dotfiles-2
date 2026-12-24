import QtQuick
import "../../globals"

// Output volume (Sound = PipeWire). Glyph click = mute.
LevelBar {
    glyph: Sound.muted ? "󰝟" : "󰕾"
    value: Sound.volume
    muted: Sound.muted
    onMoved: function(v) { Sound.setVolume(v) }
    onGlyphClicked: Sound.toggleMute()
}
