pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"

// A rofi-inspired app launcher: centered, near-black and translucent, 12px
// corners, teal selection, a `::` prompt and 32px app icons. Keyboard-first.
PanelWindow {
    id: win

    signal dismissed()

    implicitWidth: 550
    implicitHeight: 440
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "cosmic-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    HyprlandFocusGrab {
        active: true
        windows: [win]
        onCleared: win.dismissed()
    }

    function handleKey(event) {
        if (event.modifiers & Qt.ControlModifier) {
            if (event.key === Qt.Key_N) {
                apps.move(1)
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_P) {
                apps.move(-1)
                event.accepted = true
                return
            }
        }

        switch (event.key) {
        case Qt.Key_Escape:
            win.dismissed()
            event.accepted = true
            return
        case Qt.Key_Down:
            apps.move(1)
            event.accepted = true
            return
        case Qt.Key_Up:
            apps.move(-1)
            event.accepted = true
            return
        case Qt.Key_PageDown:
            apps.move(5)
            event.accepted = true
            return
        case Qt.Key_PageUp:
            apps.move(-5)
            event.accepted = true
            return
        case Qt.Key_Home:
            apps.move(-1000)
            event.accepted = true
            return
        case Qt.Key_End:
            apps.move(1000)
            event.accepted = true
            return
        case Qt.Key_Return:
        case Qt.Key_Enter:
            apps.activateCurrent()
            event.accepted = true
            return
        }
    }

    // Rofi window: dark translucent glass, no border.
    Rectangle {
        anchors.fill: parent
        radius: 12
        color: Qt.alpha(Theme.bgPrimary, Theme.alphaBG)
        border.width: 0
    }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 15

        Row {
            id: inputRow
            width: parent.width
            height: 52
            spacing: 10

            // Prompt, like rofi's inputbar: no separate box or border, just
            // the search glyph and `::` sitting on the panel background.
            Item {
                id: prompt
                width: 64
                height: parent.height

                Text {
                    anchors.centerIn: parent
                    text: "\uf002  ::"
                    color: Theme.textSecondary
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.fontSizePrimary
                }
            }

            // Entry, like rofi's padded text entry: flat, no border.
            Rectangle {
                id: searchBar
                width: parent.width - prompt.width - parent.spacing
                height: parent.height
                radius: 12
                color: "transparent"
                border.width: 0

                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    focus: true
                    color: Theme.textPrimary
                    selectionColor: Qt.alpha(Theme.accentPurple, 0.45)
                    selectedTextColor: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.fontSizePrimary

                    Component.onCompleted: forceActiveFocus()
                    Keys.onPressed: event => win.handleKey(event)

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: "Search..."
                        color: Theme.textBg
                        font: input.font
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: Math.max(0, parent.height - inputRow.height - parent.spacing)

            AppsTab {
                id: apps
                anchors.fill: parent
                query: input.text
                onLaunched: win.dismissed()
            }
        }
    }
}
