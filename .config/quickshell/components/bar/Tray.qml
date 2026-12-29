import QtQuick
import "../../globals"

// Tray apps (Steam, Discord, ...). Only while one is running.
BarButton {
    visible: TrayApps.items.length > 0
    glyph: "󰅀"
    menuPage: "tray"
}
