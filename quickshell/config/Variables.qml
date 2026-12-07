pragma Singleton
import QtQuick
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

QtObject {
    property bool panelOpen: false
    property bool launcherOpen: false
    property bool settingsOpen: false
    property bool bluetoothOpen: false
    property bool wifiOpen: false
    property bool wallpaperPickerOpen: false

    property int barHeight: 45;
    property int sectionsHeight: barHeight - 10;
    property int radiusO: 20;
    property int rightHeight: sectionsHeight -4;
    
    property int panelWidth: 450
    property int panelOffset: panelOpen ? panelWidth + 5 : 0

    property var sink: Pipewire.defaultAudioSink
    property real level: sink?.audio?.volume ?? 0

    property string profilePicture: ""
}