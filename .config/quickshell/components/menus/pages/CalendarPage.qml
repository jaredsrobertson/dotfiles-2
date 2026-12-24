import QtQuick
import Quickshell
import "../../../globals"
import "../../controls"

// Month grid (Monday first). Click the month to jump back to today.
Column {
    id: calRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapItem

    property int viewMonth: SystemState.todayMonth
    property int viewYear: SystemState.todayYear
    property var calendarDays: []

    readonly property var monthNames: ["January","February","March","April","May","June","July","August","September","October","November","December"]

    function buildCalendar() {
        let firstDay = new Date(viewYear, viewMonth - 1, 1);
        let dow = firstDay.getDay();
        let startOffset = (dow === 0) ? 6 : dow - 1;
        let daysInMonth = new Date(viewYear, viewMonth, 0).getDate();
        let cells = [];
        let weeks = Math.ceil((startOffset + daysInMonth) / 7);
        for (let i = 0; i < 7 * weeks; i++) {
            let d = i - startOffset + 1;
            cells.push((d >= 1 && d <= daysInMonth) ? d : 0);
        }
        calendarDays = cells;
    }

    readonly property string monthYearLabel: monthNames[viewMonth - 1] + " " + viewYear

    function prevMonth() { viewMonth--; if (viewMonth < 1) { viewMonth = 12; viewYear--; } buildCalendar(); }
    function nextMonth() { viewMonth++; if (viewMonth > 12) { viewMonth = 1; viewYear++; } buildCalendar(); }
    function resetToToday() { viewMonth = SystemState.todayMonth; viewYear = SystemState.todayYear; buildCalendar(); }

    Component.onCompleted: buildCalendar()

    // Month navigation
    Item {
        width: parent.width; height: Config.rowHeight

        IconButton { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; glyph: "󰅁"; size: Config.iconMd; onClicked: calRoot.prevMonth() }
        Label {
            anchors.centerIn: parent
            text: calRoot.monthYearLabel
            bold: true
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calRoot.resetToToday() }
        }
        IconButton { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; glyph: "󰅂"; size: Config.iconMd; onClicked: calRoot.nextMonth() }
    }

    Grid {
        id: calGrid
        width: parent.width
        columns: 7
        rowSpacing: Config.gapHair
        readonly property real cellW: width / 7

        // Day headers
        Repeater {
            model: ["Mo","Tu","We","Th","Fr","Sa","Su"]
            Label {
                required property string modelData
                width: calGrid.cellW; height: Config.controlSm
                text: modelData
                size: Config.textSmall
                color: Theme.fgAlpha(Config.alphaSecondary)
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            }
        }

        // Day cells
        Repeater {
            model: calRoot.calendarDays.length
            Rectangle {
                required property int index
                readonly property int dayNum: calRoot.calendarDays[index] || 0
                readonly property bool isToday: dayNum === SystemState.todayDate && calRoot.viewMonth === SystemState.todayMonth && calRoot.viewYear === SystemState.todayYear
                width: calGrid.cellW; height: Config.rowHeight
                radius: Config.radiusControl
                color: isToday ? Theme.activeBg : "transparent"
                Label {
                    anchors.centerIn: parent
                    text: parent.dayNum > 0 ? parent.dayNum.toString() : ""
                    bold: parent.isToday
                }
            }
        }
    }
}
