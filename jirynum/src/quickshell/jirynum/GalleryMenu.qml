import QtQuick
import "../"

// Bouton de la barre d'outils de la galerie avec menu déroulant
// (source, couleur, tri…). options = liste de textes.
Item {
    id: root

    property string icon: ""
    property var options: []
    property int current: 0
    property bool open: false
    property int minWidth: 120
    readonly property color fg: ThemeBackend.text

    signal selected(int index)

    width: Math.max(minWidth, row.implicitWidth + 24)
    height: 40
    z: open ? 1000 : 0

    Rectangle {
        anchors.fill: parent
        radius: JWalls.buttonRadius
        color: root.open ? ThemeBackend.surface2 : mouse.containsMouse ? ThemeBackend.surface1 : Qt.alpha(ThemeBackend.surface0, 0.9)
        border.width: 1
        border.color: mouse.containsMouse || root.open ? ThemeBackend.surface2 : Qt.alpha(ThemeBackend.surface2, 0.5)
        Behavior on color { ColorAnimation { duration: 110 } }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: 12
        spacing: 10

        Text {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            font.family: ThemeBackend.iconFont
            font.pixelSize: 14
            color: root.fg
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.options[root.current] ?? ""
            font.family: ThemeBackend.fontFamily
            font.pixelSize: 13
            color: root.fg
        }
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: 12
        text: root.open ? "\uf077" : "\uf078"
        font.family: ThemeBackend.iconFont
        font.pixelSize: 9
        color: ThemeBackend.subtext1
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.open = !root.open
    }

    // Liste
    Rectangle {
        visible: root.open
        anchors.top: parent.bottom
        anchors.topMargin: 6
        anchors.left: parent.left
        width: Math.max(root.width, 180)
        height: list.height + 8
        radius: JWalls.buttonRadius
        color: Qt.alpha(ThemeBackend.base, 0.96)
        border.width: 1
        border.color: ThemeBackend.surface2

        Column {
            id: list
            anchors.centerIn: parent
            width: parent.width - 8

            Repeater {
                model: root.options

                Rectangle {
                    required property int index
                    required property var modelData
                    width: list.width
                    height: 34
                    radius: Math.max(0, JWalls.buttonRadius - 4)
                    color: itemMouse.containsMouse ? ThemeBackend.surface1 : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        text: modelData
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: 12
                        font.bold: index === root.current
                        color: index === root.current ? ThemeBackend.blue : ThemeBackend.text
                    }
                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.open = false; root.selected(index) }
                    }
                }
            }
        }
    }
}
