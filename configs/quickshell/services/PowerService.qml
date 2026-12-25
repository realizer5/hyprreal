pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../theme"

// Battery state (from UPower), power profiles (from power-profiles-daemon)
// and session actions, shared by the bar's power icon and the power flyout.
Singleton {
    id: root

    // Battery ------------------------------------------------------------------
    readonly property var battery: UPower.displayDevice
    property int sysfsPercent: -1
    property string sysfsStatus: ""
    property bool sysfsPlugged: false
    readonly property bool upowerBattery: battery?.ready
        && battery.isLaptopBattery && battery.isPresent
    readonly property bool hasBattery: upowerBattery || sysfsPercent >= 0
    readonly property real level: upowerBattery ? battery.percentage : sysfsPercent / 100
    readonly property int percent: Math.round(level * 100)
    readonly property int state: upowerBattery ? battery.state : -1
    readonly property bool charging: upowerBattery
        ? (state === UPowerDeviceState.Charging || state === UPowerDeviceState.PendingCharge)
        : sysfsStatus === "Charging"
    readonly property bool full: upowerBattery
        ? state === UPowerDeviceState.FullyCharged
        : sysfsStatus === "Full"
    // Plugged in (charging, full, or holding at a charge limit).
    readonly property bool pluggedIn: upowerBattery ? !UPower.onBattery : sysfsPlugged

    readonly property string stateText: {
        if (!upowerBattery) {
            if (charging) return "Charging"
            if (pluggedIn) return "Plugged in"
            return "On battery"
        }
        switch (state) {
        case UPowerDeviceState.Charging:         return "Charging"
        case UPowerDeviceState.Discharging:      return "Discharging"
        case UPowerDeviceState.FullyCharged:     return "Fully charged"
        case UPowerDeviceState.Empty:            return "Empty"
        case UPowerDeviceState.PendingCharge:    return "Plugged in, not charging"
        case UPowerDeviceState.PendingDischarge: return "Not charging"
        }
        return pluggedIn ? "Plugged in" : "On battery"
    }

    // Fallback for systems where the UPower D-Bus service is unavailable.
    Process {
        id: sysfsBattery
        command: ["sh", "-c",
            "b=''; for x in /sys/class/power_supply/BAT*; do " +
            "[ -f \"$x/capacity\" ] && b=\"$x\" && break; done; " +
            "if [ -n \"$b\" ]; then cat \"$b/capacity\"; cat \"$b/status\"; else echo -1; echo Unknown; fi; " +
            "a=0; for x in /sys/class/power_supply/AC* /sys/class/power_supply/ADP*; do " +
            "[ -f \"$x/online\" ] && a=$(cat \"$x/online\") && break; done; echo \"$a\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                const percent = Number.parseInt(lines[0] ?? "-1")
                if (!Number.isNaN(percent)) root.sysfsPercent = percent
                root.sysfsStatus = lines[1] ?? ""
                root.sysfsPlugged = (lines[2] ?? "0").trim() === "1"
            }
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: sysfsBattery.running = true
    }

    // "Time to full: 1:05" / "Time left: 3:40", or "" when UPower has no estimate.
    readonly property string timeText: {
        if (charging && battery.timeToFull > 0) return "Time to full: " + formatDuration(battery.timeToFull)
        if (!pluggedIn && battery.timeToEmpty > 0) return "Time left: " + formatDuration(battery.timeToEmpty)
        return ""
    }

    function formatDuration(seconds) {
        const mins = Math.round(seconds / 60)
        const h = Math.floor(mins / 60)
        const m = mins % 60
        return h + ":" + (m < 10 ? "0" : "") + m
    }

    // Index 0 = empty ... 10 = full.
    readonly property var dischargingGlyphs: ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽",
                                              "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
    readonly property var chargingGlyphs:    ["󰢟", "󰢜", "󰂆", "󰂇", "󰂈",
                                              "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"]
    readonly property string powerGlyph: "󰐥"

    readonly property string glyph: {
        if (!hasBattery) return powerGlyph
        const i = Math.max(0, Math.min(10, Math.round(level * 10)))
        return (charging || full) ? chargingGlyphs[i] : dischargingGlyphs[i]
    }

    // State icon is separate from the meter: the ring shows the level while
    // this icon shows whether power is charging, connected, or discharging.
    readonly property string chargingGlyph: "󱐋"
    readonly property string pluggedGlyph: "󰚥"
    readonly property string onBatteryGlyph: "󰁹"
    readonly property string stateGlyph: {
        if (!hasBattery) return powerGlyph
        if (charging) return chargingGlyph
        if (pluggedIn) return pluggedGlyph
        return onBatteryGlyph
    }

    // Accent for the icon and the charge bar.
    readonly property color levelColor: {
        if (charging || full) return Theme.highlightGreen
        if (percent <= 10) return Theme.highlightRed
        if (percent <= 25) return Theme.highlightOrange
        return Theme.textPrimary
    }

    // Power profiles --------------------------------------------------------------
    // Quickshell doesn't say whether power-profiles-daemon exists, so ask D-Bus
    // once. Without it the profile buttons are hidden.
    property bool profilesAvailable: false

    Process {
        running: true
        command: ["sh", "-c",
            "busctl --system --no-legend --activatable list 2>/dev/null " +
            "| grep -q -e org.freedesktop.UPower.PowerProfiles -e net.hadess.PowerProfiles"]
        onExited: code => root.profilesAvailable = code === 0
    }

    // Opening the flyout from a keybind ----------------------------------------------
    //     qs ipc call power toggle
    // The power button on the focused monitor's bar opens (or closes) its flyout.
    signal flyoutRequested()

    IpcHandler {
        target: "power"
        function toggle(): void { root.flyoutRequested() }
    }

    // Session actions ---------------------------------------------------------------
    function shutdown() { Quickshell.execDetached(["systemctl", "poweroff"]) }
    function reboot()   { Quickshell.execDetached(["systemctl", "reboot"]) }

    // End the login session (works whether Hyprland was started directly or
    // through a session manager).
    function logout() {
        Quickshell.execDetached(["sh", "-c",
            'if [ -n "$XDG_SESSION_ID" ]; then loginctl terminate-session "$XDG_SESSION_ID"; else hyprctl dispatch exit; fi'])
    }

    function suspend() {
        Quickshell.execDetached(["systemctl", "suspend"])
    }
}
