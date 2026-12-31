//@ pragma UseQApplication
// The desktop shell: the state everything shares, the bar (Bar.qml), its menus and the wallpaper.
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland

ShellRoot {
    id: root

    // What was picked in install.sh ({ device, modules }), from the file it writes. Hardware
    // helpers and bar buttons of modules that aren't installed stay off.
    FileView {
        id: setupFile
        path: root.configHome + "/dotfiles/modules.json"
        blockLoading: true
    }
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property var setup: {
        try { return JSON.parse(setupFile.text()) } catch (e) { return {} }
    }
    readonly property var modules: setup.modules ?? []
    readonly property bool onDeck: setup.device === "deck"
    function has(module) { return modules.includes(module) }

    // Colours come from the wallpaper: `wallcolors` (Dotfiles/scripts) writes them to
    // ~/.local/state/wallcolors/colors.json, which is watched below. Catppuccin is the fallback.
    property var palette: ({})
    readonly property color bg: palette.sheet || "#1e1e2e"          // also the text on the accent colour
    readonly property color fg: palette.text || "#cdd6f4"
    readonly property color dim: palette.soft || "#a6adc8"
    readonly property color accent: palette.accent || "#89b4fa"     // only for: on, a level, selected
    readonly property color red: palette.red || "#f38ba8"
    readonly property color alarm: palette.alarm || "#7d2a3e"
    readonly property color alarmText: palette.alarmText || "#ffd9e0"
    readonly property string font: "IBM Plex Sans Condensed"
    readonly property string icons: "JetBrainsMono Nerd Font"

    // Transparency, from the settings menu. Rows on a see-through menu stay a bit more solid than
    // the menu itself, so that text on them can be read.
    function seeThrough(c, percent) { return Qt.alpha(c, 1 - percent / 100) }
    readonly property int menuTransparency: settings.get("menuTransparency")
    readonly property int barTransparency: settings.get("barTransparency")
    readonly property color sheet: seeThrough(bg, menuTransparency)
    readonly property color surface: seeThrough(palette.row || "#313244", menuTransparency * 0.6)
    readonly property color surface2: seeThrough(palette.rowHover || "#45475a", menuTransparency * 0.6)
    readonly property color barSheet: seeThrough(bg, barTransparency)
    readonly property color barCell: seeThrough(palette.row || "#313244", barTransparency * 0.6)

    // Corners are square unless rounded in the settings menu. Then rows also move in from the edge
    // of their menu and away from each other.
    readonly property int radius: settings.get("radius")
    readonly property int corner: Math.min(radius, 12)
    readonly property int inset: radius > 0 ? 8 : 0
    readonly property int gap: radius > 0 ? 4 : 2
    readonly property int barHeight: onDeck ? 40 : 32
    readonly property int rowHeight: onDeck ? 60 : 54

    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"

    FileView {
        path: root.stateHome + "/wallcolors/colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.palette = JSON.parse(text()) } catch (e) { console.warn("wallcolors:", e) }
        }
    }

    // Regenerate shell / terminal / Hyprland / RGB colours for a wallpaper (runs detached)
    function applyColors(path) {
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/wallcolors", path])
    }

    // ---- Settings (SettingsMenu.qml) ----
    readonly property Settings settings: Settings {
        folder: root.configHome + "/dotfiles"
        device: root.setup.device ?? "desktop"
        property string scheme
        property string lights
        property string look
        Component.onCompleted: { scheme = get("scheme"); lights = lightState(); look = lookState() }
        function lightState() { return get("mouseLight") + " " + get("keyboardLight") }
        // what the login screen (Dotfiles/sddm) and the boot screen (scripts/bootart) take over
        function lookState() { return ["radius", "barTransparency", "menuTransparency", "blur", "clock12"].map(k => get(k)).join(" ") }
        // wallcolors reads the file, so it runs once that is saved
        onSaved: {
            const newScheme = get("scheme") !== scheme, newLights = lightState() !== lights
            const newLook = lookState() !== look
            scheme = get("scheme"); lights = lightState(); look = lookState()
            if (newScheme) root.applyColors(root.wallpaper)
            else if (newLights) Quickshell.execDetached([root.home + "/.local/bin/wallcolors", "--lights"])
            if (newLook && (root.has("login-screen") || root.has("boot-screen"))) Quickshell.execDetached([root.home + "/.local/bin/wallcolors", "--login"])
        }
    }
    property string settingsSection: "look"
    readonly property SettingsModel settingsModel: SettingsModel { theme: root }
    function openSettings(section, screenName) {
        if (section) settingsSection = section
        openPopup("settings", screenName)
    }
    // `qs -c minimal ipc call settings toggle` (SUPER+comma), `... open sound` for one page
    IpcHandler {
        target: "settings"
        function toggle(): void { root.togglePopup("settings", root.focusedScreen()) }
        function open(section: string): void { root.openSettings(section, root.focusedScreen()) }
        function close(): void { root.closePopup() }
    }
    function toggleSettings(section) {
        if (popup === "settings" && settingsSection === section) closePopup()
        else openSettings(section, focusedScreen())
    }

    // Turning the screen off and sleeping when nobody is there. Videos and games that ask for it
    // keep the screen on; playing music keeps the computer awake.
    function setScreens(on) {
        Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.dpms({ action = "' + (on ? "on" : "off") + '" })'])
    }
    IdleMonitor {
        enabled: root.settings.get("screenOff") > 0
        timeout: root.settings.get("screenOff") * 60
        onIsIdleChanged: root.setScreens(!isIdle)
    }
    IdleMonitor {
        enabled: root.settings.get("sleepAfter") > 0 && !root.musicPlaying
        timeout: root.settings.get("sleepAfter") * 60
        onIsIdleChanged: if (isIdle) Quickshell.execDetached(["systemctl", "suspend"])
    }

    // The Deck's power button (keys.lua), as picked in the settings menu
    IpcHandler {
        target: "power"
        function button(): void {
            const what = root.settings.get("powerButton")
            if (what === "ask") root.openPopup("quick", root.focusedScreen())
            else Quickshell.execDetached(["systemctl", what === "off" ? "poweroff" : "suspend"])
        }
    }

    // keep the default sink's volume/mute properties live
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date now: clock.date
    readonly property string timeFormat: settings.get("clock12") ? "h:mm AP" : "HH:mm"

    // ---- Memory usage (bar widget) ----
    // MemAvailable is what is actually free for apps (counts reclaimable cache), like `free`'s "available".
    property real memTotal: 0   // KiB
    property real memUsed: 0    // KiB
    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            const t = text()
            const total = Number(t.match(/MemTotal:\s*(\d+)/)?.[1] ?? 0)
            const avail = Number(t.match(/MemAvailable:\s*(\d+)/)?.[1] ?? 0)
            if (total > 0) { root.memTotal = total; root.memUsed = total - avail }
        }
    }
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: meminfo.reload() }

    // ---- Wallpaper ----
    // Images are looked for in $QS_WALLPAPER_DIR, default ~/Pictures/Wallpapers (subfolders too).
    // The chosen one is remembered in ~/.local/state/quickshell-minimal/wallpaper.
    readonly property string home: Quickshell.env("HOME")
    readonly property string wallpaperDir: Quickshell.env("QS_WALLPAPER_DIR") || home + "/Pictures/Wallpapers"
    readonly property string wallpaperState: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state")
                                             + "/quickshell-minimal/wallpaper"
    property string wallpaper: ""
    property var wallpapers: []
    readonly property bool wallpapersLoading: wallpaperLister.running

    // file:// URL with each path segment escaped (spaces, #, ? in file names)
    function fileUrl(path) { return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : "" }

    function reloadWallpapers() { wallpaperLister.running = true }

    function setWallpaper(path) {
        if (!path) return
        wallpaper = path
        applyColors(path)
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"',
                                 "sh", wallpaperState, path])
    }

    function randomWallpaper() {
        const others = wallpapers.filter(p => p !== wallpaper)
        if (others.length) setWallpaper(others[Math.floor(Math.random() * others.length)])
    }

    Process {
        id: wallpaperLister
        running: true
        command: ["find", "-L", root.wallpaperDir, "-type", "f", "(",
                  "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png",
                  "-o", "-iname", "*.webp", "-o", "-iname", "*.bmp", ")"]
        stdout: StdioCollector {
            onStreamFinished: root.wallpapers = text.split("\n").filter(l => l).sort((a, b) => a.localeCompare(b))
        }
    }

    // restore the last wallpaper on startup
    Process {
        running: true
        command: ["cat", root.wallpaperState]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim()) {
                root.wallpaper = text.trim()
                root.applyColors(root.wallpaper)   // also re-sends the colour to the RGB devices
            }
        }
    }

    // Which popup is open ("menu", "clipboard", "wallpaper", "tray", "media", "keybinds", "screenshot",
    // "quick", "settings", "spotify", "lcd" or "") and on which screen.
    // Only one popup is open at a time.
    property string popup: ""
    onPopupChanged: panelPage = ""
    property string popupScreen: ""

    // Tray icon whose menu is open (popup === "tray"), and where it sits in the bar
    property var trayItem: null
    property real trayX: 0
    property real trayWidth: 0

    function toggleTrayMenu(item, screenName, x, width) {
        if (popup === "tray" && popupScreen === screenName && trayItem === item) { closePopup(); return }
        trayItem = item; trayX = x; trayWidth = width
        openPopup("tray", screenName)
    }

    function focusedScreen() { return Hyprland.focusedMonitor?.name ?? "" }

    function openPopup(name, screenName) { popup = name; popupScreen = screenName }
    function closePopup() { popup = ""; popupScreen = "" }
    function togglePopup(name, screenName) {
        if (popup === name && popupScreen === screenName) closePopup()
        else openPopup(name, screenName)
    }

    // `qs -c minimal ipc call menu toggle` (SUPER+Space, SUPER+R)
    IpcHandler {
        target: "menu"
        function toggle(): void { root.togglePopup("menu", root.focusedScreen()) }
        function open(): void { root.openPopup("menu", root.focusedScreen()) }
        function close(): void { root.closePopup() }
    }

    // `qs -c minimal ipc call clipboard toggle` (SUPER+SHIFT+V)
    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.togglePopup("clipboard", root.focusedScreen()) }
        function open(): void { root.openPopup("clipboard", root.focusedScreen()) }
        function close(): void { root.closePopup() }
    }

    // `qs -c minimal ipc call wallpaper toggle` (SUPER+SHIFT+W)
    // `qs -c minimal ipc call wallpaper set /path/to/image.jpg`, `... wallpaper random`
    IpcHandler {
        target: "wallpaper"
        function toggle(): void { root.togglePopup("wallpaper", root.focusedScreen()) }
        function open(): void { root.openPopup("wallpaper", root.focusedScreen()) }
        function close(): void { root.closePopup() }
        function set(path: string): void { root.setWallpaper(path) }
        function random(): void { root.randomWallpaper() }
        function get(): string { return root.wallpaper }
    }

    // BlueZ pairing agent (Dotfiles/scripts/btagent): Quickshell can start a pairing but can't
    // answer BlueZ's pairing requests, so this does. Restarted if it exits (e.g. bluetoothd restart).
    Process {
        id: btAgent
        running: true
        command: [root.home + "/.local/bin/btagent"]
        stdout: SplitParser { onRead: line => console.log(line) }
        stderr: SplitParser { onRead: line => console.warn("btagent:", line) }
        onExited: btAgentRestart.start()
    }
    Timer { id: btAgentRestart; interval: 5000; onTriggered: btAgent.running = true }

    // ---- Steam radial menu ----
    // Steam doesn't draw its desktop layout's radial menu, so steamradial (Dotfiles/scripts)
    // reports it and RadialMenu.qml draws it. Null while closed. Needs Steam's debugging port
    // (hypr/autostart.lua, modules/steam-input.sh).
    property var radialMenu: null
    property string radialScreen: ""
    property int radialItem: -1
    property real radialX: 0
    property real radialY: 0
    Process {
        id: steamRadial
        running: root.has("steam-input")
        // without the on-screen keyboard module, Steam keeps its own keyboard; with the Deck
        // buttons module the Steam button opens the start menu, so it shouldn't open Steam too
        command: [root.home + "/.local/bin/steamradial"].concat(root.has("keyboard") ? [] : ["--no-keyboard"],
                                                               root.has("deck-menu") ? ["--no-steam-focus"] : [])
        stdout: SplitParser {
            onRead: line => {
                let m
                try { m = JSON.parse(line) } catch (e) { return }
                if (m.keyboard) { root.toggleKeyboard(root.focusedScreen()); return }
                if (!m.active) { root.radialMenu = null; return }
                root.radialItem = m.item; root.radialX = m.x; root.radialY = m.y
                if (m.menu) { root.radialScreen = root.focusedScreen(); root.radialMenu = m.menu }
            }
        }
        stderr: SplitParser { onRead: line => console.log(line) }
        onExited: { root.radialMenu = null; steamRadialRestart.start() }
    }
    Timer { id: steamRadialRestart; interval: 5000; onTriggered: steamRadial.running = true }

    // ---- On-screen keyboard ----
    // OnScreenKeyboard.qml draws it, vkeys (Dotfiles/scripts) types. Not one of the popups: it
    // stays open next to them, so they can be typed in. Screen it is on, "" while closed.
    property string keyboardScreen: ""
    readonly property int keyboardHeight: 310
    function toggleKeyboard(screenName) { keyboardScreen = keyboardScreen || !has("keyboard") ? "" : screenName }
    function sendKey(key, down) { if (vkeys.running) vkeys.write((down ? "1 " : "0 ") + key + "\n") }
    function releaseKeys() { if (vkeys.running) vkeys.write("reset\n") }
    // Height a popup can have between the bar and the keyboard
    function popupRoom(screen) {
        return (screen?.height ?? 660) - barHeight - 24 - (screen && keyboardScreen === screen.name ? keyboardHeight - 20 : 0)
    }
    Process {
        id: vkeys
        running: root.has("keyboard")
        stdinEnabled: true
        command: [root.home + "/.local/bin/vkeys"]
        stderr: SplitParser { onRead: line => console.warn("vkeys:", line) }
        onExited: vkeysRestart.start()
    }
    Timer { id: vkeysRestart; interval: 5000; onTriggered: vkeys.running = true }

    // `qs -c minimal ipc call keyboard toggle` (SUPER+K; Steam+X comes in through steamradial)
    IpcHandler {
        target: "keyboard"
        function toggle(): void { root.toggleKeyboard(root.focusedScreen()) }
        function open(): void { if (root.has("keyboard")) root.keyboardScreen = root.focusedScreen() }
        function close(): void { root.keyboardScreen = "" }
    }

    // `qs -c minimal ipc call bluetooth toggle` (its page in the settings), `... power`
    IpcHandler {
        target: "bluetooth"
        function toggle(): void { root.toggleSettings("bluetooth") }
        function close(): void { root.closePopup() }
        function power(): void { const a = Bluetooth.defaultAdapter; if (a) a.enabled = !a.enabled }
        // `... bluetooth connect "PRO X 2"`: connect/disconnect a paired device by (part of) its name or address
        function connect(name: string): string {
            const q = name.toLowerCase()
            const d = (Bluetooth.defaultAdapter?.devices?.values ?? [])
                .find(d => d.paired && (d.name.toLowerCase().includes(q) || d.address.toLowerCase() === q))
            if (!d) return "no paired device matching " + name
            if (d.connected) { d.disconnect(); return "disconnecting " + d.name }
            d.connect(); return "connecting " + d.name
        }
    }

    // ---- Music ----
    // The player the bar controls: one picked in the media panel, else the one playing, else the first.
    property var pinnedPlayer: null
    readonly property var activePlayer: {
        const players = Mpris.players.values
        if (pinnedPlayer && players.includes(pinnedPlayer)) return pinnedPlayer
        return players.find(p => p.isPlaying) ?? players[0] ?? null
    }
    readonly property bool musicPlaying: activePlayer?.isPlaying ?? false

    // Desktop background visualizer (BackgroundVisualizer.qml in Wallpaper.qml): levels from cava
    // (cava-bg.conf), only while music plays
    property var bgVizValues: []
    Process {
        running: root.musicPlaying && root.settings.get("visualizer")
        command: ["cava", "-p", Quickshell.shellDir + "/cava-bg.conf"]
        stdout: SplitParser {
            onRead: line => root.bgVizValues = line.split(";").filter(v => v !== "").map(Number)
        }
        onRunningChanged: if (!running) root.bgVizValues = []
    }

    // `qs -c minimal ipc call media toggle | playPause | nextTrack | previousTrack`  (media keys, panel)
    IpcHandler {
        target: "media"
        function toggle(): void { root.togglePopup("media", root.focusedScreen()) }
        function close(): void { root.closePopup() }
        function playPause(): void { root.activePlayer?.togglePlaying() }
        // (not "next"/"previous": those names stop Quickshell's IPC from working at all)
        function nextTrack(): void { root.activePlayer?.next() }
        function previousTrack(): void { root.activePlayer?.previous() }
    }

    readonly property string spotifyctl: home + "/.local/bin/spotifyctl"
    // Runs spotifyctl (play … / resume / transfer). If the music plays here (not `remote`, on another
    // device), other players are paused so they don't play over it
    function playSpotify(args, remote = false) {
        if (!remote) pinnedPlayer = null
        for (const p of remote ? [] : Mpris.players.values)
            if (p.isPlaying && p.canPause && !p.dbusName.includes("spotify")) p.pause()
        Quickshell.execDetached([root.spotifyctl].concat(args))
    }

    // Playback on any of the account's devices
    property bool deckMusicShown: false   // set by QuickPanel
    readonly property SpotifyRemote spotify: SpotifyRemote {
        theme: root
        active: root.has("spotify") && (root.popup === "spotify" || root.deckMusicShown)
    }

    // `qs -c minimal ipc call spotify toggle | resume`
    IpcHandler {
        target: "spotify"
        function toggle(): void { if (root.has("spotify")) root.togglePopup("spotify", root.focusedScreen()) }
        function close(): void { root.closePopup() }
        function resume(): void { root.playSpotify(["resume"]) }
    }

    // `qs -c minimal ipc call audio toggle`
    IpcHandler {
        target: "audio"
        function toggle(): void { root.toggleSettings("sound") }
        function close(): void { root.closePopup() }
    }

    // `qs -c minimal ipc call keybinds toggle` (SUPER+/)
    IpcHandler {
        target: "keybinds"
        function toggle(): void { root.togglePopup("keybinds", root.focusedScreen()) }
        function close(): void { root.closePopup() }
    }

    // ---- Notifications ----
    // This is the desktop's notification server. Every notification stays in the history
    // (trackedNotifications) until it is dismissed here or closed by its app; `toastIds` are
    // the ones also showing as popups right now. The history is lost when the shell restarts.
    property var toastIds: []
    property string toastScreen: ""
    property var notificationTimes: ({})   // id -> Date it arrived
    property int unread: 0
    property bool dnd: false
    readonly property string dndState: stateHome + "/quickshell-minimal/dnd"
    readonly property var notifications: notificationServer.trackedNotifications.values.slice().reverse()
    readonly property var toasts: notifications.filter(n => n && toastIds.includes(n.id)).slice(0, 4)

    NotificationServer {
        id: notificationServer
        keepOnReload: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            const urgent = n.urgency === NotificationUrgency.Critical
            const panelOpen = root.historyOpen
            // transient = popup only, so there is nothing to do with it when popups are off
            if (n.transient && ((root.dnd && !urgent) || panelOpen)) return
            n.tracked = true
            if (n.lastGeneration) return   // carried over from before a config reload
            root.notificationTimes = Object.assign({}, root.notificationTimes, { [n.id]: new Date() })
            if (panelOpen) return
            root.unread++
            if (!root.dnd || urgent) {
                if (!root.toasts.length) root.toastScreen = root.focusedScreen()
                root.toastIds = root.toastIds.concat(n.id)
            }
            // keep the history bounded
            const all = notificationServer.trackedNotifications.values
            if (all.length > 100) all[0].dismiss()
        }
    }
    onNotificationsChanged: {
        if (unread > notifications.length) unread = notifications.length
    }

    function hideToast(n) {
        if (!n) return
        toastIds = toastIds.filter(id => id !== n.id)
        if (n.transient) Qt.callLater(expireNotification, n.id)   // later: a click still has to run its action
    }
    function expireNotification(id) { notifications.find(n => n.id === id)?.expire() }
    function clearNotifications() {
        for (const n of notifications) n.dismiss()
        toastIds = []
    }
    function setDnd(on) {
        dnd = on
        if (on) toastIds = []
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"',
                                 "sh", dndState, on ? "on" : "off"])
    }
    function notificationTime(n) {
        const t = n ? notificationTimes[n.id] : null
        if (!t) return ""
        const min = Math.floor((clock.date - t) / 60000)
        return min < 1 ? "now" : min < 60 ? min + "m" : Qt.formatDateTime(t, min < 720 ? timeFormat : "ddd " + timeFormat)
    }
    // The history is the first tab of the quick access panel
    property int panelTab: 1
    // What an arrow in the panel opened: a section of the settings, "wallpaper", "spotify", or "" = the tab
    property string panelPage: ""
    onPanelTabChanged: panelPage = ""
    readonly property bool historyOpen: popup === "quick" && panelTab === 0
    onHistoryOpenChanged: if (historyOpen) { unread = 0; toastIds = [] }
    // Opens where it was left, but not on the notifications: those have their own button and keys
    function toggleQuick(screenName) {
        if (popup === "quick" && popupScreen === screenName) { closePopup(); return }
        if (panelTab === 0) panelTab = 1
        openPopup("quick", screenName)
    }
    function toggleHistory(screenName) {
        if (historyOpen && popupScreen === screenName) { closePopup(); return }
        panelTab = 0
        openPopup("quick", screenName)
    }

    Process {
        running: true
        command: ["cat", root.dndState]
        stdout: StdioCollector { onStreamFinished: root.dnd = text.trim() === "on" }
    }

    // `qs -c minimal ipc call notifications toggle` (SUPER+N), `... dnd` (SUPER+SHIFT+N), `... clearAll`
    IpcHandler {
        target: "notifications"
        function toggle(): void { root.toggleHistory(root.focusedScreen()) }
        function close(): void { root.closePopup() }
        function dnd(): string { root.setDnd(!root.dnd); return root.dnd ? "on" : "off" }
        function clearAll(): void { root.clearNotifications() }
    }

    // ---- Brightness ----
    // Percentages use brightnessctl's -e4 curve, the same as the brightness keys (keys.lua).
    property string backlight: ""
    property int brightnessMax: 0
    property int brightnessRaw: 0
    property int brightnessWanted: -1      // latest value asked for while brightnessctl was still busy
    readonly property int brightness: brightnessMax > 0 ? Math.round(Math.pow(brightnessRaw / brightnessMax, 1 / 4) * 100) : 0
    readonly property string brightnessIcon: brightness > 66 ? "󰃠" : brightness > 33 ? "󰃟" : "󰃞"

    Process {
        running: true
        command: ["brightnessctl", "-m", "-c", "backlight"]   // device,class,current,percent,max
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("\n")[0].split(",")
                if (f.length < 5) return
                root.brightnessRaw = Number(f[2]); root.brightnessMax = Number(f[4]); root.backlight = f[0]
            }
        }
    }
    FileView {
        id: brightnessFile
        path: root.backlight ? "/sys/class/backlight/" + root.backlight + "/brightness" : ""
        watchChanges: true                 // the keys and other programs change it too
        onFileChanged: reload()
        onLoaded: if (!brightnessSetter.running) root.brightnessRaw = Number(text())
    }
    Process {
        id: brightnessSetter
        onExited: {
            if (root.brightnessWanted >= 0) { const p = root.brightnessWanted; root.brightnessWanted = -1; root.setBrightness(p) }
            else brightnessFile.reload()
        }
    }
    // Never below 10%, so the screen can't be made unreadable from the slider
    function setBrightness(percent) {
        if (!backlight) return
        const p = Math.max(10, Math.min(100, Math.round(percent)))
        brightnessRaw = Math.round(Math.pow(p / 100, 4) * brightnessMax)
        if (brightnessSetter.running) { brightnessWanted = p; return }
        brightnessSetter.command = ["brightnessctl", "-q", "-c", "backlight", "-e4", "-n2", "set", p + "%"]
        brightnessSetter.running = true
    }
    function stepBrightness(by) {
        if (!backlight) { setMonitorBrightness(monitorBrightness + by); return }     // the desktop
        if (by < 0 && brightness <= 10) return     // the keys go lower; setBrightness would raise it to 10%
        setBrightness(brightness + by)
    }

    // `qs -c minimal ipc call brightness set 60`, `... get`  (the slider is in QuickPanel)
    IpcHandler {
        target: "brightness"
        function set(percent: int): void { root.setBrightness(percent) }
        function get(): int { return root.brightness }
    }

    // ---- Volume and brightness popup (LevelPopup.qml) ----
    // Shown when a value changes, whoever changed it (keys, sliders, other programs).
    property string levelKind: "volume"
    property string levelScreen: ""        // "" = hidden
    Timer { id: levelTimer; interval: 1500; onTriggered: root.levelScreen = "" }
    function showLevel(kind) {
        // these menus already show the level that moves
        if ((popup === "quick" && panelTab === 1) || (popup === "settings" && settingsSection === (kind === "volume" ? "sound" : "displays"))) return
        levelKind = kind
        levelScreen = focusedScreen()
        levelTimer.restart()
    }

    // null until PipeWire has sent the output's real volume
    readonly property var sinkAudio: Pipewire.defaultAudioSink?.ready ? Pipewire.defaultAudioSink.audio : null
    readonly property int volume: Math.round((sinkAudio?.volume ?? 0) * 100)
    readonly property bool volumeMuted: sinkAudio?.muted ?? false
    // At startup and after switching outputs the volume loads (and WirePlumber restores the saved
    // one) without anyone changing it, so a new output's first second doesn't count.
    property var levelSink: null
    Timer { id: sinkSettling; interval: 1000 }
    function volumeUpdated() {
        if (sinkAudio !== levelSink) { levelSink = sinkAudio; sinkSettling.restart() }
        else if (sinkAudio && !sinkSettling.running) showLevel("volume")
    }
    onSinkAudioChanged: volumeUpdated()
    onVolumeChanged: volumeUpdated()
    onVolumeMutedChanged: volumeUpdated()
    // `backlight` is set last when the first value loads, so that one doesn't count either
    onBrightnessChanged: if (backlight) showLevel("brightness")

    // ---- Monitor brightness (DDC/CI) ----
    // scripts/monbright runs ddcutil on every external monitor. -1 = no DDC monitor (slider hidden).
    // ddcutil takes a moment per call, so while one runs only the latest value waits.
    property int monitorBrightness: -1
    property int monitorWanted: -1
    Process {
        running: root.has("monitor-brightness")
        command: [root.home + "/.local/bin/monbright", "get"]
        stdout: StdioCollector { onStreamFinished: { const v = parseInt(text); if (!isNaN(v)) root.monitorBrightness = v } }
    }
    Process {
        id: monitorSetter
        onExited: if (root.monitorWanted >= 0) { const p = root.monitorWanted; root.monitorWanted = -1; root.setMonitorBrightness(p) }
    }
    function setMonitorBrightness(percent) {
        if (monitorBrightness < 0) return
        const p = Math.max(0, Math.min(100, Math.round(percent)))
        monitorBrightness = p
        if (monitorSetter.running) { monitorWanted = p; return }
        monitorSetter.command = [home + "/.local/bin/monbright", "set", String(p)]
        monitorSetter.running = true
    }

    // ---- Case fan brightness (OpenRGB) ----
    // `wallcolors --fan-brightness N` saves it and recolours the fans with the wallpaper colour
    // scaled to N%; new wallpapers keep it. -1 = unknown yet (slider hidden).
    property int fanBrightness: -1
    property int fanWanted: -1
    Process {
        running: root.has("fans")
        command: [root.home + "/.local/bin/wallcolors", "--fan-brightness"]
        stdout: StdioCollector { onStreamFinished: { const v = parseInt(text); if (!isNaN(v)) root.fanBrightness = v } }
    }
    Process {
        id: fanSetter
        onExited: if (root.fanWanted >= 0) { const p = root.fanWanted; root.fanWanted = -1; root.setFanBrightness(p) }
    }
    function setFanBrightness(percent) {
        if (fanBrightness < 0) return
        const p = Math.max(0, Math.min(100, Math.round(percent)))
        fanBrightness = p
        if (fanSetter.running) { fanWanted = p; return }
        fanSetter.command = [home + "/.local/bin/wallcolors", "--fan-brightness", String(p)]
        fanSetter.running = true
    }

    // `qs -c minimal ipc call monitors set 60`, `... get`; `... fans set 40`, `... get`
    IpcHandler {
        target: "monitors"
        function set(percent: int): void { root.setMonitorBrightness(percent) }
        function get(): int { return root.monitorBrightness }
    }
    IpcHandler {
        target: "fans"
        function set(percent: int): void { root.setFanBrightness(percent) }
        function get(): int { return root.fanBrightness }
    }

    // ---- Cooler LCD (scripts/tuflcd) ----
    // `lcd` is the last `tuflcd status`. Changes show here at once and are sent together a moment
    // later; one tuflcd runs at a time, and its answer is ignored while newer changes wait.
    property var lcd: ({ available: false })
    property string lcdRaw: ""
    property int lcdStamp: 0            // goes up after every change, for the preview
    property var lcdPending: ({})
    property var lcdQueue: []

    function lcdRun(args) { if (!has("cooler-lcd")) return; lcdQueue.push(args); lcdNext() }
    function lcdNext() {
        if (lcdProcess.running || !lcdQueue.length) return
        lcdProcess.command = [home + "/.local/bin/tuflcd"].concat(lcdQueue.shift())
        lcdProcess.running = true
    }
    // lcdSet({ "design.layout": "clock", refresh: 1 })
    function lcdSet(values) {
        const state = JSON.parse(JSON.stringify(lcd))
        for (const key in values) {
            const path = key.split("."), last = path.pop()
            let o = state.config
            for (const p of path) o = o[p] = o[p] ?? {}
            o[last] = values[key]
            if (/^#/.test(values[key]) && path[0] === "design") state.follow = false
        }
        lcd = state
        lcdRaw = ""
        Object.assign(lcdPending, values)
        lcdDebounce.restart()
    }
    Timer {
        id: lcdDebounce
        interval: 200
        onTriggered: {
            const args = Object.entries(root.lcdPending).map(([k, v]) => k + "=" + JSON.stringify(v))
            root.lcdPending = {}
            root.lcdRun(["set"].concat(args))
        }
    }
    Process {
        id: lcdProcess
        running: root.has("cooler-lcd")
        command: [root.home + "/.local/bin/tuflcd", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (lcdDebounce.running || root.lcdQueue.length || text === root.lcdRaw) return
                try { root.lcd = JSON.parse(text) } catch (e) { console.warn("tuflcd:", e); return }
                root.lcdRaw = text
                root.lcdStamp++
            }
        }
        stderr: SplitParser { onRead: line => console.warn("tuflcd:", line) }
        onExited: root.lcdNext()
    }
    // it can also stop by itself, or be started elsewhere
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: ["lcd", "quick", "settings"].includes(root.popup)
        onTriggered: if (!lcdProcess.running && !lcdDebounce.running) root.lcdRun(["status"])
    }

    // `qs -c minimal ipc call lcd toggle`, `... start`, `... stop`, `... layout dashboard|gauges|clock|music`
    IpcHandler {
        target: "lcd"
        function toggle(): void { if (root.has("cooler-lcd")) root.togglePopup("lcd", root.focusedScreen()) }
        function close(): void { root.closePopup() }
        function start(): void { root.lcdRun(["start"]) }
        function stop(): void { root.lcdRun(["stop"]) }
        function layout(name: string): void {
            if (root.lcd.available && ["dashboard", "gauges", "clock", "music"].includes(name))
                root.lcdSet({ mode: "monitor", "design.layout": name })
        }
    }

    // ---- Night light ----
    // On while hyprsunset runs; it dies with the shell. The tile is hidden if it isn't installed.
    property bool nightLightAvailable: false
    readonly property bool nightLight: nightLightProcess.running
    function setNightLight(on) { nightLightProcess.running = on }
    Process {
        running: true
        command: ["sh", "-c", "command -v hyprsunset"]
        onExited: code => root.nightLightAvailable = code === 0
    }
    Process { id: nightLightProcess; command: ["hyprsunset", "-t", String(root.settings.get("nightWarmth"))] }
    // A new warmth while it is on: start it again with that
    Timer { id: nightLightRestart; interval: 400; onTriggered: { root.setNightLight(false); Qt.callLater(root.setNightLight, true) } }
    readonly property int nightWarmth: settings.get("nightWarmth")
    onNightWarmthChanged: if (nightLight) nightLightRestart.restart()

    // `qs -c minimal ipc call wifi toggle`
    IpcHandler {
        target: "wifi"
        function toggle(): void { root.toggleSettings("network") }
        function close(): void { root.closePopup() }
    }

    // `qs -c minimal ipc call quick toggle` (SUPER+A)
    IpcHandler {
        target: "quick"
        function toggle(): void { root.toggleQuick(root.focusedScreen()) }
        function close(): void { root.closePopup() }
    }

    // ---- Steam Deck and Steam Controller buttons ----
    // deckbuttons (Dotfiles/scripts) reports their "..." and Steam buttons, the bumpers,
    // the left stick while "..." is held (brightness), and the Steam Controller's battery
    signal panelStep(int by)
    property bool controllerOn: false      // a Steam Controller is connected
    property int controllerBattery: -1     // its battery in percent, -1 = not known
    property bool controllerCharging: false
    onControllerOnChanged: if (!controllerOn) controllerBattery = -1
    readonly property bool buttonHints: onDeck || controllerOn
    Process {
        id: deckButtons
        running: root.has("deck-menu")
        command: [root.home + "/.local/bin/deckbuttons"]
        stdout: SplitParser {
            onRead: line => {
                if (line === "quick") root.toggleQuick(root.focusedScreen())
                else if (line === "steam" && root.settings.get("steamButton")) root.togglePopup("menu", root.focusedScreen())
                else if (line === "brighter") root.stepBrightness(root.settings.get("stickStep"))
                else if (line === "dimmer") root.stepBrightness(-root.settings.get("stickStep"))
                else if (line === "l1") root.panelStep(-1)
                else if (line === "r1") root.panelStep(1)
                else if (line === "connected") root.controllerOn = true
                else if (line === "disconnected") root.controllerOn = false
                else if (line.startsWith("battery ")) {
                    root.controllerCharging = line.endsWith(" charging")
                    root.controllerBattery = parseInt(line.slice(8))
                }
            }
        }
        stderr: SplitParser { onRead: line => console.log(line) }
        onExited: { root.controllerOn = false; deckButtonsRestart.start() }
    }
    Timer { id: deckButtonsRestart; interval: 5000; onTriggered: deckButtons.running = true }

    // `qs -c minimal ipc call screenshot toggle` (SUPER+SHIFT+S)
    IpcHandler {
        target: "screenshot"
        function toggle(): void { root.togglePopup("screenshot", root.focusedScreen()) }
        function close(): void { root.closePopup() }
    }

    Variants {
        model: Quickshell.screens

        Scope {
          id: perScreen
          required property var modelData

          StartMenu {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            visible: root.popup === "menu" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
          }

          LcdMenu {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            visible: root.popup === "lcd" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
          }

          Wallpaper {
            screen: perScreen.modelData
            theme: root
            path: root.wallpaper
            vizValues: root.bgVizValues
            vizActive: root.musicPlaying && root.settings.get("visualizer")
          }

          WallpaperPicker {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            visible: root.popup === "wallpaper" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
          }

          ClipboardMenu {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            visible: root.popup === "clipboard" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
          }

          KeybindsMenu {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            visible: root.popup === "keybinds" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
          }

          TrayMenu {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            trayItem: root.trayItem
            anchorX: root.trayX
            anchorWidth: root.trayWidth
            visible: root.popup === "tray" && root.popupScreen === perScreen.modelData.name && !!root.trayItem
            onCloseRequested: root.closePopup()
          }

          RadialMenu {
            screen: perScreen.modelData
            theme: root
            menu: root.radialMenu
            item: root.radialItem
            stickX: root.radialX
            stickY: root.radialY
            visible: !!root.radialMenu && root.radialScreen === perScreen.modelData.name
          }

          OnScreenKeyboard {
            id: keyboardWindow
            screen: perScreen.modelData
            theme: root
            open: root.keyboardScreen === perScreen.modelData.name
            onCloseRequested: root.keyboardScreen = ""
          }

          MediaPanel {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            button: barWindow.songCell
            visible: root.popup === "media" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
          }

          SpotifyMenu {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            button: barWindow.songCell
            visible: root.popup === "spotify" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
          }

          NotificationPopups {
            screen: perScreen.modelData
            theme: root
            toasts: root.toasts
            visible: root.toasts.length > 0 && root.toastScreen === perScreen.modelData.name
          }

          LevelPopup {
            screen: perScreen.modelData
            theme: root
            kind: root.levelKind
            visible: root.levelScreen === perScreen.modelData.name
          }

          QuickPanel {
            id: quickPanel
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            visible: root.popup === "quick" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
            Connections {
                target: root
                function onPanelStep(by) { quickPanel.stepTab(by) }
            }
          }

          SettingsMenu {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            visible: root.popup === "settings" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
          }

          ScreenshotMenu {
            screen: perScreen.modelData
            theme: root
            bar: barWindow
            visible: root.popup === "screenshot" && root.popupScreen === perScreen.modelData.name
            onCloseRequested: root.closePopup()
          }

          Bar {
            id: barWindow
            screen: perScreen.modelData
            theme: root
            keyboard: keyboardWindow
          }
        }
    }
}
