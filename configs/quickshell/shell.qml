import QtQuick
import Quickshell
import Quickshell.Io
import "bar"
import "launcher"
import "services"

// Composition root: lists what runs, nothing more. Per-screen pieces go inside
// the Variants; global pieces sit beside it.
ShellRoot {
    id: root

    // One bar per monitor; Variants adds and removes bars as monitors change.
    Variants {
        model: Quickshell.screens

        Bar {}
    }

    // Launcher is a singleton, and Quickshell only creates a singleton the
    // first time something uses it. Referencing it here creates it at startup,
    // so `qs ipc call launcher toggle` works before the button is ever clicked.
    readonly property var launcher: Launcher
    // Same for the notification daemon: it has to claim the notification
    // D-Bus name at startup, before any app sends one.
    readonly property var notifications: NotificationService
    // And the Bluetooth pairing agent, so pairing requests are answered even
    // before the Bluetooth flyout has been opened.
    readonly property var bluetoothAgent: BluetoothAgent

    // Show/hide the bar from a keybind or script:
    //     qs ipc call bar toggle
    IpcHandler {
        target: "bar"

        function toggle(): void { ShellSettings.barHidden = !ShellSettings.barHidden }
        // Not named show(): `qs ipc call <target> show` runs `qs ipc show`.
        function open(): void { ShellSettings.barHidden = false }
        function close(): void { ShellSettings.barHidden = true }
    }
}
