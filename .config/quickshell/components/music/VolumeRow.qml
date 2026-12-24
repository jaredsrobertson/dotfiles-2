import QtQuick
import "../../globals"
import "../controls"

// Music volume (this player only, not the system output). Glyph click = mute.
LevelBar {
    property int _before: 80
    glyph: Music.volume === 0 ? "󰝟" : "󰕾"
    value: Music.volume
    commitMs: 60
    onMoved: function(v) { Music.volume = v }
    onCommitted: function(v) { Music.setVolume(v) }
    onGlyphClicked: {
        if (Music.volume > 0) { _before = Music.volume; Music.setVolume(0); }
        else Music.setVolume(_before || 80);
    }
}
