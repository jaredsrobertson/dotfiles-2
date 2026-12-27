import QtQuick

// The one image the wallpaper shaders read: 64 characters, 16 in a row. Red = the
// character, green = its glow, blue = a 64x64 tile of blue noise, repeated.
//
// One image on purpose: when a second one is loaded later, Qt 6.12 can hand it to
// shaders that asked for the first.
Image {
    visible: false
    smooth: false                       // whole texels; cheaper than blending
    source: Qt.resolvedUrl("sheet.png")
}
