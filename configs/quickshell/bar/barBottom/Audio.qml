import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../theme"
import "../../flyouts"
import "../../services"

// Pulsar's original behavior: a speaker/volume glyph that stays put instead of
// changing to the device icon on hover. Mute gets its own glyph and red tint.
Text {
    id: root

    width: Theme.barButtonWidth
    horizontalAlignment: Text.AlignHCenter

    color: AudioService.muted ? Theme.highlightRed : Theme.textPrimary
    font.family: Theme.fontFamilyAlt
    font.pointSize: Theme.fontSizePrimary

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    text: AudioService.audioIcon

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: QsWindow.window.toggleFlyout(root, flyoutComponent)
    }

    // Click to open the audio flyout beside this icon.
    Component {
        id: flyoutComponent
        AudioFlyout {}
    }
}
