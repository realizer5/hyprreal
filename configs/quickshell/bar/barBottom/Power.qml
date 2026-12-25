import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../../theme"
import "../../services"
import "../../flyouts"

// Power indicator: a battery level meter with charging/plugged/on-battery
// status shown while hovered, or a power button glyph without a battery.
// Click to open the power flyout.
Gauge {
    id: root

    value: PowerService.hasBattery ? PowerService.percent : 0
    maxValue: 100
    detailText: PowerService.hasBattery ? String(PowerService.percent) : "AC"
    icon: PowerService.stateGlyph
    trackColor: Theme.accentGray
    fillColor: PowerService.hasBattery ? PowerService.levelColor : Theme.textPrimary

    Component {
        id: flyoutComponent
        PowerFlyout {}
    }

    // `qs ipc call power toggle` (Ctrl+Alt+Delete): only the bar on the focused
    // monitor responds.
    Connections {
        target: PowerService
        function onFlyoutRequested() {
            if (Hyprland.focusedMonitor?.name === QsWindow.window?.screen?.name)
                QsWindow.window.toggleFlyout(root, flyoutComponent)
        }
    }

    onClicked: QsWindow.window.toggleFlyout(root, flyoutComponent)
}
