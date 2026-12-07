import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Shapes

import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Io
import Quickshell.Services.Pipewire

import Qt5Compat.GraphicalEffects

import "../config"

PanelWindow {
    id: bar
    implicitHeight: Variables.barHeight
    color: "transparent"

    property var panel: null

    anchors {
        top: true
        left: true
        right: true
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    Process {
        id: settingsProcess
        command: ["qs", "ipc", "call", "settings", "toggle"]
    }

    Process {
        id: panelProcess
        command: ["qs", "ipc", "call", "controlPanel", "toggle"]
    }

    Process {
        id: btProcess
        command: ["qs", "ipc", "call", "bluetooth", "toggle"]
    }

    Process {
        id: wifiProcess
        command: ["qs", "ipc", "call", "wifi", "toggle"]
    }

    Rectangle {
        id: mainBarContainer
        anchors.fill: parent
        anchors.leftMargin: 5
        anchors.rightMargin: 5 + Variables.panelOffset 
        anchors.topMargin: 4
        color: Colors.base
        radius: Variables.radiusO

        Item {
            id: mainBarGestion
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6

            Row {
                id: leftSection
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2 

                Rectangle {
                    id: settingsBase
                    height: Variables.sectionsHeight
                    width: Variables.sectionsHeight
                    color: Colors.surface0
                    radius: Variables.radiusO
                    border.width: 1
                    border.color: Colors.surface1

                    MouseArea {
                        id: settingsButton
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: settingsProcess.running = true
                    }

                    Image {
                        id: settingsIcon
                        anchors.centerIn: parent
                        source: "../icons/settings.svg"  
                        width: parent.width -20
                        height: parent.height -20
                        visible: false    
                        sourceSize.width: width
                        sourceSize.height: height
                    }
                    
                    ColorOverlay {
                        anchors.fill: settingsIcon
                        source: settingsIcon
                        color: Colors.subtext1
                    }
                }

                Rectangle {
                    id: workspaces
                    width: 60
                    height: Variables.sectionsHeight
                    color: Colors.surface0
                    radius: Variables.radiusO
                    border.width: 1
                    border.color: Colors.surface1
                }

                Rectangle {
                    id: mediaPlayer
                    width: 60
                    height: Variables.sectionsHeight
                    color: Colors.surface0
                    radius: Variables.radiusO
                    border.width: 1
                    border.color: Colors.surface1
                }

                Item {
                    id: mediaCava
                    width: 100
                    height: Variables.sectionsHeight

                    readonly property var activePlayer: Mpris.players.values[0] ?? null
                    readonly property bool isPlaying: activePlayer?.playbackState === MprisPlaybackState.Playing

                    property int barCount: 20
                    property real barSpacing: 2
                    property color barColor: Colors.subtext1
                    property var audioLevels: []

                    // Réinitialisation fluide des barres à zéro en cas de pause ou de silence
                    onIsPlayingChanged: {
                        if (!isPlaying) {
                            mediaCava.resetBars()
                        }
                    }

                    function resetBars() {
                        let emptyLevels = []
                        for (let i = 0; i < barCount; i++) {
                            emptyLevels.push(0)
                        }
                        audioLevels = emptyLevels
                    }

                    Process {
                        id: cavaBarProcess
                        running: mediaCava.isPlaying

                        command: [
                            "bash",
                            "-c",
                            "exec cava -p \"$HOME/.config/cava/quickshell.conf\""
                        ]

                        stdout: SplitParser {
                        splitMarker: "\n"

                        onRead: data => {
                            if (!mediaCava.isPlaying) return

                            let values = data.trim().split(";")
                            // S'assurer qu'on a bien reçu toutes les barres de la trame
                            if (values.length < mediaCava.barCount) return

                            let parsed = []
                            for (let i = 0; i < mediaCava.barCount; i++) {
                                let value = parseInt(values[i])
                                parsed.push(isNaN(value) ? 0 : Math.max(0, Math.min(1, value / 1000)))
                            }

                            mediaCava.audioLevels = parsed
                        }
                    }
                    }

                    Row {
                        id: cavaRow
                        anchors.centerIn: parent
                        spacing: mediaCava.barSpacing
                        height: parent.height

                        Repeater {
                            model: mediaCava.barCount

                            Rectangle {
                                // Centrage vertical : réduction/agrandissement depuis le milieu
                                anchors.verticalCenter: parent.verticalCenter

                                width: Math.max(1, (mediaCava.width - ((mediaCava.barCount - 1) * mediaCava.barSpacing)) / mediaCava.barCount)

                                // En l'absence de signal, la hauteur retombe à 2px (position initiale)
                                height: {
                                    let level = (mediaCava.audioLevels && mediaCava.audioLevels[index] !== undefined)
                                        ? mediaCava.audioLevels[index]
                                        : 0
                                    return Math.max(2, level * (mediaCava.height - 4))
                                }

                                color: mediaCava.barColor
                                radius: Variables.radiusO

                                // Animation fluide sur le retour à la position initiale
                                Behavior on height {
                                    NumberAnimation {
                                        duration: 50
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                        }
                    }
                }
            } 

            Row {
                id: centerSection
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2 

                Rectangle {
                    id: clockDate
                    width: Math.max(clockText.width, dateText.width) + 28
                    height: Variables.sectionsHeight
                    color: Colors.surface0
                    radius: Variables.radiusO
                    border.width: 1
                    border.color: Colors.surface1
                    
                    Column {
                        anchors.centerIn: parent
                        spacing: 0

                        Text {
                            id: clockText
                            anchors.left: parent.left
                            text: Qt.formatDateTime(clock.date, "hh:mm:ss")
                            color: Colors.text
                            font.pixelSize: 13
                            font.bold: true
                            font.family: "JetBrains Mono"
                        }

                        Text {
                            id: dateText
                            anchors.left: parent.left
                            text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
                            color: Colors.subtext0
                            font.pixelSize: 9
                            font.family: "JetBrains Mono"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ;
                    }
                }

                Rectangle {
                    id: activeApp
                    width: 60
                    height: Variables.sectionsHeight
                    color: Colors.surface0
                    radius: Variables.radiusO
                    border.width: 1
                    border.color: Colors.surface1
                }
            }

            Rectangle {
                id: rightSection
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: rightRow.width + 8
                height: Variables.sectionsHeight
                color: Colors.surface0
                radius: Variables.radiusO
                border.width: 1
                border.color: Colors.surface1
                
                Row {
                    id: rightRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    anchors.centerIn: parent

                    Item {
                        id: wifiCountainer
                        width: 75
                        height: Variables.rightHeight

                        Rectangle {
                            anchors.fill: parent
                            radius: Variables.radiusO
                            color: Colors.surface2
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                wifi.targetButton = wifiCountainer
                                wifiProcess.running = true
                            }
                        }
                    }

                    Item {
                        id: btCountainer
                        width: 75
                        height: Variables.rightHeight

                        Rectangle {
                            anchors.fill: parent
                            radius: Variables.radiusO
                            color: Colors.surface2
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                bluetooth.targetButton = btCountainer
                                btProcess.running = true
                            }
                        }
                    }

                    Rectangle {
                        id: power
                        width: Variables.rightHeight + 4
                        height: Variables.rightHeight
                        radius: Variables.radiusO
                        color: Colors.surface2
                        border.width: 2
                        border.color: Colors.surface2

                        Image {
                            id: powerIcon
                            anchors.centerIn: parent
                            source: "../icons/power.svg"  
                            width: Variables.rightHeight - 15
                            height: Variables.rightHeight - 16
                            visible: false    
                            sourceSize.height: Variables.rightHeight
                            sourceSize.width: Variables.rightHeight
                        }

                        ColorOverlay {
                            anchors.fill: powerIcon
                            source: powerIcon
                            color: Colors.subtext1
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelProcess.running = true
                        }
                    }
                }
            }
        }
    }
}