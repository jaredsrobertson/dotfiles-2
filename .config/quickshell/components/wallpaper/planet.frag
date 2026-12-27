#version 440
// Planet and moon of the animated wallpaper, one frame. Same formulas as
// scripts/wallpaper/planet.py (keep them in step). Lengths are in screen heights;
// the moon's place is in planet radii, z toward the viewer.
//
// QuickShell loads the compiled planet.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o planet.frag.qsb planet.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cell;               // dot size, px
    float salt;
    float beat;               // 0..2 pi
    vec2 size;                // px
    float surface;            // SURFACES in planet.js
    float finish;             // FINISHES in planet.js
    vec3 planet;              // center, radius
    vec3 light;
    vec4 moon;                // x, y, z, radius
    vec3 axis0, axis1, axis2; // the planet's own axes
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

// 0 where the ball keeps the light off the surface point
float shadow(vec3 at, vec3 ball, float radius) {
    vec3 d = ball - at;
    float b = dot(d, light);
    return b < 0.0 ? 1.0 : smoothstep(0.82, 1.12, sqrt(max(dot(d, d) - b * b, 0.0)) / radius);
}

float cover(float distance, float radius) { return clamp((radius - distance) * size.y + 0.5, 0.0, 1.0); }

float pattern(vec3 n) {
    vec3 s = vec3(dot(axis0, n), dot(axis1, n), dot(axis2, n));
    if (surface < 1.5) return sin(17.0 * s.y + 3.0 * sin(5.0 * s.y) + 0.45 * sin(5.0 * s.x + 11.0 * s.y));
    return clamp(3.0 * (sin(6.3 * s.x + 1.7 * sin(4.9 * s.z)) + sin(7.1 * s.y + 1.3 * sin(5.7 * s.x))
                        + 0.5 * sin(15.0 * s.z + 11.0 * s.y)), -1.0, 1.0);
}

void main() {
    vec2 px = floor(qt_TexCoord0 * size), at = floor(px / cell);
    vec2 p = (finish < 0.5 ? (at + 0.5) * cell : px + 0.5) / size.y;
    vec2 q = (p - planet.xy) / planet.z, m = (q - moon.xy) / moon.w;
    float moonSize = moon.w * planet.z, moonFar = length(m) * moonSize;
    float onPlanet = cover(length(q) * planet.z, planet.z), onMoon = cover(moonFar, moonSize);
    if (onPlanet == 0.0 && onMoon == 0.0) {
        fragColor = paint(stars(at));
        return;
    }

    bool front = moon.z > 0.0;
    float a = 0.0, b = 0.0;
    if (onPlanet > 0.0) {
        vec3 n = vec3(q, sqrt(max(1.0 - dot(q, q), 0.0)));
        a = 0.82 * max(dot(n, light), 0.0);
        if (a > 0.0) {
            if (front) a *= shadow(n, moon.xyz, moon.w);
            if (surface > 0.5) a *= 0.76 + 0.24 * pattern(n);
        }
    }
    if (onMoon > 0.0) {
        vec3 n = vec3(m, sqrt(max(1.0 - dot(m, m), 0.0)));
        b = pow(max(dot(n, light), 0.0), 0.7);
        if (!front) b *= shadow(moon.xyz + n * moon.w, vec3(0.0), 1.0);
    }
    // In front, a dark gap keeps the moon clear of the planet
    if (front) a = mix(a * onPlanet * (1.0 - cover(moonFar, moonSize + 0.007)), b, onMoon);
    else a = mix(b * onMoon, a, onPlanet);

    if (finish < 0.5) {
        a = a > pick(at) ? 0.80 : 0.0;
    } else if (finish < 1.5) {
        a += (pick(px) - 0.5) * 0.012;                          // hides color steps
    } else {
        float f = 5.0 * a, width = clamp(fwidth(f), 1e-4, 0.5);
        a = (floor(f) + clamp((fract(f) - 1.0 + width) / width, 0.0, 1.0)) / 5.0;
    }
    fragColor = paint(clamp(a, 0.0, 1.0));
}
