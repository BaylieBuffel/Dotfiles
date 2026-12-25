// A level that is the whole row: it fills up behind its icon, name and value. Drag, tap or scroll;
// left and right with the D-pad. `clicked` (Enter, or a tap on the icon) is for muting.
import QtQuick
import QtQuick.Layouts

MenuRow {
    id: row

    property string icon
    property string title
    property real value: 0
    property string valueText: Math.round(value * 100) + "%"
    property bool muted: false
    property real step: 0.05
    property bool iconTaps: false
    property bool more: false               // has an arrow that opens something
    signal moved(real value)
    signal moreClicked()

    hoverable: false
    color: "transparent"
    function adjust(by) { area.move(value + by * step); return true }
    function secondary() { if (more) moreClicked() }

    Fill {
        id: fill
        anchors { fill: parent; rightMargin: row.more ? 50 : 0 }
        theme: row.theme
        value: row.value
        muted: row.muted
        face: RowLayout {
            readonly property color ink: parent?.ink ?? "white"
            spacing: 12
            Glyph {
                visible: row.icon !== ""
                Layout.leftMargin: 16
                theme: row.theme; text: row.icon; color: parent.ink
            }
            Text {
                Layout.leftMargin: row.icon ? 0 : 16
                Layout.fillWidth: true
                text: row.title
                color: parent.ink
                elide: Text.ElideRight
                font { family: row.theme.font; pixelSize: 16; weight: Font.DemiBold }
            }
            Text {
                Layout.rightMargin: 16
                text: row.valueText
                color: parent.ink
                font { family: row.theme.font; pixelSize: 19; weight: Font.DemiBold; features: ({ tnum: 1 }) }
            }
        }
    }
    LevelArea {
        id: area
        anchors.fill: fill
        value: row.value
        step: row.step
        wheel: row.menu.wheelAdjusts
        onMoved: v => row.moved(v)
    }
    MouseArea {
        width: 48; height: parent.height
        enabled: row.iconTaps
        visible: enabled
        onClicked: row.clicked()
    }
    Rectangle {
        visible: row.more
        anchors { top: parent.top; right: parent.right; bottom: parent.bottom }
        width: 48
        radius: row.radius
        color: moreArea.containsMouse ? row.theme.surface2 : row.theme.surface
        Glyph { anchors.centerIn: parent; theme: row.theme; text: "󰅂"; size: 22 }
        MouseArea {
            id: moreArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: row.moreClicked()
        }
    }
}
