pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../services"
import "../theme"
import "."

// Overlay notification popups used only when notificationsOverFullscreen is on.
PanelWindow {
    id: root

    required property ShellScreen modelData

    visible: ShellSettings.notificationsOverFullscreen
             && NotificationService.popups.length > 0
             && Hyprland.focusedMonitor?.name === modelData.name
    screen: modelData
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        left: true
        bottom: true
    }
    // Match the original popup location beside the left bar.
    margins.left: Theme.barThickness + Theme.edgeMargin
    margins.bottom: Theme.barButtonHeight + Theme.barSpacing + Theme.vertPadding
    implicitWidth: stack.implicitWidth
    implicitHeight: Math.max(1, stack.implicitHeight)

    WlrLayershell.namespace: "pulsar-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    Column {
        id: stack
        width: 360
        spacing: Theme.barSpacing

        Repeater {
            model: ScriptModel {
                values: NotificationService.popups
            }

            delegate: NotificationCard {
                required property var modelData
                notification: modelData
                popup: true
                width: stack.width
            }
        }
    }
}
