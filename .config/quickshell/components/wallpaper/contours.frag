#version 440
// Contour lines of the animated wallpaper, one frame. Same formulas as
// scripts/wallpaper/contours.py (keep them in step). Lengths are in screen heights.
//
// QuickShell loads the compiled contours.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o contours.frag.qsb contours.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float halfWidth;          // line half-width, px
    vec2 size;                // px
    vec4 phase;               // of the four waves
    vec4 bg;
    vec4 accent;
};

const float LEVELS = 2.2;
const vec4 SIZE = vec4(1.0, 1.0, 0.8, 0.6);
const vec4 KX = vec4(2.3, 0.0, 2.1, 3.4);
const vec4 KY = vec4(0.0, 2.9, 2.1, -3.4);

void main() {
    vec2 p = qt_TexCoord0 * size / size.y;
    vec4 angle = p.x * KX + p.y * KY + phase;
    vec4 slope = SIZE * cos(angle);
    float height = dot(SIZE, sin(angle));
    float level = height * LEVELS;
    float dist = abs(level - floor(level + 0.5)) * size.y / (LEVELS * length(vec2(dot(KX, slope), dot(KY, slope))) + 1e-4);
    float a = clamp(halfWidth + 0.5 - dist, 0.0, 1.0) * (0.25 + 0.6 * smoothstep(-2.0, 2.4, height));
    fragColor = vec4(mix(bg.rgb, accent.rgb, a), 1.0) * qt_Opacity;
}
