import QtQuick
import Quickshell.Io
import "../../globals"

// Spectrum bars under the cover. cava (64 bands, 30 fps) listens to the
// "Music" output, before the music volume; it runs only while `running`. Its
// frames are targets the bars ease toward, 60 times a second.
Item {
    id: root

    property bool running: false
    property real spacing: 2
    readonly property int bars: 64
    readonly property real rate: 18  // easing rate (1/s): ~55 ms to settle 63 %

    property var _levels: []         // drawn, 0..100
    property var _target: []         // latest cava frame

    onRunningChanged: if (!running) { _levels = []; _target = []; }

    Timer {
        interval: 16; repeat: true
        running: root.running && root._target.length > 0
        onTriggered: {
            let k = 1 - Math.exp(-interval / 1000 * root.rate), moving = false;
            root._levels = root._target.map((to, i) => {
                let from = root._levels[i] || 0, v = from + (to - from) * k;
                if (Math.abs(to - v) <= 0.2) return to;
                moving = true;
                return v;
            });
            if (!moving) root._target = [];      // settled: rest until the next cava frame
        }
    }

    Process {
        running: root.running
        command: ["cava", "-p", Config.scriptsDir + "/music/cava.conf"]
        stdout: SplitParser {
            onRead: data => root._target = data.split(";").slice(0, root.bars).map(v => parseInt(v) || 0)
        }
    }

    Row {
        anchors.fill: parent
        spacing: root.spacing
        Repeater {
            model: root.bars
            Rectangle {
                required property int index
                readonly property real level: (root._levels[index] || 0) / 100
                width: Math.max(1, (root.width - root.spacing * (root.bars - 1)) / root.bars)
                height: Math.max(2, root.height * level)
                y: root.height - height
                radius: Math.min(width / 2, 2)
                color: Theme.accent
                opacity: 0.35 + 0.65 * level
            }
        }
    }
}
