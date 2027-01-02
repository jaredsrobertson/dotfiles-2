.pragma library

// A small pond. pond(design) is its first moment, the one scripts/wallpaper/life.py
// draws; step(pond) lives on for STEP seconds. No drawing here.
//
// Two kinds of prey, round grazers and oval swimmers, and hunters.
// Lengths are in screen heights, times in seconds, z is depth: 0 far .. 1 near.
//
// It runs for days, so it must not die out or fill up: prey stops dividing when the
// pond is full, hunters rest between meals and spare the last of a kind, and a stray swims in when a kind is about to vanish.

const STEP = 0.1;
const REGROW = [15, 45];            // plankton comes back after
const SPLIT = 12, FADE = 4, SWALLOW = 1.6;
const CHASE = 8, REST = 30;         // hunters: give up after, then pause
const DRIFT = 0.14;                 // how much offspring differs
const GRAZER = 0, SWIMMER = 1, HUNTER = 2;      // same numbers as in life.py and life.frag
// few, wait: a stray comes when no more than this many are left for this long.
// Prey: food = one plankton, meal = what a hunter gets from it, spare = hunters leave the last ones alone.
const KINDS = [
    { sense: 0.22, food: 0.085, burn: 0.0042, cruise: 0.015, dash: 0.042, turn: 0.9, life: [600, 1300], few: 3, wait: 8, spare: 5, meal: 0.50 },
    { sense: 0.20, food: 0.085, burn: 0.0046, cruise: 0.018, dash: 0.048, turn: 1.6, life: [500, 1000], few: 3, wait: 8, spare: 4, meal: 0.40 },
    { sense: 0.45, burn: 0.0024, cruise: 0.017, dash: 0.066, turn: 1.3, life: [1200, 2400], few: 1, wait: 45, room: 3 },
];
const REACH = [1.4, 1.7, 2.3];      // half the square an animal is drawn in, lengths
const LOOK = 4;                     // steps between two looks of a plankton at the animals near it
const SLOTS = 44;                   // animals at once, those fading out included

function clamp(v, low, high) { return v < low ? low : v > high ? high : v; }
function near(z) { return 0.40 + 1.10 * z; }        // how large things look at a depth
function dist(ax, ay, bx, by) { return Math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by)); }
function radius(a) { return a.gene[0] * near(a.z) * (a.kind === HUNTER ? 1 : 0.8 + 0.25 * clamp(a.energy, 0, 1)); }
function reach(a) { return a.split ? 2.3 * Math.max(1, a.gene[2]) : REACH[a.kind] * Math.max(1, a.gene[2]); }
function mouth(a) { return 1.9 * a.gene[2] * radius(a); }        // of a hunter, from its middle

// Random numbers of its own: the same design always lives the same life
function chance(w) {
    w.seed = (w.seed + 0x6D2B79F5) | 0;
    let x = Math.imul(w.seed ^ w.seed >>> 15, 1 | w.seed);
    x = x + Math.imul(x ^ x >>> 7, 61 | x) ^ x;
    return ((x ^ x >>> 14) >>> 0) / 4294967296;
}
function between(w, low, high) { return low + (high - low) * chance(w); }

function animal(w, kind, x, y, z, gene) {
    return { kind: kind, x: x, y: y, z: z, angle: between(w, 0, 6.283), gene: gene, goal: gene, energy: 0.5, beat: 0, pace: 0, size: 0,
             age: 0, end: between(w, ...KINDS[kind].life), speed: KINDS[kind].cruise,
             seen: 1, gone: 0, split: 0, bend: 0,   // 0..1: faded in, fading out, dividing; front curved by a turn
             // turn, aim: where it drifts to, direction and depth. trail: tail curved. want, spin: turn it wants, has. ox, oy: from it to where its dots are
             // counted from, so dividing leaves them in place. pace, size: for wakes
             turn: between(w, -1, 1), spin: 0, want: 0, trail: 0, ox: 0, oy: 0, aim: z,
             prey: null, clock: between(w, 0, 10), eatenBy: null, home: [between(w, 0.3, 0.7), between(w, 0.3, 0.7)] };
}

