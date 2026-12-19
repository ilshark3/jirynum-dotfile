import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../"
import "../../"
import "../../reusables"
import "../../reusables/guide"

// Paramètres › Jeux
// Bibliothèque utilisée par le lanceur de jeux (Super + G) et le widget
// « Jeux » : jeux détectés (Steam, Heroic, Lutris, applications « Jeux »),
// jeux ajoutés à la main, jeux masqués et sources de détection.
GuideTab {
    id: gamesTabRoot

    property string filter: ""
    property int viewIndex: 0                // 0 affichés · 1 ajoutés · 2 masqués
    property bool editing: false
    property string editId: ""               // "" = nouveau jeu
    property string editName: ""
    property string editCommand: ""
    property string editIcon: ""
    property string editCover: ""
    property string appSearch: ""
    property string pickerTarget: ""         // "command" | "cover"
    property string pendingRemove: ""

    readonly property var sourceIds: ["steam", "heroic", "lutris", "desktop"]
    readonly property int hiddenCount: Games.games.filter(g => g.hidden).length
    readonly property int customCount: Games.games.filter(g => g.source === "custom").length
    readonly property var shown: {
        const f = filter.toLowerCase();
        return Games.games.filter(g =>
            (viewIndex === 2 ? g.hidden : viewIndex === 1 ? g.source === "custom" : !g.hidden) &&
            (f === "" || g.name.toLowerCase().includes(f)));
    }

    function sourceName(id) { return I18n.t("guide.games.sources." + id, id); }

    onVisibleChanged: if (visible) Games.rescan()

    function startAdd() {
        editId = ""; editName = ""; editCommand = ""; editIcon = ""; editCover = ""; appSearch = "";
        editing = true;
    }
    function startEdit(g) {
        editId = g.id; editName = g.name; editCommand = g.command; editIcon = g.icon || ""; editCover = g.cover || ""; appSearch = "";
        editing = true;
    }
    function save() {
        if (editName.trim() === "") { nameInput.triggerShake(); return; }
        if (editCommand.trim() === "") { commandInput.triggerShake(); return; }
        if (editId === "") Games.add(editName.trim(), editCommand.trim(), editIcon.trim(), editCover.trim());
        else Games.edit(editId, editName.trim(), editCommand.trim(), editIcon.trim(), editCover.trim());
        editing = false;
        if (viewIndex === 2) viewIndex = 0;
    }
    function remove(g) {
        if (pendingRemove !== g.id) { pendingRemove = g.id; removeArm.restart(); return; }
        pendingRemove = "";
        Games.remove(g.id);
    }
    Timer { id: removeArm; interval: 3000; onTriggered: gamesTabRoot.pendingRemove = "" }

    function shellQuote(s) { return /^[\w@%+=:,./-]+$/.test(s) ? s : "'" + s.replace(/'/g, "'\\''") + "'"; }
    readonly property var appResults: {
        const f = appSearch.toLowerCase().trim();
        if (!editing || f === "") return [];
        return DesktopEntries.applications.values
            .filter(a => !a.noDisplay && a.name.toLowerCase().includes(f))
            .sort((a, b) => a.name.localeCompare(b.name))
            .slice(0, 6);
    }

    Loader {
        id: pickerLoader
        active: false
        sourceComponent: FilePicker {
            rootObj: gamesTabRoot.rootObj
            titleText: gamesTabRoot.pickerTarget === "cover"
                ? I18n.t("guide.games.editor.cover.picker", "Choose a cover")
                : I18n.t("guide.games.editor.command.picker", "Choose the game program")
            nameFilters: gamesTabRoot.pickerTarget === "cover" ? ["*.png", "*.jpg", "*.jpeg", "*.webp"] : ["*"]
            onFileSelected: function(filePath, fileName) {
                let p = String(filePath).replace(/^file:\/\//, "");
                try { p = decodeURIComponent(p); } catch (e) {}
                if (gamesTabRoot.pickerTarget === "cover") {
                    gamesTabRoot.editCover = p;
                } else {
                    // un .exe est lancé avec Wine
                    gamesTabRoot.editCommand = /\.exe$/i.test(p) ? "wine " + gamesTabRoot.shellQuote(p) : gamesTabRoot.shellQuote(p);
                    if (gamesTabRoot.editName === "") gamesTabRoot.editName = fileName.replace(/\.(exe|sh|x86_64|AppImage)$/i, "");
                }
            }
            onClosed: Qt.callLater(function() { if (!opened) pickerLoader.active = false; })
        }
    }
    function openPicker(target) {
        pickerTarget = target;
        pickerLoader.active = true;
        if (pickerLoader.item) pickerLoader.item.openWithOptionalPath("");
    }

    GuideScrollView {
        rootObj: gamesTabRoot.rootObj

        // ---------- en-tête ----------
        SettingsBlob {
            SettingsRow {
                rootObj: gamesTabRoot.rootObj
                settingId: "games_library"
                searchKeywords: "games jeux library bibliothèque steam heroic lutris epic gog add ajouter widget launcher lanceur"
                icon: "󰊗"
                title: I18n.t("guide.games.header.title", "Game library")
                description: Games.scanning ? I18n.t("guide.games.header.scanning", "Looking for games...")
                    : I18n.t("guide.games.header.desc", { count: Games.visibleGames.length })
                controlSpacing: rootObj.s(6)

                LoaderIcon {
                    Layout.preferredWidth: rootObj.s(28)
                    Layout.preferredHeight: rootObj.s(28)
                    Layout.alignment: Qt.AlignVCenter
                    running: Games.scanning
                    visible: Games.scanning
                    accentColor: ThemeBackend.mauve
                }
                IconButton {
                    Layout.alignment: Qt.AlignVCenter
                    size: rootObj.s(32)
                    Layout.preferredWidth: rootObj.s(32)
                    Layout.preferredHeight: rootObj.s(32)
                    cornerRadius: rootObj.s(8)
                    buttonIcon: "󰑓"
                    iconFontSize: rootObj.s(14)
                    accentColor: ThemeBackend.surface0
                    textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                    enabled: !Games.scanning
                    onClicked: Games.rescan()
                }
                IconButton {
                    Layout.alignment: Qt.AlignVCenter
                    size: rootObj.s(32)
                    Layout.preferredWidth: rootObj.s(32)
                    Layout.preferredHeight: rootObj.s(32)
                    cornerRadius: rootObj.s(8)
                    buttonIcon: "󰐕"
                    iconFontSize: rootObj.s(14)
                    accentColor: ThemeBackend.surface0
                    textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                    onClicked: gamesTabRoot.startAdd()
                }
            }

            SettingsRow {
                rootObj: gamesTabRoot.rootObj
                settingId: "games_shortcut"
                searchKeywords: "games jeux launcher lanceur shortcut raccourci super g open ouvrir"
                icon: "󰌌"
                title: I18n.t("guide.games.launcher.title", "Game launcher")
                description: I18n.t("guide.games.launcher.desc", "Opens with Super + G")

                ClickButton {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: rootObj.s(32)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonIcon: "󰊗"
                    buttonText: I18n.t("guide.games.launcher.open", "Open")
                    textFontSize: rootObj.s(11)
                    iconFontSize: rootObj.s(13)
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    onTriggered: ShellRouter.open("games", "")
                }
            }
        }

        // ---------- formulaire ----------
        GuideListBox {
            rootObj: gamesTabRoot.rootObj
            visible: gamesTabRoot.editing
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.mauve, 0.5)
            icon: gamesTabRoot.editId === "" ? "󰐕" : "󰏫"
            title: gamesTabRoot.editId === "" ? I18n.t("guide.games.editor.new", "New game") : gamesTabRoot.editName
            description: I18n.t("guide.games.editor.desc", "Pick an installed app, or give a name and a command")

            SettingsRow {
                rootObj: gamesTabRoot.rootObj
                searchable: false
                baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                icon: "󰀻"
                iconSize: 28
                iconFontSize: 14
                title: I18n.t("guide.games.editor.app.title", "From an app")
                description: I18n.t("guide.games.editor.app.desc", "Fills in the name, the command and the icon")
                titlePixelSize: 12
                descriptionPixelSize: 10
                verticalPadding: rootObj.s(10)

                Input {
                    id: appInput
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: rootObj.s(260)
                    implicitHeight: rootObj.s(30)
                    placeholderText: I18n.t("guide.games.editor.app.search", "Search an installed app...")
                    showClearButton: true
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onTextEdited: function(t) { gamesTabRoot.appSearch = t; }
                    onCleared: gamesTabRoot.appSearch = ""
                }
            }
            Flow {
                visible: gamesTabRoot.appResults.length > 0
                Layout.fillWidth: true
                spacing: rootObj.s(6)
                Repeater {
                    model: gamesTabRoot.appResults
                    Rectangle {
                        required property var modelData
                        width: appRow.implicitWidth + rootObj.s(18)
                        height: rootObj.s(34)
                        radius: ThemeBackend.borderRadius
                        color: appMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.7) : Qt.alpha(ThemeBackend.surface0, 0.6)
                        scale: appMa.pressed ? 0.95 : 1
                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Row {
                            id: appRow
                            anchors.centerIn: parent
                            spacing: rootObj.s(8)
                            IconImage {
                                anchors.verticalCenter: parent.verticalCenter
                                implicitSize: rootObj.s(18)
                                source: AppMatcher.iconSource(modelData.icon)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.name
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: rootObj.s(11)
                                color: ThemeBackend.text
                            }
                        }
                        MouseArea {
                            id: appMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                gamesTabRoot.editCommand = (modelData.command || []).map(gamesTabRoot.shellQuote).join(" ");
                                gamesTabRoot.editName = modelData.name;
                                gamesTabRoot.editIcon = modelData.icon || "";
                                appInput.clear();
                                gamesTabRoot.appSearch = "";
                            }
                        }
                    }
                }
            }

            SettingsRow {
                rootObj: gamesTabRoot.rootObj
                searchable: false
                baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                icon: "󰑕"
                iconSize: 28
                iconFontSize: 14
                title: I18n.t("guide.games.editor.name.title", "Name")
                description: I18n.t("guide.games.editor.name.desc", "Shown in the launcher and the widget")
                titlePixelSize: 12
                descriptionPixelSize: 10
                verticalPadding: rootObj.s(10)

                Input {
                    id: nameInput
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: rootObj.s(260)
                    implicitHeight: rootObj.s(30)
                    text: gamesTabRoot.editName
                    placeholderText: I18n.t("guide.games.editor.name.placeholder", "Game name")
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onTextEdited: function(t) { gamesTabRoot.editName = t; }
                }
            }

            SettingsRow {
                rootObj: gamesTabRoot.rootObj
                searchable: false
                baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                icon: "󰆍"
                iconSize: 28
                iconFontSize: 14
                title: I18n.t("guide.games.editor.command.title", "Command")
                description: I18n.t("guide.games.editor.command.desc", "Program or command that starts the game")
                titlePixelSize: 12
                descriptionPixelSize: 10
                verticalPadding: rootObj.s(10)
                controlSpacing: rootObj.s(6)

                Input {
                    id: commandInput
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: rootObj.s(300)
                    implicitHeight: rootObj.s(30)
                    text: gamesTabRoot.editCommand
                    placeholderText: I18n.t("guide.games.editor.command.placeholder", "e.g. ~/Games/game/start.sh")
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onTextEdited: function(t) { gamesTabRoot.editCommand = t; }
                }
                IconButton {
                    Layout.alignment: Qt.AlignVCenter
                    size: rootObj.s(30)
                    cornerRadius: rootObj.s(8)
                    buttonIcon: "󰉋"
                    iconFontSize: rootObj.s(14)
                    accentColor: ThemeBackend.surface0
                    textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                    onClicked: gamesTabRoot.openPicker("command")
                }
            }

            SettingsRow {
                rootObj: gamesTabRoot.rootObj
                searchable: false
                baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                icon: "󰋩"
                iconSize: 28
                iconFontSize: 14
                title: I18n.t("guide.games.editor.cover.title", "Cover")
                description: I18n.t("guide.games.editor.cover.desc", "Optional image, file or https:// link")
                titlePixelSize: 12
                descriptionPixelSize: 10
                verticalPadding: rootObj.s(10)
                controlSpacing: rootObj.s(6)

                Input {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: rootObj.s(300)
                    implicitHeight: rootObj.s(30)
                    text: gamesTabRoot.editCover
                    placeholderText: I18n.t("guide.games.editor.cover.placeholder", "Image path or link")
                    showClearButton: true
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onTextEdited: function(t) { gamesTabRoot.editCover = t; }
                    onCleared: gamesTabRoot.editCover = ""
                }
                IconButton {
                    Layout.alignment: Qt.AlignVCenter
                    size: rootObj.s(30)
                    cornerRadius: rootObj.s(8)
                    buttonIcon: "󰉋"
                    iconFontSize: rootObj.s(14)
                    accentColor: ThemeBackend.surface0
                    textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                    onClicked: gamesTabRoot.openPicker("cover")
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: rootObj.s(8)

                ClickButton {
                    Layout.preferredHeight: rootObj.s(32)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonText: I18n.t("guide.games.editor.cancel", "Cancel")
                    textFontSize: rootObj.s(11)
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    onTriggered: gamesTabRoot.editing = false
                }
                ClickButton {
                    Layout.preferredHeight: rootObj.s(32)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonIcon: "󰄬"
                    buttonText: I18n.t("guide.games.editor.save", "Save")
                    textFontSize: rootObj.s(11)
                    iconFontSize: rootObj.s(13)
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    onTriggered: gamesTabRoot.save()
                }
            }
        }

        // ---------- détection automatique ----------
        SettingsBlob {
            Repeater {
                model: gamesTabRoot.sourceIds
                SettingsRow {
                    required property string modelData
                    rootObj: gamesTabRoot.rootObj
                    settingId: "games_source_" + modelData
                    searchKeywords: "games jeux detection détection source automatic " + modelData
                    icon: ({ "steam": "󰓓", "heroic": "󰊖", "lutris": "󰺵", "desktop": "󰀻" })[modelData]
                    title: gamesTabRoot.sourceName(modelData)
                    description: {
                        const n = Games.games.filter(g => g.source === modelData).length;
                        if (!Games.sources.includes(modelData)) return I18n.t("guide.games.sources.disabled", "Disabled");
                        return n === 0 ? I18n.t("guide.games.sources.none", "No game found")
                             : I18n.t("guide.games.sources.found", { count: n });
                    }

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: Games.sources.includes(modelData)
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) { Games.setSourceEnabled(modelData, c); }
                    }
                }
            }
        }

        // ---------- liste ----------
        GuideListBox {
            rootObj: gamesTabRoot.rootObj
            icon: "󰊴"
            title: I18n.t("guide.games.list.title", "Games")
            description: I18n.t("guide.games.list.desc", "Launch, hide or edit your games")

            RowLayout {
                Layout.fillWidth: true
                spacing: rootObj.s(8)

                Input {
                    Layout.fillWidth: true
                    implicitHeight: rootObj.s(32)
                    placeholderText: I18n.t("guide.games.list.search", "Search...")
                    showClearButton: true
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onTextEdited: function(t) { gamesTabRoot.filter = t; }
                    onCleared: gamesTabRoot.filter = ""
                }
                Switch {
                    Layout.preferredWidth: rootObj.s(330)
                    Layout.preferredHeight: rootObj.s(32)
                    options: [
                        I18n.t("guide.games.list.shown", "Shown") + " (" + Games.visibleGames.length + ")",
                        I18n.t("guide.games.list.custom", "Added") + " (" + gamesTabRoot.customCount + ")",
                        I18n.t("guide.games.list.hidden", "Hidden") + " (" + gamesTabRoot.hiddenCount + ")"
                    ]
                    currentIndex: gamesTabRoot.viewIndex
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onValueChanged: function(index, value) { gamesTabRoot.viewIndex = index; }
                }
            }

            Text {
                visible: gamesTabRoot.shown.length === 0
                Layout.fillWidth: true
                Layout.topMargin: rootObj.s(6)
                Layout.bottomMargin: rootObj.s(6)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: gamesTabRoot.viewIndex === 2 ? I18n.t("guide.games.list.empty_hidden", "No hidden game")
                    : gamesTabRoot.viewIndex === 1 ? I18n.t("guide.games.list.empty_custom", "No game added yet. Use the + button.")
                    : I18n.t("guide.games.list.empty", "No game found. Install one or use the + button.")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(11)
                color: ThemeBackend.subtext0
            }

            Repeater {
                model: gamesTabRoot.shown

                SettingsRow {
                    id: gameRow
                    required property var modelData
                    rootObj: gamesTabRoot.rootObj
                    searchable: false
                    baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                    icon: ({ "steam": "󰓓", "heroic": "󰊖", "lutris": "󰺵", "desktop": "󰀻", "custom": "󰐕" })[modelData.source] || "󰊗"
                    iconSize: 28
                    iconFontSize: 14
                    title: modelData.name
                    description: gamesTabRoot.sourceName(modelData.source) + " · " + modelData.command
                    titlePixelSize: 12
                    descriptionPixelSize: 10
                    verticalPadding: rootObj.s(8)
                    controlSpacing: rootObj.s(4)

                    ClippingRectangle {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: rootObj.s(4)
                        implicitWidth: rootObj.s(24)
                        implicitHeight: rootObj.s(34)
                        radius: rootObj.s(5)
                        color: Qt.alpha(ThemeBackend.surface1, 0.6)
                        IconImage {
                            anchors.centerIn: parent
                            visible: cov.status !== Image.Ready
                            implicitSize: rootObj.s(18)
                            source: Games.iconOf(gameRow.modelData)
                        }
                        Image {
                            id: cov
                            anchors.fill: parent
                            source: Games.coverOf(gameRow.modelData)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 64
                        }
                    }
                    ClickButton {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredHeight: rootObj.s(28)
                        horizontalPadding: rootObj.s(12)
                        cornerRadius: rootObj.s(8)
                        buttonIcon: "󰐊"
                        buttonText: I18n.t("guide.games.list.launch", "Launch")
                        textFontSize: rootObj.s(11)
                        iconFontSize: rootObj.s(13)
                        accentColor: ThemeBackend.surface0
                        textColor: ThemeBackend.text
                        onTriggered: Games.launch(gameRow.modelData)
                    }
                    IconButton {
                        visible: gameRow.modelData.source === "custom"
                        Layout.alignment: Qt.AlignVCenter
                        size: rootObj.s(28)
                        cornerRadius: rootObj.s(8)
                        buttonIcon: "󰏫"
                        iconFontSize: rootObj.s(14)
                        accentColor: ThemeBackend.surface0
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                        onClicked: gamesTabRoot.startEdit(gameRow.modelData)
                    }
                    IconButton {
                        visible: gameRow.modelData.source !== "custom"
                        Layout.alignment: Qt.AlignVCenter
                        size: rootObj.s(28)
                        cornerRadius: rootObj.s(8)
                        buttonIcon: gameRow.modelData.hidden ? "󰈈" : "󰈉"
                        iconFontSize: rootObj.s(14)
                        accentColor: ThemeBackend.surface0
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                        onClicked: Games.setHidden(gameRow.modelData.id, !gameRow.modelData.hidden)
                    }
                    DeleteButton {
                        readonly property bool armed: gamesTabRoot.pendingRemove === gameRow.modelData.id
                        visible: gameRow.modelData.source === "custom"
                        Layout.alignment: Qt.AlignVCenter
                        size: rootObj.s(28)
                        cornerRadius: rootObj.s(8)
                        iconFontSize: rootObj.s(14)
                        buttonIcon: armed ? "󰄬" : "󰆴"
                        accentColor: armed ? ThemeBackend.red : ThemeBackend.surface0
                        textColor: armed ? ThemeBackend.crust : ThemeBackend.red
                        onClicked: gamesTabRoot.remove(gameRow.modelData)
                    }
                }
            }
        }
    }
}
