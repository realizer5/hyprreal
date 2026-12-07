pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../theme"
import "../services"
import "common"

// Audio flyout, split into rofi-like tabs:
//   Audio       – output volume and routes (speakers, headphones, Bluetooth)
//   Mic         – input volume, default input, input routes, and recording apps
//   Now playing – every app producing audio, with its own volume and mute
//
// The page area has a fixed height so switching tabs never moves the flyout.
// Colors come from the same Theme singleton as the bar and theme flyout.
Column {
    id: root

    readonly property int panelWidth: 340
    readonly property int corner: 12
    readonly property color accent: Theme.accentPurple
    readonly property color accentBright: Theme.highlightPurple
    readonly property color selectedBg: Qt.alpha(Theme.accentPurple, 0.20)
    readonly property color hoverBg: Qt.alpha(Theme.textBg, 0.07)

    // Requested frame styling, picked up by bar/Bar.qml.
    readonly property int frameRadius: root.corner
    readonly property color frameColor: Qt.alpha(Theme.bgPrimary, Theme.alphaBG)
    readonly property color frameBorder: "transparent"
    readonly property int frameBorderWidth: 0

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    function isSinkNode(n) {
        const name = (n.name ?? "")
        if (name.startsWith("bluez_output.")) return true
        if (name.startsWith("bluez_input.")) return false
        return !!n.isSink
    }

    function isSourceNode(n) {
        const name = (n.name ?? "")
        if (name.startsWith("bluez_input.")) return true
        if (name.startsWith("bluez_output.")) return false
        if (name.endsWith(".monitor") || (n.description ?? "").endsWith(".monitor")) return false
        return !n.isSink
    }

    readonly property var sinks: Pipewire.nodes.values.filter(n =>
        !n.isStream && n.audio && root.isSinkNode(n))

    // PipeWire sources have no isSource flag in this Quickshell version, so
    // "not a sink and not a stream" selects capture nodes. Monitor sources are
    // excluded like dwm-titus does.
    readonly property var sources: Pipewire.nodes.values.filter(n =>
        !n.isStream && n.audio && root.isSourceNode(n))

    // Live app streams (playback and capture). Filter out PipeWire's internal
    // filter-chain nodes so only real applications are listed.
    readonly property var playbackStreams: Pipewire.nodes.values.filter(n =>
        n.isStream && n.audio
        && AudioService.isPlaybackStream(n) && AudioService.hasAppIdentity(n))

    readonly property var captureStreams: Pipewire.nodes.values.filter(n =>
        n.isStream && n.audio
        && AudioService.isCaptureStream(n) && AudioService.hasAppIdentity(n))

    property int tabIndex: 0
    readonly property var tabs: ["Audio", "Mic"]

    PwObjectTracker {
        objects: root.sinks.concat(root.sources)
            .concat(root.playbackStreams).concat(root.captureStreams)
    }

    // A virtual source such as the rnnoise filter has no physical ports. Fall
    // back to the first hardware source that does so the mic routes are shown.
    readonly property var sourceForPorts: AudioPorts.portsFor(root.source, true).length
        ? root.source
        : root.sources.find(n => AudioPorts.portsFor(n, true).length) || root.source

    function portSubtitle(node) {
        const t = AudioService.typeOf(node)
        return (t === "speaker" || t === "headphone" || t === "other")
            ? "Built-in audio" : AudioService.typeLabelFor(node)
    }

    function outputRows() {
        const rows = []

        // Show all output options at all times:
        // - built-in cards expose routes (Speakers/Headphones) as rows
        // - Bluetooth/external devices are shown as their own device row
        // Selecting a route also makes its sink the default, so switching from
        // Bluetooth back to Speakers/Headphones actually works.
        for (const node of root.sinks) {
            const n = node
            const isDefault = (root.sink === n)
            const ports = AudioPorts.portsFor(n, false)
            const isBluez = String(n.name ?? "").startsWith("bluez_")

            if (ports.length > 0 && !isBluez) {
                const activePort = AudioPorts.activePortFor(n, false)
                for (const port of ports) {
                    const p = port
                    rows.push({
                        icon: AudioService.portIcon(p, false),
                        title: p.description,
                        subtitle: root.portSubtitle(n),
                        active: isDefault && p.name === activePort,
                        activate: () => AudioPorts.setDefault(n, false, p.name)
                    })
                }
            } else {
                rows.push({
                    icon: AudioService.iconFor(n),
                    title: AudioService.labelFor(n),
                    subtitle: AudioService.typeLabelFor(n),
                    active: isDefault,
                    activate: () => AudioPorts.setDefault(n, false)
                })
            }
        }

        return rows
    }

    function inputRows() {
        const rows = []
        const node = root.sourceForPorts
        if (!node) return rows

        const active = AudioPorts.activePortFor(node, true)
        for (const port of AudioPorts.portsFor(node, true)) {
            const p = port
            rows.push({
                icon: AudioService.portIcon(p, true),
                title: p.description,
                subtitle: root.portSubtitle(node),
                active: p.name === active,
                // Also make this node the default source when selecting its route.
                activate: () => AudioPorts.setDefault(node, true, p.name)
            })
        }

        return rows
    }

    // Every real capture node, so the default microphone can be chosen
    // explicitly (built-in, Bluetooth, USB, rnnoise virtual mic, ...).
    function sourceRows() {
        return root.sources.map(node => {
            const n = node
            return {
                icon: AudioService.sourceIconFor(n),
                title: AudioService.sourceLabelFor(n),
                subtitle: AudioService.sourceTypeLabelFor(n),
                active: n === root.source,
                activate: () => AudioPorts.setDefault(n, true)
            }
        })
    }



    spacing: 10

    FlyoutTabs {
        width: root.panelWidth
        tabs: root.tabs
        currentIndex: root.tabIndex
        onSelected: index => root.tabIndex = index
    }

    // Fixed height: the flyout is centered on its bar icon, so a changing
    // page height made the whole panel jump when tabs changed. Long pages
    // scroll inside this area instead.
    Item {
        id: pages
        width: root.panelWidth
        implicitHeight: 392

        // Audio -----------------------------------------------------------------
        Flickable {
            id: outputScroll
            anchors.fill: parent
            visible: root.tabIndex === 0
            contentWidth: width
            contentHeight: outputPage.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: outputPage
                width: outputScroll.width
                spacing: 8

                Item {
                    width: parent.width
                    height: Math.max(outputTitle.implicitHeight, outputMute.implicitHeight)

                    Text {
                        id: outputTitle
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Output"
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pointSize: Theme.fontSizeLarge
                        font.bold: true
                    }

                    MuteButton {
                        id: outputMute
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        muted: AudioService.muted
                        icon: AudioService.volumeIcons[4]
                        mutedIcon: AudioService.volumeIcons[0]
                        enabled: root.sink?.audio != null
                        onClicked: {
                            if (!root.sink?.audio) return
                            root.sink.audio.muted = !root.sink.audio.muted
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 6
                    visible: root.sink !== null

                    Item {
                        width: parent.width
                        height: Math.max(sinkIcon.implicitHeight, sinkName.implicitHeight)

                        Text {
                            id: sinkIcon
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            horizontalAlignment: Text.AlignHCenter
                            text: AudioService.deviceIcon
                            color: root.accentBright
                            font.family: Theme.fontFamily
                            font.pointSize: Theme.fontSizeLarge
                        }

                        Text {
                            id: sinkName
                            anchors.left: sinkIcon.right
                            anchors.leftMargin: 10
                            anchors.right: sinkPercent.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: AudioPorts.activeDescription(root.sink, false) || AudioService.labelFor(root.sink)
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pointSize: Theme.fontSizePrimary
                            font.bold: true
                        }

                        Text {
                            id: sinkPercent
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: AudioService.muted ? "Muted" : Math.round(AudioService.volume * 100) + "%"
                            color: AudioService.muted ? Theme.highlightRed : Theme.textBg
                            font.family: Theme.fontFamily
                            font.pointSize: Theme.fontSizeSmall
                        }
                    }

                    ValueSlider {
                        width: parent.width
                        value: AudioService.volume
                        fillColor: AudioService.muted ? Theme.accentGray : root.accentBright
                        onMoved: v => {
                            if (!root.sink?.audio) return
                            root.sink.audio.volume = v
                            if (root.sink.audio.muted && v > 0) root.sink.audio.muted = false
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: root.sink === null
                    text: "No audio output found"
                    color: Theme.textBg
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.fontSizePrimary
                }

                SectionLabel {
                    width: parent.width
                    visible: root.outputRows().length > 0
                    text: "Outputs"
                }

                Repeater {
                    model: ScriptModel { values: root.outputRows() }

                    delegate: ListRow {
                        required property var modelData

                        width: outputPage.width
                        cornerRadius: root.corner
                        accentColor: root.accentBright
                        activeFill: root.selectedBg
                        hoverFill: root.hoverBg
                        icon: modelData.icon
                        title: modelData.title
                        subtitle: modelData.subtitle
                        active: modelData.active
                        trailing: modelData.active ? "Active" : "Set"
                        onClicked: modelData.activate()
                    }
                }

                SectionLabel {
                    width: parent.width
                    text: root.playbackStreams.length > 0
                        ? "Now playing · " + root.playbackStreams.length
                        : "Now playing"
                }

                Text {
                    width: parent.width
                    visible: root.playbackStreams.length === 0
                    text: "No apps are playing audio"
                    color: Theme.textBg
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.fontSizeSmall
                }

                Column {
                    id: playingColumn
                    width: parent.width
                    spacing: 7

                    Repeater {
                        model: ScriptModel { values: root.playbackStreams }

                        delegate: ListRow {
                            required property var modelData

                            width: playingColumn.width
                            cornerRadius: root.corner
                            accentColor: root.accentBright
                            hoverFill: root.hoverBg
                            fillWhenExpanded: false
                            icon: AudioService.streamIcon(modelData)
                            title: AudioService.streamLabel(modelData)
                            subtitle: AudioService.streamSubtitle(modelData)
                            trailing: (modelData.audio?.muted ?? false) ? "Unmute" : "Mute"
                            expanded: true
                            onClicked: {
                                if (!modelData.audio) return
                                modelData.audio.muted = !modelData.audio.muted
                            }

                            ValueSlider {
                                width: parent.width
                                value: modelData.audio?.volume ?? 0
                                fillColor: (modelData.audio?.muted ?? false)
                                    ? Theme.accentGray : root.accentBright
                                onMoved: v => {
                                    if (!modelData.audio) return
                                    modelData.audio.volume = v
                                    if (modelData.audio.muted && v > 0)
                                        modelData.audio.muted = false
                                }
                            }
                        }
                    }
                }
            }
        }

        // Mic -------------------------------------------------------------------
        Flickable {
            id: micScroll
            anchors.fill: parent
            visible: root.tabIndex === 1
            contentWidth: width
            contentHeight: micPage.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: micPage
                width: micScroll.width
                spacing: 8

                Item {
                    width: parent.width
                    height: Math.max(micTitle.implicitHeight, micMuteButton.implicitHeight)

                    Text {
                        id: micTitle
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Microphone"
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pointSize: Theme.fontSizeLarge
                        font.bold: true
                    }

                    MuteButton {
                        id: micMuteButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        muted: AudioService.micMuted
                        icon: AudioService.micLiveIcon
                        mutedIcon: AudioService.micIcon
                        enabled: root.source?.audio != null
                        onClicked: {
                            if (!root.source?.audio) return
                            root.source.audio.muted = !root.source.audio.muted
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 6
                    visible: root.source !== null

                    Item {
                        width: parent.width
                        height: Math.max(sourceIcon.implicitHeight, sourceName.implicitHeight)

                        Text {
                            id: sourceIcon
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            horizontalAlignment: Text.AlignHCenter
                            text: AudioService.micSourceIcon
                            color: root.accentBright
                            font.family: Theme.fontFamily
                            font.pointSize: Theme.fontSizeLarge
                        }

                        Text {
                            id: sourceName
                            anchors.left: sourceIcon.right
                            anchors.leftMargin: 10
                            anchors.right: sourcePercent.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: root.source && root.source !== root.sourceForPorts
                                ? AudioService.sourceLabelFor(root.source)
                                : (AudioPorts.activeDescription(root.sourceForPorts, true)
                                   || AudioService.sourceLabelFor(root.source))
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pointSize: Theme.fontSizePrimary
                            font.bold: true
                        }

                        Text {
                            id: sourcePercent
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: AudioService.micMuted ? "Muted"
                                : Math.round(AudioService.micVolume * 100) + "%"
                            color: AudioService.micMuted ? Theme.highlightRed : Theme.textBg
                            font.family: Theme.fontFamily
                            font.pointSize: Theme.fontSizeSmall

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!root.source?.audio) return
                                    root.source.audio.muted = !root.source.audio.muted
                                }
                            }
                        }
                    }

                    ValueSlider {
                        width: parent.width
                        value: AudioService.micVolume
                        fillColor: AudioService.micMuted ? Theme.accentGray : root.accentBright
                        onMoved: v => {
                            if (!root.source?.audio) return
                            root.source.audio.volume = v
                            if (root.source.audio.muted && v > 0) root.source.audio.muted = false
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: root.source === null
                    text: "No audio input found"
                    color: Theme.textBg
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.fontSizePrimary
                }

                SectionLabel {
                    width: parent.width
                    visible: root.inputRows().length > 0
                    text: "Input routes"
                }

                Repeater {
                    model: ScriptModel { values: root.inputRows() }

                    delegate: ListRow {
                        required property var modelData

                        width: micPage.width
                        cornerRadius: root.corner
                        accentColor: root.accentBright
                        activeFill: root.selectedBg
                        hoverFill: root.hoverBg
                        icon: modelData.icon
                        title: modelData.title
                        subtitle: modelData.subtitle
                        active: modelData.active
                        trailing: modelData.active ? "Active" : "Set"
                        onClicked: modelData.activate()
                    }
                }

                SectionLabel {
                    width: parent.width
                    visible: root.captureStreams.length > 0
                    text: "Apps using the mic"
                }

                Column {
                    id: recordingColumn
                    width: parent.width
                    spacing: 7

                    Repeater {
                        model: ScriptModel { values: root.captureStreams }

                        delegate: ListRow {
                            required property var modelData

                            width: recordingColumn.width
                            cornerRadius: root.corner
                            accentColor: root.accentBright
                            hoverFill: root.hoverBg
                            fillWhenExpanded: false
                            icon: AudioService.streamIcon(modelData)
                            title: AudioService.streamLabel(modelData)
                            subtitle: AudioService.streamSubtitle(modelData)
                            trailing: (modelData.audio?.muted ?? false) ? "Unmute" : "Mute"
                            expanded: true
                            onClicked: {
                                if (!modelData.audio) return
                                modelData.audio.muted = !modelData.audio.muted
                            }

                            ValueSlider {
                                width: parent.width
                                value: modelData.audio?.volume ?? 0
                                fillColor: (modelData.audio?.muted ?? false)
                                    ? Theme.accentGray : root.accentBright
                                onMoved: v => {
                                    if (!modelData.audio) return
                                    modelData.audio.volume = v
                                    if (modelData.audio.muted && v > 0)
                                        modelData.audio.muted = false
                                }
                            }
                        }
                    }
                }

                SectionLabel {
                    width: parent.width
                    visible: root.sourceRows().length > 0
                    text: "Default input"
                }

                Repeater {
                    model: ScriptModel { values: root.sourceRows() }

                    delegate: ListRow {
                        required property var modelData

                        width: micPage.width
                        cornerRadius: root.corner
                        accentColor: root.accentBright
                        activeFill: root.selectedBg
                        hoverFill: root.hoverBg
                        icon: modelData.icon
                        title: modelData.title
                        subtitle: modelData.subtitle
                        active: modelData.active
                        trailing: modelData.active ? "Default" : "Set default"
                        onClicked: modelData.activate()
                    }
                }
            }
        }


    }
}
