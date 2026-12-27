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
    float hunter;             // 1, else a grazer
    float look;               // 0 smooth, 1 dots, 2 pixels
    float cell;               // px per dot or pixel
    float tone;
    float beat;
    float split;              // dividing, 0..1
    float radius;             // px
    vec2 corner;              // of this item on the screen, px
    vec2 area;                // its size, px
    vec2 center;              // of the animal, px
    vec2 heading;             // cos, sin
    vec2 body;                // length, wobble
    vec4 bg;
    vec4 accent;
    vec4 fg;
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

// Distance to the outline (x) and to the nucleus (y). While it divides, a grazer
// is two circles that move apart.
vec2 grazer(vec2 q) {
    float angle = atan(q.y, q.x), off = 0.88 * smoothstep(0.0, 1.0, split);
    float skin = 1.0 + body.y * (1.0 - split) * (sin(3.0 * angle + 0.35 * beat) + 0.5 * sin(2.0 * angle - 0.23 * beat));
    q.x /= mix(body.x, 1.0, split);
    float core = length(vec2(q.x - 0.12, abs(q.y) - off)) - 0.34;
    if (split == 0.0) return vec2(length(q) - skin, core);
    float r = mix(skin, 0.88, smoothstep(0.0, 0.5, split));
    return vec2(melt(length(q - vec2(0.0, off)), length(q + vec2(0.0, off)), 0.62 - 0.60 * split * split) - r, core);
}

vec2 hunt(vec2 q) {
    float x = q.x / body.x, back = clamp((0.15 - x) / 2.0, 0.0, 1.0);
    float y = q.y - 0.42 * back * sin(beat - 2.6 * x) * body.y;
    float wide = x > 0.15 ? 0.50 * sqrt(max(1.0 - (x - 0.15) * (x - 0.15) / 0.72, 0.0))
                          : 0.49 * pow(0.5 + 0.5 * cos(3.14159265 * min(1.05 * back, 1.0)), 1.15);
    float d = x > 1.0 ? length(vec2(x - 1.0, y)) : x < -1.85 ? length(vec2(x + 1.85, y)) : 0.8 * (abs(y) - wide - 0.01);
    return vec2(d, length(vec2((x - 0.55) * body.x, y)) - 0.13);
}

void main() {
    vec2 at = floor((corner + floor(qt_TexCoord0 * area)) / cell);
    vec2 p = ((at + 0.5) * cell - center) / radius;
    vec2 q = vec2(heading.x * p.x + heading.y * p.y, heading.x * p.y - heading.y * p.x);
    vec2 d = (hunter > 0.5 ? hunt(q) : grazer(q)) * radius / cell;       // now in dots
    float r = radius / cell, cover = d.x > 0.0 ? 0.0 : 1.0, t = tone;

    if (look < 0.5) {                                           // grazers: skin brighter than the body
        cover = clamp(0.5 - d.x, 0.0, 1.0);
        if (hunter < 0.5) t *= 0.55 + 0.45 * smoothstep(-0.16 * r - 1.0, -0.16 * r + 1.0, d.x);
        t *= 1.0 - 0.62 * clamp(0.5 - d.y, 0.0, 1.0);
    } else if (look < 1.5) {
        float full = hunter > 0.5 ? (d.y < 0.0 ? 0.0 : 1.0 - 0.5 * smoothstep(-0.45 * r, 0.0, d.x))
                                  : (d.y < 0.0 ? 0.85 : 0.16 + 0.84 * smoothstep(-0.75 * r, 0.0, d.x));
        if (full * (0.45 + 0.55 * min(t, 1.0)) * clamp(8.0 * t, 0.0, 1.0) < pick(at)) cover = 0.0;
        t = 0.55 + 0.35 * min(t, 1.0);
    } else {
        if (d.y < 0.25) t *= hunter > 0.5 ? 0.3 : 1.0;
        else if (hunter < 0.5 && d.x <= -1.3) t *= 0.5;
        t = floor(8.0 * t + 0.5) / 8.0;
    }
    vec3 color = t <= 1.0 ? mix(bg.rgb, accent.rgb, t) : mix(accent.rgb, fg.rgb, t - 1.0);
    fragColor = vec4(color, 1.0) * cover * qt_Opacity;
}
