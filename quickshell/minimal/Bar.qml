// The bar of one screen: start button, workspaces and the playing song | date and clock | tray,
// notifications, memory, controller battery, battery and quick access. Cells are as high as the bar; one that stands
// for a level (song position, memory, battery) fills up with it.
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: bar

    required property var theme
    required property var keyboard          // the on-screen keyboard, for the popups' focus grabs
    readonly property alias songCell: song  // the song and Spotify menus line up with it
    readonly property string name: screen?.name ?? ""
    readonly property var settings: theme.settings
    readonly property int textSize: theme.onDeck ? 16 : 15

    anchors { top: true; left: true; right: true }
    implicitHeight: theme.barHeight
    color: theme.barSheet
    surfaceFormat.opaque: false             // or it stays opaque when that colour becomes see-through later
    WlrLayershell.namespace: "quickshell-bar"

    function isOpen(popup) { return theme.popup === popup && theme.popupScreen === name }

    component Label: Text {
        color: bar.theme.fg
        textFormat: Text.PlainText
        font { family: bar.theme.font; pixelSize: bar.textSize; weight: Font.Medium }
    }

    // As high as the bar, filled while what it opens is open
    component BarButton: Rectangle {
        id: button
        property bool on: false
        readonly property color ink: on ? bar.theme.bg : bar.theme.fg
        property alias buttons: area.acceptedButtons
        signal clicked(var mouse)
        height: bar.height
        color: on ? bar.theme.accent : area.containsMouse ? bar.theme.barCell : "transparent"
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onClicked: mouse => button.clicked(mouse)
        }
    }

    // Icon and text on a cell that fills up
    component LevelCell: Fill {
        id: cell
        property string icon
        property string text
        height: bar.height
        theme: bar.theme
        radius: 0
        color: bar.theme.barCell
        face: Item {
            readonly property color ink: parent?.ink ?? "white"
            Row {
                anchors.centerIn: parent
                spacing: 6
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    theme: bar.theme; text: cell.icon; size: 16; color: parent.parent.ink
                }
                Label { anchors.verticalCenter: parent.verticalCenter; text: cell.text; color: parent.parent.ink; font.features: ({ tnum: 1 }) }
            }
        }
    }

    component ControllerCell: LevelCell {
        property int percent
        property bool charging
        width: 76
        icon: charging ? "󰨢" : "󰊗"
        text: percent + "%"
        value: percent / 100
        fillColor: !charging && percent <= 20 ? bar.theme.red : bar.theme.accent
    }

    // ---- Left ----
    Row {
        id: left
        anchors.left: parent.left

        BarButton {
            width: bar.theme.onDeck ? 56 : 44
            on: bar.isOpen("menu")
            onClicked: bar.theme.togglePopup("menu", bar.name)
            Glyph { anchors.centerIn: parent; theme: bar.theme; text: bar.theme.onDeck ? "󰺷" : "󰣇"; size: bar.theme.onDeck ? 22 : 18; color: parent.ink }
        }

        // Workspaces on this bar's monitor
        Repeater {
            model: Hyprland.workspaces
            BarButton {
                required property HyprlandWorkspace modelData
                visible: modelData.id > 0   // hide special workspaces
                    && modelData.monitor?.name === bar.name
                width: bar.theme.onDeck ? 48 : 32
                on: modelData.active
                onClicked: modelData.activate()
                Label { anchors.centerIn: parent; text: parent.modelData.id; color: parent.ink; font.weight: Font.DemiBold }
            }
        }

        Item { width: 12; height: 1 }

        // The playing song: its icon plays and pauses, the rest opens its menu (right click: Spotify).
        // Without a player it opens Spotify.
        Fill {
            id: song
            readonly property var player: bar.theme.activePlayer
            readonly property bool spotify: bar.theme.has("spotify")
            readonly property string text: player ? [player.trackTitle || player.identity, player.trackArtist].filter(t => t).join(", ") : "Spotify"
            // up to the clock, so a long title never runs into it
            readonly property real room: bar.width / 2 - middle.width / 2 - 16 - x
            visible: bar.settings.get("barSong") && (!!player || spotify)
            width: player ? Math.max(0, Math.min(300, room)) : 108
            height: bar.height
            theme: bar.theme
            radius: 0
            color: songArea.containsMouse || bar.isOpen("media") || bar.isOpen("spotify") ? bar.theme.surface2 : bar.theme.barCell
            value: player?.lengthSupported && player.length > 0 ? player.position / player.length : 0
            face: Item {
                readonly property color ink: parent?.ink ?? "white"
                Glyph {
                    id: songIcon
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    theme: bar.theme
                    text: !song.player ? "󰓇" : bar.theme.musicPlaying ? "󰏤" : "󰐊"
                    size: 18
                    color: parent.ink
                }
                Label {
                    anchors { left: songIcon.right; leftMargin: 8; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    text: song.text
                    elide: Text.ElideRight
                    color: parent.ink
                }
            }

            // MPRIS doesn't push position updates
            Timer {
                running: song.visible && bar.theme.musicPlaying
                interval: 1000; repeat: true
                onTriggered: song.player?.positionChanged()
            }
            MouseArea {
                id: songArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (song.player && mouse.button === Qt.LeftButton && mouse.x < 36) song.player.togglePlaying()
                    else if (song.spotify && (!song.player || mouse.button === Qt.RightButton)) bar.theme.togglePopup("spotify", bar.name)
                    else bar.theme.togglePopup("media", bar.name)
                }
            }
        }
    }

    // ---- Middle ----
    Row {
        id: middle
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
        spacing: 12
        Label {
            visible: bar.settings.get("barDate")
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(bar.theme.now, bar.width < 1400 ? "ddd d MMM" : "dddd d MMMM")
            color: bar.theme.barTransparency > 30 ? bar.theme.fg : bar.theme.dim
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(bar.theme.now, bar.theme.timeFormat)
            font { pixelSize: 19; weight: Font.DemiBold; features: ({ tnum: 1 }) }
        }
    }

    // ---- Right ----
    Row {
        anchors.right: parent.right

        // System tray (Discord, Steam, ...): left click activates, right click opens its menu,
        // middle click secondary-activates, scroll is passed to the app
        Repeater {
            model: bar.settings.get("barTray") ? SystemTray.items : null

            BarButton {
                id: trayItem
                required property SystemTrayItem modelData
                width: bar.theme.onDeck ? 40 : 30
                buttons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: bar.theme.onDeck ? 20 : 17
                    // some apps (Discord/Electron) send "name?path=/dir" instead of a theme icon
                    source: {
                        let icon = trayItem.modelData.icon
                        if (icon.includes("?path=")) {
                            const [name, path] = icon.split("?path=")
                            icon = "file://" + path + "/" + name.slice(name.lastIndexOf("/") + 1)
                        }
                        return icon
                    }
                    // symbolic icons (Deskflow) are one dark colour meant to be tinted by the
                    // panel: paint them in the text colour or they vanish on the bar
                    layer.enabled: /-symbolic($|\?)/.test(trayItem.modelData.icon)
                    layer.effect: MultiEffect {
                        brightness: 1
                        colorization: 1
                        colorizationColor: bar.theme.fg
                    }
                }
                function showMenu() {
                    bar.theme.toggleTrayMenu(modelData, bar.name, mapToItem(null, 0, 0).x, width)
                }
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && modelData.onlyMenu)) {
                        if (modelData.hasMenu) showMenu()
                    } else if (mouse.button === Qt.LeftButton) {
                        modelData.activate()
                    } else {
                        modelData.secondaryActivate()
                    }
                }
                WheelHandler { onWheel: event => trayItem.modelData.scroll(event.angleDelta.y / 120, false) }
            }
        }

        // Notifications: click opens them, right click toggles do not disturb
        BarButton {
            width: bellRow.width + 24
            on: bar.theme.historyOpen && bar.theme.popupScreen === bar.name
            buttons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) bar.theme.setDnd(!bar.theme.dnd)
                else bar.theme.toggleHistory(bar.name)
            }
            Row {
                id: bellRow
                anchors.centerIn: parent
                spacing: 4
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    theme: bar.theme; text: bar.theme.dnd ? "󰂛" : "󰂚"; size: 18
                    color: parent.parent.ink
                }
                Label {
                    visible: bar.theme.unread > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: bar.theme.unread
                    color: parent.parent.ink
                    font.weight: Font.DemiBold
                }
            }
        }

        // MemTotal is a bit under the installed amount (firmware/GPU reserve), so it is rounded up
        // to an even GB (14.5 -> 16)
        LevelCell {
            readonly property int installed: Math.ceil(bar.theme.memTotal / 1048576 / 2) * 2
            visible: bar.theme.memTotal > 0 && bar.settings.get("barMemory")
            width: 136
            icon: "󰍛"
            text: (bar.theme.memUsed / 1048576).toFixed(1) + " of " + installed + " GB"
            value: bar.theme.memTotal > 0 ? bar.theme.memUsed / bar.theme.memTotal : 0
            fillColor: value >= 0.9 ? bar.theme.red : bar.theme.accent
        }

        // The Steam Controller, whose battery only deckbuttons can read, and other wireless
        // controllers (PlayStation, Xbox, ...), which the kernel or Bluetooth reports to UPower
        ControllerCell {
            visible: bar.settings.get("barController") && bar.theme.controllerBattery >= 0
            percent: bar.theme.controllerBattery
            charging: bar.theme.controllerCharging
        }
        Repeater {
            model: bar.settings.get("barController") ? UPower.devices : null
            ControllerCell {
                required property UPowerDevice modelData
                visible: modelData.type === UPowerDeviceType.GamingInput && modelData.isPresent
                         // not twice, should the kernel learn to read the Steam Controller
                         && !(bar.theme.controllerBattery >= 0 && modelData.model.includes("Steam"))
                percent: Math.round(modelData.percentage * 100)
                charging: modelData.state === UPowerDeviceState.Charging
                          || modelData.state === UPowerDeviceState.PendingCharge
                          || modelData.state === UPowerDeviceState.FullyCharged
            }
        }

        LevelCell {
            readonly property var battery: UPower.displayDevice
            readonly property int percent: Math.round(battery.percentage * 100)
            // Plugged in = not on battery. UPower.onBattery also covers the Deck's
            // "pending charge" / "not charging" states near full, which state alone misses.
            // Hidden on desktops (no laptop battery).
            readonly property bool charging: !UPower.onBattery
                                             || battery.state === UPowerDeviceState.Charging
                                             || battery.state === UPowerDeviceState.PendingCharge
                                             || battery.state === UPowerDeviceState.FullyCharged
            visible: battery.isLaptopBattery
            width: 84
            icon: charging ? "󰂄" : percent > 60 ? "󰁹" : percent > 20 ? "󰁾" : "󰂃"
            text: percent + "%"
            value: battery.percentage
            fillColor: !charging && percent <= 20 ? bar.theme.red : bar.theme.accent
        }

        BarButton {
            width: bar.theme.onDeck ? 56 : 48
            on: bar.isOpen("quick") && !bar.theme.historyOpen
            onClicked: bar.theme.toggleQuick(bar.name)
            Glyph { anchors.centerIn: parent; theme: bar.theme; text: "󰘮"; size: 20; color: parent.ink }
        }
    }
}
