import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"

// Boîte de liste des paramètres : en-tête (icône, titre, description,
// contrôles à droite) puis contenu. Même construction que la boîte
// « Idle Timeout Objects » de l'onglet Veille.
Rectangle {
    id: box

    property var rootObj: null
    property string icon: ""
    property string title: ""
    property string description: ""
    default property alias content: boxCol.data
    property alias headerControls: headerRow.data

    function s(v) { return rootObj ? rootObj.s(v) : v; }

    Layout.fillWidth: true
    implicitHeight: boxCol.implicitHeight + box.s(24)
    radius: ThemeBackend.borderRadius
    color: boxGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

    GlassFill {
        id: boxGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
        tintAmount: 0.25
    }

    ColumnLayout {
        id: boxCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: box.s(12)
        spacing: box.s(8)

        RowLayout {
            id: headerRow
            Layout.fillWidth: true
            Layout.bottomMargin: box.s(2)
            spacing: box.s(12)

            IconButton {
                enabled: false
                size: box.s(32)
                Layout.preferredWidth: box.s(32)
                Layout.preferredHeight: box.s(32)
                Layout.alignment: Qt.AlignVCenter
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: box.icon
                iconFontSize: box.s(16)
                accentColor: ThemeBackend.surface0
                textColor: "#ffffff"
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                spacing: box.s(2)

                Text {
                    Layout.fillWidth: true
                    text: box.title
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: box.s(14)
                    color: ThemeBackend.text
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: box.description
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: box.s(11)
                    color: ThemeBackend.subtext0
                    elide: Text.ElideRight
                }
            }
        }
    }
}
