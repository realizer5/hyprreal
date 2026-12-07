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

    function cardFor(node) {
        if (!node) return ""
        // bluez_output.C4_60_0A_18_29_4F.1 -> bluez_card.C4_60_0A_18_29_4F
        const name = String(node.name ?? "")
        const m = name.match(/^(bluez_(?:output|input))\.(.+?)(?:\.\d+)?$/)
        if (!m) return ""
        return "bluez_card." + m[2]
    }

    function isBluezNode(node) {
        return String(node?.name ?? "").startsWith("bluez_")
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

    // Switch default device (and optionally a port on it) in one command.
    // For Bluetooth this also switches the card profile first (A2DP for output,
    // HSP/HFP for input) so the right endpoint exists.
    function setDefault(node, isSource, portName) {
        if (!node) return
        const card = root.cardFor(node)
        const bluez = root.isBluezNode(node)
        const port = String(portName ?? "")
        const profileCmd = !bluez ? "" :
            (isSource
                ? "pactl set-card-profile \"" + card + "\" headset-head-unit 2>/dev/null"
                  + " || pactl set-card-profile \"" + card + "\" headset-head-unit-msbc 2>/dev/null"
                  + " || pactl set-card-profile \"" + card + "\" headset-head-unit-cvsd 2>/dev/null"
                  + " || true; sleep 0.4; "
                : "pactl set-card-profile \"" + card + "\" a2dp-sink 2>/dev/null"
                  + " || pactl set-card-profile \"" + card + "\" a2dp-sink-aac 2>/dev/null"
                  + " || pactl set-card-profile \"" + card + "\" a2dp-sink-sbc_xq 2>/dev/null"
                  + " || pactl set-card-profile \"" + card + "\" a2dp-sink-sbc 2>/dev/null"
                  + " || true; sleep 0.4; ")

        applyProc.running = false
        if (isSource) {
            const portCmd = port ? "pactl set-source-port \"$name\" \"$2\" 2>/dev/null || true; " : ""
            applyProc.command = ["sh", "-c",
                profileCmd +
                "name=\"$1\"; "
                + "if ! pactl list short sources | grep -Fq \"$name\"; then "
                + "  name=$(pactl list short sources | awk '/bluez_input/{print $2; exit}'); "
                + "fi; "
                + "if [ -n \"$name\" ]; then " + portCmd + "pactl set-default-source \"$name\"; fi",
                "sh", String(node.name), port]
        } else {
            const portCmd = port ? "pactl set-sink-port \"$name\" \"$2\" 2>/dev/null || true; " : ""
            applyProc.command = ["sh", "-c",
                profileCmd +
                "name=\"$1\"; "
                + "if ! pactl list short sinks | grep -Fq \"$name\"; then "
                + "  name=$(pactl list short sinks | awk '/bluez_output/{print $2; exit}'); "
                + "fi; "
                + "if [ -n \"$name\" ]; then " + portCmd + "pactl set-default-sink \"$name\"; "
                + "for i in $(pactl list short sink-inputs | cut -f1); do pactl move-sink-input \"$i\" \"$name\"; done; fi",
                "sh", String(node.name), port]
        }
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

    // Re-read after a port/profile/default change so the UI follows.
    Process {
        id: applyProc
        command: ["sh", "-c", "exit 0"]
        onExited: root.refresh()
    }

    Timer {
        interval: 4000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
