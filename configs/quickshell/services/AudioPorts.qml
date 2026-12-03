pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// PipeWire exposes jack/route choices as ports on a single ALSA node (e.g.
// "Speakers" and "Headphones" on the one built-in card). Quickshell's PwNode
// API has no port property, so read the ports from the PulseAudio
// compatibility interface and switch them with `pactl set-*-port`.
Singleton {
    id: root

    property var sinkPorts: ({})      // node name -> [{ name, description }]
    property var sourcePorts: ({})
    property var activeSinkPort: ({}) // node name -> port name
    property var activeSourcePort: ({})

    function refresh() {
        listSinks.running = false
        listSources.running = false
        listSinks.running = true
        listSources.running = true
    }

    function parse(text, isSource) {
        const ports = {}
        const active = {}
        let name = ""
        let inPorts = false

        for (const rawLine of String(text).split("\n")) {
            const line = rawLine.trim()

            if (/^(Sink|Source) #\d+/.test(line)) {
                name = ""
                inPorts = false
                continue
            }
            if (line.startsWith("Name:")) {
                name = line.slice(5).trim()
                ports[name] = []
                continue
            }
            if (line === "Ports:") {
                inPorts = true
                continue
            }
            if (line.startsWith("Active Port:")) {
                if (name) active[name] = line.slice(12).trim()
                inPorts = false
                continue
            }
            if (!inPorts || !name) continue

            const colon = line.indexOf(":")
            if (colon < 1) continue

            const portName = line.slice(0, colon).trim()
            const description = line.slice(colon + 1).replace(/\s*\(type:.*$/, "").trim()
            ports[name].push({ name: portName, description: description })
        }

        if (isSource) {
            root.sourcePorts = ports
            root.activeSourcePort = active
        } else {
            root.sinkPorts = ports
            root.activeSinkPort = active
        }
    }

    function portsFor(node, isSource) {
        if (!node) return []
        const map = isSource ? root.sourcePorts : root.sinkPorts
        return map[node.name] || []
    }

    function activePortFor(node, isSource) {
        if (!node) return ""
        const map = isSource ? root.activeSourcePort : root.activeSinkPort
        return map[node.name] || ""
    }

    function activeDescription(node, isSource) {
        const active = root.activePortFor(node, isSource)
        if (!active) return ""
        const found = root.portsFor(node, isSource).find(p => p.name === active)
        return found ? found.description : ""
    }

    function setPort(node, port, isSource) {
        if (!node || !port || !port.name) return
        applyProc.running = false
        applyProc.command = [
            "sh", "-c",
            isSource ? "pactl set-source-port \"$1\" \"$2\"" : "pactl set-sink-port \"$1\" \"$2\"",
            "sh", String(node.name), String(port.name)
        ]
        applyProc.running = true
    }

    // Switching the global default with `pactl` (rather than a Quickshell
    // preference) makes the change visible to every app immediately. Playback
    // streams are moved too, so sound follows the newly selected device.
    function setDefault(node, isSource) {
        if (!node) return
        applyProc.running = false
        applyProc.command = isSource
            ? ["sh", "-c", "pactl set-default-source \"$1\"", "sh", String(node.name)]
            : ["sh", "-c",
               "pactl set-default-sink \"$1\" && " +
               "for i in $(pactl list short sink-inputs | cut -f1); do " +
               "pactl move-sink-input \"$i\" \"$1\"; done",
               "sh", String(node.name)]
        applyProc.running = true
    }

    Process {
        id: listSinks
        command: ["sh", "-c", "pactl list sinks 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: root.parse(text, false) }
    }

    Process {
        id: listSources
        command: ["sh", "-c", "pactl list sources 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: root.parse(text, true) }
    }

    // Re-read after a port change so the active marker follows immediately.
    Process {
        id: applyProc
        command: ["sh", "-c", "exit 0"]
        onRunningChanged: {
            if (!running && command[2] !== "exit 0") root.refresh()
        }
    }

    Timer {
        interval: 4000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
