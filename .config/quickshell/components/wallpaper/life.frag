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
    float bend;               // hunters: curved by a turn
    float radius;             // px
    vec2 corner;              // of this item on the screen, px
    vec2 area;                // its size, px
    vec2 center;              // of the animal, px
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

// An amoeba: distance to the outline (x) and to the nucleus (y)
vec2 amoeba(vec2 q, float beat) {
    float angle = atan(q.y, q.x);
    float skin = 1.0 + body.y * (sin(3.0 * angle + 0.35 * beat) + 0.5 * sin(2.0 * angle - 0.23 * beat));
    q.x /= body.x;
    return vec2(length(q) - skin, length(q - vec2(0.12, 0.0)) - 0.34);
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
    float core = melt(amoeba((q - early) / size, beat).y, amoeba((q + early) / size, beat).y, 0.01 + 0.5 * early.x * (1.0 - early.x / body.x));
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
    float swing = 0.36 * body.y * (0.35 + 0.65 * s), wave = beat + 2.1 * x;
    float y = q.y - swing * sin(wave) - bend * x * x;
    float slope = (2.1 * swing * cos(wave) + 2.0 * bend * x) / body.x;
    float head = min(s / 0.07, 1.0), tail = max(s - 0.35, 0.0) / 0.65;
    float wide = 0.21 * sqrt(head * (2.0 - head)) * (0.70 + 0.30 * smoothstep(0.0, 0.35, s)) * (1.0 - pow(tail, 1.8));
    float past = max(abs(x) - 1.9, 0.0) * body.x;
    return past > 0.0 ? length(vec2(past, y)) : abs(y) / sqrt(1.0 + slope * slope) - wide;
}

void main() {
    vec2 at = floor((corner + floor(qt_TexCoord0 * area)) / cell);
    vec2 p = ((at + 0.5) * cell - center) / radius;
    vec2 q = vec2(heading.x * p.x + heading.y * p.y, heading.x * p.y - heading.y * p.x);

    // How many of the dots are lit: prey more toward the skin, hunters less
    float full = 0.0;
    if (kind < 0.5) {
        vec2 d = grazer(q);
        if (d.x <= 0.0) full = d.y < 0.0 ? 0.85 : 0.16 + 0.84 * smoothstep(-0.75, 0.0, d.x);
    } else if (kind < 1.5) {
        vec2 d = swimmer(q);
        if (d.x <= 0.0) full = d.y < 0.0 ? 0.0 : 0.45 + 0.55 * smoothstep(-0.7, 0.0, d.x);
    } else {
        float d = worm(q);
        if (d <= 0.0) full = 0.85 - 0.45 * smoothstep(-0.20, 0.0, d);
    }
    float lit = full > 0.0 && full * (0.45 + 0.55 * tone) * seen >= pick(at) ? 1.0 : 0.0;
    fragColor = vec4(mix(bg.rgb, accent.rgb, 0.55 + 0.35 * tone), 1.0) * lit * qt_Opacity;
}
