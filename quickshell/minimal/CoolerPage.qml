// The cooler's LCD (ASUS TUF LC III 360): what it shows, colours and picture settings, with a live
// preview. In the settings (Lights and cooler), the quick access panel and a menu of its own (LcdMenu).
// State and changes go through `theme.lcd`, `lcdSet()` and `lcdRun()` in shell.qml, which run
// scripts/tuflcd. A running LCD picks up changes by itself.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: page

    required property var menu
    required property var model
    property bool heading: true
    readonly property var theme: menu.theme
    spacing: theme.gap

    readonly property var lcd: theme.lcd
    readonly property var cfg: lcd.config ?? ({})
    readonly property var design: cfg.design ?? ({})
    readonly property var display: cfg.display ?? ({})
    readonly property var monitor: cfg.monitor ?? ({})

    readonly property bool media: ["image", "gif", "video"].includes(cfg.mode)
    readonly property string face: media ? "media" : cfg.mode === "monitor" ? design.layout ?? "dashboard" : ""
    readonly property var faces: ["dashboard", "gauges", "clock", "music", "media"]
    readonly property var fits: ["cover", "contain", "stretch"]
    property string open: ""           // "colours", "more" or "" (folded)
    property string colorKey: "accent"

    readonly property var colorNames: ({
        bg: "Background", accent: "Accent", clock_color: "Clock", seconds_color: "Seconds", date_color: "Date",
        text: "Text", bar: "Bars", bar_track: "Bar track", card_bg: "Cards", card_label: "Card labels",
        divider: "Divider", muted: "No reading", green_color: "Cool", orange_color: "Warm", red_color: "Hot"
    })

    function set(key, value) { theme.lcdSet({ [key]: value }) }
    function setFace(name) {
        if (name === "media") model.setLcdFile(cfg.file ?? "")
        else theme.lcdSet({ mode: "monitor", "design.layout": name })
    }

    // ---- Preview ----
    property int previewCount: 0
    property bool previewAgain: false
    function drawPreview() {
        if (previewer.running) previewAgain = true
        else previewer.running = true
    }
    Component.onCompleted: drawPreview()
    Process {
        id: previewer
        command: [page.theme.home + "/.local/bin/tuflcd", "preview"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim()) {
                page.previewCount++
                preview.source = page.theme.fileUrl(text.trim()) + "?" + page.previewCount
            }
        }
        onExited: if (page.previewAgain) { page.previewAgain = false; running = true }
    }
    Connections { target: page.theme; function onLcdStampChanged() { page.drawPreview() } }
    Timer {     // clock, temperatures and song
        interval: 1000; repeat: true
        running: page.cfg.mode === "monitor"
        onTriggered: if (!previewer.running) page.drawPreview()
    }

    // ---- Building blocks ----
    component Label: Text {
        color: page.theme.fg
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font { family: page.theme.font; pixelSize: 16 }
    }
    component Toggle: SwitchRow { menu: page.menu; toggle: true }

    // A number in steps
    component Num: LevelRow {
        property real now
        property real from: 0
        property real to: 100
        property real by: 1
        property string unit
        signal picked(real number)
        menu: page.menu
        value: (now - from) / (to - from)
        step: by / (to - from)
        valueText: Number(now.toFixed(2)) + unit
        onMoved: v => {
            const number = Number(Math.min(to, from + Math.round(v * (to - from) / by) * by).toFixed(2))
            if (number !== now) picked(number)
        }
    }

    // Text setting: saved with Enter or when leaving the field, Escape puts the old text back
    component Field: MenuRow {
        id: field
        property string title
        property string value
        property string hint
        signal accepted(string text)
        function reset() { input.text = value }
        function submit() { if (input.text !== value) accepted(input.text) }
        menu: page.menu
        onClicked: input.forceActiveFocus()
        onValueChanged: if (!input.activeFocus) reset()
        Component.onCompleted: reset()
        border { width: input.activeFocus ? 2 : 0; color: theme.accent }
        RowLayout {
            anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
            spacing: 14
            Label { visible: text !== ""; text: field.title; font.weight: Font.DemiBold }
            TextInput {
                id: input
                Layout.fillWidth: true
                clip: true
                selectByMouse: true
                color: page.theme.fg
                selectionColor: page.theme.accent
                selectedTextColor: page.theme.bg
                font { family: page.theme.font; pixelSize: 16 }
                onActiveFocusChanged: if (!activeFocus) field.submit()
                Keys.onReturnPressed: page.menu.leave()
                Keys.onEnterPressed: page.menu.leave()
                Keys.onEscapePressed: { field.reset(); page.menu.leave() }
                Label { visible: !input.text; text: field.hint; color: page.theme.dim }
            }
        }
    }

    // Shows and hides the rows under it
    component Fold: SwitchRow {
        property string name
        menu: page.menu
        value: page.open === name ? "Hide" : "Show"
        onClicked: page.open = page.open === name ? "" : name
    }

    // ---- Rows ----
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: page.heading ? 14 : 0
        Layout.bottomMargin: 10
        spacing: 18

        Rectangle {
            implicitWidth: 184; implicitHeight: 184
            color: page.theme.surface
            Image {
                id: preview
                anchors { fill: parent; margins: 2 }
                cache: false        // same file every time
                smooth: true
                mipmap: true
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6
            Label { visible: page.heading; Layout.fillWidth: true; Layout.topMargin: 4; text: "Cooler screen"; font { pixelSize: 24; weight: Font.DemiBold } }
            Label {
                Layout.fillWidth: true
                Layout.fillHeight: true
                wrapMode: Text.Wrap
                maximumLineCount: 5
                color: page.lcd.error || page.lcd.device !== "ok" ? page.theme.red : page.theme.dim
                text: page.lcd.device === "missing" ? "Not connected"
                    : page.lcd.device === "denied" ? "No permission to use the LCD yet. Run install.sh to add its udev rule."
                    : page.lcd.error ? page.lcd.error
                    : page.lcd.running ? "Changes show right away." : "Turn it on to see changes on the cooler."
            }
            Toggle {
                title: "Screen"
                checked: page.lcd.running ?? false
                enabled: page.lcd.device === "ok" || checked
                opacity: enabled ? 1 : 0.4
                onClicked: page.theme.lcdRun([checked ? "stop" : "start"])
            }
        }
    }

    ChoiceRow {
        menu: page.menu
        options: ["Stats", "Gauges", "Clock", "Music", "Media"]
        index: page.faces.indexOf(page.face)
        onChosen: i => page.setFace(page.faces[i])
    }

    // Media: file and how it fits the square panel
    RowLayout {
        visible: page.media
        Layout.fillWidth: true
        spacing: page.theme.gap
        Field {
            value: page.cfg.file ?? ""
            hint: "Picture, GIF or video"
            onAccepted: text => page.model.setLcdFile(text.trim())
        }
        MenuRow {
            menu: page.menu
            Layout.fillWidth: false
            implicitWidth: 100
            onClicked: page.model.pickLcdFile()
            Label { anchors.centerIn: parent; text: "Browse"; font.weight: Font.DemiBold }
        }
    }
    ChoiceRow {
        menu: page.menu
        visible: page.media
        options: ["Fill", "Whole picture", "Stretch"]
        index: page.fits.indexOf(page.display.fit ?? "cover")
        onChosen: i => page.set("display.fit", page.fits[i])
    }

    Toggle {
        visible: ["dashboard", "clock", "music"].includes(page.face)
        title: "24-hour clock"
        checked: page.design.clock_24h ?? false
        onClicked: page.set("design.clock_24h", !checked)
    }
    Toggle {
        visible: page.face === "dashboard"
        title: "Playing song as the title"
        checked: page.design.now_playing ?? true
        onClicked: page.set("design.now_playing", !checked)
    }
    Field {
        visible: page.face === "dashboard"
        title: "Title"
        value: page.design.title ?? ""
        hint: "TUF LC III 360"
        onAccepted: text => page.set("design.title", text.trim() || "TUF LC III 360")
    }
    Num {
        title: "Brightness"; unit: "%"; from: 5; by: 5
        now: page.display.brightness ?? 100
        onPicked: v => page.set("display.brightness", v)
    }
    Toggle {
        title: "Start at login"
        checked: page.lcd.autostart ?? false
        onClicked: page.theme.lcdRun(["autostart", checked ? "off" : "on"])
    }

    // ---- Colours ----
    Toggle {
        visible: !page.media
        title: "Colours from the wallpaper"
        checked: page.lcd.follow ?? false
        onClicked: page.theme.lcdRun(["follow", checked ? "off" : "on"])
    }
    Fold { visible: !page.media; name: "colours"; title: "Own colours" }
    GridLayout {
        visible: !page.media && page.open === "colours"
        Layout.fillWidth: true
        columns: 3
        rowSpacing: page.theme.gap
        columnSpacing: page.theme.gap
        Repeater {      // palettes from TUF-LCD's config_gui.py
            model: Object.entries(page.lcd.presets ?? {})
            MenuRow {
                id: preset
                required property var modelData
                readonly property var colors: modelData[1]
                menu: page.menu
                Layout.preferredWidth: 1
                color: colors.bg
                border { width: hovered ? 2 : 0; color: theme.accent }
                onClicked: {
                    const values = {}
                    for (const k in colors) values["design." + k] = colors[k]
                    page.theme.lcdSet(values)
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: preset.modelData[0]
                        color: preset.colors.clock_color
                        font.pixelSize: 14
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 3
                        Repeater {
                            model: ["accent", "seconds_color", "bar", "green_color", "red_color"]
                            Rectangle {
                                required property string modelData
                                width: 12; height: 6
                                color: preset.colors[modelData]
                            }
                        }
                    }
                }
            }
        }
    }
    Flow {
        visible: !page.media && page.open === "colours"
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 6
        spacing: 4
        Repeater {
            model: Object.keys(page.colorNames)
            Rectangle {
                required property string modelData
                width: 25; height: 25
                color: page.design[modelData] ?? "black"
                border {
                    width: page.colorKey === modelData ? 2 : 1
                    color: page.colorKey === modelData ? page.theme.fg : page.theme.surface2
                }
                MouseArea { anchors.fill: parent; onClicked: page.colorKey = parent.modelData }
            }
        }
    }
    ColumnLayout {
        id: mixer
        visible: !page.media && page.open === "colours"
        Layout.fillWidth: true
        spacing: page.theme.gap
        readonly property string hex: page.design[page.colorKey] ?? "#000000"
        // kept here, since greys and black forget their hue
        property real h: 0
        property real s: 0
        property real v: 0
        function hsvHex() { return Qt.hsva(h, s, v, 1).toString().slice(0, 7) }
        function read() {
            if (hsvHex() === hex.toLowerCase()) return
            const c = Qt.color(hex)
            if (c.hsvHue >= 0) h = c.hsvHue
            s = c.hsvSaturation; v = c.hsvValue
        }
        function apply() { page.set("design." + page.colorKey, hsvHex()) }
        onHexChanged: read()
        Component.onCompleted: read()

        Field {
            title: page.colorNames[page.colorKey]
            value: mixer.hex
            onAccepted: text => {
                const t = "#" + text.trim().replace(/^#/, "").toLowerCase()
                if (/^#[0-9a-f]{6}$/.test(t)) page.set("design." + page.colorKey, t)
                else reset()
            }
        }
        LevelRow {
            menu: page.menu
            title: "Hue"; valueText: Math.round(value * 360) + "°"
            value: mixer.h
            onMoved: v => { mixer.h = Math.min(v, 0.999); mixer.apply() }
        }
        LevelRow { menu: page.menu; title: "Saturation"; value: mixer.s; onMoved: v => { mixer.s = v; mixer.apply() } }
        LevelRow { menu: page.menu; title: "Lightness"; value: mixer.v; onMoved: v => { mixer.v = v; mixer.apply() } }
    }

    // ---- More ----
    Fold { name: "more"; title: "Picture and sensors" }
    ColumnLayout {
        visible: page.open === "more"
        Layout.fillWidth: true
        spacing: page.theme.gap

        ChoiceRow {
            menu: page.menu
            title: "Rotation"
            options: ["0°", "90°", "180°", "270°"]
            index: (page.display.rotation ?? 0) / 90
            onChosen: i => page.set("display.rotation", i * 90)
        }
        Num {
            title: "JPEG quality"; unit: "%"; from: 10; by: 5
            now: page.display.jpeg_quality ?? 90
            onPicked: v => page.set("display.jpeg_quality", v)
        }
        Num {
            visible: !page.media
            title: "Redraw every"; unit: " s"; from: 0.25; to: 10; by: 0.25
            now: page.cfg.refresh ?? 1
            onPicked: v => page.set("refresh", v)
        }
        Num {
            visible: !page.media
            title: "Read sensors every"; unit: " s"; from: 0.5; to: 30; by: 0.5
            now: page.monitor.metric_interval ?? 1
            onPicked: v => page.set("monitor.metric_interval", v)
        }
        Num {
            visible: !page.media
            title: "Cool up to"; unit: "°"; from: 20; to: 120
            now: page.monitor.temp_green ?? 65
            onPicked: v => page.set("monitor.temp_green", Math.min(v, page.monitor.temp_orange ?? 80))
        }
        Num {
            visible: !page.media
            title: "Warm up to"; unit: "°"; from: 20; to: 120
            now: page.monitor.temp_orange ?? 80
            onPicked: v => page.set("monitor.temp_orange", Math.max(v, page.monitor.temp_green ?? 65))
        }
        Field {
            visible: !page.media
            title: "CPU sensor"
            value: page.monitor.cpu_device ?? ""
            hint: "k10temp"
            onAccepted: text => page.set("monitor.cpu_device", text.trim())
        }
        Field {
            visible: !page.media
            title: "Its reading"
            value: page.monitor.cpu_label ?? ""
            hint: "Tctl"
            onAccepted: text => page.set("monitor.cpu_label", text.trim())
        }
        SwitchRow {
            menu: page.menu
            title: "Open the TUF-LCD window"
            detail: "Fonts and USB settings"
            onClicked: {
                Quickshell.execDetached([page.theme.home + "/.local/bin/tuflcd", "gui"])
                page.theme.closePopup()
            }
        }
    }
}
