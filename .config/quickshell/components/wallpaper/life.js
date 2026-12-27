.pragma library

// A small pond. pond(design) is its first moment, the one scripts/wallpaper/life.py
// draws; step(pond) lives on for STEP seconds. No drawing here.
//
// Lengths are in screen heights, times in seconds, z is depth: 0 far .. 1 near.
//
// It runs for days, so it must not die out or fill up: grazers stop dividing when
// the pond is full, hunters rest between meals and spare the last grazers, and a
// stray swims in when a kind is about to vanish.

const STEP = 0.1;
const REGROW = [15, 45];            // plankton comes back after
const SPLIT = 9, FADE = 4, SWALLOW = 1.6;
const CHASE = 7, REST = 30;         // hunters: give up after, then pause
const SPARE = 9;                    // grazers hunters leave alone
const DRIFT = 0.14;                 // how much offspring differs
const GRAZER = { sense: 0.22, food: 0.085, burn: 0.0042, cruise: 0.015, dash: 0.042, life: [600, 1300], few: 5, wait: 8 };
const HUNTER = { sense: 0.45, food: 0.50, burn: 0.0024, cruise: 0.017, dash: 0.066, life: [1200, 2400], few: 1, wait: 45, room: 3 };
const SLOTS = 40;                   // animals at once, those fading out included

function clamp(v, low, high) { return v < low ? low : v > high ? high : v; }
function near(z) { return 0.40 + 1.10 * z; }        // how large things look at a depth
function dist(ax, ay, bx, by) { return Math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by)); }
function radius(a) { return a.gene[0] * near(a.z) * (a.hunter ? 1 : 0.8 + 0.25 * clamp(a.energy, 0, 1)); }

// Random numbers of its own: the same design always lives the same life
function chance(w) {
    w.seed = (w.seed + 0x6D2B79F5) | 0;
    let x = Math.imul(w.seed ^ w.seed >>> 15, 1 | w.seed);
    x = x + Math.imul(x ^ x >>> 7, 61 | x) ^ x;
    return ((x ^ x >>> 14) >>> 0) / 4294967296;
}
function between(w, low, high) { return low + (high - low) * chance(w); }

function animal(w, hunter, x, y, z, gene) {
    return { hunter: hunter, x: x, y: y, z: z, angle: between(w, 0, 6.283), gene: gene, energy: 0.5, beat: 0,
             age: 0, end: between(w, ...(hunter ? HUNTER : GRAZER).life), speed: (hunter ? HUNTER : GRAZER).cruise,
             seen: 1, gone: 0, split: 0,            // 0..1: faded in, fading out, dividing
             turn: between(w, -1, 1), aim: z,       // where it drifts to: direction, depth
             prey: null, clock: between(w, 0, 10), eatenBy: null, home: [between(w, 0.3, 0.7), between(w, 0.3, 0.7)] };
}

function pond(design) {
    const w = { time: 0, seed: design.seed, wide: design.w / design.h, room: design.room, kinds: design.kinds,
                plankton: [], animals: [], alone: [0, 0], season: design.seed % 1000 };
    for (const p of design.plankton) w.plankton.push({ x: p[0], y: p[1], z: p[2], phase: p[3], wait: 0, seen: 1 });
    for (const list of [design.grazers, design.hunters])
        for (const a of list)
            w.animals.push(Object.assign(animal(w, list === design.hunters, a.x, a.y, a.z, a.gene),
                                         { angle: a.angle, energy: a.energy, beat: a.beat, age: a.age, end: a.end }));
    w.plankton.forEach(remember);
    w.animals.forEach(remember);
    return w;
}

// The moment before, to glide between two steps
function remember(o) {
    o.x0 = o.x; o.y0 = o.y; o.z0 = o.z; o.seen0 = o.seen;
    if (o.gene) { o.angle0 = o.angle; o.beat0 = o.beat; o.energy0 = o.energy; o.gone0 = o.gone; o.split0 = o.split; }
}

function child(w, a) {
    return a.gene.map((v, i) => clamp(v * (1 + (chance(w) + chance(w) - 1) * DRIFT),
                                      0.65 * w.kinds[a.hunter ? 1 : 0][i], 1.5 * w.kinds[a.hunter ? 1 : 0][i]));
}

function steer(a, x, y, rate) {                     // toward a point, never on the spot
    const d = Math.atan2(y - a.y, x - a.x) - a.angle;
    a.angle += clamp(Math.atan2(Math.sin(d), Math.cos(d)), -rate * STEP, rate * STEP);
}

