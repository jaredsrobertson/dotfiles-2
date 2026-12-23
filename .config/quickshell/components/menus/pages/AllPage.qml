import QtQuick
import "../../../globals"
import "../../controls"

// Overview page: quick toggles, volume + brightness, battery line,
// recent notifications.
Column {
    id: allRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: 0

    property bool notifsExpanded: false

    // =========================================================================
    // Header
    // =========================================================================

    Label { text: Theme.themeName; color: Theme.accent; size: Config.textHeader; bold: true }
    Separator {}

    // =========================================================================
    // Toggle grid (2 columns)
    // =========================================================================

    Grid {
        id: toggleGrid
        width: parent.width
        columns: 2
        rowSpacing: Config.gapItem
        columnSpacing: Config.gapItem
        property real cellW: (width - columnSpacing) / 2

        ToggleChip {
            cellWidth: toggleGrid.cellW
            active: Net.radioOn && Net.wifiUp
            icon: Net.wifiUp ? "󰤨" : "󰤭"
            label: "WiFi"
            sublabel: Net.wifiUp ? Net.ssid : (Net.radioOn ? "Disconnected" : "Off")
            onClicked: Net.setRadio(!Net.radioOn)
        }

        ToggleChip {
            cellWidth: toggleGrid.cellW
            active: Bt.powered
            icon: Bt.powered ? "󰂯" : "󰂲"
            label: "Bluetooth"
            sublabel: {
                if (!Bt.powered) return "Off";
                if (Bt.connected.length > 0) return Bt.label(Bt.connected[0]);
                return "No devices";
            }
            onClicked: Bt.setPowered(!Bt.powered)
        }

        ToggleChip {
            cellWidth: toggleGrid.cellW
            active: Notifs.dnd
            icon: Notifs.dnd ? "󰂛" : "󰂚"
            label: "DND"
            sublabel: Notifs.dnd ? "Muted" : "Off"
            onClicked: Notifs.setDnd(!Notifs.dnd)
        }

        StayAwakeChip { cellWidth: toggleGrid.cellW }

        ToggleChip {
            cellWidth: toggleGrid.cellW
            active: Appearance.transparency !== "solid"
            icon: ({ blur: "󰂵", glass: "󰌵" })[Appearance.transparency] || "󰈈"
            label: "Transparency"
            sublabel: ({ blur: "Blur", glass: "Glass" })[Appearance.transparency] || "Solid"
            onClicked: Appearance.cycleTransparency()
        }

        ToggleChip {
            cellWidth: toggleGrid.cellW
            active: Appearance.wallpaper !== "solid"
            icon: active ? "󰸉" : "󰏘"
            label: "Wallpaper"
            sublabel: Appearance.wallpaperLabel
            onClicked: Appearance.cycleWallpaper()
        }
    }

    Separator {}

    // =========================================================================
    // Volume + brightness (BrightnessControl hides itself with no backlight)
    // =========================================================================

    Column {
        width: parent.width; spacing: Config.gapItem
        VolumeControl {}
        BrightnessControl {}
    }

    // Battery line (laptops). Its separator is inside, so the notifications
    // below get exactly one divider with or without it.
    Column {
        width: parent.width
        visible: SystemState.hasBattery

        Separator {}
        BatteryStatus {
            detail: [SystemState.battTimeRemaining, SystemState.battPowerDraw].filter(t => t !== "").join("  ·  ")
        }
    }

    Separator {}

    // =========================================================================
    // Notification History (collapsible, last 5)
    // =========================================================================

    CollapsibleHeader {
        label: "󰂚  Notifications"
        trailing: Notifs.history.length.toString()
        expanded: allRoot.notifsExpanded
        onToggled: allRoot.notifsExpanded = !allRoot.notifsExpanded
    }

    Collapsible {
        expanded: allRoot.notifsExpanded
        spacing: 2

        Repeater {
            model: Notifs.history.slice(0, 5)

            ListRow {
                required property var modelData
                interactive: false
                height: Config.rowHeight + Config.gapBlock + Config.gapTight
                label: modelData.summary || ""
                sublabel: modelData.body || ""
                trailing: {
                    if (!modelData.time) return modelData.app || "";
                    let d = new Date(modelData.time * 1000);
                    return (modelData.app ? modelData.app + "  ·  " : "")
                        + d.getHours().toString().padStart(2, '0') + ":" + d.getMinutes().toString().padStart(2, '0');
                }
            }
        }

        ActionButton {
            visible: Notifs.history.length > 0
            width: parent.width; height: Config.controlSm
            text: "Clear"
            onClicked: Notifs.clearHistory()
        }

        Label {
            visible: Notifs.history.length === 0
            text: "No recent notifications"
            color: Theme.fgAlpha(Config.alphaMuted)
            topPadding: Config.gapTight
            bottomPadding: Config.gapTight
        }
    }

}
