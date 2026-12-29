import QtQuick
import Quickshell.Widgets
import "../../globals"
import "../controls"

// Tray apps as icons (tray page). Left-click = the app's own action,
// right-click = its menu, middle-click = secondary action.
Flow {
    id: root

    signal menuRequested(var item)

    width: parent ? parent.width : 0
    spacing: Config.gapTight

    Repeater {
        model: TrayApps.items

        Rectangle {
            id: icon
            required property var modelData
            z: ma.containsMouse ? 1 : 0      // tooltip above the other icons
            width: Config.inputHeight; height: Config.inputHeight
            radius: Config.radiusControl
            color: ma.containsMouse ? Theme.hoverBg : "transparent"
            Behavior on color { enabled: !SystemState.themeSwitching; ColorAnim {} }

            IconImage {
                anchors.centerIn: parent
                source: icon.modelData.icon
                implicitSize: Config.iconLg
                visible: icon.modelData.icon !== ""
            }
            Glyph {
                anchors.centerIn: parent
                visible: icon.modelData.icon === ""
                text: "󰀻"
                size: Config.iconLg
            }
            Tooltip {
                text: icon.modelData.tooltipTitle || icon.modelData.title || icon.modelData.id || ""
                shown: ma.containsMouse
                side: icon.x < root.width / 2 ? "right" : "left"    // the page clips above and below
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
                    else if (mouse.button === Qt.RightButton || item.onlyMenu) root.menuRequested(item);
                    else item.activate();
                }
            }
        }
    }
}
