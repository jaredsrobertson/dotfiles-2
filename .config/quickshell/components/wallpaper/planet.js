.pragma library

// A planet design at time t (seconds). Pure functions; same numbers as
// scripts/wallpaper/planet.py, which is t = 0.

const ORBIT = 240, DAY = 400, SWING = 260;      // seconds: moon, planet's turn, light
const SURFACES = { plain: 0, banded: 1, patchy: 2 };
const FINISHES = { dots: 0, smooth: 1, flat: 2 };

function unit(v) {
    const size = Math.hypot(v[0], v[1], v[2]);
    return v.map(i => i / size);
}
function cross(a, b) {
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
}

// Angle from the planet to the middle of the screen, where there is room
function free(design) { return Math.atan2(0.5 - design.y, design.w / design.h / 2 - design.x); }

function light(design, t) {
    const angle = free(design) + design.light + 0.25 * Math.sin(2 * Math.PI * (t / SWING % 1) + design.swing);
    return unit([Math.cos(angle), Math.sin(angle), 0.62]);
}

// [x, y, z, radius]. A circle seen at a low angle. It hurries while the moon is
// hidden or off screen: not physics, but the moon is in view more than half the time.
function moon(design, t) {
    const even = design.orbit + 2 * Math.PI * (t / ORBIT % 1), o = even - 0.65 * Math.sin(even - 0.6);
    const a = 1.26 * Math.cos(o), b = 1.26 * 0.34 * Math.sin(o), z = 1.26 * 0.94 * Math.sin(o);
    const near = 1 / (1 - 0.16 * z), k = free(design) + design.skew;
    return [(a * Math.cos(k) - b * Math.sin(k)) * near, (a * Math.sin(k) + b * Math.cos(k)) * near, z, 0.115 * near];
}

function axes(design, t) {
    const turn = design.turn + 2 * Math.PI * (t / DAY % 1), c = Math.cos(turn), s = Math.sin(turn);
    const up = unit([0.35 * design.side, 1, 0.25]), east = unit(cross(up, [0, 0, 1])), south = cross(east, up);
    return [east.map((e, i) => e * c + south[i] * s), up, south.map((e, i) => e * c - east[i] * s)];
}
