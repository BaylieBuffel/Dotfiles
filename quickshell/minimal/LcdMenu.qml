// Cooler LCD menu (CoolerPage.qml), opened with `qs -c minimal ipc call lcd toggle`.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: popup

    required property var theme
    required property var bar
    signal closeRequested()

    anchors { top: true; right: true }
    margins.right: theme.inset
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: 464
    implicitHeight: Math.min(view.contentHeight + 12, theme.popupRoom(screen))

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-lcd"

    HyprlandFocusGrab {
        active: popup.visible
        windows: [popup, popup.bar, popup.bar.keyboard]
        onCleared: popup.closeRequested()
    }

    onVisibleChanged: if (visible) { view.current = null; keys.forceActiveFocus() }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: popup.closeRequested()
        Keys.onUpPressed: view.move(-1)
        Keys.onDownPressed: view.move(1)
        Keys.onLeftPressed: if (!view.current?.adjust(-1)) view.side(-1)
        Keys.onRightPressed: if (!view.current?.adjust(1)) view.side(1)
        Keys.onReturnPressed: view.current?.activate()
    }

    Sheet {
        anchors.fill: parent
        theme: popup.theme

        RowView {
            id: view
            anchors { fill: parent; margins: 12; topMargin: 0 }
            theme: popup.theme
            shown: popup.visible
            onLeave: keys.forceActiveFocus()
            page: Component { CoolerPage { menu: view; model: popup.theme.settingsModel; width: parent?.width ?? 0 } }
        }
    }
}
