.pragma library

// A dither design at time t (seconds). Pure functions; same numbers as
// scripts/wallpaper/dither.py, which is t = 0.

const ORBIT = 200;          // seconds for the moon to go around
const TIDE = 0, MOON = 1, RIBBON = 2;
const LOOKS = { tide: TIDE, moon: MOON, ribbon: RIBBON };

// Phases stay small: float precision in the shader runs out after days
function turn(a) { return a % (2 * Math.PI); }

// The three waves of a swell drift at speeds of their own
function swell(phase, t, speed) {
    return [turn(phase[0] + 0.09 * speed * t), turn(phase[1] - 0.067 * speed * t), turn(phase[2] + 0.11 * speed * t)];
}

// Center and radius of the moon. The orbit is a circle seen at a low angle: an
// ellipse, lower or higher at its near end, and a little askew.
function moon(design, t) {
    const aspect = design.w / design.h, side = Math.sin(design.phase[1]);
    const way = Math.sin(design.swell[1]) < 0 ? -1 : 1;         // clockwise or not
    const angle = design.phase[0] + way * 2 * Math.PI * t / ORBIT;
    const near = 1 / (1 - 0.25 * Math.sin(angle));              // 0.8 far .. 1.33 near
    const along = (aspect / 2 - 0.25) * Math.cos(angle) * near;
    const across = (side < 0 ? -1 : 1) * (0.12 + 0.12 * Math.abs(side)) * Math.sin(angle) * near;
    const roll = 0.3 * Math.sin(design.swell[0]);
    return [aspect / 2 + along * Math.cos(roll) - across * Math.sin(roll),
            0.5 + along * Math.sin(roll) + across * Math.cos(roll), 0.25 * near];
}

// tide: [level] | moon: [x, y, radius, light angle] | ribbon: unused
function shape(design, t) {
    const p = design.phase;
    if (design.look === "tide") return [0.56 + 0.11 * Math.sin(p[0] + 0.13 * t), 0, 0, 0];
    if (design.look === "moon") return moon(design, t).concat(1.9 * Math.sin(p[2] + 0.06 * t));
    return [0, 0, 0, 0];
}
