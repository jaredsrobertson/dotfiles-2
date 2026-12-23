.pragma library

// A dither design at time t (seconds). Pure functions; same numbers as
// scripts/wallpaper/dither.py, which is t = 0.

const TIDE = 0, MOON = 1, RIBBON = 2;
const LOOKS = { tide: TIDE, moon: MOON, ribbon: RIBBON };

// Phases stay small: float precision in the shader runs out after days
function turn(a) { return a % (2 * Math.PI); }

// The three waves of a swell drift at speeds of their own
function swell(phase, t, speed) {
    return [turn(phase[0] + 0.09 * speed * t), turn(phase[1] - 0.067 * speed * t), turn(phase[2] + 0.11 * speed * t)];
}

// tide: [level] | moon: [x, y, light x, light z] | ribbon: unused
function shape(design, t) {
    const p = design.phase;
    if (design.look === "tide") return [0.56 + 0.11 * Math.sin(p[0] + 0.13 * t), 0, 0, 0];
    const angle = 1.9 * Math.sin(p[2] + 0.06 * t);
    return [design.x + 0.03 * Math.sin(p[0] + 0.05 * t), 0.47 + 0.02 * Math.sin(p[1] + 0.08 * t),
            Math.sin(angle), Math.cos(angle)];
}
