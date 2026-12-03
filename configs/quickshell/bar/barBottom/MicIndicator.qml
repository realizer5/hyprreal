import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../theme"
import "../../services"

// Microphone state. The glyph switches to a muted mic and turns red when the
// default source is muted. Click to toggle mute, scroll to change input volume.
Text {
    id: root

    width: Theme.barButtonWidth
    horizontalAlignment: Text.AlignHCenter

    color: AudioService.micMuted ? Theme.highlightRed : Theme.textPrimary
    font.family: Theme.fontFamilyAlt
    font.pointSize: Theme.fontSizePrimary

    text: AudioService.micMuted ? AudioService.micIcon : AudioService.micSourceIcon

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSource]
    }

    function sourceAudio() {
        return Pipewire.defaultAudioSource?.audio
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onClicked: {
            const audio = root.sourceAudio()
            if (audio) audio.muted = !audio.muted
        }

        onWheel: event => {
            const audio = root.sourceAudio()
            if (!audio) return
            const step = event.angleDelta.y > 0 ? 0.05 : -0.05
            audio.volume = Math.max(0, Math.min(1, audio.volume + step))
        }
    }
}
