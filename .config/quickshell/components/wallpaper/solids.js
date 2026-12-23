.pragma library
.import "motion.js" as Motion

// Where every solid of a design is at time t (seconds), and how it looks from
// there. Pure functions; projection as in scripts/wallpaper/solids.py.

const MIN_SLOPE = 1e-3;     // faces seen exactly edge-on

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

// {x, y} in design pixels. Leaves the design's layout gently, then floats
// around in its own lane.
function position(solid, t) {
    const s = Math.min(1, t / Motion.EASE), ease = s * (2 - s), p = solid.phase;
    const x = solid.home[0] + solid.reach[0] * Motion.wave(t, 170, p);
    const y = solid.home[1] + solid.reach[1] * Motion.wave(t, 120, p * 1.7);
    return { x: solid.x + (x - solid.x) * ease, y: solid.y + (y - solid.y) * ease };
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
