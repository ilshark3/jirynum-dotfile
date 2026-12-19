import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../../reusables"
import "../../../"

// Widget « Jeux » de Jirynum : liste les jeux installés (détection automatique
// + ajoutés à la main, voir Paramètres › Jeux). Clic = lancer le jeu.
Item {
    id: root
    anchors.fill: parent
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 220
    property real minHeight: 160
    property real maxWidth: 1400
    property real maxHeight: 1000
    property real minAspect: 0.4
    property real maxAspect: 4.0

    // variante : "grid" (jaquettes), "list" (liste), "featured" (dernier joué)
    property string layoutMode: "grid"
    // réglage : "recent" (dernière partie d'abord) ou "name"
    property string sortMode: "recent"

    readonly property real k: Math.max(0.6, Math.min(1.8, Math.min(root.width / 320, root.height / 320)))
    function u(v) { return v * root.k; }

    readonly property var list: root.sortMode === "name" ? Games.visibleGames : Games.recentGames

    function ago(ts) {
        if (!ts) return I18n.t("games.played.never", "Never played");
        let s = Math.floor(Date.now() / 1000) - ts;
        if (s < 3600) return I18n.t("games.played.minutes", { n: Math.max(1, Math.floor(s / 60)) });
        if (s < 86400) return I18n.t("games.played.hours", { n: Math.floor(s / 3600) });
        let d = Math.floor(s / 86400);
        return d === 1 ? I18n.t("games.played.yesterday", "Yesterday") : I18n.t("games.played.days", { n: d });
    }

    // ---------- fond ----------
    Rectangle {
        id: panel
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.borderRadius

        WallpaperBlur {
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }
    }

    // ---------- en-tête ----------
    RowLayout {
        id: header
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.u(14)
        spacing: root.u(10)
        visible: root.layoutMode !== "featured" || root.list.length === 0

        Rectangle {
            implicitWidth: root.u(26)
            implicitHeight: root.u(26)
            radius: width / 2
            color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)
            Text {
                anchors.centerIn: parent
                text: "󰊗"
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.u(14)
                color: ThemeBackend.mauve
            }
        }
        Text {
            Layout.fillWidth: true
            text: I18n.t("widgets.types.games", "Games")
            elide: Text.ElideRight
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Math.max(9, root.u(14))
            font.weight: Font.Bold
        }
        Text {
            text: root.list.length
            color: ThemeBackend.subtext0
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Math.max(8, root.u(12))
        }
        Rectangle {
            implicitWidth: root.u(26)
            implicitHeight: root.u(26)
            radius: width / 2
            color: gearMouse.containsMouse ? ThemeBackend.surface1 : "transparent"
            Text {
                anchors.centerIn: parent
                text: "󰒓"
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.u(14)
                color: ThemeBackend.subtext0
            }
            MouseArea {
                id: gearMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellRouter.embeddedSettings("open", "games")
            }
        }
    }

    Item {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.top: header.visible ? header.bottom : parent.top
        anchors.margins: root.u(14)
        anchors.topMargin: header.visible ? root.u(12) : root.u(14)

        // ---------- aucun jeu ----------
        ColumnLayout {
            anchors.centerIn: parent
            visible: root.list.length === 0
            spacing: root.u(6)
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Games.scanning ? "󰑓" : "󰊴"
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.u(34)
                color: ThemeBackend.overlay1
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Games.scanning ? I18n.t("games.scanning", "Looking for games...") : I18n.t("games.empty.title", "No games found")
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, root.u(12))
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: !Games.scanning
                text: I18n.t("games.empty.hint", "Add some in Settings › Games")
                color: ThemeBackend.overlay1
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, root.u(10))
            }
        }

        // ---------- grille de jaquettes ----------
        GridView {
            id: grid
            anchors.fill: parent
            visible: root.layoutMode === "grid" && root.list.length > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            readonly property int columns: Math.max(2, Math.floor(width / root.u(96)))
            cellWidth: width / columns
            cellHeight: cellWidth * 1.5
            model: visible ? root.list : []
            delegate: Item {
                required property var modelData
                width: grid.cellWidth
                height: grid.cellHeight
                GameTile {
                    anchors.fill: parent
                    anchors.margins: root.u(4)
                    game: modelData
                    k: root.k
                    radius: Math.max(4, ThemeBackend.borderRadius * 0.6)
                }
            }
        }

        // ---------- liste ----------
        ListView {
            id: listView
            anchors.fill: parent
            visible: root.layoutMode === "list" && root.list.length > 0
            clip: true
            spacing: root.u(4)
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            model: visible ? root.list : []
            delegate: Rectangle {
                id: row
                required property var modelData
                width: listView.width
                height: root.u(46)
                radius: Math.max(4, ThemeBackend.borderRadius * 0.6)
                color: rowMouse.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.9) : Qt.alpha(ThemeBackend.surface1, 0.35)
                Behavior on color { ColorAnimation { duration: 120 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: root.u(8)
                    anchors.rightMargin: root.u(10)
                    spacing: root.u(10)

                    ClippingRectangle {
                        implicitWidth: root.u(32)
                        implicitHeight: root.u(32)
                        radius: root.u(7)
                        color: Qt.alpha(ThemeBackend.mauve, 0.2)
                        IconImage {
                            anchors.centerIn: parent
                            visible: thumb.status !== Image.Ready
                            implicitSize: root.u(24)
                            source: Games.iconOf(row.modelData)
                        }
                        Image {
                            id: thumb
                            anchors.fill: parent
                            visible: status === Image.Ready && Games.iconOf(row.modelData) === ""
                            source: visible || Games.iconOf(row.modelData) === "" ? Games.coverOf(row.modelData) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 64
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.name
                            elide: Text.ElideRight
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, root.u(12))
                            font.weight: Font.Bold
                        }
                        Text {
                            Layout.fillWidth: true
                            text: I18n.t("guide.games.sources." + row.modelData.source, row.modelData.source) + " · " + root.ago(row.modelData.lastPlayed)
                            elide: Text.ElideRight
                            color: ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(7, root.u(10))
                        }
                    }
                    Text {
                        text: "󰐊"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.u(20)
                        color: rowMouse.containsMouse ? ThemeBackend.mauve : ThemeBackend.overlay1
                    }
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Games.launch(row.modelData)
                }
            }
        }

        // ---------- dernier joué en vedette ----------
        Item {
            id: featured
            anchors.fill: parent
            visible: root.layoutMode === "featured" && root.list.length > 0
            readonly property var hero: root.list.length > 0 ? root.list[0] : null
            readonly property var others: root.list.slice(1)

            ClippingRectangle {
                id: heroBox
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: featured.others.length > 0 ? parent.height - root.u(76) : parent.height
                radius: Math.max(4, ThemeBackend.borderRadius * 0.7)
                color: Qt.alpha(ThemeBackend.mauve, 0.18)

                Image {
                    id: heroImg
                    anchors.fill: parent
                    source: featured.visible ? (Games.headerOf(featured.hero) || Games.coverOf(featured.hero)) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: Math.max(200, width)
                }
                IconImage {
                    visible: heroImg.status !== Image.Ready
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.rightMargin: root.u(20)
                    implicitSize: Math.min(parent.height * 0.6, root.u(90))
                    source: Games.iconOf(featured.hero)
                    opacity: 0.9
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.alpha(ThemeBackend.crust, 0.85) }
                        GradientStop { position: 0.7; color: Qt.alpha(ThemeBackend.crust, 0.15) }
                    }
                }
                ColumnLayout {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.margins: root.u(16)
                    spacing: root.u(4)
                    Text {
                        text: featured.hero && featured.hero.lastPlayed ? I18n.t("games.played.last", "Last played") + " · " + root.ago(featured.hero.lastPlayed) : I18n.t("games.played.try", "Not played yet")
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(8, root.u(11))
                    }
                    Text {
                        Layout.fillWidth: true
                        text: featured.hero ? featured.hero.name : ""
                        elide: Text.ElideRight
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(10, root.u(22))
                        font.weight: Font.Bold
                    }
                    Rectangle {
                        Layout.topMargin: root.u(6)
                        implicitWidth: playRow.implicitWidth + root.u(28)
                        implicitHeight: root.u(34)
                        radius: ThemeBackend.borderRadius
                        color: playMouse.containsMouse ? Qt.lighter(ThemeBackend.mauve, 1.12) : ThemeBackend.mauve
                        Row {
                            id: playRow
                            anchors.centerIn: parent
                            spacing: root.u(6)
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰐊"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.u(16)
                                color: ThemeBackend.crust
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.t("games.play", "Play")
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(8, root.u(12))
                                font.weight: Font.Bold
                                color: ThemeBackend.crust
                            }
                        }
                        MouseArea {
                            id: playMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Games.launch(featured.hero)
                        }
                    }
                }
            }

            ListView {
                id: strip
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: root.u(64)
                visible: featured.others.length > 0
                orientation: ListView.Horizontal
                spacing: root.u(8)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: featured.visible ? featured.others : []
                delegate: GameTile {
                    required property var modelData
                    width: strip.height * 1.8
                    height: strip.height
                    game: modelData
                    wide: true
                    k: root.k * 0.8
                    radius: Math.max(4, ThemeBackend.borderRadius * 0.5)
                }
            }
        }
    }
}
