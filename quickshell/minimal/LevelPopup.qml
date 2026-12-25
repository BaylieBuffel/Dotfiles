// Small popup at the top of the screen, under the bar, with the new volume or brightness. Shown
// for a moment after either changes (shell.qml decides when). It never takes focus and clicks go
// through it.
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

    anchors { top: true }
    margins { top: 0 }
    exclusiveZone: 0                    // stay below the bar
    color: "transparent"
    implicitWidth: theme.onDeck ? 310 : 360   // the Deck: just fits next to the quick access panel
    implicitHeight: 56
    mask: Region {}

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-level"

    // The same look as the levels in the menus (LevelRow)
    Fill {
        anchors.fill: parent
        theme: popup.theme
        color: popup.theme.sheet
        topLeftRadius: 0
        topRightRadius: 0
        value: popup.percent / 100
        muted: popup.muted
        face: Item {
            readonly property color ink: parent?.ink ?? "white"
            Glyph {
                id: icon
                anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                theme: popup.theme
                text: !popup.volume ? popup.theme.brightnessIcon : popup.muted ? "󰝟" : "󰕾"
                color: parent.ink
            }
            Text {
                anchors { left: icon.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: !popup.volume ? "Brightness" : popup.muted ? "Volume (muted)" : "Volume"
                color: parent.ink
                font { family: popup.theme.font; pixelSize: 16; weight: Font.DemiBold }
            }
            Text {
                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                text: popup.percent + "%"
                color: parent.ink
                font { family: popup.theme.font; pixelSize: 19; weight: Font.DemiBold; features: ({ tnum: 1 }) }
            }
        }
    }
}
