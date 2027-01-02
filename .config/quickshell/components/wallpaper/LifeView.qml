import QtQuick
import "life.js" as Life

// The pond at one moment. Unlike the other effects it has a past: life.js steps
// ten times a second, and this glides between two steps. A new design starts a new
// pond; its first moment is the picture wallpaper-gen.py drew.
//
// Items are set from _place() and not bound: 200 of them, every frame.
Item {
    id: root

    property var design: null           // wallpaper-gen.py's PARAMS file, parsed
    property real t: 0
    property real pixelRatio: 1
    property color bg
    property color accent

    // Side of a dot, whole physical pixels on any screen; its place can be between them
    readonly property real _cell: design ? Math.max(1, Math.round(design.cell * height * pixelRatio / design.h)) : 1
    property var _pond: null
    property real _seen: 0              // t at the last frame
    property real _part: 0              // seconds into the current step

    onDesignChanged: {
        _pond = design ? Life.pond(design) : null;
        _part = 0;
        _seen = t;
        if (_pond) Life.step(_pond);
        _place(true);
    }
    onTChanged: {
        if (!_pond) return;
        _part += Math.max(0, Math.min(0.5, t - _seen));
        _seen = t;
        const stepped = _part >= Life.STEP;
        while (_part >= Life.STEP) {
            Life.step(_pond);
            _part -= Life.STEP;
        }
        _place(stepped);
    }
    onWidthChanged: _place(true)
    onHeightChanged: _place(true)
    onPixelRatioChanged: _place(true)

    // all: also what only a step changes
    function _place(all) {
        if (!_pond || height <= 0) return;
        const k = _part / Life.STEP, h = height * pixelRatio, cell = _cell;

        for (let i = 0; i < specks.count; i++) {
            const item = specks.itemAt(i), p = _pond.plankton[i];
            if (!item || !p) continue;
            if (all) {
                item.visible = p.wait <= 0;
                item.side = Life.speck(p.z, cell, h);
                item.opacity = (0.18 + 0.60 * p.z) * p.seen;
            }
            if (p.wait > 0) continue;
            item.x = Life.curve(p.x1, p.x0, p.x, k) * height;
            item.y = Life.curve(p.y1, p.y0, p.y, k) * height;
        }

        for (let i = 0; i < animals.count; i++) {
            const item = animals.itemAt(i), a = _pond.animals[i];
            if (item && (a || item.visible)) item.show(a ? Life.pose(a, k) : null, a, h);
        }
    }

    Rectangle { anchors.fill: parent; color: root.bg }

    Repeater {
        id: specks
        model: root.design ? root.design.plankton.length : 0
        onItemAdded: if (count === model) root._place(true)

        Rectangle {
            property real side: 0       // px
            width: side / root.pixelRatio
            height: width
            antialiasing: true          // glides between pixels
            color: root.accent
        }
    }

    Repeater {
        id: animals
        model: root.design ? Life.SLOTS : 0
        onItemAdded: if (count === model) root._place(true)

        ShaderEffect {
            function show(pose, a, h) {
                visible = pose !== null && pose.radius * h > 0.5;
                if (!visible) return;
                const half = Life.reach(a) * pose.radius * h, ratio = root.pixelRatio;
                const left = Math.floor(pose.x * h - half), top = Math.floor(pose.y * h - half), side = Math.ceil(2 * half) + 1;
                z = pose.z;                 // near ones in front
                x = left / ratio; y = top / ratio; width = side / ratio; height = side / ratio;
                kind = a.kind;
                tone = pose.tone; seen = pose.seen; beat = pose.beat; split = pose.split; stretch = pose.stretch; bend = pose.bend; trail = pose.trail; depth = pose.z; radius = pose.radius * h;
                corner = Qt.vector2d(left, top);
                area = Qt.vector2d(side, side);
                center = Qt.vector2d(pose.x * h, pose.y * h);
                anchor = Qt.vector2d((pose.x + a.ox) * h, (pose.y + a.oy) * h);
                heading = Qt.vector2d(Math.cos(pose.angle), Math.sin(pose.angle));
                body = Qt.vector2d(a.gene[2], a.gene[3]);
            }

            visible: false
            property real kind: 0
            property real cell: root._cell
            property real tone: 0
            property real seen: 1
            property real beat: 0
            property real split: 0
            property real stretch: 1
            property real bend: 0
            property real trail: 0
            property real depth: 0
            property real radius: 1
            property vector2d corner
            property vector2d area
            property vector2d center
            property vector2d anchor
            property vector2d heading
            property vector2d body
            property color bg: root.bg
            property color accent: root.accent
            property Item sheet: noise
            fragmentShader: Qt.resolvedUrl("life.frag.qsb")
        }
    }

    Sheet { id: noise }
}
