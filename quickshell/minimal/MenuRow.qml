// Something the D-pad and the arrow keys can pick in a RowView: a filled field with a frame around
// it while it is picked. adjust() is left/right and says whether it did something.
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: base

    required property var menu          // the RowView it is in
    readonly property var theme: menu.theme
    readonly property bool isRow: true
    readonly property bool picked: menu.current === base
    property bool on: false             // filled with the accent colour
    property bool hoverable: true
    readonly property bool hovered: hoverable && area.containsMouse
    readonly property color ink: on ? theme.bg : theme.fg
    readonly property color softInk: on ? theme.bg : theme.dim
    signal clicked()
    signal dismissed()
    function activate() { clicked() }
    function secondary() { dismissed() }
    function adjust(by) { return false }

    Layout.fillWidth: true
    implicitHeight: theme.rowHeight
    radius: theme.corner
    color: on ? theme.accent : hovered ? theme.surface2 : theme.surface

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: base.clicked()
    }
    // Around the picked row. The dark line inside keeps it visible on a filled row.
    Rectangle {
        visible: base.picked
        anchors.fill: parent
        z: 10
        color: "transparent"
        radius: base.radius
        border { width: 3; color: "#ffffff" }
        Rectangle {
            anchors { fill: parent; margins: 3 }
            color: "transparent"
            radius: Math.max(0, base.radius - 3)
            border { width: 3; color: base.theme.bg }
        }
    }
}
