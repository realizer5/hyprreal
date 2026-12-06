pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "../../theme"

// Status notifier icons only. Like Waybar, this takes no space when no app has
// registered a tray item — there is no permanent tray button.
Column {
    id: root

    width: Theme.barThickness
    spacing: Theme.barSpacing

    Repeater {
        model: SystemTray.items

        delegate: Item {
            id: item

            required property SystemTrayItem modelData

            width: root.width
            height: Theme.barButtonWidth

            // Status enum: Passive=0, Active=1, NeedsAttention=2.
            readonly property bool attention: modelData.status === 2

            Image {
                id: icon
                anchors.centerIn: parent
                width: 18
                height: 18
                source: modelData.icon || ""
                visible: modelData.icon !== ""
                fillMode: Image.PreserveAspectFit
                smooth: true
                opacity: mouse.containsMouse || menuAnchor.visible ? 1 : (item.attention ? 0.95 : 0.75)
            }

            Text {
                anchors.centerIn: parent
                visible: icon.status !== Image.Ready
                // App initial when the icon theme has no matching icon.
                text: {
                    const title = modelData.tooltipTitle || modelData.title || modelData.id || ""
                    return title ? title.charAt(0).toUpperCase() : "▤"
                }
                color: mouse.containsMouse ? Theme.highlightBlue : Theme.textSecondary
                font.family: Theme.fontFamilyAlt
                font.pointSize: Theme.fontSizePrimary
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.top: parent.top
                anchors.topMargin: 10
                width: 5
                height: 5
                radius: width / 2
                color: Theme.highlightOrange
                visible: item.attention
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: event => {
                    if (event.button === Qt.MiddleButton) {
                        item.modelData.secondaryActivate()
                    } else if (item.modelData.hasMenu && item.modelData.menu) {
                        menuAnchor.open()
                    } else if (event.button === Qt.LeftButton) {
                        item.modelData.activate()
                    }
                }
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => item.modelData.scroll(event.angleDelta.y / 120, false)
            }

            QsMenuAnchor {
                id: menuAnchor

                menu: item.modelData.menu
                anchor.item: item
                anchor.edges: Edges.Top | Edges.Right
                anchor.gravity: Edges.Top | Edges.Right
                anchor.margins.left: Theme.edgeMargin
                anchor.adjustment: PopupAdjustment.Slide
            }
        }
    }
}
