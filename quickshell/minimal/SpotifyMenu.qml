// Spotify picker (SpotifyPicker.qml) under the song on the bar.
// Opened with a right click or `qs -c minimal ipc call spotify toggle`.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: popup

    required property var theme
    required property var bar
    required property Item button // the song on the bar (left edge lines up with it)
    signal closeRequested()

    anchors { top: true; left: true }
    margins {
        top: 0
        left: {
            button.x; bar.width
            return Math.max(0, Math.min(bar.width - implicitWidth, button.mapToItem(null, 0, 0).x))
        }
    }
    implicitWidth: 520          // as wide as MediaPanel, which it replaces
    implicitHeight: picker.needLogin ? picker.setupHeight + 24 : Math.min(560, theme.popupRoom(screen))
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-spotify"

    HyprlandFocusGrab {
        active: popup.visible
        windows: [popup, popup.bar, popup.bar.keyboard]
        onCleared: popup.closeRequested()
    }

    onVisibleChanged: if (visible) picker.opened()

    Sheet {
        anchors.fill: parent
        theme: popup.theme

        SpotifyPicker {
            id: picker
            anchors { fill: parent; margins: 12 }
            theme: popup.theme
            onCloseRequested: popup.closeRequested()
        }
    }
}
