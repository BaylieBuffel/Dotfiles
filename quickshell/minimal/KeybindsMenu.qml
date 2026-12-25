// Keybinds menu (KeybindsEditor.qml), opened with SUPER+/ or `qs -c minimal ipc call keybinds toggle`.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: menu

    required property var theme
    required property var bar
    signal closeRequested()

    anchors.top: true            // only top anchored: centred horizontally
    implicitWidth: 640
    implicitHeight: Math.min(660, theme.popupRoom(screen))
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-keybinds"

    HyprlandFocusGrab {
        active: menu.visible
        windows: [menu, menu.bar, menu.bar.keyboard]
        onCleared: menu.closeRequested()
    }

    onVisibleChanged: visible ? editor.opened(true) : editor.closed()

    Sheet {
        anchors.fill: parent
        theme: menu.theme

        KeybindsEditor {
            id: editor
            anchors { fill: parent; margins: 14 }
            theme: menu.theme
            onCloseRequested: menu.closeRequested()
        }
    }
}
