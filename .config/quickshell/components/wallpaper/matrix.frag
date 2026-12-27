#version 440
// One trail of matrix characters, one frame, over tube.frag. Same formulas as
// scripts/wallpaper/matrix.py (keep them in step). The look of an old monitor, not
// a simulation: scan lines, grain and ragged edges, on the characters only.
//
// QuickShell loads the compiled matrix.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o matrix.frag.qsb matrix.frag
layout(location = 0) in vec2 local;             // from matrix.vert
layout(location = 1) in vec2 screen;
layout(location = 0) out vec4 fragColor;

// Same block as in matrix.vert, explained there
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float column;
    float head;
    float len;
    float clock;
    float scan;
    float pixelRatio;
    vec2 size;
    vec2 area;
    vec2 origin;
    vec2 box;
    vec2 salt;
    vec2 grain;
    vec4 bg;
    vec4 accent;
    vec4 fg;
};
layout(binding = 1) uniform sampler2D sheet;     // Sheet.qml

// The noise tile at whole numbers: 0..1, the source of chance (dots.py)
float pick(vec2 at) {
    return (texture(sheet, (mod(at, 64.0) + 0.5) / vec2(1024.0, 256.0)).b * 255.0 + 0.5) / 256.0;
}

// Distance to the edge of the glass, screen heights; below 0 inside. Same in tube.frag.
float edge(vec2 n) {
    const float CORNER = 0.075;
    vec2 q = abs(n / (1.0 - vec2(0.045, 0.070) * n.yx * n.yx)) * 0.5 * vec2(size.x / size.y, 1.0);
    q -= 0.5 * vec2(size.x / size.y, 1.0) - CORNER;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - CORNER;
}

void main() {
    vec2 px = floor(screen), n = 2.0 * (px + 0.5) / size - 1.0;
    float line = floor(px.y / scan), part = (mod(px.y, scan) + 0.5) / scan;
    float weak = mod(line * (7.0 * line + 3.0), 61.0) / 61.0;           // chance per scan line

    float y = origin.y + local.y, row = floor(y / box.y), back = head - row;
    // Every scan line starts a little off
    vec2 inside = vec2(clamp((local.x + 0.0022 * size.y * (weak - 0.5)) / box.x, 0.0, 1.0), y / box.y - row);
    float tick = floor(clock + fract(row * 0.37 + column * 0.61));
    float which = floor(64.0 * pick(vec2(column * 3.0 + tick * 17.0 + salt.x, row * 5.0 + tick * 5.0 + salt.y)));
    vec2 g = texture(sheet, (vec2(mod(which, 16.0), floor(which / 16.0)) + inside) / vec2(16.0, 4.0)).rg;

    float fade = clamp(1.0 - back / len, 0.0, 1.0), lead = 1.0 - smoothstep(0.9, 1.8, back);
    fade *= fade;
    float halo = g.g * (0.8 * fade + 0.5 * lead);
    float tone = mix(halo, mix(0.12 + 0.95 * fade, 1.9, lead), smoothstep(0.36, 0.64, g.r))
                 * clamp(2.0 * back, 0.0, 1.0);

    tone *= 0.75 + 0.95 * pick(floor(px / 2.0) * vec2(5.0, 9.0) + grain);
    tone *= (0.15 + 3.8 * part * (1.0 - part)) * (0.8 + 0.4 * weak) * (1.0 - 0.25 * dot(n, n));
    tone = min(tone, 2.0) * clamp(0.5 - edge(n) * size.y, 0.0, 1.0);

    // Up to 1 the accent covers the glass more and more, then it turns to foreground
    float cover = min(tone, 1.0);
    fragColor = vec4(mix(accent.rgb, fg.rgb, max(tone - 1.0, 0.0)) * cover, cover) * qt_Opacity;
}
