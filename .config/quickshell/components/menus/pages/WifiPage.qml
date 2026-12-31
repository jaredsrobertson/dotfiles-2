import QtQuick
import Quickshell
import "../../../globals"
import "../../controls"
import "wifi"

// Network: Wi-Fi / primary link, speed test + DNS when online, Bluetooth.
Column {
    id: wifiRoot
    width: parent ? parent.width : Config.menuWidth - 2 * Config.menuPadding
    spacing: Config.gapTight

    // Set by UnifiedMenu: current page and menu shown. Gates the Wi-Fi scan,
    // DNS lookup and Bluetooth discovery.
    property bool pageActive: false

    WifiSection { active: wifiRoot.pageActive }

    // Connection details — whenever online (eth or wifi)
    Column {
        width: parent.width
        spacing: Config.gapTight
        visible: Net.online

        SpeedTest {}
        // One provider for every network. "Auto" hands DNS back to each network,
        // which some public Wi-Fi login pages need.
        ScriptPicker { label: "DNS"; script: "dns.sh"; active: wifiRoot.pageActive }
    }

    Separator { gap: Config.gapTight }

    BluetoothSection { active: wifiRoot.pageActive }
}
