import QtQuick
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import "../../globals"
import "../../globals/util.js" as Util
import "../controls"

// Tray apps as a row of icons (control center). Left-click = the app's own
// action, right-click = its menu (tray page), middle-click = secondary action.
Flow {
    id: root

    // Shown on the bar instead (CachyUpdate.qml)
    readonly property var pinnedIds: ["cachy-update", "arch-update"]
    readonly property var items: Util.arr(SystemTray.items.values).filter(i =>
        i.status !== Status.Passive && pinnedIds.indexOf((i.id || "").toLowerCase()) < 0)

    width: parent ? parent.width : 0
    spacing: Config.gapTight
    visible: items.length > 0

    Repeater {
        model: root.items

        Rectangle {
            id: icon
            required property var modelData
            width: Config.inputHeight; height: Config.inputHeight
            radius: Config.radiusControl
            color: ma.containsMouse ? Theme.hoverBg : "transparent"
            Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

            IconImage {
                anchors.centerIn: parent
                source: icon.modelData.icon
                implicitSize: Config.iconLg
            }
            Tooltip {
                text: icon.modelData.tooltipTitle || icon.modelData.title || icon.modelData.id || ""
                shown: ma.containsMouse
                side: "above"; align: "start"
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: function(mouse) {
                    let item = icon.modelData;
                    if (mouse.button === Qt.MiddleButton) item.secondaryActivate();
                    else if (mouse.button === Qt.RightButton || item.onlyMenu) ShellBus.call("openTrayItem", item.id);
                    else item.activate();
                }
            }
        }
    }
}
