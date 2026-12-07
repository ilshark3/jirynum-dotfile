import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets

import "../config"
import "../reusables"

PanelWindow {
    id: launcher

    visible: Variables.launcherOpen

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusiveZone: -1
    color: "transparent"

    // Layer "overlay" pour passer au-dessus de tout, y compris le control panel
    WlrLayershell.layer: WlrLayer.Overlay
    // Indispensable : sans ça, le champ de recherche ne reçoit jamais le clavier
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    function toggle() {
        Variables.launcherOpen = !Variables.launcherOpen
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void { launcher.toggle() }
        function open(): void { Variables.launcherOpen = true }
        function close(): void { Variables.launcherOpen = false }
    }

    onVisibleChanged: {
        if (visible) {
            searchField.text = ""
            searchField.forceActiveFocus()
            appList.currentIndex = 0
        }
    }

    property var filteredApps: {
        const q = searchField.text.toLowerCase().trim()
        let all = DesktopEntries.applications.values.slice()
        all.sort((a, b) => a.name.localeCompare(b.name))

        if (q === "")
            return all

        return all.filter(app =>
            app.name.toLowerCase().includes(q)
            || (app.genericName && app.genericName.toLowerCase().includes(q))
            || (app.keywords && app.keywords.some(k => k.toLowerCase().includes(q)))
        )
    }

    onFilteredAppsChanged: appList.currentIndex = 0

    function launch(app) {
        app.execute()
        Variables.launcherOpen = false
    }

    // Fond semi-transparent, clic dehors = ferme
    Rectangle {
        anchors.fill: parent
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: Variables.launcherOpen = false
        }
    }

    // Carte centrée
    Card {
        id: launcherCard
        anchors.centerIn: parent
        width: 500
        height: 420

        MouseArea {
            anchors.fill: parent
            onClicked: {} // absorbe le clic pour ne pas déclencher la fermeture du fond
        }

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            Rectangle {
                id: searchBox
                width: parent.width
                height: 50
                radius: Variables.radiusO
                color: Colors.surface0
                border.width: 2
                border.color: searchField.activeFocus ? Colors.subtext1 : Colors.surface2

                Behavior on border.color {
                    ColorAnimation { duration: 120 }
                }

                TextInput {
                    id: searchField
                    anchors.fill: parent
                    anchors.margins: 12
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "JetBrains Mono"
                    font.pixelSize: 14
                    color: Colors.text
                    clip: true

                    Keys.onDownPressed: appList.incrementCurrentIndex()
                    Keys.onUpPressed: appList.decrementCurrentIndex()
                    Keys.onReturnPressed: {
                        if (launcher.filteredApps.length > 0)
                            launcher.launch(launcher.filteredApps[appList.currentIndex])
                    }
                    Keys.onEscapePressed: Variables.launcherOpen = false

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Rechercher une application..."
                        color: Colors.subtext0
                        font.family: "JetBrains Mono"
                        font.pixelSize: 14
                        visible: searchField.text.length === 0
                    }
                }
            }

            ListView {
                id: appList
                width: parent.width
                height: parent.height - searchBox.height - 12
                clip: true
                spacing: 4
                model: launcher.filteredApps
                currentIndex: 0
                highlightMoveDuration: 100

                delegate: Rectangle {
                    width: appList.width
                    height: 52
                    radius: Variables.radiusO
                    color: ListView.isCurrentItem
                        ? Colors.surface2
                        : (itemMouse.containsMouse ? Colors.surface1 : "transparent")

                    Behavior on color {
                        ColorAnimation { duration: 100 }
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 12

                        IconImage {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 32
                            source: modelData.icon ? Quickshell.iconPath(modelData.icon) : ""
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                text: modelData.name
                                color: Colors.text
                                font.family: "JetBrains Mono"
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Text {
                                text: modelData.genericName || ""
                                color: Colors.subtext0
                                font.family: "JetBrains Mono"
                                font.pixelSize: 10
                                visible: text !== ""
                            }
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcher.launch(modelData)
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: appList.count === 0
                    text: "Aucun résultat"
                    color: Colors.subtext0
                    font.family: "JetBrains Mono"
                    font.pixelSize: 12
                }
            }
        }
    }
}
