import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Quickshell
import Quickshell.Wayland
import Quickshell.Io

import "../config" 
import "../reusables"

PanelWindow {
    id: wallpaperPicker

    visible: false

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#cc111111"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    IpcHandler {
        target: "wallpaperPicker"

        function open(): void {
            wallpaperPicker.visible = true
        }

        function close(): void {
            wallpaperPicker.visible = false
        }

        function toggle(): void {
            wallpaperPicker.visible = !wallpaperPicker.visible
        }
    }

    Rectangle {
        anchors.centerIn: parent

        width: 500
        height: 300

        radius: 20
        color: "#222222"

        Text {
            anchors.centerIn: parent

            text: "Wallpaper Picker"
            color: "white"
            font.pixelSize: 30
        }
    }

    Keys.onEscapePressed: {
        wallpaperPicker.visible = false
    }
}