// What is in the settings menu: sections with rows, as data, so that the search in the settings and
// in the start menu can go through them. SettingsMenu.qml draws them.
//   level    get/set, from, to, step, text(value)
//   toggle   get/set
//   choice   get/set, options: [[name, value], ...] or a function returning them
//   list     the same as a choice, for more options than fit in a row: they open below it
//   action   value() on the right, run()
//   head     a heading
// `detail` can be a function too, and `when` hides a row. A section's `page` is a QML file with rows of
// its own (networks, devices), drawn above its rows, or under them with `pageLast`; `editor` is for
// shortcuts, which fill the section with KeybindsEditor. `words` are extra search terms.
// The quick access panel shows sections too, so that its arrows don't lead to another menu.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "displays.js" as Displays

Scope {
    id: model

    required property var theme
    readonly property var settings: theme.settings
    readonly property bool deck: theme.onDeck
    readonly property bool open: theme.popup === "settings" || theme.panelPage !== ""
    readonly property string section: theme.panelPage || theme.settingsSection
    readonly property Connector connector: Connector {}

    function stored(key, extra) {
        return Object.assign({ get: () => settings.get(key), set: v => settings.set(key, v) }, extra)
    }
    function level(key, label, from, to, step, text, extra) {
        return stored(key, Object.assign({ type: "level", label, from, to, step, text }, extra))
    }
    function toggle(key, label, detail, extra) { return stored(key, Object.assign({ type: "toggle", label, detail }, extra)) }
    function choice(key, label, options, detail, extra) {
        return stored(key, Object.assign({ type: "choice", label, options, detail }, extra))
    }
    function head(label, extra) { return Object.assign({ type: "head", label }, extra) }
    function percent(v) { return Math.round(v) + "%" }
    function pixels(v) { return v + " px" }

    readonly property var sections: [
        { id: "network", name: "Network", group: "This computer", page: "NetworkPage.qml", words: "wi-fi wifi wireless internet", rows: [] },
        { id: "bluetooth", name: "Bluetooth", page: "BluetoothPage.qml", words: "pair headphones controller devices", rows: [] },
        { id: "sound", name: "Sound", page: "SoundPage.qml", words: "volume microphone speakers output input audio", rows: [] },
        { id: "displays", name: "Displays", page: "DisplaysPage.qml", words: "screen monitor resolution arrange move position", rows: [
            { type: "choice", label: "Position", options: [["Left", "left"], ["Right", "right"], ["Above", "above"], ["Below", "below"]],
              detail: () => otherPlaces.length === 1 ? "Next to " + otherPlaces[0].name : "Next to the others",
              get: () => place && otherPlaces.length ? Displays.sideOf(place, otherPlaces) : null,
              set: v => moveMonitors(Displays.arrange(otherPlaces).concat([Displays.toSide(place, Displays.arrange(otherPlaces), v)])),
              when: () => otherPlaces.length > 0 },
            { type: "list", label: "Resolution", options: () => sizeOptions, detail: "Asks if you want to keep it",
              get: () => monitor ? sizeText(monitor) : null, set: v => tryResolution(v), when: () => sizeOptions.length > 1 },
            { type: "choice", label: "Refresh rate", options: () => rateOptions, detail: "Asks if you want to keep it",
              get: () => monitorSetting("mode"), set: v => tryMonitor({ mode: v }), when: () => rateOptions.length > 0 },
            { type: "choice", label: "Size of everything", options: () => scaleOptions,
              get: () => monitorSetting("scale"), set: v => tryMonitor({ scale: v }), when: () => scaleOptions.length > 0 },
            { type: "level", label: "Brightness", from: 10, to: 100, step: 5, text: percent,
              get: () => theme.brightness, set: v => theme.setBrightness(v), when: () => theme.brightnessMax > 0 },
            { type: "level", label: "Monitor brightness", from: 0, to: 100, step: 5, text: percent,
              get: () => theme.monitorBrightness, set: v => theme.setMonitorBrightness(v), when: () => theme.monitorBrightness >= 0 },
            { type: "toggle", label: "Night light", detail: "Warmer colours for the evening",
              get: () => theme.nightLight, set: v => theme.setNightLight(v), when: () => theme.nightLightAvailable },
            stored("nightWarmth", { type: "level", label: "Night light warmth", from: 0, to: 100, step: 5, text: percent,
              get: () => Math.round((6500 - settings.get("nightWarmth")) / 45), set: v => settings.set("nightWarmth", 6500 - v * 45),
              when: () => theme.nightLightAvailable }),
        ] },
        { id: "power", name: "Power", words: "battery energy", rows: [
            { type: "choice", label: "Power mode",
              options: [["Saver", PowerProfile.PowerSaver], ["Balanced", PowerProfile.Balanced]]
                  .concat(PowerProfiles.hasPerformanceProfile ? [["Performance", PowerProfile.Performance]] : []),
              get: () => PowerProfiles.profile, set: v => PowerProfiles.profile = v },
            choice("screenOff", "Turn the screen off after", [["5 min", 5], ["15 min", 15], ["30 min", 30], ["Never", 0]], "Not while a video plays"),
            choice("sleepAfter", "Sleep after", [["30 min", 30], ["1 hour", 60], ["2 hours", 120], ["Never", 0]], "Not while music or a video plays"),
        ].concat(deck ? [choice("powerButton", "Power button", [["Sleep", "sleep"], ["Ask", "ask"], ["Shut down", "off"]], "Ask opens the quick access panel")] : []) },
        { id: "input", name: deck ? "Touch and buttons" : "Mouse and keyboard", words: "pointer touchpad trackpad", rows: [
            toggle("steamButton", "Steam button opens the start menu", "", { when: () => theme.has("deck-menu") }),
            level("stickStep", "Brightness speed with the left stick", 1, 10, 1, v => String(v), { when: () => theme.has("deck-menu") }),
            level("sensitivity", "Mouse speed", -1, 1, 0.1, v => Math.round((v + 1) * 50) + "%"),
            toggle("acceleration", "Mouse acceleration", "Faster movements go further"),
            toggle("naturalScroll", "Natural scrolling", "The page follows your fingers"),
            choice("accents", "Keyboard layout", [["US", false], ["US with accents", true]], "With accents, ' then e types é"),
        ] },
        { id: "look", name: "Look", group: "Dotfiles", page: "LookPage.qml", words: "theme colors wallpaper background appearance", rows: [
            choice("scheme", "Colours from the wallpaper", [["Calm", "scheme-tonal-spot"], ["Vivid", "scheme-vibrant"], ["Grey", "scheme-neutral"]]),
            level("barTransparency", "Bar transparency", 0, 70, 5, percent),
            level("menuTransparency", "Menu transparency", 0, 70, 5, percent),
            toggle("blur", "Blur", deck ? "Behind anything see-through. Uses more battery" : "Behind anything see-through"),
            level("radius", "Rounded corners", 0, 20, 1, v => v ? v + " px" : "Square"),
            level("gaps", "Space between windows", 0, 24, 2, pixels),
            toggle("shadows", "Shadows", deck ? "Uses more battery" : ""),
            toggle("animations", "Animations"),
            toggle("visualizer", "Music bars on the wallpaper"),
        ] },
        { id: "bar", name: "Bar", words: "top panel clock time", rows: [
            head("Show on the bar"),
            toggle("barSong", "Playing song"),
            toggle("barDate", "Date"),
            toggle("barTray", "App icons", "Apps that keep running in the background"),
            toggle("barMemory", "Memory"),
            toggle("barController", "Controller battery", "While a controller is on"),
            head("Clock"),
            toggle("clock12", "12-hour clock", "3:05 PM instead of 15:05, also on notifications"),
        ] },
        { id: "modules", name: "Modules", words: "features install", rows: moduleRows },
        { id: "shortcuts", name: "Shortcuts", words: "keybinds keys keyboard change", editor: true, rows: [] },
    ].concat(["fans", "mouse-rgb", "sk80", "cooler-lcd"].some(m => theme.has(m)) ? [
        { id: "lights", name: theme.has("cooler-lcd") ? "Lights and cooler" : "Lights", words: "rgb fans led lcd cooler screen",
          page: theme.has("cooler-lcd") ? "CoolerPage.qml" : "", pageLast: true, rows: [
            { type: "level", label: "Case fans", from: 0, to: 100, step: 5, text: percent,
              get: () => theme.fanBrightness, set: v => theme.setFanBrightness(v), when: () => theme.fanBrightness >= 0 },
            toggle("mouseLight", "Mouse light", "In the colour of the wallpaper", { when: () => theme.has("mouse-rgb") }),
            toggle("keyboardLight", "Keyboard light", "In the colour of the wallpaper", { when: () => theme.has("sk80") }),
        ] }] : [], [
        { id: "updates", name: "Updates", words: "upgrade packages git", rows: [
            { type: "action", label: "Dotfiles", detail: () => dotfilesText, value: () => behind > 0 ? "Update" : "",
              run: () => { if (behind > 0) terminal('cd "$1" && git pull --ff-only && ./install.sh --yes', [repoPath]) } },
            { type: "action", label: "Packages", detail: () => packagesText, value: () => packages > 0 ? "Update" : "",
              run: () => { if (packages > 0) terminal('if command -v paru; then paru -Syu; elif command -v yay; then yay -Syu; else sudo pacman -Syu; fi') } },
            { type: "action", label: "Quickshell", detail: () => rebuildText, value: () => rebuild > 0 ? "Rebuild" : "",
              run: () => { if (rebuild > 0) terminal("qs-rebuild") }, when: () => rebuild >= 0 },
            { type: "action", label: "Look again", icon: "󰑐", value: () => "", run: () => check() },
        ] },
    ])

    function byId(id) { return sections.find(s => s.id === id) ?? sections[0] }
    function shown(row) { return !row.when || row.when() }

    // Rows (and whole sections) whose name has the words in it: [{ section, label }]
    function search(query) {
        const words = query.trim().toLowerCase().split(/\s+/).filter(w => w)
        if (!words.length) return []
        const hit = text => words.every(w => text.toLowerCase().includes(w))
        const found = []
        for (const s of sections) {
            if (hit(s.name + " " + s.words)) found.push({ section: s, label: s.name })
            for (const r of s.rows)
                if (r.type !== "head" && shown(r) && hit(r.label)) found.push({ section: s, label: r.label })
        }
        return found.slice(0, 30)
    }

    // The folder this shell runs from is linked, so its real path is in the repo
    Process {
        running: true
        command: ["sh", "-c", 'dirname "$(dirname "$(readlink -f "$1")")"', "sh", Quickshell.shellDir]
        stdout: StdioCollector { onStreamFinished: model.repoPath = text.trim() }
    }
    property string repoPath: ""

    // Runs a command where it can ask for a password, and keeps its output on screen
    function terminal(script, args = []) {
        theme.closePopup()
        Quickshell.execDetached(["kitty", "-e", "bash", "-c",
            script + '\necho; read -n1 -rsp "Done. Press any key to close this window."', "bash"].concat(args))
    }

    // ---- Displays ----
    property var monitors: []           // from hyprctl, by name
    property string picked: ""          // name of the monitor the rows are about
    readonly property var monitor: monitors.find(m => m.name === picked) ?? monitors[0] ?? null
    property int secondsLeft: 0         // until a display setting goes back

    onOpenChanged: if (open) refresh()
    onSectionChanged: if (open) refresh()
    function refresh() {
        if (section === "displays") { picked = picked || theme.popupScreen; monitorReader.running = true }
        else if (section === "modules") moduleReader.running = true
        else if (section === "updates" && !checked) check()
    }
    Process {
        id: monitorReader
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                // without the headless display of a MoonDeck stream (scripts/streamdisplay)
                try { model.monitors = JSON.parse(text).filter(m => m.name !== "MOONDECK").sort((a, b) => a.name < b.name ? -1 : 1) } catch (e) { console.warn("monitors:", e) }
            }
        }
    }
    Timer { id: monitorSettle; interval: 1500; onTriggered: monitorReader.running = true }

    function modeText(m) { return m.width + "x" + m.height + "@" + m.refreshRate.toFixed(2) }
    function sizeText(m) { return m.width + "x" + m.height }
    // The monitor's modes with this resolution, slowest first: [[Hz, mode], ...]
    function ratesOf(m, size) {
        const rates = {}
        for (const mode of (m.availableModes ?? [])) {
            const [, s, rate] = mode.match(/^(\d+x\d+)@([\d.]+)Hz$/) ?? []
            if (s === size) rates[Math.round(Number(rate))] = size + "@" + rate
        }
        return Object.entries(rates).map(([hz, mode]) => [Number(hz), mode]).sort((a, b) => a[0] - b[0])
    }
    // Largest first, without the ones too small for the menus. Named as you see them, so turned with the monitor.
    readonly property var sizeOptions: {
        const m = monitor
        if (!m) return []
        const sizes = [...new Set((m.availableModes ?? []).map(mode => mode.split("@")[0]))].map(s => s.split("x").map(Number))
        return sizes.filter(([w, h]) => Math.min(w, h) >= 720 || (w === m.width && h === m.height))
            .sort((a, b) => b[0] * b[1] - a[0] * a[1] || b[0] - a[0])
            .map(([w, h]) => [m.transform % 2 ? h + " × " + w : w + " × " + h, w + "x" + h])
    }
    // the 5 fastest: some monitors list a dozen
    readonly property var rateOptions: monitor ? ratesOf(monitor, sizeText(monitor)).slice(-5).map(([hz, mode]) => [hz + " Hz", mode]) : []
    // Hyprland only takes scales (in steps of 1/120) that leave whole pixels
    function scaleFits(w, h, k) { return w * 120 % k === 0 && h * 120 % k === 0 }
    readonly property var scaleOptions: {
        const m = monitor
        if (!m) return []
        const found = []
        for (const wanted of [120, 150, 180, 240]) {
            let best = 0
            for (let k = wanted - 20; k <= wanted + 20; k++)
                if (k >= 120 && scaleFits(m.width, m.height, k) && Math.abs(k - wanted) < Math.abs(best - wanted)) best = k
            if (best && !found.includes(best)) found.push(best)
        }
        return found.map(k => [Math.round(k / 1.2) + "%", k / 120])
    }
    function monitorSetting(key) {
        const m = monitor
        if (!m) return null
        const wanted = (settings.trial ?? settings.get("monitors"))[m.name]
        if (key === "scale") {
            const scale = wanted?.scale ?? m.scale
            return (scaleOptions.find(o => Math.abs(o[1] - scale) < 0.01) ?? [])[1] ?? null
        }
        const hz = Math.round(Number((wanted?.mode ?? modeText(m)).split("@")[1]))
        return (rateOptions.find(o => Math.round(Number(o[1].split("@")[1])) === hz) ?? [])[1] ?? null
    }
    // hyprctl rounds the scale to 2 decimals
    function scaleOf(m) {
        const wanted = (settings.trial ?? settings.get("monitors"))[m.name]?.scale
        if (wanted && Math.abs(wanted - m.scale) < 0.01) return wanted
        return [-1, 0, 1].map(d => Math.round(m.scale * 120) + d)
            .filter(k => scaleFits(m.width, m.height, k))
            .sort((a, b) => Math.abs(a / 120 - m.scale) - Math.abs(b / 120 - m.scale)).map(k => k / 120)[0] ?? m.scale
    }
    // Their places next to each other (displays.js), with changes hyprctl hasn't been asked about yet
    readonly property var places: monitors.map(m => {
        const wanted = (settings.trial ?? settings.get("monitors"))[m.name]
        const [, x, y] = wanted?.position?.match(/^(-?\d+)x(-?\d+)$/) ?? [0, m.x, m.y]
        const scale = wanted?.scale ?? scaleOf(m)
        const [wide, high] = m.transform % 2 ? [m.height, m.width] : [m.width, m.height]
        return { name: m.name, x: Number(x), y: Number(y), w: Math.round(wide / scale), h: Math.round(high / scale), pixels: wide + " × " + high }
    })
    readonly property var place: places.find(p => p.name === monitor?.name) ?? null
    readonly property var otherPlaces: places.filter(p => p !== place)

    function moveMonitors(moved) {
        const all = Displays.fromZero(moved), before = Displays.fromZero(places)
        if (before.some(p => { const q = all.find(q => q.name === p.name); return q.x !== p.x || q.y !== p.y })) tryMonitors(all)
    }
    // `change` has a new mode and/or scale for the picked monitor
    function tryMonitor(change) {
        const m = monitor
        const scale = change.scale ?? scaleOf(m)
        const [w, h] = (change.mode ?? modeText(m)).split("@")[0].split("x").map(Number)
        const [wide, high] = m.transform % 2 ? [h, w] : [w, h]
        tryMonitors(Displays.fromZero(Displays.resize(places, m.name, Math.round(wide / scale), Math.round(high / scale))), change)
    }
    // At the same refresh rate if it has that, else its fastest, and with the nearest scale that fits
    function tryResolution(size) {
        const m = monitor
        if (size === sizeText(m)) return
        const rates = ratesOf(m, size), hz = Math.round(m.refreshRate)
        const [w, h] = size.split("x").map(Number)
        const old = scaleOf(m) * 120
        let scale = 120
        for (let k = 60; k <= 480; k++)
            if (scaleFits(w, h, k) && Math.abs(k - old) < Math.abs(scale - old)) scale = k
        tryMonitor({ mode: (rates.find(r => r[0] === hz) ?? rates[rates.length - 1])[1], scale: scale / 120 })
    }
    // Hyprland gets the change at once, but it is only saved by keepMonitors()
    property var monitorsBefore: []
    function tryMonitors(at, change) {
        const wanted = settings.trial ?? settings.get("monitors")
        const all = {}
        for (const m of monitors) {
            const now = wanted[m.name], spot = at.find(p => p.name === m.name)
            all[m.name] = { mode: now?.mode ?? modeText(m), scale: now?.scale ?? scaleOf(m), transform: m.transform,
                            position: monitors.length > 1 ? spot.x + "x" + spot.y : "auto" }
            if (m.name === monitor.name) Object.assign(all[m.name], change)
        }
        if (!settings.trial) monitorsBefore = monitors
        settings.trial = all
        // The rows are right at once; monitorSettle asks hyprctl what it became
        if (change) monitors = monitors.map(m => {
            if (m.name !== monitor.name) return m
            const [w, h, hz] = all[m.name].mode.split(/[x@]/).map(Number)
            return Object.assign({}, m, { width: w, height: h, refreshRate: hz, scale: all[m.name].scale })
        })
        secondsLeft = 15
        monitorSettle.restart()
    }
    function keepMonitors() { settings.set("monitors", settings.trial); settings.trial = null; secondsLeft = 0 }
    function dropMonitors() {
        settings.trial = null; secondsLeft = 0
        monitors = monitorsBefore
        monitorSettle.restart()
    }
    Timer {
        running: model.secondsLeft > 0
        interval: 1000; repeat: true
        onTriggered: if (--model.secondsLeft === 0) model.dropMonitors()
    }

    // ---- Modules ----
    property var modules: []            // from install.sh --json
    property var wanted: ({})           // changes not applied yet: name -> on
    function moduleOn(m) { return wanted[m.name] ?? m.on }
    function setModule(m, on) {
        const w = Object.assign({}, wanted, { [m.name]: on })
        if (on) for (const c of m.conflicts) w[c] = false
        for (const other of modules) if (w[other.name] === other.on) delete w[other.name]
        wanted = w
    }
    readonly property int changedModules: Object.keys(wanted).length
    function applyModules() {
        const on = modules.filter(m => moduleOn(m)).map(m => m.name).join(",")
        wanted = ({})
        terminal('"$1/install.sh" --device "$2" --modules "$3"', [repoPath, theme.setup.device ?? "desktop", on])
    }
    readonly property var moduleRows: {
        const rows = [{ type: "action", label: "Apply the changes", detail: "Runs install.sh in a terminal, which can ask for your password",
                        icon: "󰄬", marked: true, value: () => changedModules + (changedModules === 1 ? " change" : " changes"),
                        run: () => applyModules(), when: () => changedModules > 0 }]
        const groups = []
        for (const m of modules) if (!groups.includes(m.group)) groups.push(m.group)
        for (const g of groups) {
            rows.push(head(g))
            for (const m of modules.filter(m => m.group === g))
                rows.push({ type: "toggle", label: m.title, detail: m.desc, wrap: true, get: () => moduleOn(m), set: v => setModule(m, v) })
        }
        return rows
    }
    Process {
        id: moduleReader
        command: [model.repoPath + "/install.sh", "--json"]
        stdout: StdioCollector {
            onStreamFinished: try { model.modules = JSON.parse(text).modules } catch (e) { console.warn("install.sh --json:", e) }
        }
    }

    // ---- Cooler screen ----
    function setLcdFile(path) {
        const ext = path.split(".").pop().toLowerCase()
        theme.lcdSet({ file: path, mode: ext === "gif" ? "gif"
                       : ["mp4", "mkv", "webm", "avi", "mov"].includes(ext) ? "video" : "image" })
    }
    // The file dialog takes the focus, which closes the menu: open that again afterwards
    function pickLcdFile() {
        lcdPicker.from = [theme.popup, theme.popupScreen, theme.panelPage]
        lcdPicker.running = true
    }
    Process {
        id: lcdPicker
        property var from: []
        command: [model.theme.home + "/.local/bin/tuflcd", "pick"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) model.setLcdFile(text.replace(/\n$/, "")) }
        onExited: { model.theme.openPopup(from[0], from[1]); model.theme.panelPage = from[2] }
    }

    // ---- Updates ---- (-1 = unknown)
    property int behind: -1
    property int packages: -1
    property int rebuild: -1            // 1 = Quickshell was built for another Qt
    property string gitError: ""
    property bool checked: false
    readonly property string dotfilesText: gitCheck.running ? "Looking…" : behind > 0 ? behind + (behind === 1 ? " new change" : " new changes") + " on GitHub"
        : behind === 0 ? "Up to date" : gitError
    readonly property string packagesText: packageCheck.running ? "Looking…" : packages > 0 ? packages + " can be updated"
        : packages === 0 ? "Up to date" : "Couldn't look for updates"
    readonly property string rebuildText: rebuild > 0 ? "Built for another version of Qt" : "Fits the installed Qt"
    function check() {
        checked = true
        gitCheck.running = true; packageCheck.running = true; rebuildCheck.running = true
    }
    Process {
        id: gitCheck
        environment: ({ GIT_TERMINAL_PROMPT: "0" })
        command: ["sh", "-c", 'cd "$1" || exit 1; git rev-parse -q --verify "@{u}" >/dev/null || exit 2; '
            + 'timeout 30 git fetch -q || exit 1; git rev-list --count "HEAD..@{u}"', "sh", model.repoPath]
        stdout: StdioCollector { id: gitOut }
        onExited: code => {
            model.behind = code === 0 ? parseInt(gitOut.text) : -1
            model.gitError = code === 2 ? "This branch isn't on GitHub" : "Couldn't reach GitHub"
        }
    }
    Process {
        id: packageCheck    // checkupdates (pacman-contrib) exits with 2 when there is nothing
        command: ["sh", "-c", 'out=$(timeout 60 checkupdates 2>/dev/null); code=$?; [ $code = 2 ] && echo 0 && exit; [ $code = 0 ] || exit 1; echo "$out" | wc -l']
        stdout: StdioCollector { id: packageOut }
        onExited: code => model.packages = code === 0 ? parseInt(packageOut.text) : -1
    }
    Process {
        id: rebuildCheck
        command: ["sh", "-c", "command -v qs-rebuild >/dev/null || exit 9; qs-rebuild --check >/dev/null 2>&1"]
        onExited: code => model.rebuild = code === 9 ? -1 : code
    }
}
