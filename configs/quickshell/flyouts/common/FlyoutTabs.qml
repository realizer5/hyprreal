import QtQuick
import "../../theme"

// Rofi-inspired segmented tabs in the bar's pink accent. Every cell keeps the
// exact same background and text color; the active one is marked only by a
// pink underline, so switching tabs never flashes or shifts the labels.
Item {
    id: root

    property var tabs: []
    property int currentIndex: 0
    signal selected(int index)

    implicitHeight: 34

    Row {
        id: row
        anchors.fill: parent
        spacing: 7

        Repeater {
            model: root.tabs

            delegate: Rectangle {
                required property string modelData
                required property int index

                readonly property bool current: index === root.currentIndex

                width: (row.width - row.spacing * Math.max(0, root.tabs.length - 1))
                    / Math.max(1, root.tabs.length)
                height: row.height
                radius: 12
                color: "transparent"
                border.width: 0

                Text {
                    anchors.centerIn: parent
                    text: parent.modelData
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.fontSizePrimary
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    width: parent.width * 0.46
                    height: 2
                    radius: 1
                    color: Theme.highlightPurple
                    visible: parent.current
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(parent.index)
                }
            }
        }
    }
}
