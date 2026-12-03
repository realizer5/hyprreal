pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import "../theme"

// The launcher's only tab: installed apps, filtered by the search field.
// Styled like rofi drun: 32px icons, rounded teal selection, 7px row spacing.
Item {
    id: root

    property string query: ""

    signal launched()

    readonly property var apps: {
        const list = DesktopEntries.applications.values.filter(a => !a.noDisplay)
        list.sort((a, b) => a.name.localeCompare(b.name))
        return list
    }

    readonly property var filtered: {
        const q = query.trim().toLowerCase()
        if (q === "") return apps
        return apps.filter(a =>
            a.name.toLowerCase().includes(q)
            || (a.genericName || "").toLowerCase().includes(q)
            || Array.from(a.keywords || []).some(k => k.toLowerCase().includes(q)))
    }

    onFilteredChanged: {
        list.currentIndex = 0
        list.positionViewAtBeginning()
    }

    function move(delta) {
        if (filtered.length === 0) return
        list.currentIndex = Math.max(0, Math.min(filtered.length - 1, list.currentIndex + delta))
        list.positionViewAtIndex(list.currentIndex, ListView.Contain)
    }

    function activateCurrent() {
        const entry = filtered[list.currentIndex]
        if (entry) launch(entry)
    }

    function launch(entry) {
        if (entry.runInTerminal) {
            Quickshell.execDetached({
                command: ["kitty"].concat(Array.from(entry.command)),
                workingDirectory: entry.workingDirectory
            })
        } else {
            entry.execute()
        }
        launched()
    }

    ListView {
        id: list
        anchors.fill: parent
        clip: true
        spacing: 7
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 0
        highlightRangeMode: ListView.NoHighlightRange

        model: ScriptModel {
            values: root.filtered
        }

        delegate: Item {
            id: row

            required property var modelData
            required property int index
            readonly property bool selected: ListView.isCurrentItem

            width: list.width
            height: 46

            Rectangle {
                anchors.fill: parent
                radius: 12
                color: row.selected ? Qt.alpha(Theme.accentPurple, 0.24)
                     : mouse.containsMouse ? Qt.alpha(Theme.textBg, 0.06)
                     : "transparent"

                AppIcon {
                    id: icon
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    size: 32
                    icon: row.modelData.icon ?? ""
                    name: row.modelData.name ?? ""
                }

                Text {
                    anchors.left: icon.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: row.modelData.name
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.fontSizePrimary
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: list.currentIndex = row.index
                onClicked: {
                    list.currentIndex = row.index
                    root.launch(row.modelData)
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: root.filtered.length === 0
        text: "No matching apps"
        color: Theme.textBg
        font.family: Theme.fontFamily
        font.pointSize: Theme.fontSizePrimary
    }
}
