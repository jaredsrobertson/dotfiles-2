import QtQuick
import Quickshell
import Quickshell.Io
import "../../../globals"

// Launcher provider: session commands (":" prefix).
// "Reboot to Windows" is listed only where it can work (a Windows boot entry
// and the root helper, scripts/reboot-windows.sh check). Whatever ends the
// session asks twice.
Item {
    id: root

    property var results: []
    readonly property bool busy: false
    property bool windows: false

    readonly property var commands: [
        { label: "Lock",     glyph: "󰌾", argv: ["loginctl", "lock-session"] },
        { label: "Suspend",  glyph: "󰤄", argv: ["systemctl", "suspend"] },
        { label: "Logout",   glyph: "󰍃", argv: ["bash", "-c", "uwsm check is-active >/dev/null 2>&1 && exec uwsm stop; hyprctl dispatch 'hl.dsp.exit()'"],
          confirm: "Enter again to log out" },
        { label: "Reboot",   glyph: "󰜉", argv: ["systemctl", "reboot", "--no-wall"],
          confirm: "Enter again to restart" },
        { label: "Reboot to Windows", glyph: "󰖳", argv: [Config.scriptsDir + "/reboot-windows.sh"],
          confirm: "Enter again to restart into Windows", needs: "windows" },
        { label: "Shutdown", glyph: "⏻",  argv: ["systemctl", "poweroff", "--no-wall"],
          confirm: "Enter again to shut down" }
    ]

    function search(query) {
        let q = query.substring(1).toLowerCase().trim();
        results = commands
            .filter(c => (!c.needs || root[c.needs]) && (q === "" || c.label.toLowerCase().includes(q)))
            .map(c => ({ label: c.label, sublabel: "", glyph: c.glyph, argv: c.argv,
                         app: false, record: false, confirm: c.confirm || "" }));
    }

    function refresh() {}

    Process {
        running: true
        command: [Config.scriptsDir + "/reboot-windows.sh", "check"]
        onExited: function(code) { root.windows = code === 0 }
    }
}
