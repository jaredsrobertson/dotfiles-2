import QtQuick
import Quickshell
import Quickshell.Io
import "../../../globals"

// Launcher provider: session commands, quick settings and panels. All of them
// after ":" (SUPER+Escape), session first; mixed with the apps while typing.
// `bind` is the label of the matching keybind (hypr/keybinds.lua), shown as
// the hint. "Reboot to Windows" is listed only where it can work (a Windows
// boot entry and the root helper). Whatever ends the session asks twice.
Item {
    id: root

    property bool windows: false

    function onOff(on) { return on ? "On" : "Off" }
    function panel(label, glyph, call, arg, bind) {
        return { group: "Panels", label: label, glyph: glyph, call: call, arg: arg || "", bind: bind || "" };
    }

    readonly property var items: [
        { group: "Session", label: "Lock",     glyph: "󰌾", argv: ["loginctl", "lock-session"], bind: "Lock" },
        { group: "Session", label: "Suspend",  glyph: "󰤄", argv: ["systemctl", "suspend"] },
        { group: "Session", label: "Logout",   glyph: "󰍃", argv: ["bash", "-c", "uwsm check is-active >/dev/null 2>&1 && exec uwsm stop; hyprctl dispatch 'hl.dsp.exit()'"],
          confirm: "Enter again to log out" },
        { group: "Session", label: "Reboot",   glyph: "󰜉", argv: ["systemctl", "reboot", "--no-wall"],
          confirm: "Enter again to restart" },
        { group: "Session", label: "Reboot to Windows", glyph: "󰖳", argv: [Config.scriptsDir + "/reboot-windows.sh"],
          confirm: "Enter again to restart into Windows", hidden: !windows },
        { group: "Session", label: "Shutdown", glyph: "⏻",  argv: ["systemctl", "poweroff", "--no-wall"],
          confirm: "Enter again to shut down" },

        { group: "Settings", label: "Theme", glyph: "󰏘", page: "themes", meta: Theme.themeName, home: true },
        { group: "Settings", label: "Stay awake", glyph: "󰅶", meta: onOff(Power.stayAwake), on: Power.stayAwake, home: true,
          run: () => Power.stayAwake = !Power.stayAwake },
        { group: "Settings", label: "Silence notifications", glyph: "󰂛", meta: onOff(Notifs.dnd), on: Notifs.dnd, home: true,
          run: () => Notifs.setDnd(!Notifs.dnd) },
        { group: "Settings", label: "Gaming mode", glyph: "󰊴", meta: onOff(Power.gaming), on: Power.gaming, hidden: !SystemState.hasBattery,
          run: () => Power.setGaming(!Power.gaming) },
        { group: "Settings", label: "Bluetooth", glyph: "󰂯", meta: onOff(Bt.powered), on: Bt.powered, hidden: !Bt.available,
          run: () => Bt.setPowered(!Bt.powered) },
        { group: "Settings", label: "Mute sound", glyph: "󰝟", meta: onOff(Sound.muted), on: Sound.muted,
          run: () => Sound.toggleMute() },
        { group: "Settings", label: "New wallpaper", glyph: "󰸉", argv: [Config.scriptsDir + "/wallpaper.sh", "new"],
          bind: "New wallpaper design", stay: true },

        panel("Control center", "󰍜", "openMenu", "all", "Control center"),
        panel("System", "󰍛", "openMenu", "pcinfo"),
        panel("Network and Bluetooth", "󰤨", "openMenu", "wifi"),
        panel("Calendar", "󰃭", "openMenu", "calendar"),
        panel("Music", "󰎈", "toggleMusic", "", "Music panel"),
        panel("Clipboard history", "󰅍", "toggleClipboard", "", "Clipboard history"),
        panel("Keybinds", "󰌌", "toggleKeybinds", "", "Keybind help")
    ].filter(i => !i.hidden)

    readonly property var home: items.filter(i => i.home)

    function match(query) {
        let q = query.toLowerCase();
        return items.filter(i => i.label.toLowerCase().includes(q));
    }

    Process {
        running: true
        command: [Config.scriptsDir + "/reboot-windows.sh", "check"]
        onExited: function(code) { root.windows = code === 0 }
    }
}
