import Quickshell
import "./config"
import "./components"
import "./services" as Services

ShellRoot {
    Bar {
        id: bar
        panel: controlPanel
    }
    ControlPanel {
        id: controlPanel
    }
    Launcher { 
        id: launcher 
    }
    Settings {
        id: settings
    }
    Wifi {
        id: wifi
    }
    Bluetooth {
        id: bluetooth
    }
    WallpaperPicker {
        id: wallpaperPicker
    }
}
