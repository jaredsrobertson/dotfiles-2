#version 440
// The empty glass of an old monitor: faintly lit in the middle, darker outwards,
// round corners, a dark frame. It does not move. Same formulas as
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
    float d = edge(n);
    float tone = 0.055 - 0.16 * dot(n, n) + 0.10 * max(1.0 - abs(d + 0.004) / 0.003, 0.0);    // with a glint at the rim
    tone += 0.02 * (fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715)))) - 0.5);   // hides color steps
    tone = mix(-0.62, tone, clamp(0.5 - d * size.y, 0.0, 1.0));
    // Above 0 toward the accent, below 0 toward black
    fragColor = vec4(tone > 0.0 ? mix(bg.rgb, accent.rgb, tone) : bg.rgb * (1.0 + tone), 1.0) * qt_Opacity;
}
