import QtQuick
import Quickshell
import Quickshell.Io
import "../../globals"
import "../controls"

// Theme picker (SUPER+Shift+T): one card per theme, drawn in its own colors.
// Themes and their order come from themes-index.json, written by theme-switch
// (sorted by each theme's "order" key, the same order SUPER+T cycles in).
ShellOverlay {
    id: root

    onDismissed: ShellBus.call("closeThemes", "")
    // content + top padding + gap + footer + bottom
    panel.width: Config.menuWidthWide
    panel.height: Math.min(grid.implicitHeight + Config.overlayPadding + Config.gapBlock
                           + footer.implicitHeight + Config.panelBottom,
                           height * 0.80)

    property var themes: []            // [{ id, name, variant, colors }]

    // Active marker: set on click for instant feedback, and follows
    // Theme.themeId so SUPER+T cycling while open moves it too.
    property string activeId: Theme.themeId
    Connections {
        target: Theme
        function onThemeIdChanged() { root.activeId = Theme.themeId }
    }

    function apply(id) {
        activeId = id;
        ShellBus.call("switchTheme", id);
    }

    // Keyboard cursor; starts on the active theme
    property int cursor: 0
    onShownChanged: {
        if (!shown) return;
        cursor = Math.max(0, themes.findIndex(t => t.id === activeId));
        keys.forceActiveFocus();
    }
    function move(delta) {
        cursor = Math.max(0, Math.min(themes.length - 1, cursor + delta));
        let row = Math.floor(cursor / grid.columns) * (Config.themeCardHeight + grid.spacing);
        flick.contentY = Math.max(Math.min(flick.contentY, row),
                                  row + Config.themeCardHeight - flick.height);
    }

    FileView {
        path: Config.stateDir + "/themes-index.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.themes = JSON.parse(text()); } catch (e) { root.themes = []; } }
    }

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: ShellBus.call("closeThemes", "")
        Keys.onLeftPressed: root.move(-1)
        Keys.onRightPressed: root.move(1)
        Keys.onUpPressed: root.move(-grid.columns)
        Keys.onDownPressed: root.move(grid.columns)
        Keys.onReturnPressed: if (root.themes[root.cursor]) root.apply(root.themes[root.cursor].id)
        Keys.onEnterPressed: if (root.themes[root.cursor]) root.apply(root.themes[root.cursor].id)
    }

    Flickable {
        id: flick
        SmoothScroll { flickable: flick }
        anchors.top: parent.top; anchors.topMargin: Config.overlayPadding
        anchors.left: parent.left; anchors.right: parent.right
        anchors.leftMargin: Config.overlayPadding; anchors.rightMargin: Config.overlayPadding
        anchors.bottom: footer.top; anchors.bottomMargin: Config.gapBlock
        contentHeight: grid.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Grid {
            id: grid
            width: parent.width
            columns: 2
            spacing: Config.gapBlock
            readonly property real cellW: (width - spacing) / 2

            Repeater {
                model: root.themes

                Rectangle {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property var c: modelData.colors
                    readonly property bool isActive: modelData.id === root.activeId

                    width: grid.cellW
                    height: Config.themeCardHeight
                    radius: Config.radiusCard
                    color: c.bg
                    border.color: isActive ? c.accent : (index === root.cursor ? Theme.fgAlpha(Config.alphaMuted) : "transparent")
                    border.width: isActive ? 2 : 1
                    Behavior on border.color { enabled: !SystemState.themeSwitching; ColorAnim {} }

                    // Accent bar along the top edge: rounded like the card on
                    // top, squared off below.
                    Rectangle {
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                        anchors.margins: 1
                        height: Config.trackHeight
                        radius: Config.radiusCard
                        color: card.c.accent
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width; height: parent.height - 1
                            color: parent.color
                        }
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: Config.menuPadding
                        spacing: Config.gapItem

                        // Name + Active badge
                        Item {
                            width: parent.width; height: Config.controlSm

                            Label {
                                anchors.left: parent.left; anchors.right: badge.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: card.modelData.name
                                color: card.c.fg
                                size: Config.textHeader
                                bold: true
                            }

                            Rectangle {
                                id: badge
                                visible: card.isActive
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: visible ? badgeText.implicitWidth + 2 * Config.gapItem : 0
                                height: Config.controlSm - Config.gapTight
                                radius: height / 2
                                color: card.c.accent

                                Label {
                                    id: badgeText
                                    anchors.centerIn: parent
                                    text: "Active"
                                    color: card.c.bg
                                    size: Config.textBadge
                                    bold: true
                                }
                            }
                        }

                        // Color swatches
                        Row {
                            spacing: Config.gapTight

                            Repeater {
                                model: [card.c.accent, card.c.accent_alt, card.c.red, card.c.green,
                                        card.c.yellow, card.c.blue, card.c.magenta, card.c.cyan, card.c.orange]

                                Rectangle {
                                    required property string modelData
                                    width: Config.swatchSize; height: width; radius: width / 2
                                    color: modelData
                                    border.color: Theme.borderColor
                                    border.width: 1
                                }
                            }
                        }

                        // Surface strip: surface0 | surface1 | surface2, rounded
                        // at the two outer ends only.
                        Row {
                            id: strip
                            width: parent.width; height: Config.gapBlock
                            readonly property var colors: [card.c.surface0, card.c.surface1, card.c.surface2]

                            Repeater {
                                model: 3
                                Rectangle {
                                    required property int index
                                    width: strip.width / 3; height: strip.height
                                    radius: index === 1 ? 0 : Config.radiusSmall
                                    color: strip.colors[index]
                                    // square off the inner end
                                    Rectangle {
                                        visible: parent.index !== 1
                                        x: parent.index === 0 ? parent.width - width : 0
                                        width: Config.radiusSmall; height: parent.height
                                        color: parent.color
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: cardMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.cursor = card.index
                        onClicked: root.apply(card.modelData.id)
                    }
                }
            }
        }
    }

    PanelFooter { id: footer; text: "arrows select  ·  ↵ apply  ·  Super+T cycle  ·  Esc close" }

    ScrollFade { target: flick }
}
