pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../theme"
import "../services"
import "common"

// One HYPRREAL theme is installed, so the flyout keeps a consistent look
// but drops the multi-theme picker: active palette plus the bar toggle only.
Column {
    id: root

    readonly property int panelWidth: 320
    readonly property var dotKeys: ["bgPrimary", "textPrimary", "accentRed", "accentOrange",
        "accentYellow", "accentGreen", "accentAqua", "accentBlue", "accentPurple"]

    spacing: Theme.barSpacing

    FlyoutHeader {
        width: root.panelWidth
        title: "Theme"
        showToggle: false
    }

    // Bar background on/off ----------------------------------------------------
    Item {
        width: root.panelWidth
        height: Math.max(bgLabel.implicitHeight, bgToggle.implicitHeight)

        Text {
            id: bgLabel
            anchors.left: parent.left
            anchors.right: bgToggle.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: "Show bar background"
            color: Theme.textSecondary
            font.family: Theme.fontFamily
            font.pointSize: Theme.fontSizePrimary
        }

        ToggleSwitch {
            id: bgToggle
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: ShellSettings.barBackground
            onToggled: ShellSettings.barBackground = !ShellSettings.barBackground
        }
    }

    // Show notification popups over fullscreen applications -------------------
    Item {
        width: root.panelWidth
        height: Math.max(fullscreenLabel.implicitHeight, fullscreenToggle.implicitHeight)

        Text {
            id: fullscreenLabel
            anchors.left: parent.left
            anchors.right: fullscreenToggle.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: "Notifications over fullscreen"
            color: Theme.textSecondary
            font.family: Theme.fontFamily
            font.pointSize: Theme.fontSizePrimary
        }

        ToggleSwitch {
            id: fullscreenToggle
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: ShellSettings.notificationsOverFullscreen
            onToggled: ShellSettings.notificationsOverFullscreen =
                !ShellSettings.notificationsOverFullscreen
        }
    }

    // Active theme -------------------------------------------------------------
    Item {
        width: root.panelWidth
        height: Math.max(activeText.implicitHeight, accentDots.implicitHeight)

        Text {
            id: activeText
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: Theme.themeName
            color: Theme.accentPurple
            font.family: Theme.fontFamily
            font.pointSize: Theme.fontSizePrimary
            font.bold: true
        }

        Row {
            id: accentDots
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Repeater {
                model: root.dotKeys

                delegate: Rectangle {
                    required property string modelData

                    width: 14
                    height: 14
                    radius: 7
                    color: Theme[modelData] ?? "transparent"
                    border.width: 1
                    border.color: Qt.alpha(Theme.textBg, 0.6)
                }
            }
        }
    }

    Text {
        width: root.panelWidth
        wrapMode: Text.Wrap
        text: "The bar, flyouts and launcher all follow this palette."
        color: Theme.textBg
        font.family: Theme.fontFamily
        font.pointSize: Theme.fontSizeSmall
    }
}
