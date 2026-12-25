// Sleep, log out, restart and shut down. All but Sleep ask for a second tap.
import QtQuick
import QtQuick.Layouts
import Quickshell

RowLayout {
    id: buttons

    required property var menu          // for MenuRow: the RowView they belong to, or anything with `theme` and `current`
    readonly property var theme: menu.theme
    property string confirming: ""      // button waiting for its second tap
    signal done()

    spacing: theme.gap
    onVisibleChanged: confirming = ""
    Timer { id: timeout; interval: 4000; onTriggered: buttons.confirming = "" }

    function press(name, command) {
        if (name !== "Sleep" && confirming !== name) { confirming = name; timeout.restart(); return }
        confirming = ""
        done()
        Quickshell.execDetached(command)
    }

    Repeater {
        model: [
            { name: "Sleep", command: ["systemctl", "suspend"] },
            { name: "Log out", command: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
            { name: "Restart", command: ["systemctl", "reboot"] },
            { name: "Shut down", command: ["systemctl", "poweroff"] },
        ]
        MenuRow {
            id: button
            required property var modelData
            readonly property bool asking: buttons.confirming === modelData.name
            menu: buttons.menu
            Layout.preferredWidth: 1    // equal widths
            color: asking ? theme.alarm : hovered ? theme.surface2 : theme.surface
            onClicked: buttons.press(modelData.name, modelData.command)
            Text {
                anchors.centerIn: parent
                text: button.asking ? "Tap again" : button.modelData.name
                color: button.asking ? button.theme.alarmText : button.theme.fg
                font { family: button.theme.font; pixelSize: 16; weight: Font.DemiBold }
            }
        }
    }
}
