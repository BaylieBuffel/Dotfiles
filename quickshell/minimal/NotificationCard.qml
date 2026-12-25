// One notification, drawn the same way in the popups and in the history panel.
//   click        the app's default action (usually "open"), otherwise `clicked()`
//   󰅖            dismiss it (also removes it from the history)
//   buttons      the app's other actions
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets

Rectangle {
    id: card

    required property var theme
    required property var notif           // a Quickshell Notification
    property int bodyLines: 4
    readonly property color ink: critical ? theme.alarmText : theme.fg
    readonly property color softInk: critical ? theme.alarmText : theme.dim
    readonly property bool hovered: hover.hovered
    readonly property bool critical: notif?.urgency === NotificationUrgency.Critical
    readonly property var defaultAction: notif?.actions.find(a => a.identifier === "default") ?? null
    readonly property var buttons: notif?.actions.filter(a => a.identifier !== "default" && a.text) ?? []
    signal clicked()

    implicitHeight: layout.implicitHeight + 28
    radius: theme.corner
    color: critical ? theme.alarm : hovered ? theme.surface2 : theme.surface

    HoverHandler { id: hover }

    // Icon names go through the icon theme, paths and URLs are used as they are
    function iconSource(icon) {
        if (!icon) return ""
        if (icon.startsWith("/")) return theme.fileUrl(icon)
        if (icon.includes("://")) return icon
        return Quickshell.iconPath(icon, true)
    }

    // Basic markup is allowed, but no images: they could be loaded from the internet
    function bodyText(body) {
        return (body ?? "").trim().replace(/<img[^>]*>/gi, "").replace(/\n/g, "<br>")
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            const action = card.defaultAction
            card.clicked()                  // first: invoking usually destroys this card
            if (action) action.invoke()
        }
    }

    RowLayout {
        id: layout
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14; leftMargin: 16; rightMargin: 16 }
        spacing: 12

        // Picture sent with the notification, else the app's icon, else a bell
        Item {
            id: iconBox
            Layout.alignment: Qt.AlignTop
            implicitWidth: 40; implicitHeight: 40

            readonly property string picture: card.iconSource(card.notif?.image)
            readonly property string icon: card.iconSource(card.notif?.appIcon)

            ClippingRectangle {
                anchors.fill: parent
                visible: iconBox.picture !== ""
                radius: card.theme.corner
                color: "transparent"
                Image {
                    anchors.fill: parent
                    source: iconBox.picture
                    sourceSize { width: 160; height: 160 }
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
            IconImage {
                anchors.centerIn: parent
                visible: iconBox.picture === "" && iconBox.icon !== ""
                implicitSize: 32
                source: iconBox.icon
            }
            Text {
                anchors.centerIn: parent
                visible: iconBox.picture === "" && iconBox.icon === ""
                text: "󰂚"
                color: card.ink
                font { family: card.theme.icons; pixelSize: 24 }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: card.notif?.appName || "Notification"
                    textFormat: Text.PlainText
                    color: card.softInk
                    elide: Text.ElideRight
                    font { family: card.theme.font; pixelSize: 14 }
                }
                Text {
                    text: card.theme.notificationTime(card.notif)
                    color: card.softInk
                    font { family: card.theme.font; pixelSize: 14 }
                }
                Text {
                    text: "󰅖"
                    color: closeArea.containsMouse ? card.ink : card.softInk
                    font { family: card.theme.icons; pixelSize: 16 }
                    MouseArea {
                        id: closeArea
                        anchors { fill: parent; margins: -8 }
                        hoverEnabled: true
                        onClicked: card.notif?.dismiss()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: card.notif?.summary ?? ""
                textFormat: Text.PlainText
                color: card.ink
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font { family: card.theme.font; pixelSize: 17; weight: Font.DemiBold }
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: card.bodyText(card.notif?.body)
                textFormat: Text.StyledText
                color: card.ink
                linkColor: card.ink
                wrapMode: Text.Wrap
                maximumLineCount: card.bodyLines
                elide: Text.ElideRight
                font { family: card.theme.font; pixelSize: 15 }
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 4
                visible: card.buttons.length > 0
                spacing: 6

                Repeater {
                    model: card.buttons

                    Rectangle {
                        id: button
                        required property var modelData
                        width: Math.min(label.implicitWidth + 24, parent.width)
                        height: 34
                        radius: card.theme.corner
                        color: buttonArea.containsMouse ? card.theme.accent : card.theme.bg

                        Text {
                            id: label
                            anchors { left: parent.left; right: parent.right; margins: 12; verticalCenter: parent.verticalCenter }
                            text: button.modelData?.text ?? ""
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: buttonArea.containsMouse ? card.theme.bg : card.theme.fg
                            font { family: card.theme.font; pixelSize: 15; weight: Font.DemiBold }
                        }
                        MouseArea {
                            id: buttonArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: button.modelData.invoke()
                        }
                    }
                }
            }
        }
    }
}
