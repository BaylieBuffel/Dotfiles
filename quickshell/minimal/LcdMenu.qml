// Cooler LCD menu (ASUS TUF LC III 360): what it shows, colours and picture settings, with a live
// preview. Opened from the settings (Lights and cooler) or `qs -c minimal ipc call lcd toggle`.
// State and changes go through `theme.lcd`, `lcdSet()` and `lcdRun()` in shell.qml, which run
// scripts/tuflcd. A running LCD picks up changes by itself.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: popup

    required property var theme
    required property var bar
    signal closeRequested()

    anchors { top: true; right: true }
    margins { top: 0; right: theme.inset }
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: 440
    implicitHeight: content.implicitHeight + 24

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-lcd"

    HyprlandFocusGrab {
        active: popup.visible
        windows: [popup, popup.bar, popup.bar.keyboard]
        onCleared: popup.closeRequested()
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: popup.closeRequested()
    }

    readonly property var lcd: theme.lcd
    readonly property var cfg: lcd.config ?? ({})
    readonly property var design: cfg.design ?? ({})
    readonly property var display: cfg.display ?? ({})
    readonly property var monitor: cfg.monitor ?? ({})

    readonly property bool media: ["image", "gif", "video"].includes(cfg.mode)
    readonly property string face: media ? "media" : cfg.mode === "monitor" ? design.layout ?? "dashboard" : ""
    property string section: ""        // "colours", "more" or "" (folded)
    property string colorKey: "accent"

    readonly property var colorNames: ({
        bg: "Background", accent: "Accent", clock_color: "Clock", seconds_color: "Seconds", date_color: "Date",
        text: "Text", bar: "Bars", bar_track: "Bar track", card_bg: "Cards", card_label: "Card labels",
        divider: "Divider", muted: "No reading", green_color: "Cool", orange_color: "Warm", red_color: "Hot"
    })

    function set(key, value) { theme.lcdSet({ [key]: value }) }
    function setFace(name) {
        if (name === "media") setFile(cfg.file ?? "")
        else theme.lcdSet({ mode: "monitor", "design.layout": name })
    }
    function setFile(path) {
        const ext = path.split(".").pop().toLowerCase()
        theme.lcdSet({ file: path, mode: ext === "gif" ? "gif"
                       : ["mp4", "mkv", "webm", "avi", "mov"].includes(ext) ? "video" : "image" })
    }

    onVisibleChanged: {
        if (!visible) return
        section = ""
        keys.forceActiveFocus()
        drawPreview()
    }

    // ---- Preview ----
    property int previewCount: 0
    property bool previewAgain: false
    function drawPreview() {
        if (previewer.running) previewAgain = true
        else previewer.running = true
    }
    Process {
        id: previewer
        command: [popup.theme.home + "/.local/bin/tuflcd", "preview"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim()) {
                popup.previewCount++
                preview.source = popup.theme.fileUrl(text.trim()) + "?" + popup.previewCount
            }
        }
        onExited: if (popup.previewAgain) { popup.previewAgain = false; running = true }
    }
    Connections {
        target: popup.theme
        enabled: popup.visible
        function onLcdStampChanged() { popup.drawPreview() }
    }
    Timer {     // clock, temperatures and song
        interval: 1000; repeat: true
        running: popup.visible && popup.cfg.mode === "monitor"
        onTriggered: if (!previewer.running) popup.drawPreview()
    }

    // The file dialog takes the focus, which closes this menu: open it again afterwards
    Process {
        id: picker
        property string screenName
        command: [popup.theme.home + "/.local/bin/tuflcd", "pick"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) popup.setFile(text.replace(/\n$/, "")) }
        onExited: popup.theme.openPopup("lcd", screenName)
    }

    // ---- Building blocks ----
    component Label: Text {
        color: popup.theme.fg
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font { family: popup.theme.font; pixelSize: 15 }
    }

    component Chip: Rectangle {
        id: chip
        property string icon
        property string text
        property bool on: false
        signal clicked()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        radius: popup.theme.corner
        implicitHeight: icon ? 56 : 34
        color: on ? popup.theme.accent : chipArea.containsMouse ? popup.theme.surface2 : popup.theme.surface
        Column {
            anchors.centerIn: parent
            spacing: 2
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: chip.icon !== ""
                text: chip.icon
                color: chip.on ? popup.theme.bg : popup.theme.fg
                font { family: popup.theme.icons; pixelSize: 17 }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: chip.text
                color: chip.on ? popup.theme.bg : popup.theme.fg
                font { family: popup.theme.font; pixelSize: 14 }
            }
        }
        MouseArea { id: chipArea; anchors.fill: parent; hoverEnabled: true; onClicked: chip.clicked() }
    }

    component Toggle: Rectangle {
        id: toggle
        property string text
        property bool on: false
        signal toggled(bool value)
        Layout.fillWidth: true
        implicitHeight: 40
        radius: popup.theme.corner
        color: toggleArea.containsMouse ? popup.theme.surface2 : popup.theme.surface
        Label { anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter } text: toggle.text }
        Rectangle {
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: 64
            topRightRadius: toggle.radius
            bottomRightRadius: toggle.radius
            color: toggle.on ? popup.theme.accent : "transparent"
            Rectangle { width: 2; height: parent.height; color: popup.theme.sheet }
            Label {
                anchors.centerIn: parent
                text: toggle.on ? "On" : "Off"
                color: toggle.on ? popup.theme.bg : popup.theme.fg
                font.weight: Font.DemiBold
            }
        }
        MouseArea { id: toggleArea; anchors.fill: parent; hoverEnabled: true; onClicked: toggle.toggled(!toggle.on) }
    }

    component SliderRow: Fill {
        id: sliderRow
        property string text
        property string shown: Math.round(value * 100) + "%"
        signal moved(real value)
        Layout.fillWidth: true
        implicitHeight: 40
        theme: popup.theme
        face: Item {
            readonly property color ink: parent?.ink ?? "white"
            Label { anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter } text: sliderRow.text; color: parent.ink }
            Label { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: sliderRow.shown; color: parent.ink; font.weight: Font.DemiBold }
        }
        LevelArea { anchors.fill: parent; value: sliderRow.value; onMoved: v => sliderRow.moved(v) }
    }

    // Number with − and + (or scroll)
    component Stepper: RowLayout {
        id: stepper
        property string text
        property string unit
        property real value: 0
        property real step: 1
        property real from: 0
        property real to: 100
        signal moved(real value)
        function move(n) {
            const v = Math.max(from, Math.min(to, Math.round((value + n * step) / step) * step))
            moved(Number(v.toFixed(2)))
        }
        Layout.fillWidth: true
        spacing: 0
        Label { Layout.fillWidth: true; text: stepper.text }
        Repeater {
            model: ["−", "", "+"]
            Rectangle {
                id: stepButton
                required property string modelData
                required property int index
                implicitWidth: index === 1 ? 72 : 34
                implicitHeight: 32
                color: index !== 1 && stepArea.containsMouse ? popup.theme.surface2 : popup.theme.surface
                Label {
                    anchors.centerIn: parent
                    text: stepButton.modelData || Number(stepper.value.toFixed(2)) + stepper.unit
                }
                MouseArea {
                    id: stepArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: if (stepButton.index !== 1) stepper.move(stepButton.index - 1)
                    onWheel: wheel => stepper.move(wheel.angleDelta.y > 0 ? 1 : -1)
                }
            }
        }
    }

    // Text setting: saved with Enter or when leaving the field, Escape puts the old text back
    component Field: Rectangle {
        id: field
        property string value
        property string hint
        signal accepted(string text)
        function reset() { input.text = value }
        function submit() { if (input.text !== value) accepted(input.text) }
        onValueChanged: if (!input.activeFocus) reset()
        Component.onCompleted: reset()
        Layout.fillWidth: true
        implicitHeight: 34
        radius: popup.theme.corner
        color: popup.theme.surface
        border { width: 1; color: input.activeFocus ? popup.theme.accent : "transparent" }
        TextInput {
            id: input
            anchors { left: parent.left; right: parent.right; margins: 8; verticalCenter: parent.verticalCenter }
            clip: true
            selectByMouse: true
            color: popup.theme.fg
            selectionColor: popup.theme.accent
            selectedTextColor: popup.theme.bg
            font { family: popup.theme.font; pixelSize: 15 }
            onActiveFocusChanged: if (!activeFocus) field.submit()
            Keys.onReturnPressed: keys.forceActiveFocus()
            Keys.onEnterPressed: keys.forceActiveFocus()
            Keys.onEscapePressed: { field.reset(); keys.forceActiveFocus() }
            Label { visible: !input.text; text: field.hint; color: popup.theme.dim }
        }
    }

    // Heading that folds its section open and shut
    component Fold: Item {
        id: fold
        property string text
        property string name
        readonly property bool open: popup.section === name
        Layout.fillWidth: true
        implicitHeight: 32
        Label {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: fold.text
            font.bold: true
            color: foldArea.containsMouse || fold.open ? popup.theme.accent : popup.theme.fg
        }
        Label {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: fold.open ? "󰅀" : "󰅂"
            font.pixelSize: 16
        }
        MouseArea {
            id: foldArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: popup.section = fold.open ? "" : fold.name
        }
    }

    component Line: Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: popup.theme.surface }

    Sheet {
        anchors.fill: parent
        theme: popup.theme

        // clicking an empty spot leaves a text field
        MouseArea { anchors.fill: parent; onClicked: keys.forceActiveFocus() }

        ColumnLayout {
            id: content
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Rectangle {
                    implicitWidth: 184; implicitHeight: 184
                    color: popup.theme.surface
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
                    Label { Layout.fillWidth: true; text: "Cooler LCD"; font { pixelSize: 17; bold: true } }
                    Label {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 6
                        verticalAlignment: Text.AlignTop
                        font.pixelSize: 14
                        color: popup.lcd.error || popup.lcd.device !== "ok" ? popup.theme.red : popup.theme.dim
                        text: popup.lcd.device === "missing" ? "Not connected"
                            : popup.lcd.device === "denied" ? "No permission to use the LCD yet. Run install.sh to add its udev rule."
                            : popup.lcd.error ? popup.lcd.error
                            : popup.lcd.running ? "On. Changes show right away." : "Off"
                    }
                    Chip {
                        Layout.preferredWidth: -1
                        implicitHeight: 34
                        text: popup.lcd.running ? "Turn off" : "Turn on"
                        on: !(popup.lcd.running ?? false)
                        opacity: popup.lcd.device === "ok" || popup.lcd.running ? 1 : 0.4
                        onClicked: if (opacity === 1) popup.theme.lcdRun([popup.lcd.running ? "stop" : "start"])
                    }
                }
            }

            // What it shows
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { name: "dashboard", icon: "󰕮", text: "Stats" },
                        { name: "gauges", icon: "󰓅", text: "Gauges" },
                        { name: "clock", icon: "󰥔", text: "Clock" },
                        { name: "music", icon: "󰎈", text: "Music" },
                        { name: "media", icon: "󰋩", text: "Media" },
                    ]
                    Chip {
                        required property var modelData
                        icon: modelData.icon
                        text: modelData.text
                        on: popup.face === modelData.name
                        onClicked: popup.setFace(modelData.name)
                    }
                }
            }

            // Media: file and how it fits the square panel
            RowLayout {
                visible: popup.media
                Layout.fillWidth: true
                spacing: 6
                Field {
                    value: popup.cfg.file ?? ""
                    hint: "Picture, GIF or video"
                    onAccepted: text => popup.setFile(text.trim())
                }
                Chip {
                    Layout.fillWidth: false
                    Layout.preferredWidth: 80
                    text: "Browse"
                    onClicked: { picker.screenName = popup.screen.name; picker.running = true }
                }
            }
            RowLayout {
                visible: popup.media
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [["cover", "Fill"], ["contain", "Whole picture"], ["stretch", "Stretch"]]
                    Chip {
                        required property var modelData
                        text: modelData[1]
                        on: (popup.display.fit ?? "cover") === modelData[0]
                        onClicked: popup.set("display.fit", modelData[0])
                    }
                }
            }

            Toggle {
                visible: ["dashboard", "clock", "music"].includes(popup.face)
                text: "24-hour clock"
                on: popup.design.clock_24h ?? false
                onToggled: v => popup.set("design.clock_24h", v)
            }
            Toggle {
                visible: popup.face === "dashboard"
                text: "Playing song as the title"
                on: popup.design.now_playing ?? true
                onToggled: v => popup.set("design.now_playing", v)
            }
            RowLayout {
                visible: popup.face === "dashboard"
                Layout.fillWidth: true
                spacing: 12
                Label { Layout.preferredWidth: 84; text: "Title" }
                Field {
                    value: popup.design.title ?? ""
                    hint: "TUF LC III 360"
                    onAccepted: text => popup.set("design.title", text.trim() || "TUF LC III 360")
                }
            }

            SliderRow {
                text: "Brightness"
                value: (popup.display.brightness ?? 100) / 100
                onMoved: v => popup.set("display.brightness", Math.max(5, Math.round(v * 100)))
            }

            // ---- Colours ----
            Line { visible: !popup.media }
            Toggle {
                visible: !popup.media
                text: "Colours from the wallpaper"
                on: popup.lcd.follow ?? false
                onToggled: v => popup.theme.lcdRun(["follow", v ? "on" : "off"])
            }
            Fold { visible: !popup.media; name: "colours"; text: "Own colours" }
            GridLayout {
                visible: !popup.media && popup.section === "colours"
                Layout.fillWidth: true
                columns: 3
                rowSpacing: 6
                columnSpacing: 6
                Repeater {      // palettes from TUF-LCD's config_gui.py
                    model: Object.entries(popup.lcd.presets ?? {})
                    Rectangle {
                        id: preset
                        required property var modelData
                        readonly property var colors: modelData[1]
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 44
                        color: colors.bg
                        border {
                            width: 1
                            color: presetArea.containsMouse ? popup.theme.accent : popup.theme.surface2
                        }
                        Column {
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: preset.modelData[0]
                                color: preset.colors.clock_color
                                font { family: popup.theme.font; pixelSize: 14 }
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
                        MouseArea {
                            id: presetArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                const values = {}
                                for (const k in preset.colors) values["design." + k] = preset.colors[k]
                                popup.theme.lcdSet(values)
                            }
                        }
                    }
                }
            }
            Flow {
                visible: !popup.media && popup.section === "colours"
                Layout.fillWidth: true
                spacing: 4
                Repeater {
                    model: Object.keys(popup.colorNames)
                    Rectangle {
                        required property string modelData
                        width: 21; height: 21
                        color: popup.design[modelData] ?? "black"
                        border {
                            width: popup.colorKey === modelData ? 2 : 1
                            color: popup.colorKey === modelData ? popup.theme.fg : popup.theme.surface2
                        }
                        MouseArea { anchors.fill: parent; onClicked: popup.colorKey = parent.modelData }
                    }
                }
            }
            ColumnLayout {
                id: mixer
                visible: !popup.media && popup.section === "colours"
                Layout.fillWidth: true
                spacing: 6
                readonly property string hex: popup.design[popup.colorKey] ?? "#000000"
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
                function apply() { popup.set("design." + popup.colorKey, hsvHex()) }
                onHexChanged: read()
                Component.onCompleted: read()

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Label { Layout.preferredWidth: 84; text: popup.colorNames[popup.colorKey] }
                    Field {
                        value: mixer.hex
                        onAccepted: text => {
                            const t = "#" + text.trim().replace(/^#/, "").toLowerCase()
                            if (/^#[0-9a-f]{6}$/.test(t)) popup.set("design." + popup.colorKey, t)
                            else reset()
                        }
                    }
                }
                SliderRow {
                    text: "Hue"; shown: Math.round(value * 360) + "°"
                    value: mixer.h
                    onMoved: v => { mixer.h = Math.min(v, 0.999); mixer.apply() }
                }
                SliderRow { text: "Saturation"; value: mixer.s; onMoved: v => { mixer.s = v; mixer.apply() } }
                SliderRow { text: "Lightness"; value: mixer.v; onMoved: v => { mixer.v = v; mixer.apply() } }
            }

            // ---- More ----
            Line {}
            Toggle {
                text: "Start at login"
                on: popup.lcd.autostart ?? false
                onToggled: v => popup.theme.lcdRun(["autostart", v ? "on" : "off"])
            }
            Fold { name: "more"; text: "More settings" }
            ColumnLayout {
                visible: popup.section === "more"
                Layout.fillWidth: true
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label { Layout.preferredWidth: 84; text: "Rotation" }
                    Repeater {
                        model: [0, 90, 180, 270]
                        Chip {
                            required property int modelData
                            text: modelData + "°"
                            on: popup.display.rotation === modelData
                            onClicked: popup.set("display.rotation", modelData)
                        }
                    }
                }
                Stepper {
                    text: "JPEG quality"; unit: "%"; from: 10; step: 5
                    value: popup.display.jpeg_quality ?? 90
                    onMoved: v => popup.set("display.jpeg_quality", v)
                }
                Stepper {
                    visible: !popup.media
                    text: "Redraw every"; unit: " s"; from: 0.25; to: 10; step: 0.25
                    value: popup.cfg.refresh ?? 1
                    onMoved: v => popup.set("refresh", v)
                }
                Stepper {
                    visible: !popup.media
                    text: "Read sensors every"; unit: " s"; from: 0.5; to: 30; step: 0.5
                    value: popup.monitor.metric_interval ?? 1
                    onMoved: v => popup.set("monitor.metric_interval", v)
                }
                Stepper {
                    visible: !popup.media
                    text: "Cool up to"; unit: "°"
                    to: popup.monitor.temp_orange ?? 80
                    value: popup.monitor.temp_green ?? 65
                    onMoved: v => popup.set("monitor.temp_green", v)
                }
                Stepper {
                    visible: !popup.media
                    text: "Warm up to"; unit: "°"
                    from: popup.monitor.temp_green ?? 65; to: 120
                    value: popup.monitor.temp_orange ?? 80
                    onMoved: v => popup.set("monitor.temp_orange", v)
                }
                RowLayout {
                    visible: !popup.media
                    Layout.fillWidth: true
                    spacing: 6
                    Label { Layout.preferredWidth: 84; text: "CPU sensor" }
                    Field {
                        value: popup.monitor.cpu_device ?? ""
                        hint: "k10temp"
                        onAccepted: text => popup.set("monitor.cpu_device", text.trim())
                    }
                    Field {
                        value: popup.monitor.cpu_label ?? ""
                        hint: "Tctl"
                        onAccepted: text => popup.set("monitor.cpu_label", text.trim())
                    }
                }
                Chip {
                    text: "Open the TUF-LCD window (fonts, USB settings)"
                    onClicked: {
                        Quickshell.execDetached([popup.theme.home + "/.local/bin/tuflcd", "gui"])
                        popup.closeRequested()
                    }
                }
            }
        }
    }
}
