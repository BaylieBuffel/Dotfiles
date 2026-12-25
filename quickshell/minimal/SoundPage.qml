// Sound in the settings: volume of the default output and input, and which device they are.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire

ColumnLayout {
    id: page

    required property var menu
    required property var model
    readonly property var theme: menu.theme
    spacing: theme.gap

    readonly property var devices: Pipewire.nodes.values.filter(n => n.audio && !n.isStream)

    // keep every listed device's volume/mute live while this is open
    PwObjectTracker { objects: page.devices }

    function label(node) { return node.description || node.nickname || node.name }

    function icon(node) {
        const name = (node.name + " " + label(node)).toLowerCase()
        if (!node.isSink) return name.includes("bluez") || name.includes("headset") ? "󰋎" : "󰍬"
        if (name.includes("bluez") || name.includes("headset")) return "󰋋"
        if (name.includes("headphone")) return "󰋋"
        if (name.includes("hdmi") || name.includes("displayport")) return "󰡁"
        return "󰓃"
    }

    // Volume of the default one, then the devices to pick from
    component Side: ColumnLayout {
        id: side
        required property bool output
        readonly property var current: output ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource
        readonly property var audio: current?.audio ?? null
        readonly property var nodes: page.devices.filter(n => n.isSink === output)
        Layout.fillWidth: true
        spacing: page.theme.gap

        LevelRow {
            menu: page.menu
            visible: !!side.audio
            icon: side.output ? (muted ? "󰝟" : "󰕾") : (muted ? "󰍭" : "󰍬")
            title: (side.output ? "Volume" : "Microphone") + (muted ? " (muted)" : "")
            value: side.audio?.volume ?? 0
            muted: side.audio?.muted ?? false
            iconTaps: true
            onMoved: v => side.audio.volume = v
            onClicked: side.audio.muted = !side.audio.muted
        }
        Text {
            Layout.topMargin: 12; Layout.bottomMargin: 6
            text: side.nodes.length === 0 ? (side.output ? "No speakers or headphones found" : "No microphone found")
                : side.output ? "Play through" : "Listen with"
            color: page.theme.dim
            font { family: page.theme.font; pixelSize: 17 }
        }
        Repeater {
            model: ScriptModel { values: side.nodes }
            SwitchRow {
                required property var modelData
                menu: page.menu
                icon: modelData ? page.icon(modelData) : ""
                title: modelData ? page.label(modelData) : ""
                on: modelData === side.current
                onClicked: {
                    if (side.output) Pipewire.preferredDefaultAudioSink = modelData
                    else Pipewire.preferredDefaultAudioSource = modelData
                }
            }
        }
    }
    Side { output: true }
    Item { implicitHeight: 14 }
    Side { output: false }
}