function drift(w, p) {
    if (p.wait > 0) {
        p.wait -= STEP;
        if (p.wait > 0) return;
        p.x = between(w, 0, w.wide); p.y = chance(w); p.z = chance(w); p.seen = 0;
        remember(p);
        return;
    }
    remember(p);
    p.seen = Math.min(1, p.seen + STEP / 3);
    const k = STEP * 0.0045 * near(p.z);            // a slow common current, and a bit of its own
    p.x += k * (Math.sin(p.y * 5 + w.time * 0.05) + 0.5 * Math.sin(w.time * 0.21 + p.phase));
    p.y += k * (Math.cos(p.x * 4 - w.time * 0.04) + 0.5 * Math.cos(w.time * 0.17 + p.phase));
    if (p.x < 0 || p.x > w.wide || p.y < 0 || p.y > 1) {
        p.x = (p.x + w.wide) % w.wide; p.y = (p.y + 1) % 1; p.seen = 0;
        remember(p);
    }
}

function divide(w, a) {
    const side = a.angle + Math.PI / 2, off = 0.88 * radius(a), energy = a.energy / 2;
    const b = animal(w, a.hunter, a.x - Math.cos(side) * off, a.y - Math.sin(side) * off, a.z, child(w, a));
    b.angle = a.angle - 0.7; b.speed = a.speed; b.beat = a.beat; b.aim = clamp(a.z - 0.2, 0, 1);
    a.x += Math.cos(side) * off; a.y += Math.sin(side) * off;
    a.angle += 0.7; a.aim = clamp(a.z + 0.2, 0, 1); a.gene = child(w, a); a.age = 0; a.split = 0;
    a.energy = b.energy = energy;
    remember(a); remember(b);
    w.animals.push(b);
}

// Each returns the speed it wants
function graze(w, a, grazers, hunters) {
    for (const h of hunters)
        if (h.prey === a && dist(h.x, h.y, a.x, a.y) < 0.16) {
            steer(a, 2 * a.x - h.x, 2 * a.y - h.y, 1.6);
            return GRAZER.dash;
        }
    let best = null, least = GRAZER.sense;
    if (a.energy < 0.98)
        for (const p of w.plankton) {
            const dx = p.x - a.x, dy = p.y - a.y;
            if (p.wait > 0 || p.seen < 0.5 || dx > least || dx < -least || dy > least || dy < -least) continue;
            const d = Math.sqrt(dx * dx + dy * dy) + 0.25 * Math.abs(p.z - a.z);
            if (d < least) { least = d; best = p; }
        }
    if (best) {
        steer(a, best.x, best.y, 0.9);
        a.aim = best.z;
        if (dist(best.x, best.y, a.x, a.y) < 0.9 * radius(a) && Math.abs(best.z - a.z) < 0.25) {
            best.wait = between(w, ...REGROW);
            a.energy += GRAZER.food;
        }
    } else {
        a.angle += a.turn * 0.12 * STEP;
    }
    for (const o of grazers) {                      // keep some room
        const d = dist(o.x, o.y, a.x, a.y), min = 1.3 * (radius(o) + radius(a));
        if (o === a || d > min || d < 1e-6 || Math.abs(o.z - a.z) > 0.35) continue;
        const push = (min - d) / d * 0.6 * STEP;
        a.x += (a.x - o.x) * push; a.y += (a.y - o.y) * push;
    }
    return GRAZER.cruise;
}

function hunt(w, a, grazers) {
    const p = a.prey;
    if (p) {
        if (p.gone || p.split || a.clock <= 0) {
            a.prey = null; a.clock = between(w, 0.5, 1) * REST;
            return HUNTER.cruise;
        }
        const reach = 0.7 * radius(a);
        a.aim = p.z;
        steer(a, p.x, p.y, 1.5);
        if (dist(p.x, p.y, a.x + Math.cos(a.angle) * reach, a.y + Math.sin(a.angle) * reach) < 1.07 * reach && Math.abs(p.z - a.z) < 0.25) {
            p.eatenBy = a; p.gone = 1e-6;
            a.energy += HUNTER.food; a.prey = null; a.clock = between(w, 1, 2) * REST;
        }
        return HUNTER.dash;
    }
    if (a.clock > 0) {
        a.angle += a.turn * 0.10 * STEP;
        return HUNTER.cruise;
    }
    a.clock = 3;
    if (a.energy < 0.7 && grazers.length > SPARE) {
        let least = HUNTER.sense;
        for (const g of grazers) {
            if (g.split || g.x < 0 || g.x > w.wide || g.y < 0 || g.y > 1) continue;
            const d = dist(g.x, g.y, a.x, a.y) + 0.3 * Math.abs(g.z - a.z);
            if (d < least) { least = d; a.prey = g; }
        }
        if (a.prey) a.clock = CHASE;
    }
    return HUNTER.cruise;
}

