import QtQuick

// Draws a contour design at one moment: four waves, each drifting at a speed of
// its own.
ShaderEffect {
    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1

    readonly property var _d: design || { h: 1, line: 0, phase: [0, 0, 0, 0] }

    // Phases stay small: float precision in the shader runs out after days
    function _turn(i, speed) { return (_d.phase[i] + speed * t) % (2 * Math.PI); }

    property vector2d size: Qt.vector2d(width * pixelRatio, height * pixelRatio)
    property real halfWidth: _d.line / 2 * size.y / _d.h
    property vector4d phase: Qt.vector4d(_turn(0, 0.05), _turn(1, -0.041), _turn(2, 0.033), _turn(3, 0.047))
    property color bg
    property color accent

    blending: opacity < 1
    fragmentShader: Qt.resolvedUrl("contours.frag.qsb")
}
