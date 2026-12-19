import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../../"

// Vignette d'un jeu : jaquette si elle existe, sinon icône + nom sur fond coloré.
Item {
    id: tile
    property var game: null
    property real k: 1
    property real radius: 10
    property bool showName: true
    property bool wide: false            // bannière horizontale plutôt que jaquette
    signal launched()

    readonly property string imageSource: wide ? (Games.headerOf(game) || Games.coverOf(game)) : Games.coverOf(game)
    readonly property bool hasImage: img.status === Image.Ready

    scale: mouse.pressed ? 0.96 : (mouse.containsMouse ? 1.03 : 1)
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    ClippingRectangle {
        anchors.fill: parent
        radius: tile.radius
        color: Qt.alpha(ThemeBackend.surface1, 0.9)

        // fond de repli : dégradé à la couleur du thème
        Rectangle {
            anchors.fill: parent
            visible: !tile.hasImage
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(ThemeBackend.mauve, 0.35) }
                GradientStop { position: 1; color: Qt.alpha(ThemeBackend.surface0, 0.9) }
            }
        }
        IconImage {
            visible: !tile.hasImage
            anchors.centerIn: parent
            anchors.verticalCenterOffset: tile.showName ? -tile.k * 10 : 0
            implicitSize: Math.min(parent.width, parent.height) * 0.42
            source: Games.iconOf(tile.game)
        }
        Image {
            id: img
            anchors.fill: parent
            source: tile.imageSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: Math.max(64, width * 1.5)
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }

        // nom en bas (toujours visible sans image, au survol avec image)
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: nameText.implicitHeight + tile.k * 14
            visible: tile.showName
            opacity: !tile.hasImage || mouse.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(ThemeBackend.crust, tile.hasImage ? 0.75 : 0) }
            }
            Text {
                id: nameText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: tile.k * 7
                text: tile.game ? tile.game.name : ""
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.Wrap
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, tile.k * 11)
                font.weight: Font.Bold
            }
        }

        // icône « jouer » au survol
        Rectangle {
            anchors.centerIn: parent
            width: tile.k * 38
            height: width
            radius: width / 2
            color: ThemeBackend.mauve
            opacity: mouse.containsMouse ? 0.95 : 0
            scale: mouse.containsMouse ? 1 : 0.7
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: tile.k * 2
                text: "󰐊"
                font.family: ThemeBackend.iconFont
                font.pixelSize: tile.k * 22
                color: ThemeBackend.crust
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { Games.launch(tile.game); tile.launched(); }
    }
}
