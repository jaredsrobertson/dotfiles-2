.pragma library

// Where every blob of a design is at time t (seconds). Pure functions.
//
// Field strength adds up, so lobes on the same spot with r1² + r2² = R² look
// exactly like one blob of radius R. Each design is cut into lobes that start
// together (t = 0 is the design as generated), then roam: they pull apart
// into separate blobs and melt together again when paths cross.

const COUNT = 3;            // blob0..blob2 in blobs.frag: never more on screen
const EASE = 60;            // seconds from the design's layout to free roaming
const ROAM_SIZE = 0.21;     // roaming blobs together: sqrt(sum r²) at most this x height

// Two sines with unrelated periods; range about -1..1.
function wave(t, period, phase) {
    const w = 2 * Math.PI / period;
    return 0.72 * Math.sin(w * t + phase) + 0.28 * Math.sin(w * 1.618 * t + phase * 2.3);
}

// Same, but 0 at t = 0.
function drift(t, period, phase) { return wave(t, period, phase) - wave(0, period, phase); }

// Design -> COUNT lobes. Always cuts the largest.
function lobes(design) {
    const out = design.blobs.map(b => Object.assign({}, b));
    while (out.length > 0 && out.length < COUNT) {
        const i = out.reduce((m, b, j) => b.r > out[m].r ? j : m, 0);
        const b = out[i];
        out.push(Object.assign({}, b, { r: b.r * Math.sqrt(0.42) }));
        b.r *= Math.sqrt(0.58);
    }
    return out;
}

// [{x, y, r, stretch, angle}] in design pixels.
function at(design, parts, t) {
    const w = design.w, h = design.h;
    const s = Math.min(1, t / EASE), ease = s * (2 - s);    // moves off at once, settles gently
    // Smaller while roaming, big designs most: large blobs would hardly ever part
    const size = Math.sqrt(parts.reduce((sum, b) => sum + b.r * b.r, 0)) / h;
    const shrink = 1 - ease * (1 - Math.min(0.85, ROAM_SIZE / size));
    const seed = design.warpScale;                          // differs per design
    const cx = w * (0.5 + 0.09 * wave(t, 310, seed));       // the group wanders too
    return parts.map((b, i) => {
        const p = seed + i * 2.4;                           // golden angle: phases spread out
        const x = cx + w * 0.37 * wave(t, 190 + i * 29, p);
        const y = h * (0.5 + 0.33 * wave(t, 92 + i * 17, p * 1.7));
        return {
            x: b.x + (x - b.x) * ease,
            y: b.y + (y - b.y) * ease,
            r: b.r * shrink * (1 + 0.05 * drift(t, 47 + i * 11, p)),
            stretch: b.stretch * (1 + 0.07 * drift(t, 61 + i * 13, p)),
            angle: b.angle + 0.5 * drift(t, 140 + i * 31, p)
        };
    });
}
