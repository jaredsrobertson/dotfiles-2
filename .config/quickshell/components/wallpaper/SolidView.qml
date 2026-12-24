import QtQuick
import "solids.js" as Solids

// One solid at one moment, centered on its place in the design. The item is
// only as large as the solid, so the rest of the screen costs nothing.
ShaderEffect {
    id: root

    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property int number: 0              // which of its solids; later ones are in front
    property real t: 0
    property real k: 1                  // design px -> physical px
    property real pixelRatio: 1
    property real line: 0               // line width in design px
    property bool wireframe: false      // else low poly

    readonly property var solid: design && design.solids[number] || null
    readonly property var _at: solid ? Solids.pose(design, number, t) : { x: 0, y: 0, scale: 1 }
    readonly property real _r: solid ? solid.r * k * _at.scale : 0
    readonly property real _line: line * k * _at.scale
    readonly property var _p: solid ? Solids.project(solid, t, _r) : { planes: [], outline: [] }

    // Four rows; a row that is not used never wins in the shader
    function _rows(list, i, unused) {
        const a = list[i] || unused, b = list[i + 1] || unused, c = list[i + 2] || unused, d = list[i + 3] || unused;
        return Qt.matrix4x4(a[0], a[1], a[2], a[3], b[0], b[1], b[2], b[3],
                            c[0], c[1], c[2], c[3], d[0], d[1], d[2], d[3]);
    }
    function _face(i) { return _rows(_p.planes, i * 4, [0, 0, 0, 0]); }
    function _out(i) { return _rows(_p.outline, i * 4, [0, 0, -1e6, 0]); }

    visible: solid !== null
    width: 2 * extent / pixelRatio
    height: width
    x: _at.x * k / pixelRatio - width / 2
    y: _at.y * k / pixelRatio - height / 2

    property real extent: _r + 2 * _line + 1
    property real halfWidth: _line / 2
    property real radius: _r
    property real wire: wireframe ? 1 : 0
    property real cell: 1               // dither cell, physical px
    property vector2d origin: Qt.vector2d(_at.x * k, _at.y * k)
    property color bg
    property color accent
    property matrix4x4 out0: _out(0)
    property matrix4x4 out1: _out(1)
    property matrix4x4 out2: _out(2)
    property matrix4x4 face0: _face(0)
    property matrix4x4 face1: _face(1)
    property matrix4x4 face2: _face(2)

    fragmentShader: Qt.resolvedUrl("solids.frag.qsb")
}
