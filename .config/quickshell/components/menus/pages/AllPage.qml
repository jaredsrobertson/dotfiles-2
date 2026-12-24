import QtQuick
import Quickshell
import "../../../globals"
import "../../controls"
import ".."

// Control center: connections, quick toggles, levels, tray apps, recent
// notifications, and the way to the calendar and battery pages.
Column {
    id: allRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapBlock

    property bool pageActive: false
    property bool outputsOpen: false
    onPageActiveChanged: if (!pageActive) outputsOpen = false

    readonly property int maxNotifs: 3

    function hhmm(seconds) { return Qt.formatTime(new Date(seconds * 1000), "HH:mm") }

    // --- Connections -------------------------------------------------------
    Column {
        width: parent.width
        spacing: Config.gapItem

        DeviceRow {
            visible: Net.wifi !== null || Net.ethUp
            glyph: Net.ethUp ? "󰖟" : (Net.wifiUp ? "󰤨" : "󰖪")
            on: Net.online
            label: Net.ethUp ? "Ethernet" : (Net.wifiUp ? Net.ssid : "Wi-Fi")
            trailing: Net.online ? "" : (Net.radioOn ? "Not connected" : "Off")
            onToggled: if (Net.wifi) Net.setRadio(!Net.radioOn); else opened()
            onOpened: ShellBus.call("openMenu", "wifi")
        }
        DeviceRow {
            readonly property var device: Bt.connected.length > 0 ? Bt.connected[0] : null
            readonly property int batt: device ? Bt.battery(device) : -1
            visible: Bt.available
            glyph: Bt.powered ? "󰂯" : "󰂲"
            on: Bt.powered
            label: device ? Bt.label(device) : "Bluetooth"
            trailing: !Bt.powered ? "Off" : (batt >= 0 ? batt + "%" : "")
            onToggled: Bt.setPowered(!Bt.powered)
            onOpened: ShellBus.call("openMenu", "wifi")
        }
    }

    // --- Toggles -----------------------------------------------------------
    Row {
        id: tiles
        width: parent.width
        spacing: Config.gapItem
        readonly property real cell: (width - 3 * spacing) / 4

        ToggleTile {
            width: tiles.cell
            active: Notifs.dnd
            glyph: Notifs.dnd ? "󰂛" : "󰂚"
            label: "Silent"
            onClicked: Notifs.setDnd(!Notifs.dnd)
        }
        ToggleTile {
            width: tiles.cell
            active: Power.stayAwake
            glyph: Power.stayAwake ? "󰅶" : "󰾪"
            label: "Awake"
            onClicked: Power.stayAwake = !Power.stayAwake
        }
        ToggleTile {
            width: tiles.cell
            active: Appearance.transparency !== "solid"
            glyph: "󰂵"
            label: ({ blur: "Blur", glass: "Glass" })[Appearance.transparency] || "Opaque"
            onClicked: Appearance.cycleTransparency()
        }
        ToggleTile {
            width: tiles.cell
            active: Appearance.wallpaper === "generated" || Appearance.wallpaper === "animated"
            glyph: "󰸉"
            label: Appearance.wallpaper === "animated" ? (Appearance.wallpaperHold !== "" ? "Paused" : "Live")
                 : Appearance.wallpaper === "generated" ? "Still" : "Plain"
            onClicked: Appearance.cycleWallpaper()
        }
    }

    // --- Levels ------------------------------------------------------------
    Column {
        width: parent.width
        spacing: Config.gapItem

        // Volume + output picker (only with something to pick)
        Item {
            width: parent.width; height: Config.levelHeight
            VolumeControl { width: parent.width - (outputs.visible ? outputs.width + Config.gapItem : 0) }
            Rectangle {
                id: outputs
                visible: Sound.sinks.length > 1
                anchors.right: parent.right
                width: Config.levelHeight; height: Config.levelHeight
                radius: Config.radiusCard
                color: allRoot.outputsOpen ? Theme.activeBg : (outMa.containsMouse ? Theme.hoverBg : Theme.cardBg)
                Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }
                Glyph { anchors.centerIn: parent; text: "󰓃"; color: allRoot.outputsOpen ? Theme.accent : Theme.fg }
                MouseArea {
                    id: outMa
                    anchors.fill: parent; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: allRoot.outputsOpen = !allRoot.outputsOpen
                }
            }
        }
        Collapsible {
            expanded: allRoot.outputsOpen
            spacing: Config.gapHair
            Repeater {
                model: Sound.sinks
                ListRow {
                    required property var modelData
                    glyph: "󰓃"
                    label: Sound.label(modelData)
                    current: modelData === Sound.sink
                    onClicked: Sound.setDefaultSink(modelData)
                }
            }
        }

        BrightnessControl {}

        // Microphone: on = full level, off = muted
        ListRow {
            glyph: Sound.micOn ? "󰍬" : "󰍭"
            label: "Microphone"
            onClicked: Sound.setMic(!Sound.micOn)
            ToggleSwitch { checked: Sound.micOn; onToggled: Sound.setMic(!Sound.micOn) }
        }
    }

    TrayIcons {}

    // --- Recent notifications ----------------------------------------------
    Column {
        width: parent.width
        visible: Notifs.history.length > 0
        spacing: Config.gapTight

        Separator { gap: 0 }
        Item { width: 1; height: Config.gapTight }

        Repeater {
            model: Notifs.history.slice(0, allRoot.maxNotifs)
            ListRow {
                required property var modelData
                interactive: false
                label: modelData.summary || modelData.app || ""
                sublabel: (modelData.body || "").replace(/\s+/g, " ")
                trailing: modelData.time ? allRoot.hhmm(modelData.time) : ""
            }
        }
        TextLink {
            anchors.right: parent.right; anchors.rightMargin: Config.rowPadding
            text: "Clear"
            onClicked: Notifs.clearHistory()
        }
    }

    // --- Date and battery: links to their pages ----------------------------
    Column {
        width: parent.width
        spacing: Config.gapItem
        Separator { gap: 0 }
        Item {
            width: parent.width; height: Config.controlSm
            TextLink {
                anchors.left: parent.left; anchors.leftMargin: Config.rowPadding
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDate(new Date(SystemState.todayYear, SystemState.todayMonth - 1, SystemState.todayDate), "dddd, MMMM d")
                onClicked: ShellBus.call("openMenu", "calendar")
            }
            TextLink {
                visible: SystemState.hasBattery
                anchors.right: parent.right; anchors.rightMargin: Config.rowPadding
                anchors.verticalCenter: parent.verticalCenter
                text: SystemState.battTimeRemaining !== "" ? SystemState.battTimeRemaining : SystemState.battPercent + "%"
                onClicked: ShellBus.call("openMenu", "battery")
            }
        }
    }
}
