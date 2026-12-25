import QtQuick
import Quickshell
import "../../theme"
import "../../flyouts"

// Settings button; opens the theme/settings flyout.
Text {
    id: root

    readonly property bool hovered: mouse.containsMouse

    width: Theme.barButtonWidth
    horizontalAlignment: Text.AlignHCenter
    font.family: Theme.fontFamilyAlt
    font.pointSize: Theme.fontSizePrimary
    color: hovered ? Theme.highlightBlue : Theme.textPrimary
    text: "󰒓"

    Component {
        id: flyoutComponent
        ThemeFlyout {}
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: QsWindow.window.toggleFlyout(root, flyoutComponent)
    }
}
