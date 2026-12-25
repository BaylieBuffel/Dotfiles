// Start menu: apps and settings to search through, with power buttons at the bottom.
// Apps are ordered by how often they were launched from this menu, and can be
// filtered by category (Tab / Shift+Tab, or tap one).
// Opened from the bar button, SUPER+Space, the Deck's Steam button (scripts/deckbuttons), or `qs -c minimal ipc call menu toggle`.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: menu

    required property var theme   // the ShellRoot, for colours/font
    required property var bar     // the bar window on this screen (part of the focus grab)
    signal closeRequested()

    anchors { top: true; left: true }
    implicitWidth: 440
    implicitHeight: Math.min(720, theme.popupRoom(screen))
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-startmenu"

    // Close when clicking/tapping anywhere outside the menu or the bar
    HyprlandFocusGrab {
        active: menu.visible
        windows: [menu, menu.bar, menu.bar.keyboard]
        onCleared: menu.closeRequested()
    }

    onVisibleChanged: if (visible) {
        search.text = ""
        category = "all"
        list.currentIndex = 0
        search.forceActiveFocus()
    }

    // ---- Usage tracking ----
    // Launch counts per desktop-entry id, kept in ~/.local/state/quickshell/by-shell/<id>/app-usage.json
    FileView {
        id: usageFile
        path: Quickshell.statePath("app-usage.json")
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter() }

        JsonAdapter {
            id: usage
            property var counts: ({})     // id -> number of launches
            property var lastUsed: ({})   // id -> ms timestamp of last launch
        }
    }

    function recordLaunch(app) {
        // reassign copies so JsonAdapter notices the change and saves
        const c = Object.assign({}, usage.counts), l = Object.assign({}, usage.lastUsed)
        c[app.id] = (c[app.id] ?? 0) + 1
        l[app.id] = Date.now()
        usage.counts = c
        usage.lastUsed = l
    }

    // ---- Categories (freedesktop main categories) ----
    readonly property var categoryDefs: [
        { id: "all",         label: "All", cats: [] },
        { id: "games",       label: "Games", cats: ["Game"] },
        { id: "development", label: "Development", cats: ["Development"] },
        { id: "internet",    label: "Internet", cats: ["Network"] },
        { id: "media",       label: "Media", cats: ["AudioVideo", "Audio", "Video"] },
        { id: "graphics",    label: "Graphics", cats: ["Graphics"] },
        { id: "office",      label: "Office", cats: ["Office"] },
        { id: "utilities",   label: "Utilities", cats: ["Utility"] },
        { id: "system",      label: "System", cats: ["System", "Settings"] },
    ]
    property string category: "all"

    readonly property var allApps: DesktopEntries.applications.values.filter(a => !a.noDisplay)

    function inCategory(app, def) {
        return def.cats.length === 0 || (app.categories ?? []).some(c => def.cats.includes(c))
    }

    // Only show chips that have at least one app
    readonly property var categories: categoryDefs.filter(d => allApps.some(a => inCategory(a, d)))

    function cycleCategory(step) {
        const i = categories.findIndex(d => d.id === category)
        category = categories[(i + step + categories.length) % categories.length].id
    }

    onCategoryChanged: {
        list.currentIndex = 0
        const i = categories.findIndex(d => d.id === category)
        if (i >= 0) chips.positionViewAtIndex(i, ListView.Contain)
    }

    readonly property var apps: {
        const q = search.text.trim().toLowerCase()
        const def = categoryDefs.find(d => d.id === category) ?? categoryDefs[0]
        const counts = usage.counts, last = usage.lastUsed
        const hit = a => !q
            || a.name.toLowerCase().includes(q)
            || (a.genericName ?? "").toLowerCase().includes(q)
            || (a.keywords ?? []).some(k => k.toLowerCase().includes(q))
        return allApps.filter(a => inCategory(a, def) && hit(a)).sort((a, b) => {
            // when searching, names that start with the query come first
            if (q) {
                const as = a.name.toLowerCase().startsWith(q), bs = b.name.toLowerCase().startsWith(q)
                if (as !== bs) return as ? -1 : 1
            }
            // then most used, then most recently used, then A–Z
            return (counts[b.id] ?? 0) - (counts[a.id] ?? 0)
                || (last[b.id] ?? 0) - (last[a.id] ?? 0)
                || a.name.localeCompare(b.name)
        })
    }

    // Settings with that name come after the apps
    readonly property var entries: apps.map(app => ({ app }))
        .concat(category === "all" && search.text.trim().length > 1 ? theme.settingsModel.search(search.text).slice(0, 8) : [])

    function open(entry) {
        if (entry?.app) launch(entry.app)
        else if (entry) theme.openSettings(entry.section.id, screen.name)
    }
    function launch(app) {
        recordLaunch(app)
        if (app.runInTerminal)
            Quickshell.execDetached(["kitty", "-e", ...app.command])
        else
            app.execute()
        closeRequested()
    }

    Sheet {
        anchors.fill: parent
        theme: menu.theme
        roundLeft: false

        TextInput {
            id: search
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16; topMargin: 18 }
            color: menu.theme.fg
            selectionColor: menu.theme.accent
            selectedTextColor: menu.theme.bg
            font { family: menu.theme.font; pixelSize: 30; weight: Font.Medium }
            clip: true
            onTextChanged: { list.currentIndex = 0; list.positionViewAtBeginning() }

            Text {
                visible: !search.text
                text: "Search apps and settings"
                color: menu.theme.dim
                font: search.font
            }

            Keys.onEscapePressed: menu.closeRequested()
            Keys.onReturnPressed: menu.open(menu.entries[list.currentIndex])
            Keys.onEnterPressed: menu.open(menu.entries[list.currentIndex])
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onTabPressed: menu.cycleCategory(1)
            Keys.onBacktabPressed: menu.cycleCategory(-1)
        }

        // Categories (swipe sideways on the Deck if they don't all fit)
        ListView {
            id: chips
            anchors { left: parent.left; right: parent.right; top: search.bottom; topMargin: 12; leftMargin: 4; rightMargin: menu.theme.inset }
            height: 44
            orientation: ListView.Horizontal
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: menu.categories

            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool active: menu.category === modelData.id
                width: chipText.implicitWidth + 24
                height: 44
                radius: menu.theme.corner
                color: active ? menu.theme.accent : chipArea.containsMouse ? menu.theme.surface : "transparent"

                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: chip.modelData.label
                    color: chip.active ? menu.theme.bg : menu.theme.fg
                    font { family: menu.theme.font; pixelSize: 16; weight: Font.Medium }
                }
                MouseArea {
                    id: chipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: menu.category = chip.modelData.id
                }
            }
        }

        ListView {
            id: list
            anchors { left: parent.left; right: parent.right; top: chips.bottom; bottom: power.top
                      leftMargin: menu.theme.inset; rightMargin: menu.theme.inset; topMargin: 10; bottomMargin: 8 }
            clip: true
            model: menu.entries
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds   // feels right with touch on the Deck

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property var app: modelData.app ?? null
                readonly property color ink: ListView.isCurrentItem ? menu.theme.bg : menu.theme.fg
                width: ListView.view.width
                height: 52
                radius: menu.theme.corner
                color: ListView.isCurrentItem ? menu.theme.accent : "transparent"

                RowLayout {
                    anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                    spacing: 14

                    IconImage {
                        visible: !!row.app
                        implicitSize: 28
                        source: row.app ? Quickshell.iconPath(row.app.icon, "application-x-executable") : ""
                    }
                    Glyph {
                        visible: !row.app
                        Layout.preferredWidth: 28
                        theme: menu.theme; text: "󰒓"; size: 24; color: row.ink
                    }
                    Text {
                        Layout.maximumWidth: 270
                        text: row.app?.name ?? row.modelData.label
                        color: row.ink
                        elide: Text.ElideRight
                        font { family: menu.theme.font; pixelSize: 17; weight: Font.DemiBold }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: row.app ? row.app.genericName || row.app.comment || "" : row.modelData.label === row.modelData.section.name ? "Settings" : "Setting in " + row.modelData.section.name
                        color: row.ListView.isCurrentItem ? row.ink : menu.theme.dim
                        elide: Text.ElideRight
                        font { family: menu.theme.font; pixelSize: 16 }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    // not onEntered: the list moving under a still mouse shouldn't pick a row
                    onPositionChanged: list.currentIndex = row.index
                    onClicked: menu.open(row.modelData)
                }
            }

            Text {
                x: 16
                visible: list.count === 0
                width: parent.width - 32
                wrapMode: Text.Wrap
                text: "No app or setting has that name. Try a shorter word."
                color: menu.theme.fg
                font { family: menu.theme.font; pixelSize: 16 }
            }
        }

        PowerButtons {
            id: power
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: menu.theme.inset }
            menu: QtObject { readonly property var theme: menu.theme; readonly property Item current: null }
            onDone: menu.closeRequested()
        }
    }
}
