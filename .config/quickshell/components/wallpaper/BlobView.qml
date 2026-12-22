import QtQuick
import "motion.js" as Motion

// Draws a wallpaper design at one moment. t = 0 is the design as generated; the
// blobs' positions come from motion.js, the picture from blobs.frag.
ShaderEffect {
    id: root

    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1

    // Sizes in the design are physical pixels of _d.w x _d.h
    readonly property var _d: design || { w: 1, h: 1, blobs: [], levels: [], alphas: [], warp: 0, warpScale: 1 }
    readonly property real k: height * pixelRatio / _d.h
    readonly property var _rings: {
        let lv = _d.levels.slice(), al = _d.alphas.slice();
        while (lv.length < 12) { lv.push(1e6); al.push(0); }
        return { lv, al };
    }

    readonly property var _lobes: Motion.lobes(_d)
    readonly property var _now: Motion.at(_d, _lobes, t)

    function _blob(b) { return b ? Qt.vector4d(b.x * k, b.y * k, b.r * k, b.stretch) : Qt.vector4d(0, 0, 0, 1); }
    function _rot(a, b) {
        const p = a ? a.angle : 0, q = b ? b.angle : 0;
        return Qt.vector4d(Math.cos(p), Math.sin(p), Math.cos(q), Math.sin(q));
    }
    // Phases stay small: float precision in the shader runs out after days
    function _turn(a) { return a % (2 * Math.PI); }
    function _vec(a, i) { return Qt.vector4d(a[i], a[i + 1], a[i + 2], a[i + 3]); }

    property vector2d size: Qt.vector2d(width * pixelRatio, height * pixelRatio)
    property real halfWidth: 1.1 * size.y / 1080
    property vector4d warp: Qt.vector4d(_d.warp * 0.5 * k, 3 / (_d.warpScale * k), _turn(t * 0.05), _turn(1.7 - t * 0.037))
    property vector4d blob0: _blob(_now[0])
    property vector4d blob1: _blob(_now[1])
    property vector4d blob2: _blob(_now[2])
    property vector4d blob3: _blob(_now[3])
    property vector4d blob4: _blob(_now[4])
    property vector4d rot01: _rot(_now[0], _now[1])
    property vector4d rot23: _rot(_now[2], _now[3])
    property vector4d rot4: _rot(_now[4])
    property vector4d lv0: _vec(_rings.lv, 0)
    property vector4d lv1: _vec(_rings.lv, 4)
    property vector4d lv2: _vec(_rings.lv, 8)
    property vector4d al0: _vec(_rings.al, 0)
    property vector4d al1: _vec(_rings.al, 4)
    property vector4d al2: _vec(_rings.al, 8)
    property color bg
    property color accent

    blending: opacity < 1
    fragmentShader: Qt.resolvedUrl("blobs.frag.qsb")
}
