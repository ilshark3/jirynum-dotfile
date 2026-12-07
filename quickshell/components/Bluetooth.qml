import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

import "../config"
import "../reusables"

PanelWindow {
    id: bluetooth

    visible: Variables.bluetoothOpen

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
        Variables.bluetoothOpen = !Variables.bluetoothOpen
    }

    IpcHandler {
        target: "bluetooth"

        function toggle(): void { bluetooth.toggle() }
        function open(): void { Variables.bluetoothOpen = true }
        function close(): void { Variables.bluetoothOpen = false }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: Variables.bluetoothOpen = false
        }

        // Petit carré Bluetooth ancré sous le bouton
        Rectangle {
            width: 220
            height: 180
            color: Colors.base
            radius: Variables.radiusO
            border.width: 2
            border.color: Colors.surface2

            x: bluetooth.targetButton ? Math.min(bluetooth.width - width - 10, Math.max(10, bluetooth.targetButton.mapToItem(null, 0, 0).x + (bluetooth.targetButton.width / 2) - (width / 2))) : 10
            y: bluetooth.targetButton ? bluetooth.targetButton.mapToItem(null, 0, 0).y + bluetooth.targetButton.height + 6 : 10

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "\uf293"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 18
                        color: Colors.lavender
                    }

                    Text {
                        text: "Bluetooth"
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
                    text: "Appareils"
                    color: Colors.subtext0
                    font.pixelSize: 11
                    font.family: "JetBrains Mono"
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }
    }
}