pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../theme"
import "../services"
import "common"

// Power actions flyout: Shutdown / Suspend / Reboot / Log off.
// Session buttons need a second click within 3 seconds, so a stray click
// can't shut the machine down.
Column {
    id: root

    readonly property int panelWidth: 400

    // Session actions ------------------------------------------------------------------
    Row {
        id: sessionRow

        // The action waiting for its confirming second click.
        property string armed: ""

        width: root.panelWidth
        spacing: 8

        Timer {
            id: disarm
            interval: 3000
            onTriggered: sessionRow.armed = ""
        }

        Repeater {
            model: [
                { id: "shutdown", icon: "󰐥", text: "Shutdown" },
                { id: "suspend",  icon: "󰒲", text: "Suspend" },
                { id: "reboot",   icon: "󰜉", text: "Reboot" },
                { id: "logout",   icon: "󰍃", text: "Log off" }
            ]

            delegate: IconButton {
                required property var modelData
                readonly property bool isArmed: sessionRow.armed === modelData.id

                width: (sessionRow.width - sessionRow.spacing * 3) / 4
                icon: modelData.icon
                text: isArmed ? "Confirm?" : modelData.text
                accent: modelData.id === "shutdown" || modelData.id === "reboot" ? Theme.accentRed : Theme.accentBlue
                active: isArmed

                onClicked: {
                    if (!isArmed) {
                        sessionRow.armed = modelData.id
                        disarm.restart()
                        return
                    }
                    sessionRow.armed = ""
                    QsWindow.window.visible = false     // close the flyout
                    switch (modelData.id) {
                    case "shutdown": PowerService.shutdown(); break
                    case "suspend":  PowerService.suspend();  break
                    case "reboot":   PowerService.reboot();   break
                    case "logout":   PowerService.logout();   break
                    }
                }
            }
        }
    }

    component Divider: Rectangle {
        width: root.panelWidth
        height: 1
        color: Theme.accentGray
        opacity: 0.6
    }
}
