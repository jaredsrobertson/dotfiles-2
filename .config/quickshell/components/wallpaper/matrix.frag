#version 440
// Matrix of the animated wallpaper, one frame. Same formulas as
// scripts/wallpaper/matrix.py (keep them in step).
//
// QuickShell loads the compiled matrix.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o matrix.frag.qsb matrix.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float rows;
    vec2 size;                // px
    vec2 box;                 // one character, whole px
    vec2 clock;               // spans of 64 s, seconds in this one
    vec3 salt;
    vec4 bg;
    vec4 accent;
    vec4 fg;
};
layout(binding = 1) uniform sampler2D sheet;     // Sheet.qml

// 0 background, 1 accent, 2 foreground
vec4 paint(float tone) {
    return vec4(tone <= 1.0 ? mix(bg.rgb, accent.rgb, tone) : mix(accent.rgb, fg.rgb, tone - 1.0), 1.0) * qt_Opacity;
}

// The noise tile at whole numbers: 0..1, the source of chance (dots.py)
float pick(float x, float y) {
    return (texture(sheet, (mod(vec2(x, y), 64.0) + 0.5) / vec2(1024.0, 256.0)).b * 255.0 + 0.5) / 256.0;
}

void main() {
    vec2 px = floor(qt_TexCoord0 * size), at = floor(px / box);
    fragColor = paint(0.0);
    if (pick(at.x, salt.x) >= 0.60) return;                     // empty column

    float start = pick(at.x + 47.0, salt.z), v = fract(start * 37.0);    // one read for all
    float len = floor(9.0 + 9.0 * v);
    float span = rows + len + floor(2.0 + 12.0 * fract(v * 5.0));
    float speed = floor(83.0 + 122.0 * fract(start * 91.0));      // characters per 64 s
    // Whole numbers for the long part: exact after days
    float head = mod(floor(start * span) + mod(speed * clock.x, span)
                     + speed / 64.0 * clock.y, span) - at.y;
    if (head < 0.0 || head > len) return;

    vec2 inside = (px - at * box + 0.5) / box;
    float tick = mod(8.0 * mod(clock.x, 8.0) + floor(clock.y / 8.0 + pick(at.x * 5.0 + 5.0, at.y * 3.0 + 5.0)), 64.0);
    float which = floor(64.0 * pick(at.x * 3.0 + tick * 17.0 + salt.x, at.y * 5.0 + tick * 5.0 + salt.y));
    vec2 g = texture(sheet, (vec2(mod(which, 16.0), floor(which / 16.0)) + inside) / vec2(16.0, 4.0)).rg;

    float fade = 1.0 - head / len, first = 1.0 - smoothstep(0.9, 1.8, head);
    fade *= fade;
    float halo = g.g * (0.5 * fade + 0.35 * first);
    float tone = mix(0.10 + 0.82 * fade, 1.75, first);          // the leading character
    fragColor = paint(mix(halo, tone, smoothstep(0.36, 0.64, g.r)) * min(head * 2.0, 1.0));
}
