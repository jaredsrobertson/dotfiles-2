import QtQuick
import "planet.js" as Planet

// Draws a planet design at one moment. Motion comes from planet.js, the picture
// from planet.frag.
ShaderEffect {
    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1

    readonly property var _d: design || { w: 1, h: 1, cell: 1, stripes: [], finish: "dots", x: 0, y: 0, r: 1,
                                          side: 1, light: 0, swing: 0, turn: 0, orbit: 0, skew: 0, salt: 0 }
    readonly property var _moon: Planet.moon(_d, t)
    readonly property var _axes: Planet.axes(_d, t)

    function _vec(v) { return Qt.vector3d(v[0], v[1], v[2]); }

    property vector2d size: Qt.vector2d(width * pixelRatio, height * pixelRatio)
    // Dots are whole physical pixels, on any screen
    property real cell: Math.max(1, Math.round(_d.cell * size.y / _d.h))
    property real salt: _d.salt
    property real beat: 2 * Math.PI * (t / 120 % 1)
    property real dots: _d.finish === "dots" ? 1 : 0
    property real density: _d.stripes.length ? _d.stripes[0] : 0
    property vector4d vary: density ? Qt.vector4d(_d.stripes[1], _d.stripes[2], _d.stripes[3], _d.stripes[4])
                                    : Qt.vector4d(0, 0, 0, 0)
    property vector3d planet: Qt.vector3d(_d.x, _d.y, _d.r)
    property vector3d light: _vec(Planet.light(_d, t))
    property vector4d moon: Qt.vector4d(_moon[0], _moon[1], _moon[2], _moon[3])
    property vector3d axis0: _vec(_axes[0])
    property vector3d axis1: _vec(_axes[1])
    property color bg
    property color accent
    property color fg
    property Item sheet: Sheet {}

    blending: opacity < 1
    fragmentShader: Qt.resolvedUrl("planet.frag.qsb")
}