function pond(design) {
    const w = { time: 0, seed: design.seed, wide: design.w / design.h, room: design.room, genes: design.genes,
                plankton: [], animals: [], alone: [0, 0, 0], season: design.seed % 1000 };
    for (const p of design.plankton) w.plankton.push({ x: p[0], y: p[1], z: p[2], phase: p[3], wait: 0, seen: 1, vx: 0, vy: 0, wx: 0, wy: 0, eater: null });
    for (const a of design.animals)
        w.animals.push(Object.assign(animal(w, a.kind, a.x, a.y, a.z, a.gene),
                                     { angle: a.angle, energy: a.energy, beat: a.beat, age: a.age, end: a.end }));
    w.plankton.concat(w.animals).forEach(o => remember(o, true));
    return w;
}

// The two moments before, to glide between steps. reset: it starts here, or jumped.
function remember(o, reset) {
    o.x1 = reset ? o.x : o.x0; o.y1 = reset ? o.y : o.y0;
    if (o.gene) {
        o.angle1 = reset ? o.angle : o.angle0;
        o.angle0 = o.angle; o.beat0 = o.beat; o.energy0 = o.energy; o.gone0 = o.gone; o.split0 = o.split; o.bend0 = o.bend; o.trail0 = o.trail;
    }
    o.x0 = o.x; o.y0 = o.y; o.z0 = o.z; o.seen0 = o.seen;
}

function child(w, a) {
    const kind = w.genes[a.kind];
    return a.gene.map((v, i) => clamp(v * (1 + (chance(w) + chance(w) - 1) * DRIFT), 0.65 * kind[i], 1.5 * kind[i]));
}

// Swimmers squish slowly and stretch quickly; the stretch pushes them. On average 1.
function stretch(a, beat) { return 1 + Math.min(0.26 * a.gene[3], 0.35) * Math.sin(beat + 0.5 * Math.sin(beat)); }
function spurt(beat) { return 0.2 + 2.56 * Math.pow(0.5 + 0.5 * Math.cos(beat - 0.5), 3); }

// Toward a point, never on the spot. live() turns the wish into a turn that eases in and out.
function steer(a, x, y, rate) {
    const d = Math.atan2(y - a.y, x - a.x) - a.angle;
    a.want += rate * Math.tanh(1.5 * Math.atan2(Math.sin(d), Math.cos(d)) / rate);
}

// One slow current for everything: eddies without sources, so nothing piles up.
// Leaves speed in FLOW[0], FLOW[1] and how fast it turns things in FLOW[2].
const FLOW = [0, 0, 0];
function flow(t, x, y) {
    const a = 3.1 * x + 0.9 * y + 0.031 * t, b = 4.3 * y - 1.7 * x - 0.043 * t, c = 5.2 * x + 3.7 * y - 0.057 * t;
    const A = 0.0020, B = 0.00096, C = 0.0007, ca = Math.cos(a), cb = Math.cos(b), cc = Math.cos(c);
    FLOW[0] = 0.9 * A * ca + 4.3 * B * cb + 3.7 * C * cc;
    FLOW[1] = -3.1 * A * ca + 1.7 * B * cb - 5.2 * C * cc;
    FLOW[2] = 0.5 * (10.4 * A * Math.sin(a) + 21.4 * B * Math.sin(b) + 40.7 * C * Math.sin(c));
}

// Animals drag the water beside and behind them along, and part it. Food ahead stays put.
function wake(w, p) {
    let vx = 0, vy = 0;
    for (const a of w.animals) {
        const dx = p.x - a.x, dy = p.y - a.y, far = (a.kind === HUNTER ? 2.6 : 2.4) * a.size;
        if (dx > far || dx < -far || dy > far || dy < -far || Math.abs(p.z - a.z) > 0.4) continue;
        const c = Math.cos(a.angle), s = Math.sin(a.angle), ahead = c * dx + s * dy, side = c * dy - s * dx;
        const d = Math.sqrt(dx * dx + dy * dy) / far;
        if (d >= 1 || (a.kind !== HUNTER && ahead > 0.4 * a.size)) continue;
        const pull = (1 - d) * (1 - d) * a.pace, part = 0.9 * pull * (side > 0 ? 1 : -1) * Math.min(1, Math.abs(side) / (0.3 * a.size));
        vx += 1.1 * pull * c - part * s; vy += 1.1 * pull * s + part * c;
    }
    p.wx = vx; p.wy = vy;
}

