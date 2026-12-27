import QtQuick

// Draws a wallpaper design of any effect at one moment. t = 0 is the design as
// wallpaper-gen.py rendered it. All effects stay loaded, the unused ones hidden
// (free), so a design can change effect without an empty frame.
Item {
    id: root

    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1
    property color bg
    property color accent
    property color fg

    readonly property string effect: design !== null && design.effect || "blobs"
    readonly property bool blobs: effect === "blobs"
    readonly property bool solids: effect === "solids"
    readonly property bool dither: effect === "dither"
    readonly property bool contours: effect === "contours"
    readonly property bool galaxy: effect === "galaxy"
    readonly property bool matrix: effect === "matrix"
    readonly property bool planet: effect === "planet"
    readonly property bool life: effect === "life"

    // No layers in this window: Qt 6.12 then hands shaders that read an image the
    // wrong texture.

    BlobView {
        anchors.fill: parent
        visible: root.blobs
        design: root.blobs ? root.design : null
        t: root.blobs ? root.t : 0
        pixelRatio: root.pixelRatio
        bg: root.bg
        accent: root.accent
    }

    DitherView {
        anchors.fill: parent
        visible: root.dither
        design: root.dither ? root.design : null
        t: root.dither ? root.t : 0
        pixelRatio: root.pixelRatio
        bg: root.bg
        accent: root.accent
    }

    ContourView {
        anchors.fill: parent
        visible: root.contours
        design: root.contours ? root.design : null
        t: root.contours ? root.t : 0
        pixelRatio: root.pixelRatio
        bg: root.bg
        accent: root.accent
    }

    GalaxyView {
        anchors.fill: parent
        visible: root.galaxy
        design: root.galaxy ? root.design : null
        t: root.galaxy ? root.t : 0
        pixelRatio: root.pixelRatio
        bg: root.bg
        accent: root.accent
        fg: root.fg
    }

    MatrixView {
        anchors.fill: parent
        visible: root.matrix
        design: root.matrix ? root.design : null
        t: root.matrix ? root.t : 0
        pixelRatio: root.pixelRatio
        bg: root.bg
        accent: root.accent
        fg: root.fg
    }

    PlanetView {
        anchors.fill: parent
        visible: root.planet
        design: root.planet ? root.design : null
        t: root.planet ? root.t : 0
        pixelRatio: root.pixelRatio
        bg: root.bg
        accent: root.accent
        fg: root.fg
    }

    LifeView {
        anchors.fill: parent
        visible: root.life
        design: root.life ? root.design : null
        t: root.life ? root.t : 0
        pixelRatio: root.pixelRatio
        bg: root.bg
        accent: root.accent
        fg: root.fg
    }

    Rectangle {
        anchors.fill: parent
        visible: root.solids
        color: root.bg

        Repeater {
            model: 3                    // wallpaper/solids.py: never more
            SolidView {
                required property int index
                number: index
                design: root.solids ? root.design : null
                t: root.solids ? root.t : 0
                k: root.solids ? root.height * root.pixelRatio / root.design.h : 1
                pixelRatio: root.pixelRatio
                line: root.solids ? root.design.line : 0
                cell: root.solids ? Math.max(1, Math.round(root.design.cell * k)) : 1
                bg: root.bg
                accent: root.accent
            }
        }
    }
}
