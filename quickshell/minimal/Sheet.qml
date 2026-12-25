// Background of the bar's menus: one flat field in the bar's colour, hanging from the bar without a
// gap. Transparent as set in the settings; with rounded corners only the ones away from the bar are.
import QtQuick

Rectangle {
    id: sheet

    required property var theme
    property bool roundLeft: true   // round the bottom left / right corner (not at a screen edge)
    property bool roundRight: true

    color: theme.sheet
    bottomLeftRadius: roundLeft ? theme.radius : 0
    bottomRightRadius: roundRight ? theme.radius : 0
}
