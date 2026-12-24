import QtQuick
import Quickshell.Io
import "../../../globals"

// Launcher provider: themes, with their colors as dots. Order and colors come
// from themes-index.json, written by theme-switch (the order SUPER+T cycles in).
Item {
    id: root

    property var themes: []            // [{ id, name, colors }]
    // Set on click for instant feedback; follows SUPER+T too
    property string activeId: Theme.themeId
    Connections {
        target: Theme
        function onThemeIdChanged() { root.activeId = Theme.themeId }
    }

    readonly property var items: themes.map(t => ({
        group: "Themes", label: t.name, on: t.id === activeId, meta: t.id === activeId ? "Active" : "",
        dots: [t.colors.bg, t.colors.accent, t.colors.fg], stay: true,
        run: () => { root.activeId = t.id; ShellBus.call("switchTheme", t.id); }
    }))

    function match(query) {
        let q = query.toLowerCase();
        return items.filter(i => i.label.toLowerCase().includes(q));
    }

    FileView {
        path: Config.stateDir + "/themes-index.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.themes = JSON.parse(text()); } catch (e) { root.themes = []; } }
    }
}
