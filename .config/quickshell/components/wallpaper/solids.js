.pragma library
.import "motion.js" as Motion

// Where every solid of a design is at time t (seconds), and how it looks from
// there. Pure functions; projection as in scripts/wallpaper/solids.py.

const MIN_SLOPE = 1e-3;     // faces seen exactly edge-on
const DEPTH = 0.2;          // travel toward the viewer and away: 0.83x to 1.25x size

// Rotation by `angle` about a unit axis, applied to a 3x3 matrix.
function turn(axis, angle, m) {
    const x = axis[0], y = axis[1], z = axis[2];
    const c = Math.cos(angle), s = Math.sin(angle), k = 1 - c;
    const r = [[c + x * x * k, x * y * k - z * s, x * z * k + y * s],
               [y * x * k + z * s, c + y * y * k, y * z * k - x * s],
               [z * x * k - y * s, z * y * k + x * s, c + z * z * k]];
    return r.map(a => [0, 1, 2].map(j => a[0] * m[0][j] + a[1] * m[1][j] + a[2] * m[2][j]));
}

// Two turns with unrelated periods at once: the body tumbles, never just spins.
function rotation(solid, t) {
    return solid.spin.reduce((m, s) => turn(s.axis, 2 * Math.PI * (t / s.period % 1), m), solid.rot);
}

// {x, y, scale} in design pixels: leaves the design's layout gently, then
// drifts over the whole screen like the blobs, toward the viewer and away.
// Perspective: closer is larger and farther from the middle of the screen.
function pose(design, i, t) {
    const solid = design.solids[i], w = design.w, h = design.h, p = solid.phase;
    const s = Math.min(1, t / Motion.EASE), ease = s * (2 - s);
    const scale = 1 / (1 + DEPTH * Motion.wave(t, 83 + i * 19, p * 2.9));
    // Large solids stay nearer the middle: never more than a corner off screen
    const x = w / 2 + Math.min(0.37 * w, w / 2 - solid.r) * Motion.wave(t, 190 + i * 29, p) * scale;
    const y = h / 2 + Math.min(0.33 * h, h / 2 - solid.r) * Motion.wave(t, 92 + i * 17, p * 1.7) * scale;
    return { x: solid.x + (x - solid.x) * ease, y: solid.y + (y - solid.y) * ease, scale: 1 + (scale - 1) * ease };
}

// planes:  [slope x, slope y, depth, +1 near / -1 far] per face
// outline: [nx, ny, offset, 0] per line, positive outside
// Both in pixels from the center, for a body of radius r pixels.
function project(solid, t, r) {
    const m = rotation(solid, t), mx = m[0], my = m[1], mz = m[2];
    const planes = solid.faces.map(f => {
        const x = f[0], y = f[1], z = f[2];
        const depth = mz[0] * x + mz[1] * y + mz[2] * z;
        const near = depth <= 0;    // z points away from the viewer
        const nz = near ? Math.min(depth, -MIN_SLOPE) : Math.max(depth, MIN_SLOPE);
        return [-(mx[0] * x + mx[1] * y + mx[2] * z) / nz, -(my[0] * x + my[1] * y + my[2] * z) / nz,
                f[3] / nz * r, near ? 1 : -1];
    });
    const outline = [], edges = solid.edges;
    for (let e = 0; e < edges.length; e++) {
        const a = planes[edges[e][0]], b = planes[edges[e][1]];
        if (a[3] === b[3]) continue;
        const dx = a[0] - b[0], dy = a[1] - b[1], k = a[3] / Math.hypot(dx, dy);
        outline.push([dx * k, dy * k, (a[2] - b[2]) * k, 0]);
    }
    return { planes, outline };
}
