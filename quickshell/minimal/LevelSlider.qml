// Slider from 0 to 1 without a label: drag, tap or scroll. It only reports `moved(value)`; the
// owner sets `value`. LevelRow is the one with an icon, a name and the value in it.
import QtQuick

Item {
    id: slider

    required property var theme
    property real value: 0
    property bool muted: false
    property real step: 0.05
    signal moved(real value)

    implicitHeight: 24

    Fill {
        anchors.fill: parent
        theme: slider.theme
        value: slider.value
        muted: slider.muted
    }
    LevelArea {
        anchors.fill: parent
        value: slider.value
        step: slider.step
        onMoved: v => slider.moved(v)
    }
}
