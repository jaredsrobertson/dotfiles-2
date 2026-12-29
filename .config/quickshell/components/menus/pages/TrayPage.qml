import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import "../../../globals"
import "../../controls"
import ".."

// Tray apps as icons, or the menu of one of them, drawn in this panel (DBusMenu
// through QsMenuOpener). The bar's update icon opens straight to its menu.
Column {
    id: trayRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapItem

    property bool pageActive: false
    property var selectedItem: null       // SystemTrayItem; null = icons
    property var menuStack: []            // submenu chain (QsMenuEntry), innermost last

    readonly property var currentMenu: menuStack.length > 0
        ? menuStack[menuStack.length - 1]
        : (selectedItem && selectedItem.hasMenu ? selectedItem.menu : null)

    // DBusMenu labels arrive with mnemonic markup (<u>x</u>) — plain text here.
    function cleanLabel(s) { return (s || "").replace(/<\/?u>/g, ""); }

    function showItem(item) {
        menuStack = [];
        selectedItem = item;
    }

    // By id (shell.qml openTrayItem).
    function showMenuById(itemId) {
        let want = (itemId || "").toLowerCase();
        let items = SystemTray.items.values;
        for (let i = 0; i < items.length; i++) {
            if ((items[i].id || "").toLowerCase() === want) { showItem(items[i]); return; }
        }
    }

    // Back arrow: up one submenu level, or out to the icons.
    function back() {
        if (menuStack.length > 0) menuStack = menuStack.slice(0, -1);
        else leave();
    }
    function showIcons() {
        menuStack = [];
        selectedItem = null;
    }
    function leave() {
        showIcons();
        closeIfEmpty();
    }
    function closeIfEmpty() {
        if (pageActive && !selectedItem && TrayApps.items.length === 0) ShellBus.call("closeMenu", "");
    }

    Connections {
        target: TrayApps
        function onItemsChanged() { trayRoot.closeIfEmpty() }
    }

    // The selected item's app may quit while its menu is open.
    Connections {
        target: SystemTray.items
        function onValuesChanged() {
            if (!trayRoot.selectedItem) return;
            let items = SystemTray.items.values;
            for (let i = 0; i < items.length; i++)
                if (items[i] === trayRoot.selectedItem) return;
            trayRoot.leave();
        }
    }

    QsMenuOpener { id: opener; menu: trayRoot.currentMenu }

    TrayIcons {
        visible: trayRoot.selectedItem === null
        onMenuRequested: item => trayRoot.showItem(item)
    }

    Column {
        id: menuView
        width: parent.width
        spacing: Config.gapTight
        visible: trayRoot.selectedItem !== null

        ListRow {
            glyph: "󰅁"
            label: {
                if (!trayRoot.selectedItem) return "";
                if (trayRoot.menuStack.length > 0)
                    return trayRoot.cleanLabel(trayRoot.menuStack[trayRoot.menuStack.length - 1].text);
                return trayRoot.selectedItem.title || trayRoot.selectedItem.id || "Menu";
            }
            labelBold: true
            onClicked: trayRoot.back()

            IconImage {
                source: trayRoot.selectedItem ? trayRoot.selectedItem.icon : ""
                implicitSize: Config.iconMd
                visible: source != ""
            }
        }

        Separator { gap: 0 }

        Column {
            width: parent.width

            Repeater {
                model: opener.children.values

                Item {
                    id: entryItem
                    required property var modelData     // QsMenuEntry
                    width: menuView.width
                    height: modelData.isSeparator ? Config.gapItem * 2 + 1 : Config.rowHeight

                    Separator { visible: entryItem.modelData.isSeparator; gap: Config.gapItem }

                    ListRow {
                        visible: !entryItem.modelData.isSeparator
                        readonly property int kind: entryItem.modelData.buttonType
                        readonly property bool on: entryItem.modelData.checkState === Qt.Checked
                        interactive: entryItem.modelData.enabled
                        opacity: entryItem.modelData.enabled ? 1 : Config.alphaDisabled
                        glyph: kind === QsMenuButtonType.RadioButton ? (on ? "󰄯" : "󰄰")
                             : (kind === QsMenuButtonType.CheckBox ? (on ? "󰄬" : " ") : "")
                        glyphColor: Theme.accent
                        label: trayRoot.cleanLabel(entryItem.modelData.text)
                        trailing: entryItem.modelData.hasChildren ? "󰅂" : ""

                        IconImage {
                            source: entryItem.modelData.icon
                            implicitSize: Config.iconSm
                            visible: entryItem.modelData.icon !== ""
                        }

                        onClicked: {
                            let entry = entryItem.modelData;
                            if (!entry.enabled) return;
                            if (entry.hasChildren) {
                                trayRoot.menuStack = trayRoot.menuStack.concat([entry]);
                                return;
                            }
                            entry.triggered();
                            ShellBus.call("closeMenu", "");
                        }
                    }
                }
            }
        }

        Label {
            visible: opener.children.values.length === 0
            text: "No menu entries"
            color: Theme.fgAlpha(Config.alphaMuted)
        }
    }
}
