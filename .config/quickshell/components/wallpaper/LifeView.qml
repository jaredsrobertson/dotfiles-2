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
    property color fg

    readonly property var _looks: ["smooth", "dots", "pixels"]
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

    function _cell(look) {
        return look === "smooth" ? 1 : Math.max(1, Math.round(design.cells[look] * height * pixelRatio / design.h));
    }

    // all: also what only a step changes
    function _place(all) {
        if (!_pond || height <= 0) return;
        const k = _part / Life.STEP, h = height * pixelRatio;

        const look = design.looks[0], cell = _cell(look), smooth = look === "smooth";
        for (let i = 0; i < specks.count; i++) {
            const item = specks.itemAt(i), p = _pond.plankton[i];
            if (!item || !p) continue;
            if (all) {
                item.visible = p.wait <= 0;
                item.side = Life.speck(p.z, look, cell, h);
                item.opacity = (0.18 + 0.60 * p.z) * p.seen;
            }
            if (p.wait > 0) continue;
            const side = item.side, x = (p.x0 + (p.x - p.x0) * k) * h, y = (p.y0 + (p.y - p.y0) * k) * h;
            item.x = (smooth ? x - side / 2 : Math.floor(x / cell) * cell) / pixelRatio;
            item.y = (smooth ? y - side / 2 : Math.floor(y / cell) * cell) / pixelRatio;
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
            radius: root.design && root.design.looks[0] === "smooth" ? width / 2 : 0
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
                const kind = a.hunter ? 1 : 0, name = root.design.looks[kind];
                const half = 2.1 * pose.radius * h * (a.hunter ? a.gene[2] : 1), ratio = root.pixelRatio;
                const left = Math.floor(pose.x * h - half), top = Math.floor(pose.y * h - half), side = Math.ceil(2 * half) + 1;
                z = pose.z;                 // near ones in front
                x = left / ratio; y = top / ratio; width = side / ratio; height = side / ratio;
                hunter = kind;
                look = root._looks.indexOf(name);
                cell = root._cell(name);
                tone = pose.tone; beat = pose.beat; split = pose.split; radius = pose.radius * h;
                corner = Qt.vector2d(left, top);
                area = Qt.vector2d(side, side);
                center = Qt.vector2d(pose.x * h, pose.y * h);
                heading = Qt.vector2d(Math.cos(pose.angle), Math.sin(pose.angle));
                body = Qt.vector2d(a.gene[2], a.gene[3]);
            }

            visible: false
            property real hunter: 0
            property real look: 0
            property real cell: 1
            property real tone: 0
            property real beat: 0
            property real split: 0
            property real radius: 1
            property vector2d corner
            property vector2d area
            property vector2d center
            property vector2d heading
            property vector2d body
            property color bg: root.bg
            property color accent: root.accent
            property color fg: root.fg
            property Item sheet: noise
            fragmentShader: Qt.resolvedUrl("life.frag.qsb")
        }
    }

    Sheet { id: noise }
}
