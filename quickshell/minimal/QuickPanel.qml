// Quick access: a panel along the right edge with tabs for notifications, quick settings,
// performance and music, the same on both machines. Opened with SUPER+A, its bar button, the Deck's
// "..." button (scripts/deckbuttons) or `qs -c minimal ipc call quick toggle`; the bell and SUPER+N
// open it on the notifications.
//   D-pad / arrows   pick a row, left and right change a level; up from the first row is the tabs
//   A / Enter        switch or open the row        B / Escape   back, close
//   L1, R1 / Tab     previous, next tab            Y / Space    dismiss a notification, open the arrow
// Arrows open their settings (SectionPage), the wallpapers or Spotify in the panel itself, never in
// another menu. Performance settings go through steamosctl (SteamOS Manager), like Game Mode's own.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: popup

    required property var theme
    required property var bar
    signal closeRequested()

    anchors { top: true; right: true; bottom: true }
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: 480

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-quick"

    HyprlandFocusGrab {
        // Off while typing a password: a tap on Steam's on-screen keyboard counts as an outside click
        active: popup.visible && !(view.item?.asking ?? false)
        windows: [popup, popup.bar, popup.bar.keyboard]
        onCleared: popup.closeRequested()
    }

    onVisibleChanged: if (visible) { view.current = null; view.contentY = 0; tabsPicked = false; shotDelay = false; keys.forceActiveFocus() }

    // ---- Tabs ----
    readonly property var tabs: [
        { icon: "󰂚", title: "Notifications" },
        { icon: "󰘮", title: "Quick settings" },
        { icon: "󰓅", title: "Performance" },
        { icon: "󰎆", title: "Music" },
    ]
    readonly property int tab: theme.panelTab   // the last one is kept until the shell restarts
    property bool tabsPicked: false             // the D-pad is on the tabs
    function showTab(i) { theme.panelPage = ""; theme.panelTab = (i + tabs.length) % tabs.length; keys.forceActiveFocus() }
    function stepTab(by) { if (visible) showTab(tab + by) }

    // ---- Behind an arrow ----
    readonly property string page: visible ? theme.panelPage : ""
    readonly property bool picking: page === "spotify"
    readonly property var section: page === "wallpaper" ? { name: "Wallpapers", page: "LookPage.qml", with: { count: 12 }, rows: [] }
        : page === "cooler" ? { name: "Cooler LCD", page: "CoolerPage.qml", with: { heading: false }, rows: [] }
        : theme.settingsModel.byId(page)
    function open(name) {
        const byKey = view.current !== null
        theme.panelPage = name
        if (picking) picker.opened()
        else if (byKey) Qt.callLater(() => view.move(1))
    }
    function back() { theme.panelPage = ""; keys.forceActiveFocus() }

    // The page, then the power buttons under it
    function move(by) {
        if (tabsPicked) { if (by > 0) { tabsPicked = false; view.current = null; view.move(1) } return }
        const onPower = Array.from(power.children).includes(view.current)
        if (onPower) { if (by < 0) { view.current = null; pickLast() } return }
        if (view.move(by)) return
        if (by > 0) view.current = power.children[0]
        else { view.current = null; tabsPicked = true }
    }
    function pickLast() {
        const all = view.rows()
        if (all.length) view.pick(all[all.length - 1].row); else tabsPicked = true
    }
    function side(by) {
        if (tabsPicked) { stepTab(by); return }
        const buttons = Array.from(power.children).filter(c => c.isRow), i = buttons.indexOf(view.current)
        if (i >= 0) { view.current = buttons[Math.max(0, Math.min(buttons.length - 1, i + by))]; return }
        if (!view.current?.adjust(by)) view.side(by)
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            event.accepted = true
            switch (event.key) {
            case Qt.Key_Escape: popup.page ? popup.back() : popup.closeRequested(); break
            case Qt.Key_Tab: popup.stepTab(1); break
            case Qt.Key_Backtab: popup.stepTab(-1); break
            case Qt.Key_Up: popup.move(-1); break
            case Qt.Key_Down: popup.move(1); break
            case Qt.Key_Left: popup.side(-1); break
            case Qt.Key_Right: popup.side(1); break
            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (popup.tabsPicked) popup.move(1)
                else if (!event.isAutoRepeat) view.current?.activate()
                break
            case Qt.Key_Space: if (!event.isAutoRepeat) view.current?.secondary(); break
            default: event.accepted = false
            }
        }
    }

    // ---- State ----
    readonly property var wifiNetwork: Networking.devices.values.find(d => d.type === DeviceType.Wifi)
        ?.networks.values.find(n => n.connected) ?? null
    readonly property bool hasWifi: Networking.devices.values.some(d => d.type === DeviceType.Wifi)
    readonly property string screenName: screen?.name ?? ""
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var btConnected: adapter?.devices?.values.filter(d => d.connected) ?? []
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var battery: UPower.displayDevice
    readonly property var player: theme.activePlayer
    readonly property bool showingPerf: visible && tab === 2
    readonly property bool showingMusic: visible && tab === 3
    onShowingMusicChanged: theme.deckMusicShown = showingMusic

    // The music tab is about Spotify on another device when that was picked or is playing (and
    // nothing plays here), or when there is no player here
    readonly property var spotify: theme.spotify
    readonly property bool remote: !!spotify.player?.title
        && (!player || (spotify.chosen ? spotify.elsewhere : spotify.elsewhere && !theme.musicPlaying))

    readonly property var profiles: [PowerProfile.PowerSaver, PowerProfile.Balanced]
        .concat(PowerProfiles.hasPerformanceProfile ? [PowerProfile.Performance] : [])
    readonly property var profileNames: ["Power saver", "Balanced", "Performance"].slice(0, profiles.length)
    function stepProfile(by) {
        const n = profiles.length
        PowerProfiles.profile = profiles[(profiles.indexOf(PowerProfiles.profile) + by + n) % n]
    }

    function duration(s) {
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
        return h > 0 ? h + "h " + m + "m" : m + "m"
    }

    // Temperatures and fan speed, only while they are shown
    property var sensors: ({})
    Timer {
        running: popup.showingPerf
        interval: 2000; repeat: true; triggeredOnStart: true
        onTriggered: sensorReader.running = true
    }
    Process {
        id: sensorReader
        command: ["sh", "-c", 'for d in /sys/class/hwmon/*; do case $(cat "$d/name") in '
            + 'k10temp) echo "cpu $(cat "$d/temp1_input")";; '
            + 'amdgpu) echo "gpu $(cat "$d/temp1_input")";; '
            + 'steamdeck_hwmon) echo "fan $(cat "$d/fan1_input")";; esac; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const s = {}
                for (const line of text.trim().split("\n")) {
                    const [name, value] = line.split(" ")
                    if (value) s[name] = Number(value)
                }
                popup.sensors = s
            }
        }
    }

    // SteamOS Manager's settings. `perf` is empty if it isn't running, which hides them.
    property var perf: ({})
    onShowingPerfChanged: if (showingPerf) readPerf()
    function readPerf() { if (!perfReader.running) perfReader.running = true }
    Process {
        id: perfReader
        command: ["steamosctl", "get-all-properties"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (popup.perfBusy) return      // out of date already
                const get = name => text.match(new RegExp("\\." + name + ": (?:uint32 )?\"?([^\"\\n]*)"))?.[1]
                const p = {}
                if (get("TdpLimit")) {
                    p.tdp = Number(get("TdpLimit")); p.tdpMin = Number(get("TdpLimitMin")); p.tdpMax = Number(get("TdpLimitMax"))
                }
                if (get("GpuPerformanceLevel")) {
                    p.gpuManual = get("GpuPerformanceLevel") === "manual"
                    p.gpu = Number(get("ManualGpuClock")); p.gpuMin = Number(get("ManualGpuClockMin")); p.gpuMax = Number(get("ManualGpuClockMax"))
                }
                if (get("CpuBoostState")) p.boost = get("CpuBoostState") === "1"
                popup.perf = p
            }
        }
    }

    // Changes show at once and are sent one at a time; while a slider moves only the newest
    // value of each setting is kept. Afterwards the real values are read back.
    property var perfQueue: ({})        // steamosctl command -> value
    readonly property bool perfBusy: perfSetter.running || perfDelay.running
    function setPerf(change, command, value) {
        perf = Object.assign({}, perf, change)
        perfQueue = Object.assign({}, perfQueue, { [command]: String(value) })
        perfDelay.restart()
    }
    function sendPerf() {
        if (perfSetter.running) return      // continues when it is done
        const command = Object.keys(perfQueue)[0]
        if (!command) { readPerf(); return }
        const value = perfQueue[command]
        const rest = Object.assign({}, perfQueue)
        delete rest[command]
        perfQueue = rest
        perfSetter.command = ["steamosctl", command, value]
        perfSetter.running = true
    }
    Timer { id: perfDelay; interval: 150; onTriggered: popup.sendPerf() }
    Process {
        id: perfSetter
        stderr: SplitParser { onRead: line => console.warn("steamosctl:", line) }
        onExited: Qt.callLater(popup.sendPerf)
    }

    // MPRIS doesn't push position updates: poll while visible and playing
    Timer {
        running: popup.visible && popup.tab === 3 && popup.theme.musicPlaying
        interval: 500; repeat: true
        onTriggered: popup.player?.positionChanged()
    }
    function time(s) {
        s = Math.max(0, Math.floor(s))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }

    // ---- Building blocks ----
    component Label: Text {
        color: popup.theme.fg
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font { family: popup.theme.font; pixelSize: 16 }
    }
    component Page: ColumnLayout {
        width: parent?.width ?? 0
        spacing: popup.theme.gap
    }

    // Name and state; filled while it is on. The arrow opens its settings.
    component Tile: MenuRow {
        id: tile
        property string title
        property string detail
        property string section         // what the arrow opens, "" = no arrow
        signal moreClicked()
        menu: view
        Layout.preferredWidth: 1        // equal columns
        implicitHeight: 80
        function secondary() { if (section) popup.open(section) }
        ColumnLayout {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12; bottomMargin: 10 }
            spacing: 0
            Label { Layout.fillWidth: true; text: tile.title; color: tile.ink; font.weight: Font.DemiBold }
            Label { Layout.fillWidth: true; text: tile.detail; color: tile.softInk; font.pixelSize: 15 }
        }
        MouseArea {
            visible: tile.section !== ""
            anchors { top: parent.top; right: parent.right }
            width: 44; height: 40
            onClicked: popup.open(tile.section)
            Glyph { anchors.centerIn: parent; theme: popup.theme; text: "󰅂"; size: 20; color: tile.ink }
        }
    }

    // Takes a screenshot, once the panel has faded out (0.6 s, hypr/looks.lua)
    property bool shotDelay: false
    component Shot: MenuRow {
        id: shot
        property string icon
        property string title
        property string mode
        menu: view
        Layout.preferredWidth: 1
        implicitHeight: 64
        onClicked: if (mode) {
            popup.closeRequested()
            Quickshell.execDetached([popup.theme.home + "/.local/bin/screenshot", mode, popup.shotDelay ? "3" : "0.7"])
        }
        Column {
            anchors.centerIn: parent
            spacing: 2
            Glyph { anchors.horizontalCenter: parent.horizontalCenter; theme: popup.theme; text: shot.icon; size: 22; color: shot.ink }
            Label { text: shot.title; color: shot.ink; font { pixelSize: 15; weight: Font.DemiBold } }
        }
    }

    // Opens something
    component Link: SwitchRow {
        property string shortcut
        menu: view
        implicitHeight: popup.theme.rowHeight - 6
        value: popup.theme.onDeck ? "" : shortcut
    }

    component Stat: ColumnLayout {
        id: stat
        property string label
        property string value
        property string unit
        spacing: 2
        RowLayout {
            spacing: 4
            Label { text: stat.value; font { pixelSize: 32; weight: Font.DemiBold } }
            Label { Layout.alignment: Qt.AlignBaseline; text: stat.unit; font { pixelSize: 17; weight: Font.DemiBold } }
        }
        Label { text: stat.label; color: popup.theme.dim; font.pixelSize: 15 }
    }

    component Gap: Item { implicitHeight: 10 }

    // ---- Pages ----
    Component {
        id: notificationsPage
        Page {
            ColumnLayout {
                visible: popup.theme.notifications.length === 0
                Layout.margins: 18
                spacing: 2
                Label { text: "No notifications"; font { pixelSize: 24; weight: Font.DemiBold } }
                Label { text: "New ones stay here until you dismiss them." }
            }
            Repeater {
                model: ScriptModel { values: popup.theme.notifications }
                MenuRow {
                    id: entry
                    required property var modelData
                    menu: view
                    color: "transparent"
                    implicitHeight: card.implicitHeight
                    // the card handles taps itself, this is for the D-pad
                    onClicked: {
                        const action = card.defaultAction
                        if (action) { popup.closeRequested(); action.invoke() }
                    }
                    onDismissed: { if (!view.move(1)) view.move(-1); modelData?.dismiss() }
                    NotificationCard {
                        id: card
                        width: parent.width
                        height: implicitHeight
                        theme: popup.theme
                        notif: entry.modelData
                        bodyLines: 6
                        onClicked: if (defaultAction) popup.closeRequested()
                    }
                }
            }
            Gap {}
            RowLayout {
                Layout.fillWidth: true
                spacing: popup.theme.gap
                MenuRow {
                    menu: view
                    Layout.preferredWidth: 1
                    on: popup.theme.dnd
                    onClicked: popup.theme.setDnd(!popup.theme.dnd)
                    Label { anchors.centerIn: parent; text: "Do not disturb"; color: parent.ink; font.weight: Font.DemiBold }
                }
                MenuRow {
                    menu: view
                    Layout.preferredWidth: 1
                    visible: popup.theme.notifications.length > 0
                    onClicked: { view.current = null; popup.theme.clearNotifications() }
                    Label { anchors.centerIn: parent; text: "Clear all"; font.weight: Font.DemiBold }
                }
            }
        }
    }

    Component {
        id: settingsPage
        Page {
            LevelRow {
                menu: view
                visible: popup.theme.brightnessMax > 0
                icon: popup.theme.brightnessIcon
                title: "Brightness"
                value: popup.theme.brightness / 100
                onMoved: v => popup.theme.setBrightness(v * 100)
            }
            LevelRow {      // external monitors over DDC/CI
                menu: view
                visible: popup.theme.monitorBrightness >= 0
                icon: "󰍹"
                title: "Monitors"
                value: popup.theme.monitorBrightness / 100
                onMoved: v => popup.theme.setMonitorBrightness(v * 100)
            }
            LevelRow {      // case fan lighting; tap the icon to turn it off/on
                menu: view
                visible: popup.theme.fanBrightness >= 0
                icon: "󰈐"
                title: "Case fans"
                value: popup.theme.fanBrightness / 100
                iconTaps: true
                onMoved: v => popup.theme.setFanBrightness(v * 100)
                onClicked: popup.theme.setFanBrightness(popup.theme.fanBrightness > 0 ? 0 : 100)
            }
            LevelRow {
                menu: view
                visible: !!popup.audio
                icon: muted ? "󰝟" : "󰕾"
                title: muted ? "Volume (muted)" : "Volume"
                value: popup.audio?.volume ?? 0
                muted: popup.audio?.muted ?? false
                iconTaps: true
                more: true
                onMoved: v => popup.audio.volume = v
                onClicked: popup.audio.muted = !popup.audio.muted
                onMoreClicked: popup.open("sound")
            }
            Gap {}
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: popup.theme.gap
                rowSpacing: popup.theme.gap
                Tile {
                    visible: popup.hasWifi
                    title: "Wi-Fi"
                    detail: !Networking.wifiEnabled ? "Off" : popup.wifiNetwork?.name ?? "Not connected"
                    on: Networking.wifiEnabled
                    section: "network"
                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                }
                Tile {
                    visible: !!popup.adapter
                    title: "Bluetooth"
                    detail: !popup.adapter?.enabled ? "Off" : popup.btConnected.length > 1 ? popup.btConnected.length + " devices"
                            : popup.btConnected[0]?.name ?? "On"
                    on: popup.adapter?.enabled ?? false
                    section: "bluetooth"
                    onClicked: popup.adapter.enabled = !popup.adapter.enabled
                }
                Tile {
                    title: "Power mode"
                    detail: popup.profileNames[popup.profiles.indexOf(PowerProfiles.profile)] ?? ""
                    onClicked: popup.stepProfile(1)
                }
                Tile {
                    title: "Do not disturb"
                    detail: popup.theme.dnd ? "On" : "Off"
                    on: popup.theme.dnd
                    onClicked: popup.theme.setDnd(!popup.theme.dnd)
                }
                Tile {
                    visible: popup.theme.nightLightAvailable
                    title: "Night light"
                    detail: popup.theme.nightLight ? "On" : "Off"
                    on: popup.theme.nightLight
                    section: "displays"
                    onClicked: popup.theme.setNightLight(!popup.theme.nightLight)
                }
                Tile {
                    visible: popup.theme.has("keyboard")
                    title: "Keyboard"
                    detail: popup.theme.keyboardScreen ? "On" : "Off"
                    on: popup.theme.keyboardScreen !== ""
                    onClicked: { popup.theme.toggleKeyboard(popup.screenName); popup.closeRequested() }
                }
                Tile {
                    visible: popup.theme.lcd.available ?? false
                    title: "Cooler LCD"
                    detail: popup.theme.lcd.running ? "On" : "Off"
                    on: popup.theme.lcd.running ?? false
                    section: "cooler"
                    onClicked: popup.theme.lcdRun([on ? "stop" : "start"])
                }
            }
            Label { Layout.margins: 12; Layout.bottomMargin: 4; text: "Take a screenshot"; color: popup.theme.dim }
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 10
                spacing: popup.theme.gap
                Shot { icon: "󰩭"; title: "Region"; mode: "region" }
                Shot { icon: "󰖯"; title: "Window"; mode: "window" }
                Shot { icon: "󰍹"; title: "Screen"; mode: "screen" }
                Shot { icon: "󰔝"; title: "3 s delay"; on: popup.shotDelay; onClicked: popup.shotDelay = !popup.shotDelay }
            }
            Link {
                icon: "󰸉"; title: "Change wallpaper"; more: true
                onClicked: popup.open("wallpaper")
            }
            Link {
                icon: "󰒓"; title: "Settings"; shortcut: "Super ,"
                onClicked: popup.theme.openSettings("", popup.screenName)
            }
        }
    }

    Component {
        id: performancePage
        Page {
            Flow {
                Layout.fillWidth: true
                Layout.margins: 16
                spacing: 26
                Stat { visible: "cpu" in popup.sensors; label: "CPU"; value: Math.round(popup.sensors.cpu / 1000); unit: "°C" }
                Stat { visible: "gpu" in popup.sensors; label: "GPU"; value: Math.round(popup.sensors.gpu / 1000); unit: "°C" }
                Stat { visible: "fan" in popup.sensors; label: "Fan"; value: popup.sensors.fan || "Off"; unit: popup.sensors.fan > 0 ? "rpm" : "" }
                Stat { label: "Memory in use"; value: (popup.theme.memUsed / 1048576).toFixed(1); unit: "GB" }
                Stat {
                    visible: popup.battery.isLaptopBattery
                    label: {
                        const b = popup.battery
                        if (UPower.onBattery) return b.timeToEmpty > 0 ? popup.duration(b.timeToEmpty) + " left" : "Battery"
                        return b.timeToFull > 0 ? popup.duration(b.timeToFull) + " to full" : "Plugged in"
                    }
                    value: Math.round(popup.battery.percentage * 100); unit: "%"
                }
                Stat {
                    visible: popup.battery.isLaptopBattery
                    label: UPower.onBattery ? "Power use" : "Charging"
                    value: Math.abs(popup.battery.changeRate).toFixed(1); unit: "W"
                }
            }
            ChoiceRow {
                menu: view
                options: popup.profileNames
                index: popup.profiles.indexOf(PowerProfiles.profile)
                onChosen: i => PowerProfiles.profile = popup.profiles[i]
            }
            LevelRow {
                menu: view
                visible: "tdp" in popup.perf
                readonly property real range: popup.perf.tdpMax - popup.perf.tdpMin || 1
                icon: "󱐋"
                title: "Power limit"
                valueText: (popup.perf.tdp ?? 0) + " W"
                value: (popup.perf.tdp - popup.perf.tdpMin) / range || 0
                step: 1 / range
                onMoved: v => {
                    const w = Math.round(popup.perf.tdpMin + v * range)
                    if (w !== popup.perf.tdp) popup.setPerf({ tdp: w }, "set-tdp-limit", w)
                }
            }
            SwitchRow {
                menu: view
                visible: "gpuManual" in popup.perf
                icon: "󰢮"
                title: "Fixed GPU clock"
                toggle: true
                checked: popup.perf.gpuManual ?? false
                onClicked: popup.setPerf({ gpuManual: !checked }, "set-gpu-performance-level", checked ? "auto" : "manual")
            }
            LevelRow {
                menu: view
                visible: popup.perf.gpuManual ?? false
                readonly property real range: popup.perf.gpuMax - popup.perf.gpuMin || 1
                icon: "󰾆"
                title: "GPU clock"
                valueText: (popup.perf.gpu ?? 0) + " MHz"
                value: (popup.perf.gpu - popup.perf.gpuMin) / range || 0
                step: 100 / range
                onMoved: v => {
                    const mhz = Math.round((popup.perf.gpuMin + v * range) / 100) * 100
                    if (mhz !== popup.perf.gpu) popup.setPerf({ gpu: mhz }, "set-manual-gpu-clock", mhz)
                }
            }
            SwitchRow {
                menu: view
                visible: "boost" in popup.perf
                icon: "󰻠"
                title: "CPU boost"
                toggle: true
                checked: popup.perf.boost ?? false
                onClicked: popup.setPerf({ boost: !checked }, "set-cpu-boost-state", checked ? "disabled" : "enabled")
            }
        }
    }

    component PlayButton: MenuRow {
        property string icon
        property int size: 28
        menu: view
        Layout.preferredWidth: 1
        implicitHeight: 64
        opacity: enabled ? 1 : 0.4
        Glyph { anchors.centerIn: parent; theme: popup.theme; text: parent.icon; size: parent.size; color: parent.ink }
    }

    Component {
        id: musicPage
        Page {
            RowLayout {
                visible: popup.remote || !!popup.player
                Layout.fillWidth: true
                spacing: 18
                ClippingRectangle {
                    implicitWidth: 176; implicitHeight: 176
                    radius: popup.theme.corner
                    color: popup.theme.surface
                    Glyph { anchors.centerIn: parent; visible: art.status !== Image.Ready; theme: popup.theme; text: "󰎆"; size: 56; color: popup.theme.dim }
                    Image {
                        id: art
                        anchors.fill: parent
                        source: (popup.remote ? popup.spotify.player.art : popup.player?.trackArtUrl) ?? ""
                        sourceSize { width: 400; height: 400 }
                        fillMode: Image.PreserveAspectCrop
                        clip: true
                        asynchronous: true
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 6
                    Layout.rightMargin: 14
                    spacing: 4
                    Label {
                        Layout.fillWidth: true
                        text: popup.remote ? popup.spotify.player.title : popup.player?.trackTitle || popup.player?.identity || ""
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        lineHeight: 0.95
                        font { pixelSize: 27; weight: Font.DemiBold }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: (popup.remote ? popup.spotify.player.sub : popup.player?.trackArtist) ?? ""
                        font.pixelSize: 18
                    }
                    Label {
                        Layout.fillWidth: true
                        text: popup.remote ? "Playing on " + (popup.spotify.targetDevice?.name ?? "another device") : popup.player?.trackAlbum ?? ""
                        color: popup.theme.dim
                    }
                }
            }
            ColumnLayout {
                visible: !popup.remote && !popup.player
                Layout.margins: 18
                spacing: 2
                Label { text: "Nothing playing"; font { pixelSize: 24; weight: Font.DemiBold } }
                Label { text: popup.theme.has("spotify") ? "Pick something from Spotify, or start a player." : "Start a player and it shows up here." }
            }
            LevelRow {
                menu: view
                visible: !popup.remote && !!popup.player && popup.player.lengthSupported && popup.player.length > 0
                enabled: popup.player?.canSeek ?? false
                readonly property real length: popup.player?.length || 1
                title: popup.time(popup.player?.position ?? 0)
                valueText: popup.time(length)
                value: (popup.player?.position ?? 0) / length
                step: 10 / length
                onMoved: v => popup.player.position = v * length
            }
            RowLayout {
                visible: popup.remote || !!popup.player
                Layout.fillWidth: true
                spacing: popup.theme.gap
                PlayButton {
                    icon: "󰒮"
                    enabled: (popup.remote ? popup.spotify.player.canPrevious : popup.player?.canGoPrevious) ?? false
                    onClicked: popup.remote ? popup.spotify.control("previous") : popup.player.previous()
                }
                PlayButton {
                    readonly property bool playing: popup.remote ? popup.spotify.player.playing : popup.theme.musicPlaying
                    icon: playing ? "󰏤" : "󰐊"
                    size: 34
                    enabled: popup.remote || (popup.player?.canTogglePlaying ?? false)
                    onClicked: popup.remote ? popup.spotify.togglePlaying() : popup.player.togglePlaying()
                }
                PlayButton {
                    icon: "󰒭"
                    enabled: (popup.remote ? popup.spotify.player.canNext : popup.player?.canGoNext) ?? false
                    onClicked: popup.remote ? popup.spotify.control("next") : popup.player.next()
                }
            }
            LevelRow {
                menu: view
                visible: popup.remote && popup.spotify.hasVolume
                icon: "󰕾"
                title: "Volume on " + (popup.spotify.targetDevice?.name ?? "")
                value: popup.spotify.volume
                onMoved: v => popup.spotify.setVolume(v)
            }
            Gap {}
            Link {
                visible: popup.theme.has("spotify")
                icon: "󰓇"; title: "Pick from Spotify"; more: true
                onClicked: popup.open("spotify")
            }
            Label {
                visible: popup.spotify.devices.length > 0
                Layout.margins: 12
                Layout.bottomMargin: 4
                text: "Play Spotify on"
                color: popup.theme.dim
            }
            Repeater {
                // ids, so that rows stay (and stay picked) when the rest is refreshed
                model: ScriptModel { values: popup.spotify.devices.map(d => d.id) }
                SwitchRow {
                    required property string modelData
                    menu: view
                    icon: popup.spotify.icon(modelData)
                    title: popup.spotify.device(modelData)?.name ?? ""
                    on: modelData === popup.spotify.target
                    onClicked: popup.spotify.pickDevice(modelData)
                }
            }
        }
    }

    // ---- Layout ----
    Sheet {
        anchors.fill: parent
        theme: popup.theme
        roundRight: false

        RowLayout {
            id: strip
            anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 8
                      leftMargin: popup.theme.inset; rightMargin: popup.theme.inset }
            spacing: 0
            component Bumper: Label {
                visible: popup.theme.buttonHints
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                color: popup.theme.dim
                font.weight: Font.DemiBold
            }
            Bumper { text: "L1" }
            Repeater {
                model: popup.tabs
                Rectangle {
                    id: tabButton
                    required property var modelData
                    required property int index
                    readonly property bool active: popup.tab === index
                    Layout.fillWidth: true
                    implicitHeight: popup.theme.rowHeight
                    radius: popup.theme.corner
                    color: active ? popup.theme.accent : tabArea.containsMouse ? popup.theme.surface : "transparent"
                    border { width: active && popup.tabsPicked ? 3 : 0; color: "#ffffff" }
                    Glyph {
                        id: tabIcon
                        anchors.centerIn: parent
                        theme: popup.theme
                        text: tabButton.modelData.icon
                        size: 24
                        color: tabButton.active ? popup.theme.bg : popup.theme.fg
                    }
                    Label {         // unread notifications
                        visible: tabButton.index === 0 && popup.theme.unread > 0
                        anchors { left: tabIcon.right; leftMargin: 4; verticalCenter: parent.verticalCenter }
                        text: popup.theme.unread
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: tabArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { popup.tabsPicked = false; popup.showTab(tabButton.index) }
                    }
                }
            }
            Bumper { text: "R1" }
        }

        // Where an arrow led, and the way back
        MenuRow {
            id: header
            menu: view
            visible: popup.page !== ""
            anchors { left: parent.left; right: parent.right; top: strip.bottom; topMargin: 12
                      leftMargin: popup.theme.inset; rightMargin: popup.theme.inset }
            height: visible ? popup.theme.rowHeight : 0
            color: hovered ? popup.theme.surface : "transparent"
            onClicked: popup.back()
            Glyph {
                id: backIcon
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                theme: popup.theme; text: "󰁍"; size: 24
            }
            Label {
                anchors { left: backIcon.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: popup.picking ? "Spotify" : popup.section.name
                font { pixelSize: 24; weight: Font.DemiBold }
            }
        }

        RowView {
            id: view
            anchors { left: parent.left; right: parent.right; top: popup.page ? header.bottom : strip.bottom; bottom: power.top
                      leftMargin: popup.theme.inset; rightMargin: popup.theme.inset; topMargin: popup.page ? 8 : 12; bottomMargin: 8 }
            theme: popup.theme
            shown: popup.visible
            visible: !popup.picking
            onLeave: keys.forceActiveFocus()
            page: popup.page && !popup.picking ? sectionPage
                : [notificationsPage, settingsPage, performancePage, musicPage][popup.tab]
        }
        Component {
            id: sectionPage
            SectionPage { menu: view; section: popup.section; width: parent?.width ?? 0 }
        }
        SpotifyPicker {
            id: picker
            anchors { fill: view; leftMargin: 12; rightMargin: 12 }
            visible: popup.picking
            theme: popup.theme
            onCloseRequested: popup.back()
        }

        PowerButtons {
            id: power
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: popup.theme.inset }
            menu: view
            onDone: popup.closeRequested()
        }
    }
}
