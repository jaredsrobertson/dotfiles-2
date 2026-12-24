import QtQuick
import "dither.js" as Dither

// Draws a dither design at one moment. Motion comes from dither.js, the picture
// from dither.frag.
ShaderEffect {
    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1

    readonly property var _d: design || { look: "tide", w: 1, h: 1, cell: 1, swell: [0, 0, 0], width: [0, 0, 0], phase: [0, 0, 0] }
    readonly property var _shape: Dither.shape(_d, t)

    function _phase(phase, speed) {
        const p = Dither.swell(phase, t, speed);
        return Qt.vector3d(p[0], p[1], p[2]);
    }

    property vector2d size: Qt.vector2d(width * pixelRatio, height * pixelRatio)
    // Dots are whole physical pixels, on any screen
    property real cell: Math.max(1, Math.round(_d.cell * size.y / _d.h))
    property real look: Dither.LOOKS[_d.look]
    property vector3d swellPhase: _phase(_d.swell, _d.look === "tide" ? 1.3 : 1.2)
    property vector3d widthPhase: _phase(_d.width, 1)
    property vector4d shape: Qt.vector4d(_shape[0], _shape[1], _shape[2], _shape[3])
    property color bg
    property color accent
    property Item noise: tile

    blending: opacity < 1
    fragmentShader: Qt.resolvedUrl("dither.frag.qsb")

    Image {
        id: tile
        visible: false
        smooth: false
        source: Qt.resolvedUrl("noise.png")
    }
}
