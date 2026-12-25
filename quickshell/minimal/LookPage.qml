// Wallpapers: the one in use and some others, with a row that shows more of them. In the look
// settings and in the quick access panel.
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

GridLayout {
    id: page

    required property var menu
    required property var model
    readonly property var theme: menu.theme
    // chosen when the page opens, so that picking one doesn't move them around
    property var shown: []
    property int count: 3               // how many it starts with
    Component.onCompleted: { theme.reloadWallpapers(); pick() }
    Connections { target: page.theme; function onWallpapersChanged() { page.pick() } }
    function pick() {
        const all = theme.wallpapers, i = Math.max(0, all.indexOf(theme.wallpaper))
        shown = all.slice(i).concat(all.slice(0, i))
    }

    columns: 3
    columnSpacing: theme.gap
    rowSpacing: theme.gap

    Repeater {
        model: page.shown.slice(0, page.count)
        MenuRow {
            id: wall
            required property string modelData
            menu: page.menu
            Layout.preferredWidth: 1
            implicitHeight: (page.width - 2 * page.columnSpacing) / 3 * 10 / 16
            onClicked: page.theme.setWallpaper(modelData)
            ClippingRectangle {
                anchors.fill: parent
                radius: page.theme.corner
                color: "transparent"
                Image {
                    anchors.fill: parent
                    source: page.theme.fileUrl(wall.modelData)
                    sourceSize { width: 480; height: 300 }
                    fillMode: Image.PreserveAspectCrop
                    clip: true
                    asynchronous: true
                }
                Rectangle {
                    visible: page.theme.wallpaper === wall.modelData
                    anchors { left: parent.left; bottom: parent.bottom }
                    width: inUse.implicitWidth + 28; height: 36
                    color: page.theme.accent
                    Text {
                        id: inUse
                        anchors.centerIn: parent
                        text: "In use"
                        color: page.theme.bg
                        font { family: page.theme.font; pixelSize: 16; weight: Font.DemiBold }
                    }
                }
            }
        }
    }
    SwitchRow {
        visible: page.shown.length > page.count
        menu: page.menu
        Layout.columnSpan: 3
        icon: "󰸉"
        title: "More wallpapers"
        value: page.count + " of " + page.shown.length
        onClicked: page.count += 12
    }
    Item { Layout.columnSpan: 3; implicitHeight: 14 }
}
