// One section of the settings (SettingsModel.qml), inside a RowView: in the settings menu, and in the
// quick access panel behind the arrows. `section.with` are extra properties for its page.
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: page

    required property var menu          // the RowView it is in
    required property var section
    readonly property var theme: menu.theme
    readonly property var model: theme.settingsModel
    readonly property bool asking: above.item?.asking ?? false     // for a password
    spacing: theme.gap

    component Label: Text {
        color: page.theme.fg
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font { family: page.theme.font; pixelSize: 17 }
    }

    component Custom: Loader {
        property string file
        Layout.fillWidth: true
        visible: file !== ""
        onFileChanged: load()
        function load() {
            if (file) setSource(file, Object.assign({ menu: page.menu, model: page.model }, page.section.with))
            else source = ""
        }
    }

    function call(x) { return typeof x === "function" ? x() : x ?? "" }

    Component {
        id: headRow
        Label {
            property var row
            topPadding: 16; bottomPadding: 6; leftPadding: page.theme.inset ? 4 : 0
            text: row.label
            color: page.theme.dim
        }
    }
    Component {
        id: levelRow
        LevelRow {
            property var row
            readonly property real now: row.get()
            menu: page.menu
            title: row.label
            value: (now - row.from) / (row.to - row.from)
            valueText: row.text(now)
            step: row.step / (row.to - row.from)
            onMoved: v => {
                // in whole steps, without 0.30000000000000004
                const to = Number((row.from + Math.round(v * (row.to - row.from) / row.step) * row.step).toFixed(3))
                if (to !== now) row.set(to)
            }
        }
    }
    Component {
        id: toggleRow
        SwitchRow {
            property var row
            menu: page.menu
            title: row.label
            detail: page.call(row.detail)
            wrap: row.wrap ?? false
            toggle: true
            checked: row.get()
            onClicked: row.set(!checked)
            function adjust(by) { if (checked !== (by > 0)) row.set(by > 0); return by > 0 || checked }
        }
    }
    Component {
        id: choiceRow
        ChoiceRow {
            property var row
            readonly property var pairs: page.call(row.options)
            readonly property var now: row.get()
            menu: page.menu
            title: row.label
            detail: page.call(row.detail)
            options: pairs.map(o => o[0])
            index: pairs.findIndex(o => o[1] === now)
            onChosen: i => row.set(pairs[i][1])
        }
    }
    Component {
        id: listRow
        ColumnLayout {
            id: list
            property var row
            property bool unfolded: false
            readonly property var pairs: page.call(row.options)
            readonly property var now: row.get()
            spacing: page.theme.gap
            SwitchRow {
                id: listHead
                menu: page.menu
                title: list.row.label
                detail: page.call(list.row.detail)
                value: list.pairs.find(o => o[1] === list.now)?.[0] ?? ""
                more: true
                moreIcon: list.unfolded ? "󰅃" : "󰅀"
                onClicked: list.unfolded = !list.unfolded
            }
            Repeater {
                model: list.unfolded ? list.pairs : []
                SwitchRow {
                    required property var modelData
                    menu: page.menu
                    Layout.leftMargin: 24
                    title: modelData[0]
                    on: modelData[1] === list.now
                    onClicked: {
                        const row = list.row, value = modelData[1]
                        if (page.menu.current) page.menu.current = listHead     // this one is gone after folding
                        page.menu.contentY = 0      // where it asks to keep a display setting
                        list.unfolded = false
                        row.set(value)
                    }
                }
            }
        }
    }
    Component {
        id: actionRow
        SwitchRow {
            property var row
            menu: page.menu
            icon: row.icon ?? ""
            title: row.label
            detail: page.call(row.detail)
            value: row.value()
            more: row.more ?? false
            on: row.marked ?? false
            hoverable: !!row.run
            onClicked: row.run?.()
        }
    }

    // A display setting that is being tried out
    RowLayout {
        visible: page.model.secondsLeft > 0
        Layout.fillWidth: true
        spacing: page.theme.gap
        Label {
            Layout.fillWidth: true
            text: "Does this look right? It goes back in " + page.model.secondsLeft + " s"
            font.weight: Font.DemiBold
        }
        MenuRow {
            menu: page.menu
            Layout.fillWidth: false
            implicitWidth: 120
            onClicked: page.model.dropMonitors()
            Label { anchors.centerIn: parent; text: "Go back"; font.weight: Font.DemiBold }
        }
        MenuRow {
            menu: page.menu
            Layout.fillWidth: false
            implicitWidth: 120
            on: true
            onClicked: page.model.keepMonitors()
            Label { anchors.centerIn: parent; text: "Keep"; color: parent.ink; font.weight: Font.DemiBold }
        }
    }
    Custom { id: above; file: page.section.pageLast ? "" : page.section.page ?? "" }
    Repeater {
        model: page.section.rows
        Loader {
            id: slot
            required property var modelData
            Layout.fillWidth: true
            visible: page.model.shown(modelData)
            sourceComponent: ({ head: headRow, level: levelRow, toggle: toggleRow, choice: choiceRow, list: listRow, action: actionRow })[modelData.type]
            onLoaded: item.row = modelData
        }
    }
    Custom { file: page.section.pageLast ? page.section.page ?? "" : "" }
    Item { implicitHeight: 14 }
}
