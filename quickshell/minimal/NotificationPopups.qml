// Notification popups, top right under the bar. They never take keyboard focus.
// A popup hides after a few seconds (paused while hovered) and stays in the history
// (the first tab of QuickPanel.qml); urgent ones stay until they are clicked or dismissed.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland

PanelWindow {
    id: popup

    required property var theme
    property var toasts: []       // Notifications to show, newest first

    anchors { top: true; right: true }
    margins { top: 0; right: theme.inset }
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: 400
    implicitHeight: Math.max(1, column.implicitHeight)

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-notifications"

    Column {
        id: column
        width: parent.width
        spacing: popup.theme.gap

        Repeater {
            // ScriptModel keeps the existing cards (and their timers) when the list changes
            model: ScriptModel { values: popup.toasts }

            NotificationCard {
                id: toast
                required property var modelData
                width: column.width
                theme: popup.theme
                notif: modelData
                radius: popup.theme.corner
                // on the wallpaper, not in a menu: no lighter than the menus themselves
                color: critical ? popup.theme.alarm : hovered ? popup.theme.surface : popup.theme.sheet
                onClicked: popup.theme.hideToast(modelData)

                Timer {
                    id: timer
                    // expireTimeout is in ms: -1 = up to us, 0 = never
                    readonly property real wanted: toast.modelData?.expireTimeout ?? -1
                    interval: wanted > 0 ? Math.max(2000, Math.min(wanted, 30000)) : 6000
                    running: popup.visible && !toast.hovered && !toast.critical && wanted !== 0
                    onTriggered: popup.theme.hideToast(toast.modelData)
                }

                // The app changed the notification: give the new text its full time
                Connections {
                    target: toast.modelData
                    function onSummaryChanged() { if (timer.running) timer.restart() }
                    function onBodyChanged() { if (timer.running) timer.restart() }
                }
            }
        }
    }
}
