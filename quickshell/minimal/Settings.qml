// What was changed in the settings menu, kept in ~/.config/dotfiles/settings.json. get() falls back
// to `defaults`, so only changes are saved. Hyprland's part is also written as settings.lua, which
// hypr/settings.lua applies, followed by a `hyprctl reload`; wallcolors reads settings.json itself.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: store

    required property string folder
    required property string device
    readonly property bool deck: device === "deck"

    // The Hyprland ones repeat what looks.lua, input.lua and device-*.lua set
    readonly property var defaults: ({
        // look
        barTransparency: 0, menuTransparency: 0,    // percent
        blur: !deck, shadows: !deck, animations: true,
        radius: 0, gaps: 8,                         // pixels
        scheme: "scheme-tonal-spot",
        visualizer: true,
        // bar
        barSong: true, barDate: true, barTray: true, barMemory: true, barController: true,
        clock12: false,
        // displays: monitors = { name: { mode, scale, position, transform } }
        monitors: ({}), nightWarmth: 4000,
        // power: minutes, 0 = never
        screenOff: 0, sleepAfter: 0, powerButton: "sleep",
        // input
        sensitivity: 0, acceleration: deck, naturalScroll: false, accents: false,
        steamButton: true, stickStep: 3,
        // lights that follow the wallpaper
        mouseLight: true, keyboardLight: true,
    })
    readonly property var forHyprland: ["barTransparency", "menuTransparency", "blur", "shadows", "animations",
        "radius", "gaps", "sensitivity", "acceleration", "naturalScroll", "accents"]

    property var values: ({})
    property var trial: null        // monitors being tried out, not saved yet

    function get(key) { return values[key] ?? defaults[key] }
    function set(key, value) {
        const v = Object.assign({}, values)
        if (JSON.stringify(value) === JSON.stringify(defaults[key])) delete v[key]
        else v[key] = value
        values = v
        saving.restart()
    }
    signal saved()

    onTrialChanged: writeLua()
    // Sliders change a lot at once
    Timer {
        id: saving
        interval: 250
        onTriggered: { file.setText(JSON.stringify(store.values, null, 2) + "\n"); store.writeLua() }
    }

    FileView {
        id: file
        path: store.folder + "/settings.json"
        blockLoading: true
        printErrors: false
        onSaved: store.saved()
        onSaveFailed: console.warn("settings: couldn't save", path)
    }
    FileView {
        id: luaFile
        path: store.folder + "/settings.lua"
        blockLoading: true
        printErrors: false
        onSaved: Quickshell.execDetached(["hyprctl", "reload"])
    }

    function lua(value) {
        if (value === null || typeof value !== "object") return JSON.stringify(value)
        return "{ " + Object.entries(value).map(([k, v]) => "[" + JSON.stringify(k) + "] = " + lua(v)).join(", ") + " }"
    }
    function writeLua() {
        const v = {}
        for (const key of forHyprland) if (key in values) v[key] = values[key]
        const monitors = trial ?? get("monitors")
        if (Object.keys(monitors).length) v.monitors = monitors
        const text = "-- written by Quickshell's settings menu\nreturn {\n"
            + Object.entries(v).map(([k, x]) => "\t" + k + " = " + lua(x) + ",\n").join("") + "}\n"
        if (text !== luaFile.text() && (Object.keys(v).length || luaFile.text())) luaFile.setText(text)
    }

    Component.onCompleted: {
        try { values = JSON.parse(file.text()) } catch (e) { if (file.text()) console.warn("settings.json:", e) }
        writeLua()      // also undoes a display setting that was only being tried
    }
}
