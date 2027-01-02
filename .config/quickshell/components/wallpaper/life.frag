#version 440
// One animal of the pond, one frame. Same formulas as scripts/wallpaper/life.py
// (keep them in step). Lengths are in radii of the animal unless noted.
//
// QuickShell loads the compiled life.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o life.frag.qsb life.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float kind;               // 0 grazer, 1 swimmer, 2 hunter
    float cell;               // px per dot
    float tone;               // 0..1
    float seen;               // share of its dots, while it comes or goes
    float beat;
    float split;              // grazers: dividing, 0..1
    float stretch;            // swimmers: longer and thinner, or the opposite below 1
    float bend;               // hunters: front curved by a turn
    float trail;              // and the tail, later
    float depth;              // 0 far .. 1 near
    float radius;             // px
    vec2 corner;              // of this item on the screen, px
    vec2 area;                // its size, px
    vec2 center;              // of the animal, px
    vec2 anchor;              // where its dots are counted from, px
    vec2 heading;             // cos, sin
    vec2 body;                // length, wobble
    vec4 bg;
    vec4 accent;
};
layout(binding = 1) uniform sampler2D sheet;     // Sheet.qml

// The noise tile at whole numbers: 0..1 (dots.py)
float pick(vec2 at) {
    return (texture(sheet, (mod(at, 64.0) + 0.5) / vec2(1024.0, 256.0)).b * 255.0 + 0.5) / 256.0;
}

float melt(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - 0.25 * h * h * k;
}

// An amoeba: distance to the outline (x) and to the nucleus (y). It crawls: bulges
// form in front, left and right by turns, and slide back; the nucleus follows late.
vec2 amoeba(vec2 q, float beat) {
    float crawl = 0.32 * beat;
    q.x /= body.x * (1.0 + 0.05 * sin(crawl));
    float r = length(q), c = q.x / max(r, 1e-4), s = q.y / max(r, 1e-4);
    float bulge = 0.5 + 0.5 * cos(2.1 * acos(0.94 * c) - crawl + 1.5 * s + 0.8 * sin(0.11 * beat) * c);
    float skin = 0.90 + (0.11 + 1.5 * body.y) * bulge * bulge * (0.65 + 0.35 * c) + 0.6 * body.y * s * c * sin(0.19 * beat);
    vec2 core = vec2(0.02 - 0.13 * sin(crawl - 0.9), 0.13 * sin(0.5 * crawl + 0.6));
    return vec2(r - skin, length((q - core) * vec2(1.0 + 0.12 * sin(crawl), 1.0)) - 0.34);
}

// While it divides, a grazer is two amoebas that part along its length, each slowly
// getting a shape of its own. At split = 1 they are what life.js divide() makes of
// them, so nothing jumps.
vec2 grazer(vec2 q) {
    if (split == 0.0) return amoeba(q, beat);
    float part = smoothstep(0.0, 1.0, split), size = 1.0 - 0.12 * part;
    vec2 off = vec2(part * body.x, 0.0), early = vec2(smoothstep(0.0, 0.75, split) * body.x, 0.0);
    float front = amoeba((q - off) / size, beat + 4.0 * part).x, back = amoeba((q + off) / size, beat - 4.0 * part).x;
    // The nucleus parts first
    float core = melt(amoeba((q - early) / size, beat + 4.0 * part).y, amoeba((q + early) / size, beat - 4.0 * part).y, 0.01 + 0.5 * early.x * (1.0 - early.x / body.x));
    return size * vec2(melt(front, back, 0.01 + 1.7 * part * (1.0 - split)), core);
}

// Outline and nucleus. Slowly squished, quickly stretched.
vec2 swimmer(vec2 q) {
    q *= vec2(1.0 / stretch, stretch);
    return vec2(length(vec2(q.x / body.x, q.y)) - 1.0, length(vec2(q.x - 0.35 * body.x, q.y)) - 0.30);
}

// Outline of a worm; the wave runs from head to tail
float worm(vec2 q) {
    float x = q.x / body.x, s = clamp((1.9 - x) / 3.8, 0.0, 1.0);           // 0 head .. 1 tail
    float bow = x > 0.0 ? bend : trail;
    float swing = 0.36 * body.y * (0.35 + 0.65 * s), wave = beat + 2.1 * x;
    float y = q.y - swing * sin(wave) - bow * x * x;
    float slope = (2.1 * swing * cos(wave) + 2.0 * bow * x) / body.x;
    float head = min(s / 0.07, 1.0), tail = max(s - 0.35, 0.0) / 0.65;
    float wide = 0.21 * sqrt(head * (2.0 - head)) * (0.70 + 0.30 * smoothstep(0.0, 0.35, s)) * (1.0 - pow(tail, 1.8));
    float past = max(abs(x) - 1.9, 0.0) * body.x;
    return past > 0.0 ? length(vec2(past, y)) : abs(y) / sqrt(1.0 + slope * slope) - wide;
}

// Full inside (d below 0), over the width of a pixel or so
float inside(float d, float soft) { return clamp(0.5 - d / soft, 0.0, 1.0); }

void main() {
    vec2 at = corner + floor(qt_TexCoord0 * area) + 0.5, p = (at - center) / radius;
    vec2 q = vec2(heading.x * p.x + heading.y * p.y, heading.x * p.y - heading.y * p.x);

    // How many of the dots are lit: prey more toward the skin, hunters less
    float full, d;
    if (kind < 0.5) {
        vec2 g = grazer(q);
        d = g.x;
        full = mix(0.16 + 0.84 * smoothstep(-0.75, 0.0, d), 0.85, inside(g.y, 0.08));
    } else if (kind < 1.5) {
        vec2 g = swimmer(q);
        d = g.x;
        full = (0.45 + 0.55 * smoothstep(-0.7, 0.0, d)) * (1.0 - inside(g.y, 0.11));
    } else {
        d = worm(q);
        full = 0.85 - 0.45 * smoothstep(-0.20, 0.0, d);
    }
    // Far ones have no sharp edge
    float haze = (kind < 1.5 ? 0.55 : 0.22) * (1.0 - depth) * (1.0 - depth);
    full *= smoothstep(0.0, 1.0, inside(d, haze + 1.0 / radius)) * (0.45 + 0.55 * tone) * seen;
    if (full <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    // The dots belong to the animal: their grid moves with it, between pixels too.
    // A pixel takes its share of the up to four dots under it, and dots come and
    // go softly.
    float wide = max(1.0 / cell, 0.5);
    vec2 low = (at - anchor) / cell - 0.5 * wide, dot0 = floor(low), k = clamp((low + wide - dot0 - 1.0) / wide, 0.0, 1.0);
    vec4 need = vec4(pick(dot0), pick(dot0 + vec2(1.0, 0.0)), pick(dot0 + vec2(0.0, 1.0)), pick(dot0 + vec2(1.0, 1.0)));
    vec4 lit = smoothstep(need - 0.06, need + 0.06, vec4(full));
    float cover = mix(mix(lit.x, lit.y, k.x), mix(lit.z, lit.w, k.x), k.y);
    fragColor = vec4(mix(bg.rgb, accent.rgb, 0.55 + 0.35 * tone), 1.0) * cover * qt_Opacity;
}
