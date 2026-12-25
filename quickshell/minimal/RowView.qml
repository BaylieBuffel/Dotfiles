// Scrolling page of MenuRows (`page`), moved through with the D-pad or the arrow keys. Rows can be
// anywhere in the page, also next to each other: the nearest one in that direction is picked.
import QtQuick

Flickable {
    id: view

    required property var theme
    property alias page: loader.sourceComponent
    property alias shown: loader.active
    readonly property alias item: loader.item
    property Item current: null         // the picked row, null until the D-pad or arrows are used
    property bool wheelAdjusts: true    // scrolling over a level changes it

    signal leave()                      // a page is done with a text field of its own

    clip: true
    contentHeight: loader.height
    boundsBehavior: Flickable.StopAtBounds
    onPageChanged: { current = null; contentY = 0 }

    function rows() {
        const found = []
        const visit = item => {
            if (!item.visible) return
            if (item.isRow) { if (item.enabled) found.push(item); return }
            for (const child of item.children) visit(child)
        }
        visit(loader)
        return found.map(row => ({ row, at: row.mapToItem(loader, 0, 0) }))
                    .sort((a, b) => a.at.y - b.at.y || a.at.x - b.at.x)
    }
    function pick(row) {
        current = row
        const y = row.mapToItem(loader, 0, 0).y
        if (y < contentY + 60) contentY = Math.max(0, y - 60)
        else if (y + row.height > contentY + height) contentY = Math.min(contentHeight - height, y + row.height + 8 - height)
    }
    // Up/down. False if there is no row further that way.
    function move(by) {
        const all = rows()
        if (!all.length) return false
        const here = all.find(r => r.row === current)
        if (!here) { pick(all[0].row); return true }
        const next = all.filter(r => by > 0 ? r.at.y >= here.at.y + here.row.height : r.at.y + r.row.height <= here.at.y)
        if (!next.length) return false
        const line = by > 0 ? next[0].at.y : next[next.length - 1].at.y
        const middle = here.at.x + here.row.width / 2
        const off = r => Math.abs(r.at.x + r.row.width / 2 - middle)
        pick(next.filter(r => r.at.y === line).sort((a, b) => off(a) - off(b))[0].row)
        return true
    }
    // Left/right, for rows that don't use it themselves. False if there is none on that side.
    function side(by) {
        const all = rows(), here = all.find(r => r.row === current)
        if (!here) return false
        const line = all.filter(r => r.at.y === here.at.y)
        const next = line[line.indexOf(here) + by]
        if (next) pick(next.row)
        return !!next
    }

    Loader { id: loader; width: view.width }
}
