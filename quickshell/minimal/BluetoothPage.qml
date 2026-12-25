// Bluetooth in the settings (Quickshell.Bluetooth / BlueZ).
//   click a device     connect / disconnect; an unpaired device is paired, trusted and connected
//   󰅖 on a device      forget it (needs a second tap)
// Pairing needs the `btagent` script (Dotfiles/scripts) running; shell.qml starts it.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

ColumnLayout {
    id: page

    required property var menu
    required property var model
    readonly property var theme: menu.theme
    spacing: theme.gap

    readonly property var connector: model.connector
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter?.enabled ?? false

    // Paired/connected devices first, then the rest; nameless devices found by a scan are hidden
    readonly property var devices: {
        const all = adapter?.devices?.values ?? []
        return all.filter(d => d.paired || d.connected || (d.name && d.name !== d.address
                                                            && d.name.replace(/-/g, ":") !== d.address))
                  .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired)
                                  || a.name.localeCompare(b.name))
    }

    Component.onDestruction: if (adapter?.discovering) adapter.discovering = false
    // a failed pairing from last time is no news
    Component.onCompleted: {
        for (const address in connector.pairState)
            if (connector.pairState[address] === "failed") connector.setPairState(address, null)
    }

    property string forgetting: ""    // address of the device whose 󰅖 waits for its second tap
    Timer { id: forgetTimeout; interval: 4000; onTriggered: page.forgetting = "" }
    function forget(dev) {
        if (forgetting !== dev.address) { forgetting = dev.address; forgetTimeout.restart(); return }
        forgetting = ""
        dev.forget()
    }

    function activate(dev) {
        if (dev.connected) dev.disconnect()
        else if (dev.paired) dev.connect()
        else {
            connector.setPairState(dev.address, "pending")
            if (adapter.discovering) adapter.discovering = false   // scanning makes pairing flaky
            dev.trusted = true   // lets the agent authorise its services
            dev.pair()
        }
    }

    function statusText(dev) {
        if (dev.pairing) return "Pairing…"
        if (!dev.paired && connector.pairState[dev.address] === "failed")
            return "Pairing failed. Put it in pairing mode and try again"
        switch (dev.state) {
        case BluetoothDeviceState.Connecting: return "Connecting…"
        case BluetoothDeviceState.Disconnecting: return "Disconnecting…"
        case BluetoothDeviceState.Connected:
            return dev.batteryAvailable ? "Connected, battery at " + Math.round(dev.battery * 100) + "%" : "Connected"
        }
        return forgetting === dev.address ? "Tap again to forget it" : dev.paired ? "Paired" : "New device"
    }

    SwitchRow {
        menu: page.menu
        icon: page.powered ? "󰂯" : "󰂲"
        title: "Bluetooth"
        detail: page.adapter ? "" : "This computer has no Bluetooth adapter"
        toggle: !!page.adapter
        checked: page.powered
        onClicked: if (page.adapter) page.adapter.enabled = !page.adapter.enabled
    }
    SwitchRow {
        menu: page.menu
        visible: page.powered
        icon: "󰑐"
        title: page.adapter?.discovering ? "Looking for devices…" : "Look for new devices"
        detail: "Put the device in pairing mode first"
        on: page.adapter?.discovering ?? false
        onClicked: page.adapter.discovering = !page.adapter.discovering
    }
    Text {
        visible: page.powered && page.devices.length > 0
        Layout.topMargin: 16; Layout.bottomMargin: 6
        text: "Devices"
        color: page.theme.dim
        font { family: page.theme.font; pixelSize: 17 }
    }
    Repeater {
        model: ScriptModel { values: page.powered ? page.devices : [] }
        RowLayout {
            id: entry
            required property var modelData
            readonly property bool busy: !modelData || modelData.pairing
                || modelData.state === BluetoothDeviceState.Connecting
                || modelData.state === BluetoothDeviceState.Disconnecting
            Layout.fillWidth: true
            spacing: page.theme.gap
            SwitchRow {
                menu: page.menu
                icon: {
                    const kind = entry.modelData?.icon ?? ""
                    return kind.includes("headset") || kind.includes("headphone") ? "󰋋" : kind.includes("gaming") ? "󰊗"
                        : kind.includes("keyboard") ? "󰌌" : kind.includes("mouse") ? "󰍽" : kind.includes("phone") ? "󰏲"
                        : kind.includes("audio") ? "󰓃" : "󰂯"
                }
                title: entry.modelData?.name || entry.modelData?.address || ""
                detail: entry.modelData ? page.statusText(entry.modelData) : ""
                on: entry.modelData?.connected ?? false
                value: entry.busy ? "" : on ? "Disconnect" : entry.modelData.paired ? "Connect" : "Pair"
                onClicked: if (!entry.busy) page.activate(entry.modelData)
            }
            MenuRow {   // forget (paired devices only)
                menu: page.menu
                visible: !entry.busy && entry.modelData.paired
                Layout.fillWidth: false
                implicitWidth: 54
                color: page.forgetting === entry.modelData?.address ? theme.alarm : hovered ? theme.surface2 : theme.surface
                onClicked: page.forget(entry.modelData)
                Glyph { anchors.centerIn: parent; theme: page.theme; text: "󰅖" }
            }
        }
    }
}
