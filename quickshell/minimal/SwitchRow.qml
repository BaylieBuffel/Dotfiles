// Icon, title and detail with On/Off, a value and/or an arrow. With an arrow only, the row opens
// something; with a switch too, the arrow is a tap target of its own.
import QtQuick
import QtQuick.Layouts

MenuRow {
    id: row

    property string icon
    property string title
    property string detail
    property string value
    property color titleColor: theme.fg
    property bool wrap: false           // show all of the detail
    property bool toggle: false
    property bool checked: false
    property bool more: false
    property string moreIcon: "󰅂"
    signal moreClicked()

    implicitHeight: Math.max(theme.rowHeight, wrap ? texts.implicitHeight + 18 : 0)

    RowLayout {
        anchors { fill: parent; leftMargin: 16 }
        spacing: 12

        Glyph { visible: row.icon !== ""; theme: row.theme; text: row.icon; color: row.ink }
        ColumnLayout {
            id: texts
            Layout.fillWidth: true
            spacing: 0
            Text {
                Layout.fillWidth: true
                text: row.title
                textFormat: Text.PlainText
                color: row.on ? row.ink : row.titleColor
                elide: Text.ElideRight
                font { family: row.theme.font; pixelSize: 16; weight: Font.DemiBold }
            }
            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: row.detail
                textFormat: Text.PlainText
                color: row.softInk
                elide: Text.ElideRight
                wrapMode: row.wrap ? Text.Wrap : Text.NoWrap
                font { family: row.theme.font; pixelSize: 14 }
            }
        }
        Text {
            visible: row.value !== ""
            Layout.maximumWidth: row.width / 2
            Layout.rightMargin: row.more || row.toggle ? 0 : 16
            text: row.value
            textFormat: Text.PlainText
            color: row.ink
            elide: Text.ElideRight
            font { family: row.theme.font; pixelSize: 16; weight: Font.DemiBold }
        }
        Item {
            visible: row.more
            implicitWidth: 44
            Layout.fillHeight: true
            Glyph { anchors.centerIn: parent; theme: row.theme; text: row.moreIcon; size: 22; color: row.ink }
            MouseArea {
                anchors.fill: parent
                enabled: row.toggle
                onClicked: row.moreClicked()
            }
        }
        Rectangle {
            visible: row.toggle
            implicitWidth: 80
            Layout.fillHeight: true
            Layout.leftMargin: -10
            topRightRadius: row.radius
            bottomRightRadius: row.radius
            color: row.checked ? row.theme.accent : "transparent"
            Rectangle { width: 2; height: parent.height; color: row.theme.sheet }
            Text {
                anchors.centerIn: parent
                text: row.checked ? "On" : "Off"
                color: row.checked ? row.theme.bg : row.theme.fg
                font { family: row.theme.font; pixelSize: 16; weight: Font.DemiBold }
            }
        }
    }
}
