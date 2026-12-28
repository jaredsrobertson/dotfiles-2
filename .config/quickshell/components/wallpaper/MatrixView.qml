import QtQuick

// Draws a matrix design at one moment: the glass of an old monitor, and on it only
// the trails of characters, so the empty part of the screen costs next to nothing.
// As many columns as fit are spread from edge to edge; the curve pulls their ends
// inward, so none ever leaves the screen. One row continues past top and bottom.
Item {
    id: root

    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1
    property color bg
    property color accent
    property color fg

    readonly property vector2d size: Qt.vector2d(width * pixelRatio, height * pixelRatio)
    // One character, whole physical pixels
    readonly property real _k: design ? size.y / design.h : 1
    readonly property vector2d box: design ? Qt.vector2d(Math.max(1, Math.round(design.box[0] * _k)),
                                                         Math.max(1, Math.round(design.box[1] * _k))) : Qt.vector2d(1, 1)
    readonly property int columns: Math.max(1, Math.floor(size.x / box.x))
    readonly property int rows: Math.ceil(size.y / box.y)
    readonly property int _beat: Math.floor(t * 12) % 64        // grain changes 12 times a second

    ShaderEffect {
        anchors.fill: parent
        property vector2d size: root.size
        property color bg: root.bg
        property color accent: root.accent
        blending: opacity < 1
        fragmentShader: Qt.resolvedUrl("tube.frag.qsb")
    }

    Repeater {
        model: root.design ? root.design.trails : []

        ShaderEffect {
            required property var modelData     // matrix.py: column, start, length, span, speed

            readonly property int _first: Math.max(-1, Math.ceil(head - len))
            readonly property int _last: Math.min(root.rows, Math.floor(head))

            visible: _last >= _first && column < root.columns
            x: origin.x / root.pixelRatio
            y: origin.y / root.pixelRatio
            width: area.x / root.pixelRatio
            height: area.y / root.pixelRatio

            property real column: modelData[0]
            property real head: (modelData[1] + modelData[4] * root.t) % modelData[3] - 1
            property real len: modelData[2]
            property real clock: root.t / 8 % 64
            property real scan: Math.max(2, Math.round(root.size.y / 400))
            property real pixelRatio: root.pixelRatio
            property vector2d size: root.size
            property vector2d area: Qt.vector2d(root.box.x, Math.max(0, _last - _first + 1) * root.box.y)
            property vector2d origin: Qt.vector2d((column + 0.5) * root.size.x / root.columns - root.box.x / 2, _first * root.box.y)
            property vector2d box: root.box
            property vector2d salt: Qt.vector2d(root.design.salt[0], root.design.salt[1])
            property vector2d grain: Qt.vector2d(root._beat * 17 % 64, root._beat * 29 % 64)
            property color bg: root.bg
            property color accent: root.accent
            property color fg: root.fg
            property Item sheet: letters

            mesh: GridMesh { resolution: Qt.size(1, 16) }
            vertexShader: Qt.resolvedUrl("matrix.vert.qsb")
            fragmentShader: Qt.resolvedUrl("matrix.frag.qsb")
        }
    }

    Sheet {
        id: letters
        smooth: true
    }
}