function live(w, a, grazers, hunters) {
    const kind = a.hunter ? HUNTER : GRAZER;
    a.age += STEP; a.clock -= STEP; a.seen = Math.min(1, a.seen + STEP / FADE);
    if (a.eatenBy) {                                // drawn into the mouth, shrinking
        const h = a.eatenBy, pull = 3 * STEP, reach = 0.6 * radius(h);
        a.x += (h.x + Math.cos(h.angle) * reach - a.x) * pull;
        a.y += (h.y + Math.sin(h.angle) * reach - a.y) * pull;
        a.z += (h.z - a.z) * pull;
        a.gone += STEP / SWALLOW;
        return;
    }
    if (a.gone) { a.gone += STEP / FADE; a.y += 0.004 * STEP; return; }
    a.energy -= kind.burn * (0.6 + 0.4 * a.gene[1]) * STEP;
    if (!a.split && (a.energy <= 0 || a.age > a.end)) { a.gone = 1e-6; return; }

    let want = kind.cruise;
    if (a.split) {
        a.split += STEP / SPLIT; want *= 0.25;
        if (a.split >= 1) divide(w, a);
    } else {
        if (a.energy > 1) {
            a.energy = 1;
            const all = a.hunter ? hunters : grazers;
            // Good and lean times. One that divides counts twice.
            const room = a.hunter ? HUNTER.room : w.room + 6 * Math.sin(w.time / 170 + w.season);
            if (all.length + all.filter(o => o.split).length < room && w.animals.length < SLOTS - 4) a.split = 1e-6;
        }
        want = a.hunter ? hunt(w, a, grazers) : graze(w, a, grazers, hunters);
    }
    want *= a.gene[1];

    if (chance(w) < 0.10 * STEP) {
        a.turn = between(w, -1, 1);
        if (!a.prey && chance(w) < 0.4) a.aim = chance(w);
    }
    const out = Math.max(-a.x, a.x - w.wide, -a.y, a.y - 1) + 0.02;     // back in near the edges
    if (out > 0) steer(a, w.wide * a.home[0], a.home[1], 0.6 + 6 * out);

    a.speed += (want - a.speed) * 1.2 * STEP;
    const climb = (a.prey ? 0.15 : 0.05) * STEP;
    a.z = clamp(a.z + clamp(a.aim - a.z, -climb, climb), 0, 1);
    a.x += Math.cos(a.angle) * a.speed * near(a.z) * STEP;
    a.y += Math.sin(a.angle) * a.speed * near(a.z) * STEP;
    a.beat += (1.2 + 70 * a.speed) * STEP;
}

function step(w) {
    w.time += STEP;
    for (const p of w.plankton) drift(w, p);
    w.animals = w.animals.filter(a => a.gone < 1);
    const grazers = w.animals.filter(a => !a.hunter && !a.gone), hunters = w.animals.filter(a => a.hunter && !a.gone);
    const all = w.animals.slice();
    all.forEach(remember);
    for (const a of all) live(w, a, grazers, hunters);

    [grazers, hunters].forEach((list, i) => {
        const kind = i ? HUNTER : GRAZER;
        w.alone[i] = list.length <= kind.few ? w.alone[i] + STEP : 0;
        if (w.alone[i] < kind.wait) return;
        const left = chance(w) < 0.5;
        const a = animal(w, i === 1, left ? -0.12 : w.wide + 0.12, between(w, 0.2, 0.8), between(w, 0.3, 0.9), w.kinds[i].slice());
        a.angle = left ? 0 : Math.PI;
        remember(a);
        w.animals.push(a);
        w.alone[i] = 0;
    });
}

function mix(a, b, k) { return a + (b - a) * k; }

// How an animal looks at part k (0..1) of the way from the step before to now
function pose(a, k) {
    const z = mix(a.z0, a.z, k), gone = mix(a.gone0, a.gone, k), turn = a.angle - a.angle0;
    const size = a.gene[0] * near(z) * (a.hunter ? 1 : 0.8 + 0.25 * clamp(mix(a.energy0, a.energy, k), 0, 1));
    return { x: mix(a.x0, a.x, k), y: mix(a.y0, a.y, k), z: z, angle: a.angle0 + Math.atan2(Math.sin(turn), Math.cos(turn)) * k,
             beat: mix(a.beat0, a.beat, k), split: mix(a.split0, a.split, k),
             radius: a.eatenBy ? size * (1 - gone) : size,
             tone: (a.hunter ? 0.45 + 0.85 * z : 0.18 + 0.70 * z) * mix(a.seen0, a.seen, k) * (a.eatenBy ? 1 : 1 - gone) };
}

// Side of a plankton, px, as in life.py's _speck
function speck(z, look, cell, height) {
    const r = 0.0032 * near(z) * height;
    return look === "smooth" ? 2 * r : look === "pixels" ? cell : Math.max(1, Math.floor(1.4 * r / cell + 0.5)) * cell;
}
