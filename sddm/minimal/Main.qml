// SDDM login screen: the desktop's wallpaper and bar, with a login menu hanging from the bar.
// SDDM makes one of these per screen; only the primary one gets the menu. It runs as the user
// `sddm`, without Quickshell, so nothing from quickshell/minimal can be used here.
// From SDDM: sddm, userModel, sessionModel, keyboard, primaryScreen and config (theme.conf).
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

Item {
    id: root

    width: 1920
    height: 1080

    // ---- Look: the same names as in quickshell/minimal/shell.qml ----
    readonly property color bg: config.sheet || "#1e1e2e"           // also the text on the accent colour
    readonly property color fg: config.text || "#cdd6f4"
    readonly property color dim: config.soft || "#a6adc8"
    readonly property color accent: config.accent || "#89b4fa"
    readonly property color alarm: config.alarm || "#7d2a3e"
    readonly property color alarmText: config.alarmText || "#ffd9e0"
    readonly property int menuTransparency: Number(config.menuTransparency) || 0
    readonly property int barTransparency: Number(config.barTransparency) || 0
    readonly property color sheet: seeThrough(bg, menuTransparency)
    readonly property color surface: seeThrough(config.row || "#313244", menuTransparency * 0.6)
    readonly property color surface2: seeThrough(config.rowHover || "#45475a", menuTransparency * 0.6)
    readonly property color barSheet: seeThrough(bg, barTransparency)
    readonly property int radius: Number(config.radius) || 0
    readonly property int corner: Math.min(radius, 12)
    readonly property int inset: radius > 0 ? 8 : 0
    readonly property int gap: radius > 0 ? 4 : 2
    readonly property int barHeight: 32
    readonly property int rowHeight: 54
    readonly property string font: "IBM Plex Sans Condensed"
    readonly property string icons: "JetBrainsMono Nerd Font"
    readonly property bool blurred: String(config.blur) === "true" && (barTransparency > 0 || menuTransparency > 0)
                                    && wallpaper.status === Image.Ready
    function seeThrough(c, percent) { return Qt.alpha(c, 1 - percent / 100) }

    // ---- Logging in ----
    property int user: Math.max(0, userModel.lastIndex)
    property int session: Math.max(0, sessionModel.lastIndex)
    readonly property bool listed: users.count > 0      // else the name has to be typed
    readonly property var person: users.count > user ? users.objectAt(user) : null
    property bool busy: false
    property string message: ""         // from PAM, or why it failed; shown in the password's row
    property bool failed: false
    property string confirming: ""      // power button waiting for its second press

    // The models' data as objects, as they can't be indexed from QML
    Instantiator {
        id: users
        model: userModel
        QtObject {
            required property string name
            required property string realName
        }
    }
    Instantiator {
        id: sessions
        model: sessionModel
        QtObject { required property string name }
    }

    function login() {
        const name = listed ? person?.name : nameField.text
        if (busy || !name) return
        busy = true
        failed = false
        message = ""
        sddm.login(name, password.text, session)
    }
    function step(count, index, by) { return (index + by + count) % count }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.failed = true
            root.message = "Wrong password, try again"
            password.clear()
            password.forceActiveFocus()
        }
        function onInformationMessage(message) { root.message = message }
    }

    Timer { id: confirmTimeout; interval: 4000; onTriggered: root.confirming = "" }

    // ---- Background ----
    Rectangle { anchors.fill: parent; color: root.bg }
    Image {
        id: wallpaper
        anchors.fill: parent
        source: config.wallpaper ? "file://" + config.wallpaper : ""
        sourceSize { width: root.width; height: root.height }
        fillMode: Image.PreserveAspectCrop
    }

    // Blur behind the bar and the menu, which Hyprland does on the desktop
    Item {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: root.blurred
        Rectangle { width: parent.width; height: root.barHeight; visible: root.barTransparency > 0 }
        Rectangle {
            visible: menu.visible && root.menuTransparency > 0
            x: menu.x; y: menu.y; width: menu.width; height: menu.height
            bottomLeftRadius: root.radius
            bottomRightRadius: root.radius
        }
    }
    MultiEffect {
        anchors.fill: parent
        visible: root.blurred
        source: wallpaper
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        blurMax: 32
        maskEnabled: true
        maskSource: mask
    }

    // A click beside the menu goes back to typing the password
    MouseArea { anchors.fill: parent; onClicked: password.forceActiveFocus() }

    component Label: Text {
        color: root.fg
        textFormat: Text.PlainText
        font { family: root.font; pixelSize: 16; weight: Font.Medium }
    }
    component Glyph: Text {
        property int size: 20
        width: size + 2
        horizontalAlignment: Text.AlignHCenter
        color: root.fg
        font { family: root.icons; pixelSize: size }
    }

    // A row of the menu, with a frame around it while Tab has picked it (MenuRow.qml)
    component MenuRow: Rectangle {
        id: row
        property bool framed: activeFocus
        readonly property bool hovered: area.containsMouse
        signal clicked()
        signal adjusted(int by)
        activeFocusOnTab: true
        Layout.fillWidth: true
        implicitHeight: root.rowHeight
        radius: root.corner
        color: hovered ? root.surface2 : root.surface
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        Keys.onSpacePressed: clicked()
        Keys.onLeftPressed: adjusted(-1)
        Keys.onRightPressed: adjusted(1)
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: row.clicked() }
        Rectangle {
            visible: row.framed
            anchors.fill: parent
            z: 10
            color: "transparent"
            radius: row.radius
            border { width: 3; color: "#ffffff" }
            Rectangle {
                anchors { fill: parent; margins: 3 }
                color: "transparent"
                radius: Math.max(0, row.radius - 3)
                border { width: 3; color: root.bg }
            }
        }
    }

    // One of several: left/right, or a click for the next one
    component Choice: MenuRow {
        id: choice
        property string title
        property string value
        onClicked: adjusted(1)
        Label { anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter } text: choice.title }
        Label {
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            text: "‹  " + choice.value + "  ›"
            color: root.dim
        }
    }

    // ---- Bar ----
    Rectangle {
        width: parent.width
        height: root.barHeight
        color: root.barSheet

        Label {
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            text: sddm.hostName ?? ""
            font.pixelSize: 15
        }
        Row {
            anchors.centerIn: parent
            spacing: 12
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.now, "dddd d MMMM")
                color: root.barTransparency > 30 ? root.fg : root.dim
                font.pixelSize: 15
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.now, String(config.clock12) === "true" ? "h:mm AP" : "HH:mm")
                font { pixelSize: 19; weight: Font.DemiBold; features: ({ tnum: 1 }) }
            }
        }
    }
    Timer {
        id: clock
        property date now: new Date()
        interval: 1000; repeat: true; running: true
        onTriggered: now = new Date()
    }

    // ---- Login menu ----
    Rectangle {
        id: menu
        visible: primaryScreen
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.barHeight
        width: 440
        height: rows.height + rows.anchors.topMargin + root.inset
        color: root.sheet
        bottomLeftRadius: root.radius
        bottomRightRadius: root.radius

        ColumnLayout {
            id: rows
            anchors { left: parent.left; right: parent.right; top: parent.top
                      leftMargin: root.inset; rightMargin: root.inset; topMargin: 18 }
            spacing: root.gap

            Label {
                visible: root.listed
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.bottomMargin: 14
                text: root.person ? root.person.realName || root.person.name : ""
                elide: Text.ElideRight
                font.pixelSize: 30
            }
            // No users to pick from (SDDM hides them all): type the name
            TextInput {
                id: nameField
                visible: !root.listed
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.bottomMargin: 14
                activeFocusOnTab: true
                clip: true
                color: root.fg
                selectionColor: root.accent
                selectedTextColor: root.bg
                font { family: root.font; pixelSize: 30; weight: Font.Medium }
                onAccepted: password.forceActiveFocus()
                Label { visible: !nameField.text; text: "User name"; color: root.dim; font: nameField.font }
            }

            Choice {
                visible: users.count > 1
                title: "User"
                value: root.person?.name ?? ""
                onAdjusted: by => {
                    root.user = root.step(users.count, root.user, by)
                    root.failed = false
                    root.message = ""
                    password.clear()
                }
            }

            RowLayout {
                spacing: root.gap
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: root.rowHeight
                    radius: root.corner
                    color: root.failed ? root.alarm : root.surface

                    TextInput {
                        id: password
                        anchors { left: parent.left; right: caps.visible ? caps.left : parent.right
                                  leftMargin: 16; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        focus: true
                        activeFocusOnTab: true
                        clip: true
                        readOnly: root.busy
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        color: root.fg
                        selectionColor: root.accent
                        selectedTextColor: root.bg
                        font { family: root.font; pixelSize: 20; weight: Font.Medium; letterSpacing: text ? 3 : 0 }
                        onTextEdited: { root.failed = false; root.message = "" }
                        onAccepted: root.login()
                        Keys.onEscapePressed: clear()

                        Label {
                            visible: !password.text
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            elide: Text.ElideRight
                            text: root.message || (root.busy ? "Logging in" : "Password")
                            color: root.failed ? root.alarmText : root.dim
                            font.pixelSize: 20
                        }
                    }
                    Glyph {
                        id: caps
                        visible: keyboard.capsLock
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        text: "󰪛"
                        color: root.failed ? root.alarmText : root.fg
                    }
                }
                MenuRow {
                    Layout.fillWidth: false
                    implicitWidth: 104
                    onClicked: root.login()
                    Label { anchors.centerIn: parent; text: root.busy ? "Wait" : "Log in"; font.weight: Font.DemiBold }
                }
            }

            Choice {
                visible: sessions.count > 1
                title: "Session"
                value: sessions.count > root.session ? sessions.objectAt(root.session).name : ""
                onAdjusted: by => root.session = root.step(sessions.count, root.session, by)
            }

            // As in PowerButtons.qml: all but Sleep ask for a second press
            RowLayout {
                visible: sddm.canSuspend || sddm.canReboot || sddm.canPowerOff
                Layout.topMargin: 14
                spacing: root.gap
                Repeater {
                    model: [
                        { name: "Sleep", can: sddm.canSuspend, run: () => sddm.suspend() },
                        { name: "Restart", can: sddm.canReboot, run: () => sddm.reboot() },
                        { name: "Shut down", can: sddm.canPowerOff, run: () => sddm.powerOff() },
                    ]
                    MenuRow {
                        id: button
                        required property var modelData
                        readonly property bool asking: root.confirming === modelData.name
                        visible: modelData.can
                        Layout.preferredWidth: 1    // equal widths
                        color: asking ? root.alarm : hovered ? root.surface2 : root.surface
                        onClicked: {
                            if (modelData.name !== "Sleep" && !asking) {
                                root.confirming = modelData.name
                                confirmTimeout.restart()
                                return
                            }
                            root.confirming = ""
                            modelData.run()
                        }
                        Label {
                            anchors.centerIn: parent
                            text: button.asking ? "Press again" : button.modelData.name
                            color: button.asking ? root.alarmText : root.fg
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: (listed ? password : nameField).forceActiveFocus()
}
