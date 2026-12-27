import QtQuick

// Draws a matrix design at one moment. Everything moves in matrix.frag; it only
// needs the time.
ShaderEffect {
    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1

    readonly property var _d: design || { h: 1, box: [1, 1], salt: [0, 0, 0] }

    function _px(side) { return Math.max(1, Math.round(_d.box[side] * size.y / _d.h)); }

    property vector2d size: Qt.vector2d(width * pixelRatio, height * pixelRatio)
    property vector2d box: Qt.vector2d(_px(0), _px(1))
    property real rows: Math.ceil(size.y / box.y)
    // In two parts: a float in the shader cannot hold days and milliseconds at once
    property vector2d clock: Qt.vector2d(Math.floor(t / 64), t % 64)
    property vector3d salt: Qt.vector3d(_d.salt[0], _d.salt[1], _d.salt[2])
    property color bg
    property color accent
    property color fg
    property Item sheet: Sheet { smooth: true }

    blending: opacity < 1
    fragmentShader: Qt.resolvedUrl("matrix.frag.qsb")
}
