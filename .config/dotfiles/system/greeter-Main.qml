import QtQuick

// SDDM greeter: clock, date, user, password. Same layout and sizes as the lock
// screen (hypr/hyprlock.conf), so login and unlock look alike: change both.
//
// The user name is a line of text, filled in with the last user; click it (or
// Shift+Tab) to type another one. One field, one message line, nothing moves.
Rectangle {
    id: root
    width: Screen.width
    height: Screen.height
    color: config.bg || "#1a1b26"

    readonly property color bg: config.bg || "#1a1b26"
    readonly property color fg: config.fg || "#c0caf5"
    readonly property color accent: config.accent || "#7aa2f7"
    readonly property color red: config.red || "#f7768e"
    readonly property string fontFamily: config.fontFamily || "JetBrainsMono Nerd Font"

    property bool failed: false
    property bool busy: false

    // Same steps as the shell (Config.mix*)
    function mix(t) { return Qt.rgba(bg.r + (fg.r - bg.r) * t, bg.g + (fg.g - bg.g) * t, bg.b + (fg.b - bg.b) * t, 1) }

    component Line: Text {
        anchors.horizontalCenter: parent.horizontalCenter
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: 14
    }

    // =========================================================================
    // Clock + date
    // =========================================================================

    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    Line {
        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -150
        text: Qt.formatTime(root.now, "HH:mm")
        font.pixelSize: 88
        font.weight: Font.Light
    }
    Line {
        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -80
        text: Qt.formatDate(root.now, "dddd, MMMM d")
        color: root.mix(0.75)
    }

    // =========================================================================
    // User + password
    // =========================================================================

    TextInput {
        id: user
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 40
        width: field.width; height: 32
        horizontalAlignment: TextInput.AlignHCenter
        verticalAlignment: TextInput.AlignVCenter
        text: userModel.lastUser
        font.family: root.fontFamily
        font.pixelSize: 14
        color: root.fg
        selectionColor: root.accent
        selectedTextColor: root.bg
        selectByMouse: true
        clip: true
        enabled: !root.busy
        KeyNavigation.tab: password
        Keys.onReturnPressed: password.forceActiveFocus()
        Keys.onEnterPressed: password.forceActiveFocus()

        Line {
            anchors.verticalCenter: parent.verticalCenter
            visible: user.text === ""
            text: "User"
            color: root.mix(0.6)
        }
        // Editing: a line under the name, in place of a second box
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
            width: Math.max(user.contentWidth, 48) + 16; height: 1
            visible: user.activeFocus
            color: root.accent
        }
    }

    Rectangle {
        id: field
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 88
        width: 280; height: 44; radius: 12
        color: root.mix(0.05)
        border.width: 1
        border.color: root.failed ? root.red : password.activeFocus ? root.accent : root.mix(0.15)
        opacity: root.busy ? 0.6 : 1
        Behavior on border.color { ColorAnimation { duration: 120 } }
        Behavior on opacity { NumberAnimation { duration: 120 } }

        TextInput {
            id: password
            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            font.family: root.fontFamily
            font.pixelSize: 14
            font.letterSpacing: text === "" ? 0 : 3
            color: root.fg
            selectionColor: root.accent
            selectedTextColor: root.bg
            echoMode: TextInput.Password
            passwordCharacter: "\u2022"
            clip: true
            readOnly: root.busy
            KeyNavigation.backtab: user
            KeyNavigation.tab: user
            onTextEdited: root.failed = false
            Keys.onReturnPressed: root.login()
            Keys.onEnterPressed: root.login()
            Keys.onEscapePressed: text = ""

            Line {
                anchors.verticalCenter: parent.verticalCenter
                visible: password.text === ""
                text: "Password"
                color: root.mix(0.6)
            }
        }
    }

    // One message at a time; its place is always reserved
    Line {
        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 132
        text: root.failed ? "Wrong user or password" : (keyboard.capsLock ? "Caps Lock is on" : "")
        color: root.failed ? root.red : root.mix(0.75)
        font.pixelSize: 12
    }

    // =========================================================================
    // Login
    // =========================================================================

    // The uwsm session when there is one (what the dotfiles expect), else the
    // last one used. Role: SDDM's SessionModel::FileRole.
    property int sessionIndex: {
        for (var i = 0; i < sessionModel.rowCount(); i++) {
            var file = String(sessionModel.data(sessionModel.index(i, 0), Qt.UserRole + 2) || "");
            if (file.indexOf("uwsm") >= 0) return i;
        }
        return Math.max(0, sessionModel.lastIndex);
    }

    function login() {
        if (busy) return;
        if (user.text === "") { user.forceActiveFocus(); return; }
        if (password.text === "") return;
        busy = true;
        failed = false;
        sddm.login(user.text, password.text, sessionIndex);
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false;
            root.failed = true;
            password.text = "";
            password.forceActiveFocus();
        }
        function onLoginSucceeded() { root.busy = false }
    }

    // The window takes focus a moment after it is created
    Timer {
        interval: 200; running: true
        onTriggered: (user.text !== "" ? password : user).forceActiveFocus()
    }
}
