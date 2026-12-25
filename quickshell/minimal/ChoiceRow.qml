// Pick one of a few options, shown next to each other. Left and right with the D-pad.
import QtQuick
import QtQuick.Layouts

MenuRow {
    id: row

    property string title
    property string detail
    property var options: []            // names
    property int index: -1
    signal chosen(int index)

    hoverable: false
    function adjust(by) {
        const i = Math.max(0, Math.min(options.length - 1, index + by))
        if (i !== index) chosen(i)
        return true
    }

    RowLayout {
        anchors { fill: parent; leftMargin: row.title ? 16 : 0 }
        spacing: 0
        ColumnLayout {
            visible: row.title !== ""
            Layout.fillWidth: true
            spacing: 0
            Text {
                Layout.fillWidth: true
                text: row.title
                color: row.theme.fg
                elide: Text.ElideRight
                font { family: row.theme.font; pixelSize: 16; weight: Font.DemiBold }
            }
            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: row.detail
                color: row.theme.dim
                elide: Text.ElideRight
                font { family: row.theme.font; pixelSize: 14 }
            }
        }
        Repeater {
            model: row.options
            Rectangle {
                id: option
                required property string modelData
                required property int index
                readonly property bool on: index === row.index
                Layout.fillHeight: true
                Layout.fillWidth: row.title === ""
                Layout.preferredWidth: row.title === "" ? 1 : -1
                implicitWidth: Math.max(76, name.implicitWidth + 28)
                topLeftRadius: index === 0 && row.title === "" ? row.radius : 0
                bottomLeftRadius: topLeftRadius
                topRightRadius: index === row.options.length - 1 ? row.radius : 0
                bottomRightRadius: topRightRadius
                color: on ? row.theme.accent : optionArea.containsMouse ? row.theme.surface2 : "transparent"
                Rectangle {
                    visible: option.index > 0 || row.title !== ""
                    width: 2; height: parent.height
                    color: row.theme.sheet
                }
                Text {
                    id: name
                    anchors.centerIn: parent
                    text: option.modelData
                    color: option.on ? row.theme.bg : row.theme.fg
                    font { family: row.theme.font; pixelSize: 16; weight: Font.DemiBold }
                }
                MouseArea {
                    id: optionArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: row.chosen(option.index)
                }
            }
        }
    }
}
