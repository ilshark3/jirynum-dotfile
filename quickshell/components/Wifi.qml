import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

import "../config"
import "../reusables"

PanelWindow {
    id: wifi

    visible: Variables.wifiOpen || card.height > 0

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

    property var targetButton: null

    function toggle() {
        Variables.wifiOpen = !Variables.wifiOpen
    }

    IpcHandler {
        target: "wifi"

        function toggle(): void { wifi.toggle() }
        function open(): void { Variables.wifiOpen = true }
        function close(): void { Variables.wifiOpen = false }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: Variables.wifiOpen = false
        }

        // Carre Wi-Fi colle au bas de la barre principale
        Rectangle {
            id: card
            width: 220
            color: Colors.base
            
            // Coins arrondis uniquement sur le bas pour fusionner avec le bas de la barre
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: Variables.radiusO
            bottomRightRadius: Variables.radiusO

            // Bordure identique a mainBarContainer (0 si la barre n'en a pas)
            border.width: wifi.targetButton && wifi.targetButton.parent && wifi.targetButton.parent.parent && wifi.targetButton.parent.parent.parent
                          ? wifi.targetButton.parent.parent.parent.border.width
                          : 0
            border.color: Colors.surface1

            // Position X : Centre sous le bouton
            x: wifi.targetButton 
               ? Math.min(wifi.width - width - 10, Math.max(10, wifi.targetButton.mapToItem(null, 0, 0).x + (wifi.targetButton.width / 2) - (width / 2))) 
               : 10

            // Position Y : Coller pile au BAS du mainBarContainer
            y: wifi.targetButton && wifi.targetButton.parent && wifi.targetButton.parent.parent && wifi.targetButton.parent.parent.parent
               ? wifi.targetButton.parent.parent.parent.mapToItem(null, 0, 0).y + wifi.targetButton.parent.parent.parent.height
               : Variables.barHeight

            // Animation de hauteur
            height: Variables.wifiOpen ? 180 : 0
            clip: true

            Behavior on height {
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.OutCubic
                }
            }

            // Masque la bordure du haut pour coller visuellement a la barre
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: card.border.width + 1
                color: Colors.base
                visible: card.border.width > 0
            }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "\uf1eb"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 18
                        color: Colors.yellow
                    }

                    Text {
                        text: "Wi-Fi"
                        color: Colors.text
                        font.bold: true
                        font.pixelSize: 14
                        font.family: "JetBrains Mono"
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Colors.surface1
                }

                Text {
                    text: "Réseau connecté"
                    color: Colors.subtext0
                    font.pixelSize: 11
                    font.family: "JetBrains Mono"
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }
    }
}