// One icon from the Nerd Font
import QtQuick
import QtQuick.Layouts

Text {
    required property var theme
    property int size: 20
    width: size + 2                 // the glyphs differ a little in width
    Layout.preferredWidth: size + 2
    horizontalAlignment: Text.AlignHCenter
    color: theme.fg
    font { family: theme.icons; pixelSize: size }
}
