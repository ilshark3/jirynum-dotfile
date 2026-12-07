import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

import "../config"
import "../reusables"

// Widget de test : édite en live quelques valeurs de Variables.qml
// (radiusO, profilePicture) pour vérifier que le principe "settings"
// fonctionne, avant de l'étoffer avec plus d'options.
PanelWindow {
    id: settings

    visible: Variables.settingsOpen

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusiveZone: -1
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    function toggle() {
        Variables.settingsOpen = !Variables.settingsOpen
    }

    IpcHandler {
        target: "settings"

        function toggle(): void { settings.toggle() }
        function open(): void { Variables.settingsOpen = true }
        function close(): void { Variables.settingsOpen = false }
    }

    // NOTE: duplication volontaire et temporaire du picker de ControlPanel.qml,
    // le temps de valider ce widget. À terme, à extraire dans un singleton
    // partagé (ex: services/profile.qml) pour ne pas avoir deux Process
    // qui écrivent dans le même fichier depuis deux endroits différents.
    Process {
        id: savePfpProcess
        command: []
        function savePath(path) {
            command = ["sh", "-c", "mkdir -p ~/.config/quickshell/config && echo '" + path + "' > ~/.config/quickshell/config/pfp.txt"]
            running = true
        }
    }

    Process {
        id: pfpPickerProcess
        command: ["zenity", "--file-selection", "--title=Choisir une photo de profil", "--file-filter=Images | *.png *.jpg *.jpeg *.webp"]

        stdout: SplitParser {
            onRead: data => {
                let path = data.trim()
                if (path !== "") {
                    Variables.profilePicture = "file://" + path
                    savePfpProcess.savePath(path)
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#99000000"

        MouseArea {
            anchors.fill: parent
            onClicked: Variables.settingsOpen = false
        }
    }

    Card {
        id: settingsCard
        anchors.centerIn: parent
        width: 380
        height: 320

        MouseArea {
            anchors.fill: parent
            onClicked: {} // absorbe le clic, ne ferme pas le panneau
        }

        Column {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 24

            Text {
                text: "Paramètres"
                font.family: "JetBrains Mono"
                font.pixelSize: 16
                font.bold: true
                color: Colors.text
            }

            // --- Photo de profil ---
            Row {
                width: parent.width
                spacing: 16

                Rectangle {
                    id: pfpPreview
                    width: 64
                    height: 64
                    radius: Variables.radiusO
                    color: Colors.surface0
                    border.width: 2
                    border.color: Colors.surface2
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: Variables.profilePicture
                        fillMode: Image.PreserveAspectCrop
                        visible: status === Image.Ready
                    }
                }

                Column {
                    anchors.verticalCenter: pfpPreview.verticalCenter
                    spacing: 6

                    Text {
                        text: "Photo de profil"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 12
                        font.bold: true
                        color: Colors.text
                    }

                    Rectangle {
                        width: changeText.width + 20
                        height: 26
                        radius: Variables.radiusO > 10 ? 10 : Variables.radiusO
                        color: changeMouse.containsMouse ? Colors.surface2 : Colors.surface0
                        border.width: 1
                        border.color: Colors.surface2

                        Behavior on color {
                            ColorAnimation { duration: 100 }
                        }

                        Text {
                            id: changeText
                            anchors.centerIn: parent
                            text: "Changer"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                            color: Colors.subtext1
                        }

                        MouseArea {
                            id: changeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pfpPickerProcess.running = true
                        }
                    }
                }
            }

            // --- Rayon des coins (Variables.radiusO) ---
            Column {
                width: parent.width
                spacing: 8

                Text {
                    text: "Rayon des coins : " + Variables.radiusO + "px"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 12
                    color: Colors.text
                }

                Row {
                    spacing: 10

                    Rectangle {
                        width: 32
                        height: 32
                        radius: Variables.radiusO > 8 ? 8 : Variables.radiusO
                        color: minusMouse.containsMouse ? Colors.surface2 : Colors.surface0
                        border.width: 1
                        border.color: Colors.surface2

                        Text {
                            anchors.centerIn: parent
                            text: "−"
                            font.pixelSize: 16
                            font.bold: true
                            color: Colors.text
                        }

                        MouseArea {
                            id: minusMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Variables.radiusO = Math.max(0, Variables.radiusO - 2)
                        }
                    }

                    // Aperçu live : prend directement Variables.radiusO, sans plafond,
                    // pour bien voir l'effet réel appliqué au reste du panel
                    Rectangle {
                        width: 32
                        height: 32
                        radius: Variables.radiusO
                        color: Colors.surface1
                        border.width: 2
                        border.color: Colors.subtext1
                    }

                    Rectangle {
                        width: 32
                        height: 32
                        radius: Variables.radiusO > 8 ? 8 : Variables.radiusO
                        color: plusMouse.containsMouse ? Colors.surface2 : Colors.surface0
                        border.width: 1
                        border.color: Colors.surface2

                        Text {
                            anchors.centerIn: parent
                            text: "+"
                            font.pixelSize: 16
                            font.bold: true
                            color: Colors.text
                        }

                        MouseArea {
                            id: plusMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Variables.radiusO = Math.min(40, Variables.radiusO + 2)
                        }
                    }
                }
            }
        }
    }
}
