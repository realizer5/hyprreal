pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import "../theme"
import "common"

// Bluetooth flyout. Scan for ten seconds; click a device to connect.
// Actions run through scripts/bt-action.sh, which uses bluetoothctl.
Column {
    id: root

    readonly property int panelWidth: 320

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter?.enabled ?? false
    readonly property var devices: adapter ? adapter.devices.values : []

    readonly property var connectedDevices: devices.filter(d => d.connected)
    // Paired devices first, then new ones; skip nameless devices nearby.
    readonly property var availableDevices: devices
        .filter(d => !d.connected && (d.paired || d.deviceName !== ""))
        .sort((a, b) => (b.paired - a.paired) || a.name.localeCompare(b.name))
        .slice(0, 12)

    // The row showing its buttons (by address); one at a time.
    property string expanded: ""
    property string busyAddress: ""
    property string actionError: ""

    function toggleExpanded(address) {
        expanded = expanded === address ? "" : address
    }

    function addr(device) {
        return device?.address ?? ""
    }

    function scriptPath() {
        return Quickshell.shellDir + "/scripts/bt-action.sh"
    }

    function runAction(address, action) {
        busyAddress = address
        actionError = ""
        actionProc.command = ["bash", scriptPath(), action, address]
        actionProc.running = true
    }

    function connectDevice(device) {
        const a = addr(device)
        if (a) runAction(a, "connect")
    }

    function disconnectDevice(device) {
        const a = addr(device)
        if (a) runAction(a, "disconnect")
    }

    function forgetDevice(device) {
        const a = addr(device)
        // Remove clears pairing/bond/trust.
        if (a) runAction(a, "forget")
    }

    function cancelPair(device) {
        // Best-effort: only meaningful while BlueZ is waiting for pairing.
        const a = addr(device)
        if (a) runAction(a, "cancel")
    }

    // Glyph for a device, from its freedesktop icon name.
    function iconFor(device) {
        const icon = device.icon ?? ""
        if (icon.includes("headset") || icon.includes("headphone")) return "󰋋"
        if (icon.startsWith("audio")) return "󰓃"
        if (icon.includes("mouse")) return "󰍽"
        if (icon.includes("keyboard")) return "󰌌"
        if (icon.includes("gaming")) return "󰊴"
        if (icon.includes("phone")) return "󰄜"
        if (icon.includes("computer")) return "󰌢"
        return "󰂯"
    }

    function statusOf(device) {
        const a = addr(device)
        if (root.busyAddress === a) return "Working..."
        if (device.state === BluetoothDeviceState.Connecting) return "Connecting..."
        if (device.state === BluetoothDeviceState.Disconnecting) return "Disconnecting..."
        if (device.connected && device.batteryAvailable) return "Battery " + Math.round(device.battery * 100) + "%"
        if (device.paired) return "Paired"
        return ""
    }

    // One bounded scan per opening; Rescan starts another ten-second scan.
    readonly property int scanDurationMs: 10000

    function startScan() {
        if (!adapter || !adapter.enabled) return
        if (!adapter.discovering) adapter.discovering = true
        scanTimer.restart()
    }

    function rescan() {
        startScan()
    }

    function stopScan() {
        scanTimer.stop()
        if (adapter && adapter.discovering) adapter.discovering = false
    }

    onPoweredChanged: powered ? startScan() : stopScan()
    Component.onCompleted: startScan()
    Component.onDestruction: {
        actionProc.running = false
        stopScan()
    }

    Timer {
        id: scanTimer
        interval: root.scanDurationMs
        repeat: false
        onTriggered: root.stopScan()
    }

    spacing: Theme.barSpacing

    FlyoutHeader {
        width: root.panelWidth
        title: "Bluetooth"
        enabled: root.adapter !== null
        checked: root.powered
        onToggled: root.adapter.enabled = !root.adapter.enabled
    }

    Text {
        width: root.panelWidth
        visible: !root.powered
        text: root.adapter === null ? "No Bluetooth adapter found" : "Bluetooth is off"
        color: Theme.textBg
        font.family: Theme.fontFamily
        font.pointSize: Theme.fontSizePrimary
    }

    Text {
        width: root.panelWidth
        visible: root.actionError !== ""
        wrapMode: Text.Wrap
        text: root.actionError
        color: Theme.highlightRed
        font.family: Theme.fontFamily
        font.pointSize: Theme.fontSizeSmall
    }

    // Connected devices ------------------------------------------------------------
    SectionLabel {
        width: root.panelWidth
        visible: root.powered && root.connectedDevices.length > 0
        text: "Connected"
    }

    Repeater {
        model: ScriptModel { values: root.powered ? root.connectedDevices : [] }

        delegate: ListRow {
            id: connectedRow
            required property var modelData

            width: root.panelWidth
            icon: root.iconFor(modelData)
            title: modelData.name
            subtitle: root.statusOf(modelData)
            active: true
            expanded: root.expanded === modelData.address
            onClicked: root.toggleExpanded(modelData.address)

            FlyoutButton {
                text: "Disconnect"
                accent: Theme.accentRed
                onClicked: root.disconnectDevice(connectedRow.modelData)
            }
        }
    }

    // Available devices --------------------------------------------------------------
    Item {
        width: root.panelWidth
        height: Math.max(availableLabel.implicitHeight, rescanButton.implicitHeight)
        visible: root.powered

        SectionLabel {
            id: availableLabel
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: scanTimer.running ? "Available · Scanning..." : "Available"
        }

        FlyoutButton {
            id: rescanButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Rescan"
            enabled: root.powered
            onClicked: root.rescan()
        }
    }

    Repeater {
        model: ScriptModel { values: root.powered ? root.availableDevices : [] }

        delegate: ListRow {
            id: availableRow
            required property var modelData

            width: root.panelWidth
            icon: root.iconFor(modelData)
            title: modelData.name
            subtitle: root.statusOf(modelData)
            expanded: availableRow.modelData.paired || availableRow.modelData.pairing
            onClicked: root.connectDevice(availableRow.modelData)

            Row {
                spacing: 8

                FlyoutButton {
                    visible: availableRow.modelData.pairing
                    text: "Cancel"
                    accent: Theme.accentGray
                    onClicked: root.cancelPair(availableRow.modelData)
                }

            }
        }
    }

    Text {
        width: root.panelWidth
        visible: root.powered && root.availableDevices.length === 0
        text: "No devices found yet"
        color: Theme.textBg
        font.family: Theme.fontFamily
        font.pointSize: Theme.fontSizeSmall
    }

    Process {
        id: actionProc
        command: []
        stdout: StdioCollector { id: actionOutput }
        stderr: StdioCollector { id: actionErrorOutput }

        onExited: exitCode => {
            root.busyAddress = ""
            if (exitCode !== 0) {
                const details = actionErrorOutput.text.trim() || actionOutput.text.trim()
                root.actionError = details || "Bluetooth action failed"
            }
        }
    }
}
