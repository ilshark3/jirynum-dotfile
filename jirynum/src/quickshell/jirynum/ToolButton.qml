import QtQuick
import "../"

// Bouton de la galerie : fond plein, icône + texte optionnel.
// `active` = état allumé (ex : image en favori), `accent` = action principale.
Rectangle {
    id: root

    property string icon: ""
    property string text: ""
    property string tooltip: ""
    property bool active: false
    property bool accent: false
    property bool danger: false
    property color activeColor: ThemeBackend.yellow
    signal clicked()

    width: text === "" ? height : row.implicitWidth + 28
    height: 40
    radius: JWalls.buttonRadius
    opacity: enabled ? 1 : 0.4
    color: accent ? (mouse.pressed ? ThemeBackend.mauve : mouse.containsMouse ? Qt.lighter(ThemeBackend.blue, 1.1) : ThemeBackend.blue)
         : mouse.pressed ? ThemeBackend.surface2
         : mouse.containsMouse ? (danger ? Qt.alpha(ThemeBackend.maroon, 0.9) : ThemeBackend.surface1)
         : Qt.alpha(ThemeBackend.surface0, 0.9)
    border.width: 1
    border.color: accent ? "transparent" : mouse.containsMouse ? ThemeBackend.surface2 : Qt.alpha(ThemeBackend.surface2, 0.5)

    Behavior on color { ColorAnimation { duration: 110 } }
    scale: mouse.pressed ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: 90 } }

    readonly property color fg: accent ? ThemeBackend.base
        : danger && mouse.containsMouse ? ThemeBackend.red
        : active ? activeColor : ThemeBackend.text

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 9

        Text {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            font.family: ThemeBackend.iconFont
            font.pixelSize: 14
            color: root.fg
        }
        Text {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: 13
            font.bold: root.accent
            color: root.fg
        }
    }

    // Info-bulle au survol (au-dessus du bouton)
    Rectangle {
        visible: root.tooltip !== "" && mouse.containsMouse
        anchors.bottom: parent.top
        anchors.bottomMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: tip.implicitWidth + 16
        height: tip.implicitHeight + 10
        radius: 8
        color: Qt.alpha(ThemeBackend.base, 0.95)
        border.width: 1
        border.color: ThemeBackend.surface2
        Text {
            id: tip
            anchors.centerIn: parent
            text: root.tooltip
            font.family: ThemeBackend.fontFamily
            font.pixelSize: 11
            color: ThemeBackend.text
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
