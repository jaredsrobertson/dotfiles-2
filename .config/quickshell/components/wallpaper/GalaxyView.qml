import QtQuick
import "galaxy.js" as Galaxy

// Draws a galaxy design at one moment. Motion comes from galaxy.js, the picture
// from galaxy.frag.
ShaderEffect {
    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1

    readonly property var _d: design || { h: 1, cell: 1, x: 0, y: 0, arms: 2, wind: 0, bulge: 1, sharp: 0,
                                          clumps: 0, disc: 1, way: 1, roll: 0, tilt: 0, phase: [0, 0, 0], salt: 0 }
    readonly property real _roll: Galaxy.roll(_d, t)
    readonly property var _flares: Galaxy.flares(_d, t, size.y / cell)

    function _four(first, n) {
        const f = _flares;
        return Qt.vector4d(f[first][n], f[first + 1][n], f[first + 2][n], f[first + 3][n]);
    }

    property vector2d size: Qt.vector2d(width * pixelRatio, height * pixelRatio)
    // Dots are whole physical pixels, on any screen
    property real cell: Math.max(1, Math.round(_d.cell * size.y / _d.h))
    property real salt: _d.salt
    property real beat: 2 * Math.PI * (t / 120 % 1)
    property vector2d center: Qt.vector2d(_d.x, _d.y)
    property vector2d roll: Qt.vector2d(Math.cos(_roll), Math.sin(_roll))
    property real stretch: 1 / Math.cos(Galaxy.tilt(_d, t))
    property real disc: _d.disc
    property vector4d arms: Qt.vector4d(_d.arms, _d.wind, _d.bulge, _d.sharp)
    property vector3d turn: Qt.vector3d(_d.way, Galaxy.spin(t), _d.phase[2])
    property real clumps: _d.clumps
    property vector4d flareX0: _four(0, 0)
    property vector4d flareY0: _four(0, 1)
    property vector4d flareSize0: _four(0, 2)
    property vector4d flareX1: _four(4, 0)
    property vector4d flareY1: _four(4, 1)
    property vector4d flareSize1: _four(4, 2)
    property color bg
    property color accent
    property color fg
    property Item sheet: Sheet {}

    blending: opacity < 1
    fragmentShader: Qt.resolvedUrl("galaxy.frag.qsb")
}
