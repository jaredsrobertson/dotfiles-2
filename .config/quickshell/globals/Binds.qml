pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The compositor's live keybinds, for the keybind help and the launcher.
// hypr/keybinds.lua tags each listed bind with  desc = "Section|Label"  or
// "Section|Label|Shown combo". Binds without a desc and submap binds are not
// listed. Order = order in keybinds.lua.
//
//   Binds.entries          [{ kind: "section" | "keybind", action, combo }]
//   Binds.comboFor(label)  "Super + M", "" when nothing has that label
//   Binds.refresh()        read again (edited binds show without a restart)
Singleton {
    id: root

    property var entries: []

    function comboFor(label) {
        let e = entries.find(e => e.kind === "keybind" && e.action === label);
        return e ? e.combo : "";
    }
    function refresh() { load.running = true }
    Component.onCompleted: refresh()

    // xkb modmask bits, in display order
    readonly property var mods: [[64, "Super"], [4, "Ctrl"], [8, "Alt"], [1, "Shift"]]
    readonly property var keyNames: ({
        "mouse:272": "LMB", "mouse:273": "RMB", "grave": "`", "slash": "/",
        "bracketleft": "[", "bracketright": "]", "backspace": "Backspace",
        "escape": "Esc", "space": "Space", "tab": "Tab", "print": "Print"
    })

    function keyName(key) {
        let name = keyNames[key.toLowerCase()];
        if (name) return name;
        return key.length === 1 ? key.toUpperCase() : key[0].toUpperCase() + key.slice(1).toLowerCase();
    }

    function combo(bind) {
        let key = bind.key || (bind.keycode ? "code:" + bind.keycode : "?");
        let parts = mods.filter(m => (bind.modmask || 0) & m[0]).map(m => m[1]);
        return parts.concat([keyName(key)]).join(" + ");
    }

    function parse(binds) {
        let entries = [], section = null;
        for (let b of binds) {
            if (!b.description || b.submap) continue;
            let p = b.description.split("|").map(s => s.trim());
            let sec = p.length > 1 ? p[0] : "Other";
            let label = p.length > 1 ? p[1] : p[0];
            if (sec !== section) { section = sec; entries.push({ kind: "section", action: sec, combo: "" }); }
            entries.push({ kind: "keybind", action: label, combo: p[2] || combo(b) });
        }
        return entries;
    }

    Process {
        id: load
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.entries = root.parse(JSON.parse(text)); }
                catch (e) { console.warn("keybinds: cannot read hyprctl binds:", e); return; }
            }
        }
    }
}
