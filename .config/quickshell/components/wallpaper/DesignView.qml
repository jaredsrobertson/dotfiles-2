import QtQuick

// Draws a wallpaper design of any effect at one moment. t = 0 is the design as
// wallpaper-gen.py rendered it. Both effects stay loaded, the unused one hidden
// (free), so a design can change effect without an empty frame.
Item {
    id: root

    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1
    property color bg
    property color accent

    readonly property bool solids: design !== null && design.effect === "solids"

    // Fades as one picture, not every solid on its own
    layer.enabled: solids && opacity < 1

    BlobView {
        anchors.fill: parent
        visible: !root.solids
        design: root.solids ? null : root.design
        t: visible ? root.t : 0
        pixelRatio: root.pixelRatio
        bg: root.bg
        accent: root.accent
    }

    Rectangle {
        anchors.fill: parent
        visible: root.solids
        color: root.bg

        Repeater {
            model: 3                    // wallpaper/solids.py: never more
            SolidView {
                required property int index
                solid: root.solids && root.design.solids[index] || null
                t: solid ? root.t : 0
                k: root.solids ? root.height * root.pixelRatio / root.design.h : 1
                pixelRatio: root.pixelRatio
                line: root.solids ? root.design.line : 0
                wireframe: root.solids && root.design.style === "wire"
                cell: root.solids ? Math.max(1, Math.round(root.design.cell * k)) : 1
                accent: root.accent
            }
        }
    }
}
