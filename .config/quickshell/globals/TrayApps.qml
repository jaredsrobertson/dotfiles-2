pragma Singleton
import QtQuick
import Quickshell.Services.SystemTray
import "util.js" as Util

// Tray items, split by where they show: the update applet has its own bar icon
// (CachyUpdate.qml), all others are in the tray page.
QtObject {
    // CachyOS registers the applet as "Cachy-Update", upstream as "Arch-Update"
    readonly property var updaterIds: ["cachy-update", "arch-update"]
    function isUpdater(item) { return updaterIds.indexOf((item.id || "").toLowerCase()) >= 0 }

    readonly property var all: Util.arr(SystemTray.items.values)
    readonly property var updater: all.find(i => isUpdater(i)) || null
    readonly property var items: all.filter(i => i.status !== Status.Passive && !isUpdater(i))
}
