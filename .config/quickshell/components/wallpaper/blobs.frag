#version 440
// Animated wallpaper, one frame. Same formulas as scripts/wallpaper-gen.py (keep
// them in step): d = 1/sqrt(sum of blob fields), blob inside d = 1, rings at
// fixed levels of d. Units: physical pixels.
//
// QuickShell loads the compiled blobs.frag.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o blobs.frag.qsb blobs.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float halfWidth;          // ring half-width, px
    vec2 size;
    vec4 warp;                // amount px, 1/scale, phase x, phase y
    vec4 blob0, blob1, blob2, blob3, blob4; // x, y, radius (0 = unused), stretch
    vec4 rot01, rot23, rot4;  // cos, sin per blob
    vec4 lv0, lv1, lv2;       // ring levels, unused = 1e6
    vec4 al0, al1, al2;       // ring strengths
    vec4 bg, accent;
};

const float FILL = 0.85;

float field(vec2 p, vec4 b, vec2 r) {
    vec2 q = p - b.xy;
    vec2 u = vec2(q.x * r.x + q.y * r.y, q.y * r.x - q.x * r.y) * vec2(1.0 / b.w, b.w);
    return b.z * b.z / (dot(u, u) + 1.0);
}

// Nearest ring in four levels: (distance, strength)
vec2 nearer(vec2 best, float d, vec4 lv, vec4 al) {
    vec4 e = abs(vec4(d) - lv);
    if (e.x < best.x) best = vec2(e.x, al.x);
    if (e.y < best.x) best = vec2(e.y, al.y);
    if (e.z < best.x) best = vec2(e.z, al.z);
    if (e.w < best.x) best = vec2(e.w, al.w);
    return best;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 s = p.yx * warp.y;
    p += warp.x * vec2(sin(s.x + warp.z) + 0.5 * sin(s.y * 1.7 + warp.w),
                       sin(s.y + warp.w) + 0.5 * sin(s.x * 1.7 + warp.z));

    float f = field(p, blob0, rot01.xy) + field(p, blob1, rot01.zw) + field(p, blob2, rot23.xy)
            + field(p, blob3, rot23.zw) + field(p, blob4, rot4.xy);
    float d = inversesqrt(f);
    float grad = length(vec2(dFdx(d), dFdy(d))) + 1e-6;

    float a = clamp(0.5 + (1.0 - d) / grad, 0.0, 1.0) * FILL;
    vec2 ring = nearer(nearer(nearer(vec2(1e6, 0.0), d, lv0, al0), d, lv1, al1), d, lv2, al2);
    a = max(a, step(1.0, d) * ring.y * clamp(1.0 - ring.x / grad / halfWidth, 0.0, 1.0));

    fragColor = vec4(mix(bg.rgb, accent.rgb, a), 1.0) * qt_Opacity;
}
