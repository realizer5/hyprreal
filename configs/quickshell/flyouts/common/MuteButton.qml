import QtQuick
import "../../theme"

// Mute control: a soft pink pill with a glyph and label, no border.
// Fixed height/width so switching between "Mute"/"Muted" never resizes the
// header or nudges the surrounding rows.
Rectangle {
    id: root

    property bool muted: false
    property string icon: ""
    property string mutedIcon: ""
    property string label: "Mute"
    property string mutedLabel: "Muted"
    signal clicked()

    implicitWidth: 94
    implicitHeight: 30
    radius: height / 2
    color: !enabled ? Qt.alpha(Theme.accentPurple, 0.10)
        : mouse.pressed ? Qt.alpha(Theme.accentPurple, 0.40)
        : mouse.containsMouse ? Qt.alpha(Theme.accentPurple, 0.30)
        : muted ? Qt.alpha(Theme.accentPurple, 0.26)
        : Qt.alpha(Theme.accentPurple, 0.18)
    border.width: 0
    opacity: enabled ? 1 : 0.5

    Behavior on color { ColorAnimation { duration: Theme.animDuration } }

    Row {
        anchors.centerIn: parent
        spacing: 7

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.muted ? root.mutedIcon : root.icon
            color: Theme.highlightPurple
            font.family: Theme.fontFamily
            font.pointSize: Theme.fontSizePrimary
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.muted ? root.mutedLabel : root.label
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pointSize: Theme.fontSizeSmall
            font.bold: true
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
