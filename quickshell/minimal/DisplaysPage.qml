// The monitors next to each other, to pick which one the display settings are about. Only shown
// when there is more than one.
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: page

    required property var menu
    required property var model
    readonly property var theme: menu.theme
    readonly property var monitors: model.monitors.length > 1 ? model.monitors : []
    function wide(m) { return m.transform % 2 ? m.height : m.width }
    function high(m) { return m.transform % 2 ? m.width : m.height }
    // pixels to units on this page: they all fit next to each other, and aren't higher than 150
    readonly property real zoom: Math.min((menu.width - 40) / monitors.reduce((sum, m) => sum + wide(m), 1),
                                          150 / monitors.reduce((most, m) => Math.max(most, high(m)), 1))

    visible: monitors.length > 0
    spacing: 4
    Item { Layout.fillWidth: true }
    Repeater {
        model: page.monitors
        MenuRow {
            id: monitor
            required property var modelData
            menu: page.menu
            Layout.fillWidth: false
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: 16
            implicitWidth: page.wide(modelData) * page.zoom
            implicitHeight: page.high(modelData) * page.zoom
            on: page.model.monitor?.name === modelData.name
            onClicked: page.model.picked = modelData.name
            Column {
                anchors { left: parent.left; bottom: parent.bottom; margins: 14 }
                Text {
                    text: monitor.modelData.name
                    color: monitor.ink
                    font { family: page.theme.font; pixelSize: 20; weight: Font.DemiBold }
                }
                Text {
                    text: page.wide(monitor.modelData) + " × " + page.high(monitor.modelData)
                    color: monitor.softInk
                    font { family: page.theme.font; pixelSize: 16 }
                }
            }
        }
    }
    Item { Layout.fillWidth: true }
}
