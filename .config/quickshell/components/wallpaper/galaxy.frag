#version 440
// Galaxy of the animated wallpaper, one frame. Same formulas as
// scripts/wallpaper/galaxy.py (keep them in step). Lengths are in screen heights.
//
// QuickShell loads the compiled galaxy.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o galaxy.frag.qsb galaxy.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cell;               // dot size, px
    float salt;
    float beat;               // 0..2 pi
    vec2 size;                // px
    vec2 center;
    vec2 roll;                // cos, sin
    float stretch;            // 1 / cos(tilt)
    float disc;               // radius
    vec4 arms;                // number, winding, bulge radius, sharpness
    vec3 turn;                // direction, angle, clump phase
    float clumps;
    vec4 flareX0, flareY0, flareSize0;      // eight sparkles, in dots
    vec4 flareX1, flareY1, flareSize1;
    vec4 bg;
    vec4 accent;
    vec4 fg;
};
layout(binding = 1) uniform sampler2D sheet;     // Sheet.qml

// 0 background, 1 accent, 2 foreground
vec4 paint(float tone) {
    return vec4(tone <= 1.0 ? mix(bg.rgb, accent.rgb, tone) : mix(accent.rgb, fg.rgb, tone - 1.0), 1.0) * qt_Opacity;
}

// The noise tile at whole numbers: 0..1, also the source of chance (dots.py)
float pick(vec2 at) {
    return (texture(sheet, (mod(at, 64.0) + 0.5) / vec2(1024.0, 256.0)).b * 255.0 + 0.5) / 256.0;
}

// Fixed stars, one in three twinkling. Same in galaxy.frag and planet.frag.
float stars(vec2 at) {
    vec2 field = floor(at / 26.0);
    float chance = pick(field * vec2(5.0, 9.0) + salt);
    if (chance >= 0.10) return 0.0;
    vec2 off = at - field * 26.0 - floor(23.0 * vec2(pick(field * vec2(3.0, 7.0) + vec2(11.0, salt)),
                                                     pick(field * vec2(7.0, 3.0) + vec2(salt, 23.0))));
    if (min(off.x, off.y) < 0.0 || max(off.x, off.y) >= 2.0) return 0.0;
    if (chance >= 0.03) return 0.5;
    float turns = 8.0 + 4.0 * floor(chance * 256.0);            // whole turns per beat: no jump
    return 0.15 + 0.75 * pow(0.5 + 0.5 * sin(turns * beat + field.x * 1.7 + field.y * 2.3), 4.0);
}

// A cross of dots, brightest in the middle
float flare(vec2 at, vec4 x, vec4 y, vec4 reach) {
    vec4 dx = abs(at.x - x), dy = abs(at.y - y), low = min(dx, dy);
    if (min(min(low.x, low.y), min(low.z, low.w)) > 0.5) return 0.0;
    vec4 far = dx + dy;
    vec4 on = step(low, vec4(0.5)) * step(far + 0.001, reach) * (1.9 - 0.9 * far / (reach + 1.0));
    return max(max(on.x, on.y), max(on.z, on.w));
}

void main() {
    vec2 at = floor(qt_TexCoord0 * size / cell);
    vec2 d = (at + 0.5) * cell / size.y - center;
    vec2 q = vec2(roll.x * d.x + roll.y * d.y, roll.x * d.y - roll.y * d.x);
    float core = 1.0 / (1.0 + 0.6 * dot(q, q) / (arms.z * arms.z));
    core *= core;
    q.y *= stretch;
    float r = length(q) + 1e-4, tone = 0.0;

    if (r < 0.74 * disc) {                                      // too thin for a dot farther out
        float angle = atan(q.y, q.x) * turn.x - turn.y;
        float arm = 0.5 + 0.5 * cos(arms.x * (angle + arms.y * log(r)));
        arm *= arm;
        arm = mix(arm, arm * arm, arms.w);
        arm *= smoothstep(0.8, 2.2, r / arms.z);                // none inside the ball
        float clump = 1.0 - clumps + clumps * sin(5.0 * angle + 31.0 * r + turn.z) * sin(3.0 * angle - 23.0 * r);
        float fall = 1.0 - r / disc;
        float density = fall * fall * fall * (0.06 + 1.3 * arm * clump) + 1.2 * core - 0.022;
        if (density > 0.0 && density > pick(at)) {
            float chance = pick(at * vec2(5.0, 9.0) + vec2(salt, 17.0));        // one dot in 25 blinks
            tone = 0.80 + 0.7 * core;
            if (chance < 0.04) {
                float turns = 12.0 + 3.0 * floor(chance * 256.0);
                tone += 1.1 * pow(0.5 + 0.5 * sin(turns * beat + at.x * 0.7 + at.y * 1.3), 8.0);
            }
            tone = min(tone, 1.9);
        }
    }
    if (tone == 0.0) tone = stars(at);
    tone = max(tone, max(flare(at, flareX0, flareY0, flareSize0), flare(at, flareX1, flareY1, flareSize1)));
    fragColor = paint(tone);
}
