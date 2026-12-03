pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Hottest thermal zone, refreshed every couple of seconds. Sysfs reports
// millidegrees on most machines, so values over 1000 are divided by 1000.
Singleton {
    id: root

    readonly property int interval: 2000

    property real celsius: 0
    property bool available: false

    function parse(text) {
        let max = 0
        let found = false

        for (const line of text.split("\n")) {
            const raw = Number(line.trim())
            if (!isFinite(raw) || raw <= 0) continue
            found = true
            max = Math.max(max, raw > 1000 ? raw / 1000 : raw)
        }

        root.available = found
        root.celsius = Math.round(max * 10) / 10
    }

    Process {
        id: reader
        running: true
        command: ["sh", "-c",
            "for f in /sys/class/thermal/thermal_zone*/temp; do " +
            "[ -r \"$f\" ] && cat \"$f\"; done"]

        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Timer {
        interval: root.interval
        running: true
        repeat: true
        onTriggered: reader.running = true
    }
}
