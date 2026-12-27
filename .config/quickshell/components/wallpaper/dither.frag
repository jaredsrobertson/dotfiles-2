#version 440
// Dithered looks of the animated wallpaper, one frame. Same formulas as
// scripts/wallpaper/dither.py (keep them in step). Lengths are in screen heights.
//
// QuickShell loads the compiled dither.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o dither.frag.qsb dither.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float look;               // LOOKS in dither.js
    float cell;               // dot size, px
    vec2 size;                // px
    vec3 swellPhase;
    vec3 widthPhase;
    vec4 shape;               // see dither.js
    vec4 bg;
    vec4 accent;
};
layout(binding = 1) uniform sampler2D sheet;     // Sheet.qml

const float STRENGTH = 0.72;

float swell(float x, vec3 phase) {
    return 0.5 * sin(x * 2.1 + phase.x) + 0.3 * sin(x * 3.7 + phase.y) + 0.2 * sin(x * 6.1 + phase.z);
}

float tide(vec2 p) {
    float level = shape.x + 0.12 * swell(p.x, swellPhase);
    return 0.85 * pow(clamp((p.y - level) / 0.52, 0.0, 1.0), 1.25);
}

float moon(vec2 p) {
    vec2 q = (p - shape.xy) / shape.z;
    float rr = q.x * q.x + q.y * q.y;
    if (rr >= 1.0) return 0.0;
    vec3 light = vec3(sin(shape.w), -0.35, cos(shape.w)) / 1.0594810;
    float lit = q.x * light.x + q.y * light.y + sqrt(1.0 - rr) * light.z;
    return 0.95 * pow(max(lit, 0.0), 1.3);
}

float ribbon(vec2 p) {
    float q = p.y - 0.42 - 0.20 * swell(p.x * 0.9, swellPhase);
    q /= 0.26 + 0.12 * swell(p.x * 0.7, widthPhase);
    return q < 0.0 ? 0.0 : 0.8 * exp(-2.6 * q * q);
}

void main() {
    vec2 at = floor(qt_TexCoord0 * size / cell);
    vec2 p = (at + 0.5) * cell / size.y;
    float density = look < 0.5 ? tide(p) : look < 1.5 ? moon(p) : ribbon(p);
    float threshold = (texture(sheet, (mod(at, 64.0) + 0.5) / vec2(1024.0, 256.0)).b * 255.0 + 0.5) / 256.0;
    fragColor = vec4(mix(bg.rgb, accent.rgb, density > threshold ? STRENGTH : 0.0), 1.0) * qt_Opacity;
}
