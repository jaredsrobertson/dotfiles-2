.pragma library

// A galaxy design at time t (seconds). Pure functions; same numbers as
// scripts/wallpaper/galaxy.py, which is t = 0.

const SPIN = 300, TILT = 110, ROLL = 170;   // seconds per turn or swing
const FLARES = 8;                           // sparkle slots, each lit now and then
const FLARE_TIME = 1.5;                     // seconds one lasts

function wave(t, period, phase) { return Math.sin(2 * Math.PI * (t / period % 1) + phase); }

function tilt(design, t) { return design.tilt + 0.12 * wave(t, TILT, design.phase[0]); }
function roll(design, t) { return design.roll + 0.40 * wave(t, ROLL, design.phase[1]); }
function spin(t) { return 2 * Math.PI * (t / SPIN % 1); }

// Random number 0..1 for the n-th value of a flare
function chance(slot, round, n) {
    const x = Math.sin(slot * 127.1 + round * 311.7 + n * 74.7) * 43758.5453;
    return x - Math.floor(x);
}

// Sparkles, each on an arm, as [x, y, reach] in dots; reach 0 = not lit. Slots
// have periods of their own, so there is no rhythm. None is lit at t = 0.
function flares(design, t, rows) {
    const cosTilt = Math.cos(tilt(design, t)), r = roll(design, t), c = Math.cos(r), s = Math.sin(r);
    const out = [];
    for (let i = 0; i < FLARES; i++) {
        const period = 3.4 + 0.45 * i, clock = t / period + 0.5 + 0.06 * i;
        const round = Math.floor(clock), age = (clock - round) * period / FLARE_TIME;
        if (age >= 1) {
            out.push([0, 0, 0]);
            continue;
        }
        const radius = 0.05 + 0.45 * design.disc * chance(i, round, 0);
        const arm = Math.floor(chance(i, round, 1) * design.arms) / design.arms * 2 * Math.PI;
        const angle = (arm - design.wind * Math.log(Math.max(radius, design.bar))
                       + 0.3 * (chance(i, round, 2) - 0.5) + spin(t)) * design.way;
        const x = radius * Math.cos(angle), y = radius * Math.sin(angle) * cosTilt;
        out.push([Math.floor((design.x + c * x - s * y) * rows), Math.floor((design.y + s * x + c * y) * rows),
                  Math.sin(age * Math.PI) * (3 + 5 * chance(i, round, 3))]);
    }
    return out;
}
