import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../globals"

PanelWindow {
    id: root

    WlrLayershell.namespace: "qs-bar"

    // Registered so the menu's focus grab lets bar clicks through (switch
    // pages instead of closing).
    Component.onCompleted: ShellBus.registerBar(root)
    Component.onDestruction: ShellBus.unregisterBar(root)

    anchors {
        top: Config.barTop
        bottom: !Config.barTop
        left: true
        right: true
    }

    margins {
        top: Config.barTop ? Config.barMargin : 0
        bottom: Config.barTop ? 0 : Config.barMargin
        left: Config.barMargin
        right: Config.barMargin
    }

    implicitHeight: Config.barHeight
    color: "transparent"

    // Stay awake / Gaming: block idle dim/lock/suspend while this window is
    // mapped. hypridle keeps running, so lid close still locks + suspends.
    IdleInhibitor {
        window: root
        enabled: Power.stayAwake || Power.gaming
    }

    // LEFT: Media (conditional)
    Media {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Config.gapTight
    }

    // CENTER: Workspaces
    Workspaces {
        anchors.centerIn: parent
    }

    // RIGHT: system, network, volume (desktop), agent, battery, clock (= control center).
    // Tray, updates, muted and stay awake show up only while they apply.
    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        spacing: 0
        rightPadding: Config.gapTight

        Tray {
            anchors.verticalCenter: parent.verticalCenter
        }

        CachyUpdate {
            anchors.verticalCenter: parent.verticalCenter
        }

        // Only while muted; click = unmute. On a desktop, Volume shows it.
        BarButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: Sound.muted && SystemState.isLaptop
            glyph: "󰝟"
            glyphColor: Theme.red
            onClicked: Sound.toggleMute()
        }

        PcInfo {
            anchors.verticalCenter: parent.verticalCenter
        }

        Network {
            anchors.verticalCenter: parent.verticalCenter
        }

        Volume {
            anchors.verticalCenter: parent.verticalCenter
        }

        VoiceAgent {
            anchors.verticalCenter: parent.verticalCenter
        }

        // Stay awake / Gaming indicator (opens the page with its toggle)
        BarButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: Power.stayAwake || Power.gaming
            glyph: Power.gaming ? "󰊴" : "󰅶"
            glyphColor: Theme.accent
            menuPage: SystemState.hasBattery ? "battery" : "all"
        }

        Battery {
            anchors.verticalCenter: parent.verticalCenter
        }

        Clock {
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