function drift(w, p, look) {
    if (p.eater) {                                  // sinks into the animal instead of vanishing
        remember(p);
        p.x += (p.eater.x - p.x) * 3 * STEP; p.y += (p.eater.y - p.y) * 3 * STEP;
        p.seen -= STEP / 0.8;
        if (p.seen <= 0) { p.seen = 0; p.eater = null; p.wait = between(w, ...REGROW); }
        return;
    }
    if (p.wait > 0) {
        p.wait -= STEP;
        if (p.wait > 0) return;
        p.x = between(w, 0, w.wide); p.y = chance(w); p.z = chance(w); p.seen = 0; p.vx = p.vy = p.wx = p.wy = 0;
        remember(p, true);
        return;
    }
    remember(p);
    p.seen = Math.min(1, p.seen + STEP / 3);
    // The common current, and a bit of its own
    flow(w.time, p.x, p.y);
    p.x += STEP * near(p.z) * (FLOW[0] + 0.0027 * Math.sin(w.time * 0.21 + p.phase));
    p.y += STEP * near(p.z) * (FLOW[1] + 0.0027 * Math.cos(w.time * 0.17 + p.phase));
    if (look) wake(w, p);
    p.vx += (p.wx - p.vx) * 0.25; p.vy += (p.wy - p.vy) * 0.25;   // thick water: starts and stops softly
    p.x += p.vx * STEP; p.y += p.vy * STEP;
    if (p.x < 0 || p.x > w.wide || p.y < 0 || p.y > 1) {
        p.x = (p.x + w.wide) % w.wide; p.y = (p.y + 1) % 1; p.seen = 0; p.vx = p.vy = p.wx = p.wy = 0;
        remember(p, true);
    }
}

// Grazers: one becomes two. Both start out as life.frag drew them last, and turn
// into themselves from there.
function divide(w, a) {
    const off = radius(a) * a.gene[2], x = Math.cos(a.angle) * off, y = Math.sin(a.angle) * off;
    const b = animal(w, a.kind, a.x - x, a.y - y, a.z, a.gene.slice());
    b.goal = child(w, a); a.goal = child(w, a);
    b.angle = a.angle; b.speed = a.speed; b.beat = a.beat - 4; b.aim = clamp(a.z - 0.2, 0, 1); b.turn = -1;
    b.ox = a.ox + x; b.oy = a.oy + y; a.ox -= x; a.oy -= y;
    b.spin = a.spin;
    a.x += x; a.y += y; a.beat += 4; a.aim = clamp(a.z + 0.2, 0, 1); a.turn = 1;
    a.age = 0; a.split = 0; a.energy = b.energy = a.energy / 2;
    remember(a, true); remember(b, true);
    w.animals.push(b);
}

// The others: a young one fades in beside its parent
function bear(w, a) {
    const b = animal(w, a.kind, a.x, a.y, a.z, child(w, a));
    b.angle = a.angle + (chance(w) < 0.5 ? -0.8 : 0.8); b.beat = a.beat + 2; b.seen = 0;
    b.aim = clamp(a.z + (a.z < 0.5 ? 0.3 : -0.3), 0, 1);
    a.energy = b.energy = a.energy / 2; a.age = 0;
    remember(b, true);
    w.animals.push(b);
}

// Each returns the speed it wants
function graze(w, a, prey, hunters) {
    const kind = KINDS[a.kind];
    for (const h of hunters)
        if (h.prey === a && dist(h.x, h.y, a.x, a.y) < 0.16) {
            steer(a, 2 * a.x - h.x, 2 * a.y - h.y, 1.6);
            return kind.dash;
        }
    let best = null, least = kind.sense;
    if (a.energy < 0.98)
        for (const p of w.plankton) {
            const dx = p.x - a.x, dy = p.y - a.y;
            if (p.wait > 0 || p.eater || p.seen < 0.5 || dx > least || dx < -least || dy > least || dy < -least) continue;
            const d = Math.sqrt(dx * dx + dy * dy) + 0.25 * Math.abs(p.z - a.z);
            if (d < least) { least = d; best = p; }
        }
    if (best) {
        steer(a, best.x, best.y, kind.turn);
        a.aim = best.z;
        if (dist(best.x, best.y, a.x, a.y) < 0.9 * radius(a) && Math.abs(best.z - a.z) < 0.25) {
            best.eater = a;
            a.energy += kind.food;
        }
    } else {
        a.want += 0.14 * a.turn;
    }
    for (const o of prey) {                         // keep some room
        const d = dist(o.x, o.y, a.x, a.y), min = 1.3 * (radius(o) + radius(a));
        if (o === a || d > min || d < 1e-6 || Math.abs(o.z - a.z) > 0.35) continue;
        const push = (min - d) / d * 0.6 * Math.min(1, a.age / 8) * STEP;       // gently after dividing
        a.x += (a.x - o.x) * push; a.y += (a.y - o.y) * push;
    }
    return kind.cruise;
}

