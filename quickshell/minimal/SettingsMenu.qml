// Settings for this computer and for the dotfiles: a list of sections with the rows of one of them
// next to it (SettingsModel.qml says what is in them). Opened with SUPER+comma, from the quick access
// panel, or on one section with `qs -c minimal ipc call settings open sound`.
//   type             search all settings
//   arrows / D-pad   pick a row, left and right change it; left of the rows are the sections
//   Enter / A        switch or open the row        Tab, L1, R1   next, previous section
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: win

    required property var theme
    required property var bar
    signal closeRequested()

    readonly property var model: theme.settingsModel
    readonly property var section: model.byId(theme.settingsSection)
    readonly property bool searching: search.text.trim() !== ""
    readonly property bool full: theme.onDeck
    property bool sectionsPicked: false     // the D-pad is on the sections

    anchors { top: true; bottom: full; left: full; right: full }
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: Math.min(1080, (screen?.width ?? 1080) - 40)
    implicitHeight: Math.min(800, theme.popupRoom(screen))

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-settings"

    HyprlandFocusGrab {
        // Off while typing a password: a tap on Steam's on-screen keyboard counts as an outside click
        active: win.visible && !(view.item?.asking ?? false)
        windows: [win, win.bar, win.bar.keyboard]
        onCleared: win.closeRequested()
    }

    onVisibleChanged: if (visible) { search.text = ""; sectionsPicked = false; view.current = null; keys.forceActiveFocus() }
    Connections { target: win.theme; function onPanelStep(by) { if (win.visible) win.step(by) } }

    function show(id) { search.text = ""; theme.settingsSection = id; view.current = null; keys.forceActiveFocus() }
    function step(by) {
        const all = model.sections, i = all.indexOf(section)
        show(all[Math.max(0, Math.min(all.length - 1, i + by))].id)
        nav.positionViewAtIndex(all.indexOf(section), ListView.Contain)
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            event.accepted = true
            const picked = win.sectionsPicked
            switch (event.key) {
            case Qt.Key_Escape: win.closeRequested(); break
            case Qt.Key_Tab: win.step(1); break
            case Qt.Key_Backtab: win.step(-1); break
            case Qt.Key_Up: picked ? win.step(-1) : view.move(-1); break
            case Qt.Key_Down: picked ? win.step(1) : view.move(1); break
            case Qt.Key_Left:
                if (!picked && !view.current?.adjust(-1) && !view.side(-1)) { win.sectionsPicked = true; view.current = null }
                break
            case Qt.Key_Right:
                if (picked) { win.sectionsPicked = false; view.move(1) }
                else if (!view.current?.adjust(1)) view.side(1)
                break
            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (picked) { win.sectionsPicked = false; view.move(1) }
                else if (!event.isAutoRepeat) view.current?.activate()
                break
            case Qt.Key_Space: if (!event.isAutoRepeat) view.current?.secondary(); break
            default:
                // start searching by just typing
                if (event.text.trim() && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                    search.forceActiveFocus()
                    search.insert(search.length, event.text)
                } else event.accepted = false
            }
        }
    }

    component Label: Text {
        color: win.theme.fg
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font { family: win.theme.font; pixelSize: 17 }
    }

    // ---- Rows ----
    function call(x) { return typeof x === "function" ? x() : x ?? "" }

    Component {
        id: headRow
        Label {
            property var row
            topPadding: 16; bottomPadding: 6; leftPadding: win.theme.inset ? 4 : 0
            text: row.label
            color: win.theme.dim
        }
    }
    Component {
        id: levelRow
        LevelRow {
            property var row
            readonly property real now: row.get()
            menu: view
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
            menu: view
            title: row.label
            detail: win.call(row.detail)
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
            readonly property var pairs: win.call(row.options)
            readonly property var now: row.get()
            menu: view
            title: row.label
            detail: win.call(row.detail)
            options: pairs.map(o => o[0])
            index: pairs.findIndex(o => o[1] === now)
            onChosen: i => row.set(pairs[i][1])
        }
    }
    Component {
        id: actionRow
        SwitchRow {
            property var row
            menu: view
            icon: row.icon ?? ""
            title: row.label
            detail: win.call(row.detail)
            value: row.value()
            more: row.more ?? false
            on: row.marked ?? false
            hoverable: !!row.run
            onClicked: row.run?.()
        }
    }

    Component {
        id: sectionPage
        ColumnLayout {
            readonly property bool asking: custom.item?.asking ?? false
            width: parent?.width ?? 0
            spacing: win.theme.gap
            // A display setting that is being tried out
            RowLayout {
                visible: win.model.secondsLeft > 0
                Layout.fillWidth: true
                spacing: win.theme.gap
                Label {
                    Layout.fillWidth: true
                    text: "Does this look right? It goes back in " + win.model.secondsLeft + " s"
                    font.weight: Font.DemiBold
                }
                MenuRow {
                    menu: view
                    Layout.fillWidth: false
                    implicitWidth: 120
                    onClicked: win.model.dropMonitors()
                    Label { anchors.centerIn: parent; text: "Go back"; font.weight: Font.DemiBold }
                }
                MenuRow {
                    menu: view
                    Layout.fillWidth: false
                    implicitWidth: 120
                    on: true
                    onClicked: win.model.keepMonitors()
                    Label { anchors.centerIn: parent; text: "Keep"; color: parent.ink; font.weight: Font.DemiBold }
                }
            }
            Loader {
                id: custom
                readonly property string page: win.section.page ?? ""
                Layout.fillWidth: true
                visible: page !== ""
                onPageChanged: page ? setSource(page, { menu: view, model: win.model }) : source = ""
                Component.onCompleted: pageChanged()
            }
            Repeater {
                model: win.section.rows
                Loader {
                    id: slot
                    required property var modelData
                    Layout.fillWidth: true
                    visible: win.model.shown(modelData)
                    sourceComponent: ({ head: headRow, level: levelRow, toggle: toggleRow, choice: choiceRow, action: actionRow })[modelData.type]
                    onLoaded: item.row = modelData
                }
            }
            Item { implicitHeight: 14 }
        }
    }
    Component {
        id: results
        ColumnLayout {
            width: parent?.width ?? 0
            spacing: win.theme.gap
            Repeater {
                id: hits
                model: win.model.search(search.text)
                SwitchRow {
                    required property var modelData
                    menu: view
                    title: modelData.label
                    detail: modelData.label === modelData.section.name ? "" : modelData.section.name
                    more: true
                    onClicked: win.show(modelData.section.id)
                }
            }
            Label { visible: hits.count === 0; Layout.fillWidth: true; wrapMode: Text.Wrap; text: "No setting has that name. Try a shorter word." }
        }
    }

    // ---- Layout ----
    Sheet {
        anchors.fill: parent
        theme: win.theme
        roundLeft: !win.full
        roundRight: !win.full

        Rectangle {
            id: searchBox
            anchors { left: parent.left; top: parent.top; leftMargin: win.theme.inset; topMargin: win.theme.inset }
            width: 250; height: 48
            radius: win.theme.corner
            color: win.theme.surface
            Label {
                visible: !search.text
                anchors { left: search.left; verticalCenter: parent.verticalCenter }
                text: "Search settings"
                color: win.theme.dim
            }
            TextInput {
                id: search
                anchors { left: parent.left; right: parent.right; margins: 20; verticalCenter: parent.verticalCenter }
                color: win.theme.fg
                selectionColor: win.theme.accent
                selectedTextColor: win.theme.bg
                font { family: win.theme.font; pixelSize: 17 }
                clip: true
                Keys.onEscapePressed: { text = ""; keys.forceActiveFocus() }
                Keys.onDownPressed: { keys.forceActiveFocus(); view.current = null; view.move(1) }
                Keys.onReturnPressed: { const hit = win.model.search(text)[0]; if (hit) win.show(hit.section.id) }
            }
        }

        ListView {
            id: nav
            anchors { left: searchBox.left; right: searchBox.right; top: searchBox.bottom; bottom: parent.bottom; bottomMargin: win.theme.inset }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.model.sections
            delegate: Column {
                id: entry
                required property var modelData
                readonly property bool current: !win.searching && win.section.id === modelData.id
                width: ListView.view.width
                Label {
                    visible: !!entry.modelData.group
                    text: entry.modelData.group ?? ""
                    topPadding: 14; bottomPadding: 6; leftPadding: 20
                    font.pixelSize: 15
                    color: win.theme.dim
                }
                Rectangle {
                    width: parent.width
                    height: 44
                    radius: win.theme.corner
                    color: entry.current ? win.theme.accent : navArea.containsMouse ? win.theme.surface : "transparent"
                    border { width: entry.current && win.sectionsPicked ? 3 : 0; color: "#ffffff" }
                    Label {
                        anchors { fill: parent; leftMargin: 20; rightMargin: 10 }
                        verticalAlignment: Text.AlignVCenter
                        text: entry.modelData.name
                        color: entry.current ? win.theme.bg : win.theme.fg
                        font.weight: Font.Medium
                    }
                    MouseArea {
                        id: navArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { win.sectionsPicked = false; win.show(entry.modelData.id) }
                    }
                }
            }
        }

        Label {
            id: heading
            anchors { left: searchBox.right; leftMargin: 24; top: parent.top; topMargin: 18; right: close.left }
            text: win.searching ? "Found" : win.section.name
            font { pixelSize: 34; weight: Font.DemiBold }
        }
        Rectangle {
            id: close
            anchors { right: parent.right; rightMargin: 20; verticalCenter: heading.verticalCenter }
            width: 44; height: 44
            radius: win.theme.corner
            color: closeArea.containsMouse ? win.theme.surface2 : "transparent"
            Glyph { anchors.centerIn: parent; theme: win.theme; text: "󰅖"; size: 24 }
            MouseArea { id: closeArea; anchors.fill: parent; hoverEnabled: true; onClicked: win.closeRequested() }
        }

        RowView {
            id: view
            anchors { left: heading.left; right: close.right; top: heading.bottom; topMargin: 14; bottom: parent.bottom }
            theme: win.theme
            shown: win.visible
            wheelAdjusts: false
            onLeave: keys.forceActiveFocus()
            page: win.searching ? results : sectionPage
        }
    }
}
