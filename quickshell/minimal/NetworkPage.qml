// Wi-Fi in the settings. Uses Quickshell.Networking (NetworkManager).
//   click a network     connect; asks for the password if there is no saved one or it is refused
//   󰅖 on a network      forget it and its password (needs a second tap)
// Looks for networks as long as it is open.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking

ColumnLayout {
    id: page

    required property var menu
    required property var model
    readonly property var theme: menu.theme
    spacing: theme.gap

    readonly property bool powered: Networking.wifiEnabled
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool asking: askingFor !== ""

    // In range only. Sorted by whole signal bars, so small changes don't move rows under your finger.
    readonly property var networks: (wifi?.networks.values ?? [])
        .filter(n => n.name && (n.connected || n.signalStrength > 0))
        .sort((a, b) => (b.connected - a.connected) || (b.known - a.known)
                        || bars(b) - bars(a) || a.name.localeCompare(b.name))
    function bars(n) { return Math.min(4, Math.ceil(n.signalStrength * 4)) }

    property string askingFor: ""     // network whose password field is open
    property string forgetting: ""    // network whose 󰅖 waits for its second tap
    readonly property var connector: model.connector
    Connections { target: page.connector; function onRefused(name) { if (!page.asking) page.askingFor = name } }

    Timer { id: forgetTimeout; interval: 4000; onTriggered: page.forgetting = "" }

    // Scanning only while open: it costs battery
    Binding {
        target: page.wifi
        when: !!page.wifi
        property: "scannerEnabled"
        value: page.powered
    }
    Component.onDestruction: { if (wifi) wifi.scannerEnabled = false; connector.errors = ({}) }

    function isOpen(n) { return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe }

    function stopAsking() { askingFor = ""; menu.leave() }

    function activate(n) {
        if (n.connected || n.stateChanging) return
        connector.setError(n.name, "")
        if (askingFor === n.name) { stopAsking(); return }
        if (asking) stopAsking()
        if (n.known) n.connect()
        else if (isOpen(n)) { connector.setAdded(n.name, true); n.connect() }
        else if (connector.usesPassword(n)) askingFor = n.name
        else connector.setError(n.name, "This type of network isn't supported here")
    }

    function submit(n, password) {
        if (password.length < 8) { connector.setError(n.name, "Passwords have at least 8 characters"); return }
        connector.setError(n.name, "")
        if (!n.known) connector.setAdded(n.name, true)
        stopAsking()
        n.connectWithPsk(password)
    }

    function forget(n) {
        if (forgetting !== n.name) { forgetting = n.name; forgetTimeout.restart(); return }
        forgetting = ""
        n.forget()
    }

    function statusText(n) {
        if (n.state === ConnectionState.Connecting) return "Connecting…"
        if (n.state === ConnectionState.Disconnecting) return "Disconnecting…"
        if (forgetting === n.name) return "Tap again to forget it"
        if (connector.errors[n.name]) return connector.errors[n.name]
        if (n.connected) return "Connected"
        return n.known ? "Saved" : isOpen(n) ? "Open, no password" : "Secured"
    }

    SwitchRow {
        menu: page.menu
        icon: page.powered ? "󰤨" : "󰤭"
        title: "Wi-Fi"
        detail: page.wifi ? "" : "This computer has no Wi-Fi adapter"
        toggle: !!page.wifi
        checked: page.powered
        onClicked: if (page.wifi) Networking.wifiEnabled = !Networking.wifiEnabled
    }
    Text {
        visible: !!page.wifi
        Layout.topMargin: 16; Layout.bottomMargin: 6
        text: !page.powered ? "Turn Wi-Fi on to see networks" : page.networks.length ? "Networks" : "Looking for networks…"
        color: page.theme.dim
        font { family: page.theme.font; pixelSize: 17 }
    }

    Repeater {
        // ScriptModel keeps the rows (and a half-typed password) when the list changes
        model: ScriptModel { values: page.powered ? page.networks : [] }

        ColumnLayout {
            id: entry
            required property var modelData
            readonly property string name: modelData?.name ?? ""
            readonly property bool asking: name !== "" && page.askingFor === name
            Layout.fillWidth: true
            spacing: 0
            onAskingChanged: { password.text = ""; if (asking) password.forceActiveFocus() }

            RowLayout {
                Layout.fillWidth: true
                spacing: page.theme.gap
                SwitchRow {
                    menu: page.menu
                    icon: ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"][entry.modelData ? page.bars(entry.modelData) : 0]
                    title: entry.name
                    detail: entry.modelData ? page.statusText(entry.modelData) : ""
                    on: entry.modelData?.connected ?? false
                    value: on ? "Disconnect" : ""
                    onClicked: on ? entry.modelData.disconnect() : page.activate(entry.modelData)
                }
                MenuRow {   // forget (saved networks only)
                    menu: page.menu
                    visible: (entry.modelData?.known ?? false) && !entry.modelData.stateChanging
                    Layout.fillWidth: false
                    implicitWidth: 54
                    color: page.forgetting === entry.name ? theme.alarm : hovered ? theme.surface2 : theme.surface
                    onClicked: page.forget(entry.modelData)
                    Glyph { anchors.centerIn: parent; theme: page.theme; text: "󰅖" }
                }
            }

            // Password: Enter or the arrow connects, Esc cancels
            Rectangle {
                visible: entry.asking
                Layout.fillWidth: true
                implicitHeight: 54
                color: page.theme.surface2

                TextInput {
                    id: password
                    anchors { left: parent.left; right: showIcon.left; margins: 16; verticalCenter: parent.verticalCenter }
                    property bool shown: false
                    echoMode: shown ? TextInput.Normal : TextInput.Password
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                    color: page.theme.fg
                    selectionColor: page.theme.accent
                    font { family: page.theme.font; pixelSize: 17 }
                    clip: true
                    Keys.onEscapePressed: page.stopAsking()
                    onAccepted: page.submit(entry.modelData, text)

                    Text {
                        visible: !password.text
                        text: "Password"
                        color: page.theme.dim
                        font: password.font
                    }
                }
                Glyph {
                    id: showIcon
                    anchors { right: goIcon.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    theme: page.theme; text: password.shown ? "󰈉" : "󰈈"
                    MouseArea { anchors { fill: parent; margins: -10 } onClicked: password.shown = !password.shown }
                }
                Glyph {
                    id: goIcon
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    theme: page.theme; text: "󰁔"
                    opacity: password.text.length >= 8 ? 1 : 0.4
                    MouseArea { anchors { fill: parent; margins: -10 } onClicked: page.submit(entry.modelData, password.text) }
                }
            }
        }
    }
}
