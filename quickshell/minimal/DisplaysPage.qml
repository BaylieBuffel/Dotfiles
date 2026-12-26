// The monitors as they are next to each other: click one to pick which the display settings are about,
// drag it to move it. Without a mouse, the Position row moves it. Only shown when there is more than one.
import QtQuick
import QtQuick.Layouts
import "displays.js" as Displays

ColumnLayout {
    id: page

    required property var menu
    required property var model
    readonly property var theme: menu.theme
    readonly property var places: model.places
    readonly property var area: Displays.bounds(places)

    // While dragging: the monitor where the mouse has it, the others without it, and where it will go
    property var held: null
    property var rest: []
    readonly property var landing: held ? Displays.snap(held, rest, 14 / desk.zoom) : null

    function drop() {
        const all = rest.concat([landing])
        held = null
        model.moveMonitors(all)
    }

    visible: places.length > 1
    spacing: 8

    Item {
        id: desk
        // pixels to units on this page, with room around the monitors to drag one there
        readonly property real zoom: Math.min((page.menu.width - 20) / (page.area.w * 1.3), height / (page.area.h * 1.3),
                                              120 / Math.max(...page.places.map(m => m.h)))
        function across(x) { return (x - page.area.x - page.area.w / 2) * zoom + width / 2 }
        function down(y) { return (y - page.area.y - page.area.h / 2) * zoom + height / 2 }

        Layout.fillWidth: true
        implicitHeight: 300
        z: 1

        Rectangle {     // where it will go
            visible: page.held !== null
            z: 3
            x: desk.across(page.landing?.x ?? 0) + 2
            y: desk.down(page.landing?.y ?? 0) + 2
            width: (page.landing?.w ?? 0) * desk.zoom - 4
            height: (page.landing?.h ?? 0) * desk.zoom - 4
            radius: page.theme.corner
            color: "transparent"
            border { width: 3; color: page.theme.accent }
        }
        Repeater {
            id: tiles
            model: page.places.length       // not the list, which would make new ones during a drag
            MenuRow {
                id: monitor
                required property int index
                readonly property var place: page.places[index] ?? { name: "", x: 0, y: 0, w: 0, h: 0 }
                readonly property bool dragged: page.held?.name === place.name
                readonly property var shown: dragged ? page.held : page.held && page.rest.find(m => m.name === place.name) || place
                menu: page.menu
                x: desk.across(shown.x) + 2
                y: desk.down(shown.y) + 2
                z: dragged ? 2 : 0
                width: place.w * desk.zoom - 4
                height: place.h * desk.zoom - 4
                opacity: dragged ? 0.8 : 1
                on: page.model.monitor?.name === place.name
                onClicked: page.model.picked = place.name
                Behavior on x { enabled: !monitor.dragged; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: !monitor.dragged; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                // Left and right with the D-pad, also when they aren't at the same height
                function adjust(by) {
                    const order = page.places.map((m, i) => ({ m, i })).sort((a, b) => a.m.x - b.m.x || a.m.y - b.m.y)
                    const next = order[order.findIndex(o => o.i === index) + by]
                    if (next) page.menu.pick(tiles.itemAt(next.i))
                    return !!next
                }

                Column {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                    Text {
                        width: parent.width
                        text: monitor.place.name
                        color: monitor.ink
                        elide: Text.ElideRight
                        font { family: page.theme.font; pixelSize: 20; weight: Font.DemiBold }
                    }
                    Text {
                        width: parent.width
                        text: monitor.place.pixels ?? ""
                        color: monitor.softInk
                        elide: Text.ElideRight
                        font { family: page.theme.font; pixelSize: 16 }
                    }
                }
                MouseArea {
                    property point from     // where in the monitor it is held
                    anchors.fill: parent
                    preventStealing: true   // by the page, which scrolls
                    cursorShape: pressed && monitor.dragged ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: mouse => { from = Qt.point(mouse.x, mouse.y); monitor.clicked() }
                    onPositionChanged: mouse => {
                        if (!page.held) {
                            if (Math.hypot(mouse.x - from.x, mouse.y - from.y) < 8) return
                            page.rest = Displays.arrange(page.places.filter(m => m.name !== monitor.place.name))
                        }
                        // its middle stays in the picture
                        const at = mapToItem(desk, mouse.x - from.x, mouse.y - from.y)
                        const x = Math.max(-width / 2, Math.min(desk.width - width / 2, at.x))
                        const y = Math.max(-height / 2, Math.min(desk.height - height / 2, at.y))
                        page.held = Object.assign({}, monitor.place, {
                            x: Math.round(monitor.place.x + (x - desk.across(monitor.place.x)) / desk.zoom),
                            y: Math.round(monitor.place.y + (y - desk.down(monitor.place.y)) / desk.zoom)
                        })
                    }
                    onReleased: if (page.held) page.drop()
                    onCanceled: page.held = null
                }
            }
        }
    }
    Text {
        Layout.fillWidth: true
        Layout.bottomMargin: 12
        horizontalAlignment: Text.AlignHCenter
        text: "Drag a display to move it"
        color: page.theme.dim
        font { family: page.theme.font; pixelSize: 15 }
    }
}
