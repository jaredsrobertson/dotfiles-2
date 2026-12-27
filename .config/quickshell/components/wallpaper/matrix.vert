#version 440
// Bends a trail of matrix characters to the curve of the tube: only corners of its
// mesh move, so it costs nothing per pixel. Same formula as bend() in
// scripts/wallpaper/matrix.py (keep them in step).
//
// QuickShell loads the compiled matrix.vert.qsb. After an edit (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o matrix.vert.qsb matrix.vert
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 local;            // px in the trail, before bending
layout(location = 1) out vec2 screen;           // px on the screen

// Same block as in matrix.frag
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float column;
    float head;               // row of the leading character
    float len;                // rows of the trail
    float clock;              // characters change when it passes a whole number
    float scan;               // px per scan line
    float pixelRatio;
    vec2 size;                // screen, px
    vec2 area;                // this item, px
    vec2 origin;              // its place on the screen, px
    vec2 box;                 // one character, px
    vec2 salt;
    vec2 grain;
    vec4 bg;
    vec4 accent;
    vec4 fg;
};

const vec2 BEND = vec2(0.045, 0.070);

void main() {
    local = qt_MultiTexCoord0 * area;
    vec2 n = 2.0 * (origin + local) / size - 1.0;
    n *= 1.0 - BEND * n.yx * n.yx;
    screen = 0.5 * (n + 1.0) * size;
    gl_Position = qt_Matrix * vec4((screen - origin) / pixelRatio, 0.0, 1.0);
}