function hunt(w, a, prey, count) {
    const kind = KINDS[HUNTER], p = a.prey;
    if (p) {
        if (p.gone || p.split || a.clock <= 0) {
            a.prey = null; a.clock = between(w, 0.5, 1) * REST;
            return kind.cruise;
        }
        const reach = mouth(a);
        a.aim = p.z;
        steer(a, p.x, p.y, kind.turn);
        if (dist(p.x, p.y, a.x + Math.cos(a.angle) * reach, a.y + Math.sin(a.angle) * reach) < 0.3 * radius(a) + 0.7 * radius(p)
                && Math.abs(p.z - a.z) < 0.25) {
            p.eatenBy = a; p.gone = 1e-6;
            a.energy += KINDS[p.kind].meal; a.prey = null; a.clock = between(w, 1, 2) * REST;
        }
        return kind.dash;
    }
    if (a.clock > 0) {
        a.want += 0.12 * a.turn;
        return kind.cruise;
    }
    a.clock = 3;
    if (a.energy < 0.7) {
        let least = kind.sense;
        for (const g of prey) {
            if (count[g.kind] <= KINDS[g.kind].spare || g.split || g.x < 0 || g.x > w.wide || g.y < 0 || g.y > 1) continue;
            const d = dist(g.x, g.y, a.x, a.y) + 0.3 * Math.abs(g.z - a.z);
            if (d < least) { least = d; a.prey = g; }
        }
        if (a.prey) a.clock = CHASE;
    }
    return kind.cruise;
}

// count: how many of each kind; one that divides counts twice
function live(w, a, prey, hunters, count) {
    const kind = KINDS[a.kind];
    a.age += STEP; a.clock -= STEP; a.seen = Math.min(1, a.seen + STEP / FADE);
    if (a.eatenBy) {                                // drawn into the mouth, shrinking
        const h = a.eatenBy, pull = 3 * STEP, reach = 0.9 * mouth(h);
        a.x += (h.x + Math.cos(h.angle) * reach - a.x) * pull;
        a.y += (h.y + Math.sin(h.angle) * reach - a.y) * pull;
        a.z += (h.z - a.z) * pull;
        a.gone += STEP / SWALLOW;
        return;
    }
    a.want = 0;
    if (a.gone) { a.gone += STEP / FADE; a.y += 0.004 * STEP; return; }
    for (let i = 0; i < 4; i++) a.gene[i] += (a.goal[i] - a.gene[i]) * 0.15 * STEP;     // grows into its own
    a.energy -= kind.burn * (0.6 + 0.4 * a.gene[1]) * STEP;
    if (!a.split && (a.energy <= 0 || a.age > a.end)) { a.gone = 1e-6; return; }

    let want = kind.cruise;
    if (a.split) {
        a.split += STEP / SPLIT; want *= 0.25;
        if (a.split >= 1) divide(w, a);
    } else {
        if (a.energy > 1) {
            a.energy = 1;
            // Good and lean times
            const room = kind.room || w.room[a.kind] + 3 * Math.sin(w.time / 170 + w.season + 2 * a.kind);
            if (count[a.kind] < room && w.animals.length < SLOTS - 4) {
                count[a.kind]++;
                if (a.kind === GRAZER) a.split = 1e-6; else bear(w, a);
            }
        }
        want = a.kind === HUNTER ? hunt(w, a, prey, count) : graze(w, a, prey, hunters);
    }
    want *= a.gene[1];

    if (chance(w) < 0.10 * STEP) {
        a.turn = between(w, -1, 1);
        if (!a.prey && chance(w) < 0.4) a.aim = chance(w);
    }
    const out = Math.max(-a.x, a.x - w.wide, -a.y, a.y - 1) + 0.02;     // back in near the edges
    if (out > 0) steer(a, w.wide * a.home[0], a.home[1], 0.6 + 6 * out);

    a.spin += (a.want - a.spin) * 2.6 * STEP;
    a.angle += a.spin * STEP;
    // A worm's head turns first, its tail follows where the head went
    a.bend += (0.26 * Math.tanh(1.6 * a.spin) - a.bend) * 1.8 * STEP;
    a.trail += (a.bend - a.trail) * 0.55 * STEP;
    a.speed += (want - a.speed) * 1.2 * STEP;
    const climb = (a.prey ? 0.15 : 0.05) * STEP;
    a.z = clamp(a.z + clamp(a.aim - a.z, -climb, climb), 0, 1);
    const way = a.speed * near(a.z) * (a.kind === SWIMMER ? spurt(a.beat) : a.kind === GRAZER ? 1 + 0.45 * Math.sin(0.32 * a.beat) : 1) * STEP;
    a.x += Math.cos(a.angle) * way;
    a.y += Math.sin(a.angle) * way;
    a.pace = way / STEP; a.size = radius(a) * a.gene[2];
    flow(w.time, a.x, a.y);
    a.x += STEP * near(a.z) * FLOW[0]; a.y += STEP * near(a.z) * FLOW[1]; a.angle += STEP * FLOW[2];
    a.beat += (a.kind === SWIMMER ? 1 + 45 * a.speed : 1.2 + 70 * a.speed) * STEP;
}

