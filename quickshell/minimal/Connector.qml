// Networks and Bluetooth devices the settings are connecting to. Not in their pages, because it has
// to go on when the menu is closed halfway.
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking

Scope {
    id: connector

    function put(map, name, value) {
        const m = Object.assign({}, map)
        if (value) m[name] = value; else delete m[name]
        return m
    }

    // ---- Wi-Fi ----
    property var errors: ({})       // network name -> why connecting failed
    property var added: ({})        // networks that are being connected to for the first time
    signal refused(string name)     // the password was probably wrong

    function setError(name, text) { errors = put(errors, name, text) }
    function setAdded(name, yes) { added = put(added, name, yes) }
    function usesPassword(n) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(n.security)
    }

    function failed(n, reason) {
        if (reason === ConnectionFailReason.WifiNetworkLost) setError(n.name, "Network not found")
        else if (usesPassword(n)) { setError(n.name, "Couldn't connect, check the password"); refused(n.name) }
        else setError(n.name, "Couldn't connect")
        // NetworkManager already saved it: don't keep a network that never worked
        if (added[n.name]) { setAdded(n.name, false); n.forget() }
    }

    Instantiator {
        model: Networking.devices.values.find(d => d.type === DeviceType.Wifi)?.networks ?? null
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectionFailed(reason) { connector.failed(modelData, reason) }
            function onConnectedChanged() {
                if (!modelData.connected) return
                connector.setAdded(modelData.name, false)
                connector.setError(modelData.name, "")
            }
        }
    }

    // ---- Bluetooth ----
    // Pairing started here, by address: "pending" until it ends, "failed" if it didn't pair
    property var pairState: ({})
    function setPairState(address, state) { pairState = put(pairState, address, state) }

    // Connects a device once the pairing started here succeeds, and notes failures
    Instantiator {
        model: Bluetooth.defaultAdapter?.devices ?? null
        delegate: Connections {
            required property BluetoothDevice modelData
            target: modelData
            function onPairingChanged() {
                const d = modelData
                if (d.pairing || connector.pairState[d.address] !== "pending") return
                connector.setPairState(d.address, d.paired ? null : "failed")
                if (d.paired && !d.connected) d.connect()
            }
        }
    }
}
