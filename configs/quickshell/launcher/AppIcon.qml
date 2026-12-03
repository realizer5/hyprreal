import QtQuick
import Quickshell
import Quickshell.Widgets
import "../theme"

// An app's icon, or a calm fallback tile when the icon theme has no match.
// Icons are kept square and smoothly scaled so they don't look stretched.
Item {
    id: root

    property string icon: ""
    property string name: ""
    property int size: 24

    implicitWidth: size
    implicitHeight: size

    readonly property bool isFile: icon.startsWith("/")
    readonly property bool hasIcon: icon !== "" && (isFile || Quickshell.hasThemeIcon(icon))

    readonly property color accent: Theme.accentPurple

    // Real icons sit directly on the rofi panel; only the letter fallback
    // gets a soft tile behind it.
    Rectangle {
        anchors.fill: parent
        radius: 2
        color: image.visible ? "transparent" : Qt.alpha(Theme.bgModule, 0.9)
        border.width: 0
    }

    IconImage {
        id: image
        anchors.fill: parent
        anchors.margins: 2
        visible: root.hasIcon && status !== Image.Error
        source: !root.hasIcon ? ""
              : root.isFile ? "file://" + root.icon
              : Quickshell.iconPath(root.icon)
    }

    Text {
        anchors.centerIn: parent
        visible: !image.visible
        text: root.name.trim().charAt(0).toUpperCase() || "?"
        color: root.accent
        font.family: Theme.fontFamilyAlt
        font.pointSize: Math.max(9, Math.round(root.size * 0.42))
        font.bold: true
    }
}
