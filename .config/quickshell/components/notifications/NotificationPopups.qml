import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../../globals"
import "../../globals/util.js" as Util
import "../controls"

// Notification popups, top-right under the bar (Notifs = data + server).
// Up to Notifs.maxPopups cards, newest on top, "+N more" under them.
// Normal: the sender's timeout, else Notifs.timeoutMs (paused while hovered). Critical: stays until
// clicked or closed. Click body = default action (if any) + dismiss;
// buttons = the app's other actions; × = dismiss.
//
// Cards slide in from the right edge and out to it. Each sits in a slot that
// opens and closes, and slots are stacked by a Column: a card's place always
// follows from the real heights above it, so cards cannot overlap, however
// fast they come and go or change size.
//
// `cards` lists what is on screen: the shown popups plus those still sliding
// out. The window is a fixed column (no resize per card); its input mask is the
// card list, so the empty part never blocks clicks.
PanelWindow {
    id: root

    readonly property var shown: Notifs.popups.slice(0, Notifs.maxPopups)
    readonly property int hidden: Math.max(0, Notifs.popups.length - Notifs.maxPopups)
    readonly property int slide: Config.gapBlock * 2

    ListModel { id: cards }                      // { nid, leaving }, newest (highest id) first
    onShownChanged: sync()
    Component.onCompleted: sync()

    function sync() {
        let want = shown.map(n => n.id);
        for (let i = 0; i < cards.count; i++)
            cards.setProperty(i, "leaving", want.indexOf(cards.get(i).nid) < 0);
        for (let id of want) {
            let at = 0;
            while (at < cards.count && cards.get(at).nid > id) at++;
            if (at === cards.count || cards.get(at).nid !== id) cards.insert(at, { nid: id, leaving: false });
        }
    }
    function drop(nid) {
        for (let i = 0; i < cards.count; i++)
            if (cards.get(i).nid === nid) { cards.remove(i); return; }
    }

    visible: cards.count > 0

    anchors { top: true; right: true; bottom: true }
    margins {
        top: Config.barTop ? Config.belowBar : Config.edge
        bottom: Config.barTop ? Config.edge : Config.belowBar
        right: Config.edge
    }
    implicitWidth: Config.notifWidth
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "qs-notif"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region { item: list }

    Column {
        id: list
        width: parent.width

        Repeater {
            model: cards

            Item {
                id: slot
                required property int nid
                required property bool leaving
                property real open: 0            // share of its height the slot takes
                property real vis: 0             // card: 0 = out to the right, 1 = in place

                width: list.width
                height: open * (card.height + Config.gapItem)
                clip: true

                Component.onCompleted: if (!leaving) enter.start()
                onLeavingChanged: {
                    if (leaving) { enter.stop(); exit.start(); }
                    else { exit.stop(); enter.start(); }
                }
                ParallelAnimation {
                    id: enter
                    Anim { target: slot; property: "open"; to: 1; duration: Config.animEnter }
                    Anim { target: slot; property: "vis"; to: 1; duration: Config.animEnter }
                }
                SequentialAnimation {
                    id: exit
                    NumberAnimation { target: slot; property: "vis"; to: 0; duration: Config.animExit
                        easing.type: Easing.BezierSpline; easing.bezierCurve: Config.curveExit }
                    Anim { target: slot; property: "open"; to: 0 }
                    ScriptAction { script: root.drop(slot.nid) }
                }

                Rectangle {
                    id: card
                    readonly property var n: Notifs.popups.find(p => p.id === slot.nid) || null

                    x: (1 - slot.vis) * root.slide
                    opacity: slot.vis
                    width: slot.width

                    // Snapshot of the notification: kept while the card animates out
                    // after the server has dropped the object.
                    property string appName: ""
                    property string summary: ""
                    property string body: ""
                    property string icon: ""
                    property bool critical: false
                    property var actions: []
                    Binding on appName { when: !!card.n; value: card.n ? card.n.appName : ""; restoreMode: Binding.RestoreNone }
                    Binding on summary { when: !!card.n; value: card.n ? card.n.summary : ""; restoreMode: Binding.RestoreNone }
                    Binding on body { when: !!card.n; value: card.n ? card.n.body : ""; restoreMode: Binding.RestoreNone }
                    Binding on critical { when: !!card.n; value: card.n ? card.n.urgency === NotificationUrgency.Critical : false; restoreMode: Binding.RestoreNone }
                    Binding on actions { when: !!card.n; value: card.n ? Util.arr(card.n.actions) : []; restoreMode: Binding.RestoreNone }
                    Binding on icon {
                        when: !!card.n
                        value: !card.n ? "" : (card.n.image !== "" ? card.n.image
                            : (card.n.appIcon !== "" ? Quickshell.iconPath(card.n.appIcon, true) : ""))
                        restoreMode: Binding.RestoreNone
                    }
                    readonly property var defaultAction: actions.find(a => a.identifier === "default") || null
                    readonly property var buttons: actions.filter(a => a.identifier !== "default")

                    height: content.implicitHeight + 2 * Config.gapBlock
                    radius: Config.radiusPanel
                    color: Theme.panelBg
                    border.width: critical ? 2 : 1
                    border.color: critical ? Theme.red : Theme.borderColor

                    Timer {
                        // The sender's own time (notify-send -t, ms) when it gives one
                        interval: card.n && card.n.expireTimeout > 0 ? card.n.expireTimeout : Notifs.timeoutMs
                        running: !!card.n && !card.critical && !hover.containsMouse
                        onTriggered: if (card.n) card.n.expire()
                    }

                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // invoke() dismisses non-resident notifications itself
                        onClicked: {
                            if (!card.n) return;
                            if (card.defaultAction) {
                                card.defaultAction.invoke();
                                if (card.n && card.n.resident) card.n.dismiss();
                            } else {
                                card.n.dismiss();
                            }
                        }
                    }

                    Row {
                        id: content
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Config.gapBlock
                        spacing: Config.gapBlock

                        Image {
                            visible: card.icon !== ""
                            source: card.icon
                            width: Config.notifIcon; height: Config.notifIcon
                            sourceSize: Qt.size(2 * Config.notifIcon, 2 * Config.notifIcon)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }

                        Column {
                            width: content.width - (card.icon !== "" ? Config.notifIcon + content.spacing : 0)
                            spacing: 2

                            Item {
                                width: parent.width; height: appText.implicitHeight
                                Label {
                                    id: appText
                                    anchors.left: parent.left; anchors.right: closeGlyph.left; anchors.rightMargin: Config.gapItem
                                    text: card.appName
                                    size: Config.textBadge
                                    bold: true
                                    color: card.critical ? Theme.red : Theme.accent
                                }
                                Glyph {
                                    id: closeGlyph
                                    anchors.right: parent.right
                                    text: "󰅖"
                                    size: Config.textSmall
                                    color: closeMa.containsMouse ? Theme.fg : Theme.fgAlpha(Config.alphaMuted)
                                    MouseArea {
                                        id: closeMa
                                        anchors.fill: parent; anchors.margins: -Config.gapTight
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: if (card.n) card.n.dismiss()
                                    }
                                }
                            }

                            Label {
                                width: parent.width
                                text: card.summary
                                bold: true
                                wrapMode: Text.Wrap; maximumLineCount: 2
                            }

                            Label {
                                visible: text !== ""
                                width: parent.width
                                text: card.body
                                textFormat: Text.PlainText
                                size: Config.textSmall
                                color: Theme.fgAlpha(Config.alphaMeta)
                                wrapMode: Text.Wrap; maximumLineCount: 4
                            }

                            Flow {
                                visible: card.buttons.length > 0
                                width: parent.width
                                spacing: Config.gapTight
                                topPadding: Config.gapTight

                                Repeater {
                                    model: card.buttons
                                    ActionButton {
                                        required property var modelData
                                        height: Config.controlSm
                                        text: modelData.text
                                        onClicked: modelData.invoke()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Label {
            visible: root.hidden > 0
            anchors.right: parent.right; anchors.rightMargin: Config.rowPadding
            text: "+" + root.hidden + " more"
            size: Config.textSmall
            color: Theme.fgAlpha(Config.alphaMeta)
        }
    }
}