function step(w) {
    w.time += STEP;
    const turn = Math.round(w.time / STEP) % LOOK;
    w.plankton.forEach((p, i) => drift(w, p, i % LOOK === turn));
    w.animals = w.animals.filter(a => a.gone < 1);
    const alive = w.animals.filter(a => !a.gone), prey = alive.filter(a => a.kind !== HUNTER);
    const hunters = alive.filter(a => a.kind === HUNTER), all = w.animals.slice();
    const count = KINDS.map((_, i) => alive.reduce((n, a) => n + (a.kind === i ? a.split ? 2 : 1 : 0), 0));
    all.forEach(o => remember(o));
    for (const a of all) live(w, a, prey, hunters, count);

    KINDS.forEach((kind, i) => {
        w.alone[i] = count[i] <= kind.few ? w.alone[i] + STEP : 0;
        if (w.alone[i] < kind.wait) return;
        const left = chance(w) < 0.5;
        const a = animal(w, i, left ? -0.2 : w.wide + 0.2, between(w, 0.2, 0.8), between(w, 0.3, 0.9), w.genes[i].slice());
        a.angle = left ? 0 : Math.PI;
        remember(a, true);
        w.animals.push(a);
        w.alone[i] = 0;
    });
}

function mix(a, b, k) { return a + (b - a) * k; }

// How an animal looks at part k (0..1) of the way from the step before to now
// Between two steps: through the middles of the last three moments, so speed never jumps
function curve(a, b, c, k) { return 0.5 * (1 - k) * (1 - k) * a + (0.5 + k - k * k) * b + 0.5 * k * k * c; }
function pose(a, k) {
    const z = mix(a.z0, a.z, k), gone = mix(a.gone0, a.gone, k);
    const size = a.gene[0] * near(z) * (a.kind === HUNTER ? 1 : 0.8 + 0.25 * clamp(mix(a.energy0, a.energy, k), 0, 1));
    return { x: curve(a.x1, a.x0, a.x, k), y: curve(a.y1, a.y0, a.y, k), z: z, angle: curve(a.angle1, a.angle0, a.angle, k),
             trail: mix(a.trail0, a.trail, k),
             beat: mix(a.beat0, a.beat, k), stretch: a.kind === SWIMMER ? stretch(a, mix(a.beat0, a.beat, k)) : 1, split: mix(a.split0, a.split, k), bend: mix(a.bend0, a.bend, k),
             radius: a.eatenBy ? size * (1 - gone) : size,
             tone: Math.min(1, a.kind === HUNTER ? 0.45 + 0.85 * z : 0.18 + 0.70 * z),
             seen: mix(a.seen0, a.seen, k) * (a.eatenBy ? 1 : 1 - gone) };
}

// Side of a plankton, px, as in life.py's _speck
function speck(z, cell, height) { return Math.max(1, Math.floor(1.4 * 0.0032 * near(z) * height / cell + 0.5)) * cell; }
