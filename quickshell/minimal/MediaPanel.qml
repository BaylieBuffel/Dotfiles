// What is playing, under the song on the bar (MPRIS: Spotify, browsers, mpv, …).
//   seek row           drag or click to jump (players that support seeking)
//   controls           shuffle, previous, play/pause, next, loop
//   other players      switch which player the bar controls (when more than one is running)
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: popup

    required property var theme   // the ShellRoot: colours/font, and activePlayer
    required property var bar
    required property Item button // the bar's song (left edge lines up with it)
    signal closeRequested()

    readonly property var player: theme.activePlayer

    // Layer-shell panel pinned top-left under the button (PopupWindows don't get clicks here)
    anchors { top: true; left: true }
    margins {
        top: 0
        left: {
            button.x; button.width; button.parent.x; bar.width
            return Math.max(0, Math.min(bar.width - implicitWidth, button.mapToItem(null, 0, 0).x))
        }
    }
    exclusiveZone: 0
    implicitWidth: 520
    implicitHeight: content.implicitHeight + theme.inset
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-media"

    HyprlandFocusGrab {
        active: popup.visible
        windows: [popup, popup.bar, popup.bar.keyboard]
        onCleared: popup.closeRequested()
    }

    onVisibleChanged: if (visible) keys.forceActiveFocus()

    // MPRIS doesn't push position updates: poll while visible and playing
    Timer {
        running: popup.visible && (popup.player?.isPlaying ?? false)
        interval: 500
        repeat: true
        onTriggered: popup.player.positionChanged()
    }

    function time(s) {
        s = Math.max(0, Math.floor(s))
        const m = Math.floor(s / 60), sec = s % 60
        return m + ":" + (sec < 10 ? "0" : "") + sec
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: popup.closeRequested()
        Keys.onSpacePressed: popup.player?.togglePlaying()
        Keys.onLeftPressed: popup.player?.previous()
        Keys.onRightPressed: popup.player?.next()
    }

    component PlayButton: MenuRow {
        property string icon
        property int size: 26
        menu: rows
        Layout.preferredWidth: 1        // equal widths
        implicitHeight: 64
        opacity: enabled ? 1 : 0.4
        Glyph { anchors.centerIn: parent; theme: popup.theme; text: parent.icon; size: parent.size; color: parent.ink }
    }
    component Label: Text {
        Layout.fillWidth: true
        visible: text !== ""
        color: popup.theme.fg
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font { family: popup.theme.font; pixelSize: 16 }
    }
    // For the MenuRows: they aren't moved through with keys here
    QtObject {
        id: rows
        readonly property var theme: popup.theme
        readonly property Item current: null
        readonly property bool wheelAdjusts: true
    }

    Sheet {
        anchors.fill: parent
        theme: popup.theme

        ColumnLayout {
            id: content
            anchors { left: parent.left; right: parent.right; top: parent.top
                      leftMargin: popup.theme.inset; rightMargin: popup.theme.inset; topMargin: popup.theme.inset }
            spacing: popup.theme.gap

            Label { visible: !popup.player; Layout.margins: 18; text: "Nothing playing"; font { pixelSize: 24; weight: Font.DemiBold } }

            RowLayout {
                visible: !!popup.player
                Layout.fillWidth: true
                spacing: 20

                ClippingRectangle {
                    implicitWidth: 200; implicitHeight: 200
                    radius: popup.theme.corner
                    color: popup.theme.surface

                    Glyph { anchors.centerIn: parent; visible: art.status !== Image.Ready; theme: popup.theme; text: "󰎆"; size: 64; color: popup.theme.dim }
                    Image {
                        id: art
                        anchors.fill: parent
                        source: popup.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        clip: true
                        asynchronous: true
                        sourceSize { width: 400; height: 400 }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: 12; Layout.bottomMargin: 10; Layout.rightMargin: 16
                    spacing: 4

                    Label {
                        text: popup.player?.trackTitle || "Unknown title"
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        lineHeight: 0.95
                        font { pixelSize: 32; weight: Font.DemiBold }
                    }
                    Label { text: popup.player?.trackArtist ?? ""; font.pixelSize: 18 }
                    Label { text: popup.player?.trackAlbum ?? ""; color: popup.theme.dim }
                    Item { Layout.fillHeight: true }
                    Label { text: popup.player?.identity ?? ""; color: popup.theme.dim }
                }
            }

            LevelRow {
                menu: rows
                readonly property real length: popup.player?.length || 1
                visible: !!popup.player && popup.player.lengthSupported && popup.player.length > 0
                enabled: popup.player?.canSeek ?? false
                title: popup.time(popup.player?.position ?? 0)
                valueText: popup.time(length)
                value: (popup.player?.position ?? 0) / length
                step: 10 / length
                onMoved: v => popup.player.position = v * length
            }

            RowLayout {
                visible: !!popup.player
                Layout.fillWidth: true
                spacing: popup.theme.gap

                PlayButton {
                    visible: popup.player?.shuffleSupported ?? false
                    icon: "󰒝"; size: 22
                    on: popup.player?.shuffle ?? false
                    onClicked: popup.player.shuffle = !popup.player.shuffle
                }
                PlayButton { icon: "󰒮"; enabled: popup.player?.canGoPrevious ?? false; onClicked: popup.player.previous() }
                PlayButton {
                    icon: popup.player?.isPlaying ? "󰏤" : "󰐊"; size: 34
                    enabled: popup.player?.canTogglePlaying ?? false
                    onClicked: popup.player.togglePlaying()
                }
                PlayButton { icon: "󰒭"; enabled: popup.player?.canGoNext ?? false; onClicked: popup.player.next() }
                PlayButton {
                    visible: popup.player?.loopSupported ?? false
                    icon: popup.player?.loopState === MprisLoopState.Track ? "󰑘" : "󰑖"; size: 22
                    on: (popup.player?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                    onClicked: {
                        const p = popup.player
                        p.loopState = p.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                                    : p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track
                                    : MprisLoopState.None
                    }
                }
            }

            // Other players (only with more than one)
            Repeater {
                model: Mpris.players.values.length > 1 ? Mpris.players : null
                SwitchRow {
                    required property MprisPlayer modelData
                    menu: rows
                    icon: modelData.isPlaying ? "󰐊" : "󰏤"
                    title: modelData.identity
                    on: modelData === popup.player
                    onClicked: popup.theme.pinnedPlayer = modelData
                }
            }

            SwitchRow {
                menu: rows
                visible: popup.theme.has("spotify")
                icon: "󰓇"; title: "Pick from Spotify"; more: true
                onClicked: popup.theme.openPopup("spotify", popup.screen.name)
            }
        }
    }
}
