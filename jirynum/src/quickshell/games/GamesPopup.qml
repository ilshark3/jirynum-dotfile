import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../"
import "../reusables"

// Lanceur de jeux (Super + G, `jirynum msg toggle games`).
// Panneau attaché à la barre, construit comme le lanceur d'applications :
// recherche en haut, grille de jaquettes, navigation au clavier.
Item {
    id: window
    visible: false
    focus: true

    function s(val) {
        return Scaler.s(val);
    }

    property bool vertical: false

    implicitWidth: vertical ? window.s(440) : window.s(900)
    implicitHeight: vertical ? window.s(900) : window.s(560)

    readonly property real panelRadius: Math.min(ThemeBackend.borderRadius, window.s(28))
    property color backgroundColor: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
    property real cornerTopLeft: panelRadius
    property real cornerTopRight: panelRadius
    property real cornerBottomLeft: panelRadius
    property real cornerBottomRight: panelRadius

    property int sortIndex: 0                       // 0 = récents, 1 = A–Z
    property string query: ""
    property int selectedIndex: 0
    property bool isKeyboardNav: false

    readonly property var list: {
        let base = window.sortIndex === 1 ? Games.visibleGames : Games.recentGames;
        let q = window.query.toLowerCase().trim();
        return q === "" ? base : base.filter(g => g.name.toLowerCase().includes(q));
    }
    readonly property int gridColumns: Math.max(3, Math.floor((gameGrid.width > 0 ? gameGrid.width : window.implicitWidth) / window.s(150)))

    // entrée en cascade, comme le lanceur
    property real introProgress: 0
    function getItemProgress(row) {
        let p = (window.introProgress * 6) - row * 0.6;
        return Math.max(0, Math.min(1, p));
    }

    NumberAnimation {
        id: introAnim
        target: window
        property: "introProgress"
        from: 0
        to: 1
        duration: 700
        easing.type: Easing.OutCubic
    }

    function forceInputFocus() {
        searchInput.forceInputFocus();
    }

    function restartOpen() {
        window.query = "";
        searchInput.clear();
        window.selectedIndex = 0;
        gameGrid.contentY = 0;
        Games.rescan();
        introAnim.restart();
        window.forceInputFocus();
    }

    onVisibleChanged: {
        if (visible) restartOpen();
    }

    function launchSelected() {
        let g = window.list[window.selectedIndex];
        if (!g) return;
        Games.launch(g);
        GamesController.hide();
    }

    function moveSelection(delta) {
        if (window.list.length === 0) return;
        window.isKeyboardNav = true;
        keyboardNavTimer.restart();
        window.selectedIndex = Math.max(0, Math.min(window.list.length - 1, window.selectedIndex + delta));
        gameGrid.ensureVisible(window.selectedIndex);
    }

    Timer {
        id: keyboardNavTimer
        interval: 600
        onTriggered: window.isKeyboardNav = false
    }

    Rectangle {
        id: bodyRoot
        anchors.fill: parent
        radius: window.panelRadius
        topLeftRadius: window.cornerTopLeft
        topRightRadius: window.cornerTopRight
        bottomLeftRadius: window.cornerBottomLeft
        bottomRightRadius: window.cornerBottomRight
        color: window.backgroundColor
        clip: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: window.s(14)
            spacing: window.s(12)

            // ---------- recherche, tri, paramètres ----------
            RowLayout {
                Layout.fillWidth: true
                spacing: window.s(8)

                Input {
                    id: searchInput
                    Layout.fillWidth: true
                    Layout.preferredHeight: window.s(36)
                    focus: true
                    Keys.priority: Keys.BeforeItem
                    baseColor: ThemeBackend.surface0
                    bgOpacity: ThemeBackend.glassActive ? 0.0 : 1.0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: window.s(12)
                    charSpacing: 1
                    placeholderText: I18n.t("games.launcher.search", "Search games...")
                    showClearButton: true
                    isWidgetVisible: window.visible

                    onTextEdited: function(newText) {
                        window.query = newText;
                        window.selectedIndex = 0;
                    }
                    onCleared: {
                        window.query = "";
                        window.selectedIndex = 0;
                    }
                    onAccepted: window.launchSelected()

                    Keys.onTabPressed: function(event) {
                        window.sortIndex = (window.sortIndex + 1) % 2;
                        sortSwitch.currentIndex = window.sortIndex;
                        event.accepted = true;
                    }
                    Keys.onDownPressed: function(event) { window.moveSelection(window.gridColumns); event.accepted = true; }
                    Keys.onUpPressed: function(event) { window.moveSelection(-window.gridColumns); event.accepted = true; }
                    Keys.onLeftPressed: function(event) { window.moveSelection(-1); event.accepted = true; }
                    Keys.onRightPressed: function(event) { window.moveSelection(1); event.accepted = true; }
                    Keys.onReturnPressed: function(event) { window.launchSelected(); event.accepted = true; }
                    Keys.onEnterPressed: function(event) { window.launchSelected(); event.accepted = true; }
                }

                Switch {
                    id: sortSwitch
                    Layout.preferredWidth: window.s(170)
                    Layout.preferredHeight: window.s(36)
                    options: [I18n.t("games.sort.recent", "Recent"), I18n.t("games.sort.name", "A–Z")]
                    currentIndex: window.sortIndex
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: window.s(11)
                    onValueChanged: function(index, value) {
                        window.sortIndex = index;
                        window.selectedIndex = 0;
                        window.forceInputFocus();
                    }
                }

                IconButton {
                    Layout.preferredWidth: window.s(36)
                    Layout.preferredHeight: window.s(36)
                    size: window.s(36)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonIcon: "󰒓"
                    iconFontSize: window.s(15)
                    accentColor: ThemeBackend.surface0
                    textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                    onClicked: {
                        GamesController.hide();
                        ShellRouter.embeddedSettings("open", "games");
                    }
                }
            }

            // ---------- grille ----------
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                GridView {
                    id: gameGrid
                    anchors.fill: parent
                    clip: true
                    model: window.list
                    cellWidth: width / window.gridColumns
                    cellHeight: cellWidth * 1.42
                    boundsBehavior: Flickable.StopAtBounds
                    highlightFollowsCurrentItem: false
                    cacheBuffer: Math.round(cellHeight * 0.5)

                    Keys.forwardTo: [searchInput]

                    function ensureVisible(idx) {
                        let rowH = cellHeight;
                        let top = Math.floor(idx / window.gridColumns) * rowH;
                        let bottom = top + rowH;
                        let target = contentY;
                        if (top < contentY) target = top;
                        else if (bottom > contentY + height) target = bottom - height;
                        if (Math.abs(target - contentY) > 0.5) {
                            scrollAnim.to = Math.max(0, target);
                            scrollAnim.restart();
                        }
                    }

                    NumberAnimation {
                        id: scrollAnim
                        target: gameGrid
                        property: "contentY"
                        duration: 250
                        easing.type: Easing.OutCubic
                    }

                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        width: gameGrid.cellWidth
                        height: gameGrid.cellHeight

                        readonly property bool isSelected: index === window.selectedIndex
                        readonly property int row: Math.floor(index / window.gridColumns)

                        opacity: window.getItemProgress(row)
                        transform: Translate { y: window.s(15) * (1.0 - window.getItemProgress(cell.row)) }

                        Item {
                            id: cellContent
                            anchors.fill: parent
                            anchors.margins: window.s(4)

                            scale: cellMa.pressed ? 0.94 : (cell.isSelected ? 1.03 : (cellMa.containsMouse ? 1.015 : 1.0))
                            Behavior on scale {
                                NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                            }

                            Rectangle {
                                id: cellBg
                                anchors.fill: parent
                                radius: ThemeBackend.borderRadius
                                color: cell.isSelected ? ThemeBackend.mauve
                                     : (cellMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.7) : Qt.alpha(ThemeBackend.surface0, 0.45))
                                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }

                            ClippingRectangle {
                                id: coverBox
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.bottom: nameText.top
                                anchors.margins: window.s(6)
                                anchors.bottomMargin: window.s(6)
                                radius: Math.max(window.s(4), ThemeBackend.borderRadius - window.s(6))
                                color: Qt.alpha(ThemeBackend.surface1, 0.6)

                                IconImage {
                                    anchors.centerIn: parent
                                    visible: coverImg.status !== Image.Ready
                                    implicitSize: Math.min(parent.width, parent.height) * 0.45
                                    source: Games.iconOf(cell.modelData)
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: coverImg.status !== Image.Ready && Games.iconOf(cell.modelData) === ""
                                    text: "󰊗"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: window.s(28)
                                    color: ThemeBackend.subtext0
                                }
                                Image {
                                    id: coverImg
                                    anchors.fill: parent
                                    source: Games.coverOf(cell.modelData)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    smooth: true
                                    sourceSize.width: Math.max(64, width * 1.5)
                                    opacity: status === Image.Ready ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: 200 } }
                                }
                            }

                            Text {
                                id: nameText
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: window.s(8)
                                anchors.rightMargin: window.s(8)
                                anchors.bottomMargin: window.s(8)
                                text: cell.modelData.name
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: window.s(11)
                                font.weight: cell.isSelected ? Font.Bold : Font.Medium
                                color: cell.isSelected ? ThemeBackend.crust : ThemeBackend.text
                            }

                            MouseArea {
                                id: cellMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: {
                                    if (!window.isKeyboardNav) window.selectedIndex = cell.index;
                                }
                                onClicked: {
                                    window.selectedIndex = cell.index;
                                    window.launchSelected();
                                }
                            }
                        }
                    }
                }

                // ---------- aucun jeu ----------
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: window.list.length === 0
                    spacing: window.s(6)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Games.scanning && window.query === "" ? "󰑓" : "󰊴"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: window.s(40)
                        color: ThemeBackend.overlay1
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: window.query !== "" ? I18n.t("games.launcher.no_match", "No matching games")
                            : I18n.t("games.empty.title", "No games found")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: window.s(13)
                        color: ThemeBackend.subtext0
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        visible: window.query === ""
                        text: I18n.t("games.empty.hint", "Add some in Settings › Games")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: window.s(11)
                        color: ThemeBackend.overlay1
                    }
                }
            }
        }
    }
}
