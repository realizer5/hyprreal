pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    // Track every node, not just the default sink/source: application streams
    // only expose isStream/audio/properties after they are tracked, and the
    // flyout's app list is built from those streams.
    PwObjectTracker {
        objects: Pipewire.nodes.values
    }

    readonly property string errorIcon: "󱆶"
    readonly property var volumeIcons: ["", "", "", "", ""]
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    // Bluetooth nodes from WirePlumber can arrive with raw IDs instead of a
    // friendly headset name. Prefer the real description/nickname and clean up
    // percent-encoding and `bluez_output.AA_BB_...` style identifiers.
    function displayLabel(node, isSource) {
        if (!node) return isSource ? "No input" : "No output"

        let label = String(node.description || node.nickname || node.name || "").trim()
        const raw = ((node.name ?? "") + " " + (node.iconName ?? "")).toLowerCase()
        const isBluetooth = raw.includes("bluez") || raw.includes("bluetooth")

        if (isBluetooth) {
            const looksRaw = !label || label === node.name || /^[0-9a-f_.:-]+$/i.test(label)
            if (looksRaw) label = isSource ? "Bluetooth microphone" : "Bluetooth audio"
            // A headset often reports "Headphones", which is the same name as
            // the built-in card's headphone port. Prefix it so the two rows
            // are never confused.
            if (!/^bluetooth\b/i.test(label)) label = "Bluetooth – " + label
            // Keep input/output distinct like pavucontrol: the same headset
            // exposes both a sink and a source.
            if (isSource && !/\b(mic|microphone|input)\b/i.test(label))
                label = label + " (Mic)"
        }

        try { label = decodeURIComponent(label) } catch (e) {}
        return label.replace(/\s+/g, " ").trim()
            || (isSource ? "Microphone" : "Audio output")
    }

    // What kind of node this is: headphone, speaker, display, bluetooth,
    // virtual, other, or "" when there is no node.
    function typeOf(node) {
        if (!node) return ""
        const raw = ((node.name ?? "") + " " + (node.description ?? "")
            + " " + (node.nickname ?? "") + " " + (node.iconName ?? "")).toLowerCase()
        if (raw.includes("bluez") || raw.includes("bluetooth")) return "bluetooth"
        if (raw.includes("headphone") || raw.includes("headset")
            || raw.includes("earphone") || raw.includes("earbud")
            || raw.includes("airpod") || raw.includes("buds")) return "headphone"
        if (raw.includes("speaker")) return "speaker"
        if (raw.includes("hdmi") || raw.includes("displayport")) return "display"
        if (raw.includes("rnnoise")) return "virtual"
        if (raw.includes("built-in") || raw.includes("builtin")) return "speaker"
        return "other"
    }

    function iconFor(node) {
        switch (typeOf(node)) {
        case "":          return errorIcon
        case "headphone": return ""
        case "speaker":   return "󰓃"
        case "display":   return "󰽟"
        case "bluetooth": return "󰂰"
        case "virtual":   return micLiveIcon
        default:          return "󰤽"
        }
    }

    function labelFor(node) { return displayLabel(node, false) }
    function sourceLabelFor(node) { return displayLabel(node, true) }

    // Ports are named by their route ("Speakers", "Headphones",
    // "Internal Microphone"), so they get more specific glyphs than nodes.
    function portIcon(port, isSource) {
        const raw = (port?.description ?? "").toLowerCase()
        if (raw.includes("bluetooth")) return "󰂰"
        if (raw.includes("headphone") || raw.includes("earphone") || raw.includes("headset")) return ""
        if (raw.includes("speaker")) return "󰓃"
        if (raw.includes("hdmi") || raw.includes("display")) return "󰽟"
        if (isSource || raw.includes("mic")) return micLiveIcon
        return "󰤽"
    }

    function typeLabelFor(node) {
        switch (typeOf(node)) {
        case "":          return "Unavailable"
        case "headphone": return "Headphones / headset"
        case "speaker":   return "Speaker"
        case "display":   return "HDMI / display"
        case "bluetooth": return "Bluetooth"
        case "virtual":   return "Virtual device"
        default:          return "Audio device"
        }
    }

    function sourceTypeLabelFor(node) {
        switch (typeOf(node)) {
        case "":          return "Unavailable"
        case "bluetooth": return "Bluetooth input (headset mic)"
        case "headphone": return "Headset microphone"
        case "virtual":   return "Virtual microphone"
        case "speaker":   return "Built-in microphone"
        default:          return "Microphone"
        }
    }

    function sourceIconFor(node) {
        switch (typeOf(node)) {
        case "":          return errorIcon
        case "headphone": return ""
        case "bluetooth": return "󰂰"
        case "display":   return "󰽟"
        default:          return micLiveIcon
        }
    }

    // Per-application streams -----------------------------------------------------
    // Playback and capture streams both appear as PwNode streams. The media
    // class is the reliable way to tell them apart; isSink is the fallback.
    function streamProp(node, key) {
        const props = node ? node.properties : null
        if (!props) return ""
        const value = props[key]
        return value === undefined || value === null ? "" : String(value)
    }

    function streamClass(node) {
        return streamProp(node, "media.class")
    }

    function isPlaybackStream(node) {
        const cls = streamClass(node)
        if (cls) return cls.includes("Output")
        return !!node?.isSink
    }

    function isCaptureStream(node) {
        const cls = streamClass(node)
        if (cls) return cls.includes("Input")
        return !node?.isSink
    }

    // Filter out PipeWire's own filter-chain nodes: only real apps should show
    // up in the app list.
    function hasAppIdentity(node) {
        const props = node?.properties ?? {}
        return !!(node?.appName || props["application.name"]
            || props["application.process.binary"])
    }

    function streamLabel(node) {
        if (!node) return "Unknown app"
        const props = node.properties ?? {}
        return node.appName
            || props["application.name"]
            || props["media.name"]
            || node.description
            || node.nickname
            || node.name
            || "Unknown app"
    }

    function streamSubtitle(node) {
        if (!node) return ""
        const audio = node.audio
        const state = (audio?.muted ?? false)
            ? "Muted"
            : Math.round((audio?.volume ?? 0) * 100) + "%"

        const props = node.properties ?? {}
        const media = String(props["media.name"] ?? "")
        const label = streamLabel(node)
        return media && media !== label ? media + " · " + state : state
    }

    function streamIcon(node) {
        if (isCaptureStream(node)) return micLiveIcon
        const label = streamLabel(node)
        return label.charAt(0).toUpperCase() || "󰓃"
    }

    readonly property string sinkType: typeOf(sink)
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real volume: sink?.audio?.volume ?? 0

    readonly property string audioIcon: {
        if (sinkType === "") return errorIcon
        // Show the muted/crossed glyph only when actually muted or at zero.
        // Low volume (>0%) should still show a speaker glyph, not "muted".
        if (muted || volume <= 0) return volumeIcons[0]
        return volumeIcons[Math.max(1, Math.min(4, Math.floor(volume * 5)))]
    }
    readonly property string deviceIcon: iconFor(sink)

    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property string micIcon: ""       // muted microphone
    readonly property string micLiveIcon: ""   // microphone
    readonly property string micSourceIcon: {
        if (!source) return errorIcon
        const t = typeOf(source)
        if (t === "headphone" || t === "bluetooth") return ""
        return micLiveIcon
    }
}
