#version 440
// The empty glass of an old monitor: faintly lit in the middle, the background
// color outwards and around it. Only a thin glint shows its rim. It does not move. Same formulas as
// scripts/wallpaper/matrix.py (keep them in step).
//
// QuickShell loads the compiled tube.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o tube.frag.qsb tube.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;                // px
    vec4 bg;
    vec4 accent;
};

// Distance to the edge of the glass, screen heights; below 0 inside. Same in matrix.frag.
float edge(vec2 n) {
    const float CORNER = 0.075;
    vec2 q = abs(n / (1.0 - vec2(0.045, 0.070) * n.yx * n.yx)) * 0.5 * vec2(size.x / size.y, 1.0);
    q -= 0.5 * vec2(size.x / size.y, 1.0) - CORNER;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - CORNER;
}

void main() {
    vec2 px = floor(qt_TexCoord0 * size), n = 2.0 * (px + 0.5) / size - 1.0;
    float lit = max(1.0 - dot(n, n), 0.0), glint = max(1.0 - abs(edge(n) + 0.004) / 0.003, 0.0);
    float grain = fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));     // hides color steps
    float tone = lit * lit * (0.06 + 0.02 * (grain - 0.5)) + 0.07 * glint;
    fragColor = vec4(mix(bg.rgb, accent.rgb, tone), 1.0) * qt_Opacity;
}
