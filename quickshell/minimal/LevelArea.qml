// Mouse and touch for a level: drag sideways, tap or scroll. It only reports `moved(value)`. A drag
// up or down is left to the page around it, so scrolling over a level on the Deck doesn't change it.
import QtQuick

MouseArea {
    id: area

    property real value: 0
    property real step: 0.05
    property bool wheel: true
    property real startX: 0
    property bool dragging: false
    signal moved(real value)

    function move(v) { moved(Math.max(0, Math.min(1, v))) }

    preventStealing: dragging
    onPressed: mouse => { startX = mouse.x; dragging = false }
    onPositionChanged: mouse => {
        if (pressed && Math.abs(mouse.x - startX) > 6) dragging = true
        if (dragging) move(mouse.x / width)
    }
    onReleased: dragging = false
    onCanceled: dragging = false
    onClicked: mouse => move(mouse.x / width)
    onWheel: event => {
        if (area.wheel) move(value + (event.angleDelta.y > 0 ? step : -step))
        else event.accepted = false
    }
}
