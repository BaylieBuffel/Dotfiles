// A field that fills up from the left with the accent colour as `value` goes from 0 to 1. Its
// content (`face`) is drawn twice, in the text colour and on the filled part in the dark one.
import QtQuick

Rectangle {
    id: fill

    required property var theme
    property real value: 0
    property bool muted: false
    property color fillColor: muted ? theme.dim : theme.accent
    property Component face: null       // gets the colour as `ink` through its Loader (parent.ink)
    readonly property real shown: Math.max(0, Math.min(1, value))

    color: theme.surface
    radius: theme.corner

    Loader {
        readonly property color ink: fill.theme.fg
        anchors.fill: parent
        sourceComponent: fill.face
    }
    Item {
        width: Math.round(parent.width * fill.shown)
        height: parent.height
        clip: true
        Rectangle {
            width: fill.width; height: fill.height
            radius: fill.radius
            topLeftRadius: fill.topLeftRadius
            topRightRadius: fill.topRightRadius
            color: fill.fillColor
        }
        Loader {
            readonly property color ink: fill.theme.bg
            width: fill.width; height: fill.height
            sourceComponent: fill.face
        }
    }
}
