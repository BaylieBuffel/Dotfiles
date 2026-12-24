// Small popup at the bottom of the screen with the new volume or brightness, shown for a moment
// after either changes (shell.qml decides when). It never takes focus and clicks go through it.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: popup

    required property var theme
    property string kind: "volume"      // or "brightness"

    readonly property bool volume: kind === "volume"
    readonly property bool muted: volume && theme.volumeMuted
    readonly property int percent: volume ? theme.volume : theme.brightness

    anchors { bottom: true }
    margins { bottom: 48 }
    exclusiveZone: 0                    // stay above the on-screen keyboard
    color: "transparent"
    implicitWidth: 260
    implicitHeight: 44
    mask: Region {}

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-level"

    Rectangle {
        anchors.fill: parent
        radius: 0
        color: popup.theme.bg
        border { width: 2; color: popup.theme.surface2 }

        Text {
            id: icon
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            width: 22
            text: !popup.volume ? popup.theme.brightnessIcon : popup.muted ? "󰝟" : "󰕾"
            color: popup.muted ? popup.theme.red : popup.theme.fg
            font { family: popup.theme.font; pixelSize: 18 }
        }
        // Same look as the bar in LevelSlider, without its handle
        Rectangle {
            anchors { left: icon.right; leftMargin: 8; right: label.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            height: 6; radius: 0
            color: popup.theme.surface
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, popup.percent / 100))
                height: parent.height; radius: 0
                color: popup.muted ? popup.theme.dim : popup.theme.accent
            }
        }
        Text {
            id: label
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            width: 40
            horizontalAlignment: Text.AlignRight
            text: popup.percent + "%"
            color: popup.muted ? popup.theme.dim : popup.theme.fg
            font { family: popup.theme.font; pixelSize: 13 }
        }
    }
}
