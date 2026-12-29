import QtQuick
import "../../globals"

// Pins the update applet's tray item to the bar.
// Left-click: run cachy-update in a floating terminal.
// Right-click: open its DBusMenu (Run / Check / Exit) in the tray page.
BarButton {
    id: root

    readonly property var item: TrayApps.updater

    visible: item !== null
    iconSource: item ? item.icon : ""
    onClicked: Config.launchApp(updateCommand)
    onRightClicked: ShellBus.call("openTrayItem", item ? item.id : "")

    // Floating terminal — title 'cachy-update' matches a rules.lua float rule.
    // In its own unit: a shell restart must not end a running upgrade.
    readonly property var updateCommand: ["kitty", "--title", "cachy-update", "-e", "bash", "-c",
        "cachy-update; echo; read -n1 -r -p 'Done — press any key…'"]
}
