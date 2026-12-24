#version 440
// One solid of the animated wallpaper, one frame. Same formulas as
// scripts/wallpaper/solids.py (keep them in step). Depths are linear on screen,
// so the distance to an edge is exact: lines keep an even width and square
// corners at any angle. Units: physical pixels from the solid's center.
//
// QuickShell loads the compiled solids.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o solids.frag.qsb solids.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float extent;             // half the item's size, px
    float radius;
    float halfWidth;          // line half-width, px
    float wire;               // 1 = wireframe, 0 = low poly
    float cell;               // dither cell, px
    vec2 origin;              // the center's place on the screen, px
    vec4 bg;
    vec4 accent;
    mat4 out0, out1, out2;    // outline, a line per row
    mat4 face0, face1, face2; // a plane per row
};

const float BACK = 0.28;
const float SEAM = 0.6;
const float TONES = 5.0;
const float FALLOFF = 0.16;
const vec3 LIGHT = vec3(-0.597022, -0.696526, -0.398015);

float line(float d, float width) { return clamp(width + 0.5 - d, 0.0, 1.0); }
float most(vec4 v) { return max(max(v.x, v.y), max(v.z, v.w)); }
float least(vec4 v) { return min(min(v.x, v.y), min(v.z, v.w)); }

// One tone per face, falling off across the body, away from the light
float shade(vec2 slope, vec2 p) {
    float light = 0.5 + 0.5 * dot(normalize(vec3(slope, -1.0)), LIGHT);
    return 0.24 + 0.62 * light * light + FALLOFF * dot(p, LIGHT.xy) / radius;
}

// 4x4 ordered dither: few tones, mixed in a pattern fixed to the screen.
// Never down to the background, or the darkest faces would dissolve in it.
float bayer2(vec2 c) { return fract(c.x * 0.5 + c.y * c.y * 0.75); }
float dither(float a, vec2 p) {
    vec2 c = mod(floor(p / cell), 4.0);
    float t = bayer2(floor(c * 0.5)) * 0.25 + bayer2(c) + 0.03125;
    return clamp(floor(a * TONES + t), 1.0, TONES) / TONES;
}

// Visible face of one side (+1 near, -1 far): slope x, slope y, depth
void pick(inout vec3 best, mat4 m, vec4 q, float side) {
    vec4 t = m * q;
    for (int i = 0; i < 4; i++)
        if (m[3][i] * side > 0.5 && (t[i] - best.z) * side > 0.0) best = vec3(m[0][i], m[1][i], t[i]);
}

vec3 visible(vec4 q, float side) {
    vec3 f = vec3(0.0, 0.0, -1e9 * side);
    pick(f, face0, q, side); pick(f, face1, q, side); pick(f, face2, q, side);
    return f;
}

// Distance from a face to its nearest edge
float edge(vec3 face, mat4 m, vec4 q) {
    vec4 dx = face.x - m[0], dy = face.y - m[1], dt = face.z - m * q;
    vec4 slope = sqrt(dx * dx + dy * dy);
    vec4 skip = step(slope + abs(dt), vec4(1e-4)) + 1.0 - abs(m[3]);    // itself, unused rows
    return least(m[3] * dt / max(slope, vec4(1e-6)) + 1e6 * skip);
}

float nearest(vec3 f, vec4 q) { return min(min(edge(f, face0, q), edge(f, face1, q)), edge(f, face2, q)); }

void main() {
    vec4 q = vec4((qt_TexCoord0 * 2.0 - 1.0) * extent, 1.0, 0.0);
    float outside = max(max(most(out0 * q), most(out1 * q)), most(out2 * q));

    float a = 0.0;            // accent
    float body = 0.0;         // how much of a solid behind this one is hidden
    if (outside < 2.0 * halfWidth + 0.5) {
        vec3 front = visible(q, 1.0);
        float d = nearest(front, q);
        if (wire > 0.5) {
            a = outside > 0.0 ? line(outside, halfWidth)
                : max(line(d, halfWidth), BACK * line(nearest(visible(q, -1.0), q), halfWidth));
            // Seen through this one, others look like its own far side
            body = 1.0 - (1.0 - (1.0 - BACK) * line(outside, 0.0)) * (1.0 - a);
        } else {
            // Faces stand apart by a gap in the background color
            a = clamp(0.5 - outside, 0.0, 1.0) * (1.0 - line(d, halfWidth * SEAM))
                * dither(shade(front.xy, q.xy), q.xy + origin);
            body = line(outside, 2.0 * halfWidth * SEAM);       // with a gap around it
        }
    }
    fragColor = vec4(accent.rgb * a + bg.rgb * (body - a), body) * qt_Opacity;
}
