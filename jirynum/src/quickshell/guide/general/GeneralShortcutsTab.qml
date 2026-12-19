import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../"
import "../../"
import "../../reusables"
import "../../reusables/guide"

// Général › Raccourcis
// Liste les raccourcis de ~/.config/hypr/config/keybinds.lua par catégorie,
// permet de les modifier, de les supprimer et d'en ajouter qui lancent une
// application ou une commande. Les écritures passent par
// scripts/system/keybinds.py (copie de sauvegarde, rechargement de Hyprland,
// retour arrière si Hyprland refuse la configuration).
GuideTab {
    id: shortcutsTabRoot

    readonly property string script: Caching.jirynumDir + "/scripts/system/keybinds.py"
    property var binds: []
    property string filter: ""
    property int categoryIndex: 0              // 0 = toutes
    property string listError: ""
    property string writeError: ""
    property bool busy: false

    // ---------- éditeur ----------
    property bool editing: false
    property bool adding: false
    property var editEntry: null
    property var editMods: []
    property string editKey: ""
    property string editCommand: ""
    property string editName: ""
    property string appSearch: ""
    property int pendingDelete: -2

    readonly property var categoryIds: ["custom", "shell", "apps", "windows", "workspaces", "screenshots", "media"]
    readonly property var categoryIcons: ({
        "custom": "󰐕", "shell": "󰕮", "apps": "󰀻", "windows": "󰖯",
        "workspaces": "󰕰", "screenshots": "󰹑", "media": "󰝚"
    })
    function categoryName(id) {
        return I18n.t("guide.shortcuts.categories." + id, id);
    }
    readonly property var usedCategories: categoryIds.filter(c => countIn(c) > 0)
    readonly property string shownCategory: categoryIndex > 0 ? (usedCategories[categoryIndex - 1] || "") : ""

    onVisibleChanged: {
        if (visible) reload();
        else if (categoryDropdown.isOpen) categoryDropdown.closePopup();
    }
    Component.onCompleted: reload()

    // ---------- lecture / écriture ----------
    property bool reloadAgain: false
    function reload() {
        if (listProc.running) { reloadAgain = true; return; }
        listProc.running = true;
    }

    Process {
        id: listProc
        command: ["python3", "-I", shortcutsTabRoot.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "") return;
                try {
                    shortcutsTabRoot.binds = JSON.parse(text);
                    shortcutsTabRoot.listError = "";
                } catch (e) {
                    shortcutsTabRoot.listError = I18n.t("guide.shortcuts.errors.read", "Could not read keybinds.lua") + " : " + e;
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") shortcutsTabRoot.listError = I18n.t("guide.shortcuts.errors.read", "Could not read keybinds.lua") + " : " + text.trim().split("\n").pop()
        }
        onExited: {
            if (shortcutsTabRoot.reloadAgain) { shortcutsTabRoot.reloadAgain = false; running = true; }
        }
    }

    Process {
        id: writeProc
        stdout: StdioCollector {
            onStreamFinished: {
                shortcutsTabRoot.busy = false;
                let res = null;
                try { res = JSON.parse(text.trim().split("\n").pop()); } catch (e) {}
                if (res && res.ok) {
                    shortcutsTabRoot.writeError = "";
                    shortcutsTabRoot.editing = false;
                } else {
                    shortcutsTabRoot.writeError = res && res.error
                        ? I18n.t("guide.shortcuts.errors.refused", "Hyprland refused this shortcut") + " : " + res.error
                        : I18n.t("guide.shortcuts.errors.write", "Saving failed");
                }
                shortcutsTabRoot.reload();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") shortcutsTabRoot.writeError = text.trim()
        }
    }

    function run(args) {
        busy = true;
        writeError = "";
        writeProc.command = ["python3", "-I", script].concat(args);
        writeProc.running = true;
    }

    // ---------- présentation ----------
    function category(b) {
        if (b.loop) return "workspaces";
        if (b.custom) return "custom";
        const c = b.command || "";
        if (c.startsWith("jirynum screenshot")) return "screenshots";
        if (c.startsWith("playerctl") || b.key.startsWith("XF86")) return "media";
        if (c.startsWith("jirynum")) return "shell";
        if (c === "") return "windows";
        return "apps";
    }
    function countIn(cat) { return binds.filter(b => category(b) === cat).length; }

    function entryForCommand(cmd) {
        const first = (cmd || "").split(" ")[0];
        if (!first) return null;
        const apps = DesktopEntries.applications.values;
        return apps.find(a => a.command && a.command.length > 0 && (a.command[0] === first || a.command[0].endsWith("/" + first)))
            ?? DesktopEntries.heuristicLookup(first);
    }
    function titleOf(b) {
        if (b.label) return b.label;
        if (b.labelKey) return I18n.t("guide.shortcuts.actions." + b.labelKey, b.labelKey);
        const e = entryForCommand(b.command);
        if (e) return e.name;
        return b.command || b.action;
    }
    function keyLabel(k) {
        const ids = { "RETURN": "return", "SPACE": "space", "TAB": "tab", "ESCAPE": "escape", "BACKSPACE": "backspace",
                      "DELETE": "delete", "Print": "print", "mouse:272": "mouse_left", "mouse:273": "mouse_right" };
        const arrows = { "Left": "←", "Right": "→", "Up": "↑", "Down": "↓" };
        if (arrows[k]) return arrows[k];
        if (ids[k]) return I18n.t("guide.shortcuts.keys." + ids[k], k);
        if (k.startsWith("XF86")) return k.replace("XF86", "").replace(/([a-z])([A-Z])/g, "$1 $2");
        return k;
    }
    function modLabel(m) {
        const ids = { "SUPER": "super", "SHIFT": "shift", "CTRL": "ctrl", "CONTROL": "ctrl", "ALT": "alt" };
        return ids[m] ? I18n.t("guide.shortcuts.keys." + ids[m], m) : m;
    }
    function sameCombo(a, mods, key) {
        const n = l => l.map(x => x === "CONTROL" ? "CTRL" : x).sort().join("+");
        return n(a.mods) === n(mods) && a.key.toLowerCase() === key.toLowerCase();
    }
    readonly property var conflict: {
        if (!editing || editKey === "") return null;
        return binds.find(b => !b.loop && sameCombo(b, editMods, editKey) && (!editEntry || b.line !== editEntry.line)) ?? null;
    }
    function visibleBinds(cat) {
        if (shownCategory !== "" && cat !== shownCategory) return [];
        const f = filter.toLowerCase();
        return binds.filter(b => category(b) === cat && (f === "" ||
            (titleOf(b) + " " + b.command + " " + b.mods.join(" ") + " " + b.key).toLowerCase().includes(f)));
    }

    // ---------- actions ----------
    function startEdit(b) {
        adding = false;
        editEntry = b;
        editMods = b.mods.slice();
        editKey = b.key;
        editCommand = b.command;
        editName = "";
        appSearch = "";
        writeError = "";
        editing = true;
    }
    function startAdd() {
        adding = true;
        editEntry = null;
        editMods = ["SUPER"];
        editKey = "";
        editCommand = "";
        editName = "";
        appSearch = "";
        writeError = "";
        editing = true;
        Qt.callLater(() => keyCapture.forceActiveFocus());
    }
    function toggleMod(m) {
        const l = editMods.slice();
        const i = l.indexOf(m);
        if (i >= 0) l.splice(i, 1); else l.push(m);
        const order = ["SUPER", "CTRL", "ALT", "SHIFT"];
        editMods = l.sort((a, b) => order.indexOf(a) - order.indexOf(b));
    }
    function save() {
        if (editKey === "") { keyCaptureBox.shake(); return; }
        if (adding) {
            if (editCommand.trim() === "") { commandInput.triggerShake(); return; }
            if (shownCategory !== "") categoryIndex = Math.max(0, usedCategories.indexOf("custom") + 1);
            run(["add", editMods.join("+"), editKey, editCommand.trim(), editName.trim()]);
        } else {
            const args = ["set", String(editEntry.line), editMods.join("+"), editKey];
            if (editEntry.commandEditable) args.push(editCommand);
            run(args);
        }
    }
    function remove(b) {
        if (pendingDelete !== b.line) { pendingDelete = b.line; deleteArm.restart(); return; }
        pendingDelete = -2;
        deleteArm.stop();
        run(["delete", String(b.line)]);
    }
    Timer { id: deleteArm; interval: 3000; onTriggered: shortcutsTabRoot.pendingDelete = -2 }

    function shellQuote(s) { return /^[\w@%+=:,./-]+$/.test(s) ? s : "'" + s.replace(/'/g, "'\\''") + "'"; }
    readonly property var appResults: {
        const f = appSearch.toLowerCase().trim();
        if (!editing || f === "") return [];
        return DesktopEntries.applications.values
            .filter(a => !a.noDisplay && (a.name.toLowerCase().includes(f) || (a.genericName || "").toLowerCase().includes(f)))
            .sort((a, b) => a.name.localeCompare(b.name))
            .slice(0, 6);
    }

    // touche Qt -> nom de touche Hyprland (xkb)
    function keyName(event) {
        const k = event.key;
        if (k >= Qt.Key_A && k <= Qt.Key_Z) return String.fromCharCode(k);
        if (k >= Qt.Key_0 && k <= Qt.Key_9) return String.fromCharCode(k);
        if (k >= Qt.Key_F1 && k <= Qt.Key_F24) return "F" + (k - Qt.Key_F1 + 1);
        const map = {};
        map[Qt.Key_Return] = "RETURN"; map[Qt.Key_Enter] = "RETURN"; map[Qt.Key_Space] = "SPACE";
        map[Qt.Key_Tab] = "TAB"; map[Qt.Key_Backspace] = "BACKSPACE"; map[Qt.Key_Delete] = "DELETE";
        map[Qt.Key_Insert] = "Insert"; map[Qt.Key_Home] = "Home"; map[Qt.Key_End] = "End";
        map[Qt.Key_PageUp] = "Prior"; map[Qt.Key_PageDown] = "Next"; map[Qt.Key_Print] = "Print";
        map[Qt.Key_Left] = "Left"; map[Qt.Key_Right] = "Right"; map[Qt.Key_Up] = "Up"; map[Qt.Key_Down] = "Down";
        map[Qt.Key_Comma] = "comma"; map[Qt.Key_Period] = "period"; map[Qt.Key_Minus] = "minus";
        map[Qt.Key_Equal] = "equal"; map[Qt.Key_Slash] = "slash"; map[Qt.Key_Semicolon] = "semicolon";
        map[Qt.Key_Apostrophe] = "apostrophe"; map[Qt.Key_BracketLeft] = "bracketleft";
        map[Qt.Key_BracketRight] = "bracketright"; map[Qt.Key_Backslash] = "backslash"; map[Qt.Key_QuoteLeft] = "grave";
        map[Qt.Key_VolumeUp] = "XF86AudioRaiseVolume"; map[Qt.Key_VolumeDown] = "XF86AudioLowerVolume";
        map[Qt.Key_VolumeMute] = "XF86AudioMute"; map[Qt.Key_MediaPlay] = "XF86AudioPlay";
        map[Qt.Key_MediaTogglePlayPause] = "XF86AudioPlay"; map[Qt.Key_MediaNext] = "XF86AudioNext";
        map[Qt.Key_MediaPrevious] = "XF86AudioPrev"; map[Qt.Key_MediaPause] = "XF86AudioPause";
        map[Qt.Key_MonBrightnessUp] = "XF86MonBrightnessUp"; map[Qt.Key_MonBrightnessDown] = "XF86MonBrightnessDown";
        return map[k] ?? "";
    }

    // ---------- composants locaux ----------
    // Touche affichée comme les badges des paramètres (cf. onglet Veille)
    component KeyCap: Rectangle {
        property string label: ""
        implicitWidth: Math.max(implicitHeight, capText.implicitWidth + shortcutsTabRoot.rootObj.s(10))
        implicitHeight: shortcutsTabRoot.rootObj.s(22)
        radius: shortcutsTabRoot.rootObj.s(5)
        color: Qt.alpha(ThemeBackend.surface1, 0.8)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.surface2, 0.6)
        Text {
            id: capText
            anchors.centerIn: parent
            text: parent.label
            font.family: ThemeBackend.fontFamily
            font.pixelSize: shortcutsTabRoot.rootObj.s(10)
            font.bold: true
            color: ThemeBackend.text
        }
    }

    GuideScrollView {
        rootObj: shortcutsTabRoot.rootObj

        // ---------- en-tête ----------
        SettingsBlob {
            SettingsRow {
                rootObj: shortcutsTabRoot.rootObj
                settingId: "shortcuts_list"
                searchKeywords: "keyboard shortcuts keybinds hotkeys bind keys raccourcis clavier touches add ajouter"
                icon: "󰌌"
                title: I18n.t("guide.shortcuts.header.title", "Keyboard shortcuts")
                description: I18n.t("guide.shortcuts.header.desc", { count: shortcutsTabRoot.binds.length })
                controlSpacing: rootObj.s(6)

                IconButton {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    size: rootObj.s(32)
                    Layout.preferredWidth: rootObj.s(32)
                    Layout.preferredHeight: rootObj.s(32)
                    cornerRadius: rootObj.s(8)
                    buttonIcon: "󰐕"
                    iconFontSize: rootObj.s(14)
                    accentColor: ThemeBackend.surface0
                    textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                    onClicked: shortcutsTabRoot.startAdd()
                }
            }

            SettingsRow {
                rootObj: shortcutsTabRoot.rootObj
                settingId: "shortcuts_filter"
                searchKeywords: "shortcuts filter search category catégorie trier sort"
                icon: "󰈲"
                title: I18n.t("guide.shortcuts.filter.title", "Filter")
                description: I18n.t("guide.shortcuts.filter.desc", "Search a shortcut or show a single category")
                controlSpacing: rootObj.s(6)

                Input {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: rootObj.s(200)
                    implicitHeight: rootObj.s(32)
                    placeholderText: I18n.t("guide.shortcuts.filter.search", "Search...")
                    showClearButton: true
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onTextEdited: function(t) { shortcutsTabRoot.filter = t; }
                    onCleared: shortcutsTabRoot.filter = ""
                }

                Dropdown {
                    id: categoryDropdown
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: rootObj.s(250)
                    Layout.preferredHeight: rootObj.s(32)
                    options: [I18n.t("guide.shortcuts.filter.all", "All categories") + " (" + shortcutsTabRoot.binds.length + ")"]
                        .concat(shortcutsTabRoot.usedCategories.map(c => shortcutsTabRoot.categoryName(c) + " (" + shortcutsTabRoot.countIn(c) + ")"))
                    currentIndex: shortcutsTabRoot.categoryIndex
                    fuzzySearch: false
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface0
                    hoverColor: ThemeBackend.surface1
                    dropdownColor: ThemeBackend.surface0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onSelected: function(index, value) { shortcutsTabRoot.categoryIndex = index; }
                }
            }
        }

        // ---------- erreurs ----------
        Rectangle {
            Layout.fillWidth: true
            visible: shortcutsTabRoot.listError !== "" || shortcutsTabRoot.writeError !== ""
            implicitHeight: errText.implicitHeight + rootObj.s(20)
            radius: ThemeBackend.borderRadius
            color: Qt.alpha(ThemeBackend.red, 0.12)
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.red, 0.4)
            RowLayout {
                anchors.fill: parent
                anchors.margins: rootObj.s(10)
                spacing: rootObj.s(10)
                Text {
                    text: "󰀦"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: rootObj.s(16)
                    color: ThemeBackend.red
                }
                Text {
                    id: errText
                    Layout.fillWidth: true
                    text: [shortcutsTabRoot.listError, shortcutsTabRoot.writeError].filter(t => t !== "").join("\n")
                    wrapMode: Text.Wrap
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(11)
                    color: ThemeBackend.red
                }
            }
        }

        // ---------- éditeur ----------
        GuideListBox {
            rootObj: shortcutsTabRoot.rootObj
            visible: shortcutsTabRoot.editing
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.mauve, 0.5)
            icon: shortcutsTabRoot.adding ? "󰐕" : "󰏫"
            title: shortcutsTabRoot.adding ? I18n.t("guide.shortcuts.editor.new", "New shortcut")
                 : (shortcutsTabRoot.editEntry ? shortcutsTabRoot.titleOf(shortcutsTabRoot.editEntry) : "")
            description: shortcutsTabRoot.adding ? I18n.t("guide.shortcuts.editor.new_desc", "Choose the keys, then the app or command to launch")
                 : I18n.t("guide.shortcuts.editor.edit_desc", "Change the keys of this shortcut")

            // combinaison
            SettingsRow {
                rootObj: shortcutsTabRoot.rootObj
                searchable: false
                baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                icon: "󰌌"
                iconSize: 28
                iconFontSize: 14
                title: I18n.t("guide.shortcuts.editor.keys.title", "Keys")
                description: I18n.t("guide.shortcuts.editor.keys.desc", "Click the field and press the combination")
                titlePixelSize: 12
                descriptionPixelSize: 10
                verticalPadding: rootObj.s(10)
                controlSpacing: rootObj.s(4)

                Repeater {
                    model: ["SUPER", "CTRL", "ALT", "SHIFT"]
                    ClickButton {
                        required property string modelData
                        readonly property bool on: shortcutsTabRoot.editMods.includes(modelData)
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredHeight: rootObj.s(30)
                        horizontalPadding: rootObj.s(10)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonText: shortcutsTabRoot.modLabel(modelData)
                        textFontSize: rootObj.s(11)
                        accentColor: on ? ThemeBackend.mauve : ThemeBackend.surface0
                        textColor: on ? ThemeBackend.crust : ThemeBackend.text
                        onTriggered: shortcutsTabRoot.toggleMod(modelData)
                    }
                }

                // zone de capture, dessinée comme un champ Input
                Rectangle {
                    id: keyCaptureBox
                    Layout.alignment: Qt.AlignVCenter
                    Layout.leftMargin: rootObj.s(4)
                    implicitWidth: rootObj.s(170)
                    implicitHeight: rootObj.s(30)
                    radius: ThemeBackend.borderRadius
                    color: ThemeBackend.surface0
                    border.width: 1
                    border.color: keyCapture.activeFocus ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.surface2, 0.6)
                    Behavior on border.color { ColorAnimation { duration: 150 } }
                    transform: Translate { id: captureShake }
                    function shake() { shakeAnim.restart(); }
                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: captureShake; property: "x"; to: -6; duration: 50 }
                        NumberAnimation { target: captureShake; property: "x"; to: 6; duration: 50 }
                        NumberAnimation { target: captureShake; property: "x"; to: -4; duration: 50 }
                        NumberAnimation { target: captureShake; property: "x"; to: 0; duration: 50 }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - rootObj.s(16)
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: shortcutsTabRoot.editKey !== "" ? shortcutsTabRoot.keyLabel(shortcutsTabRoot.editKey)
                            : (keyCapture.activeFocus ? I18n.t("guide.shortcuts.editor.keys.press", "Press a key...")
                                                      : I18n.t("guide.shortcuts.editor.keys.click", "Click, then press"))
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(11)
                        font.bold: shortcutsTabRoot.editKey !== ""
                        color: shortcutsTabRoot.editKey !== "" ? ThemeBackend.text : ThemeBackend.subtext0
                    }
                    Item {
                        id: keyCapture
                        anchors.fill: parent
                        Keys.onPressed: function(event) {
                            const mods = [];
                            if (event.modifiers & Qt.MetaModifier) mods.push("SUPER");
                            if (event.modifiers & Qt.ControlModifier) mods.push("CTRL");
                            if (event.modifiers & Qt.AltModifier) mods.push("ALT");
                            if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT");
                            const name = shortcutsTabRoot.keyName(event);
                            event.accepted = true;
                            if (name === "") return;
                            if (mods.length > 0) shortcutsTabRoot.editMods = mods;
                            shortcutsTabRoot.editKey = name;
                            keyCapture.focus = false;
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.IBeamCursor
                        onClicked: keyCapture.forceActiveFocus()
                    }
                }
            }

            // conflit
            Text {
                visible: shortcutsTabRoot.conflict !== null
                Layout.fillWidth: true
                Layout.leftMargin: rootObj.s(4)
                wrapMode: Text.Wrap
                text: shortcutsTabRoot.conflict ? I18n.t("guide.shortcuts.editor.conflict", { name: shortcutsTabRoot.titleOf(shortcutsTabRoot.conflict) }) : ""
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(10)
                color: ThemeBackend.peach
            }

            // application
            SettingsRow {
                visible: shortcutsTabRoot.adding || (shortcutsTabRoot.editEntry && shortcutsTabRoot.editEntry.commandEditable)
                rootObj: shortcutsTabRoot.rootObj
                searchable: false
                baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                icon: "󰀻"
                iconSize: 28
                iconFontSize: 14
                title: I18n.t("guide.shortcuts.editor.app.title", "Application")
                description: I18n.t("guide.shortcuts.editor.app.desc", "Pick an installed app to fill in the command")
                titlePixelSize: 12
                descriptionPixelSize: 10
                verticalPadding: rootObj.s(10)

                Input {
                    id: appInput
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: rootObj.s(260)
                    implicitHeight: rootObj.s(30)
                    placeholderText: I18n.t("guide.shortcuts.editor.app.search", "Search an app...")
                    showClearButton: true
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onTextEdited: function(t) { shortcutsTabRoot.appSearch = t; }
                    onCleared: shortcutsTabRoot.appSearch = ""
                }
            }
            Flow {
                visible: shortcutsTabRoot.appResults.length > 0
                Layout.fillWidth: true
                spacing: rootObj.s(6)
                Repeater {
                    model: shortcutsTabRoot.appResults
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
                                shortcutsTabRoot.editCommand = (modelData.command || []).map(shortcutsTabRoot.shellQuote).join(" ");
                                if (shortcutsTabRoot.adding && shortcutsTabRoot.editName === "") shortcutsTabRoot.editName = modelData.name;
                                appInput.clear();
                                shortcutsTabRoot.appSearch = "";
                            }
                        }
                    }
                }
            }

            // commande
            SettingsRow {
                visible: shortcutsTabRoot.adding || (shortcutsTabRoot.editEntry && shortcutsTabRoot.editEntry.commandEditable)
                rootObj: shortcutsTabRoot.rootObj
                searchable: false
                baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                icon: "󰆍"
                iconSize: 28
                iconFontSize: 14
                title: I18n.t("guide.shortcuts.editor.command.title", "Command")
                description: I18n.t("guide.shortcuts.editor.command.desc", "What the shortcut runs")
                titlePixelSize: 12
                descriptionPixelSize: 10
                verticalPadding: rootObj.s(10)

                Input {
                    id: commandInput
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: rootObj.s(320)
                    implicitHeight: rootObj.s(30)
                    text: shortcutsTabRoot.editCommand
                    placeholderText: I18n.t("guide.shortcuts.editor.command.placeholder", "e.g. firefox, kitty -e btop")
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onTextEdited: function(t) { shortcutsTabRoot.editCommand = t; }
                }
            }

            // nom
            SettingsRow {
                visible: shortcutsTabRoot.adding
                rootObj: shortcutsTabRoot.rootObj
                searchable: false
                baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                icon: "󰑕"
                iconSize: 28
                iconFontSize: 14
                title: I18n.t("guide.shortcuts.editor.name.title", "Name")
                description: I18n.t("guide.shortcuts.editor.name.desc", "Shown in this list (optional)")
                titlePixelSize: 12
                descriptionPixelSize: 10
                verticalPadding: rootObj.s(10)

                Input {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: rootObj.s(240)
                    implicitHeight: rootObj.s(30)
                    text: shortcutsTabRoot.editName
                    placeholderText: I18n.t("guide.shortcuts.editor.name.placeholder", "Shortcut name")
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onTextEdited: function(t) { shortcutsTabRoot.editName = t; }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: rootObj.s(8)

                LoaderIcon {
                    Layout.preferredWidth: rootObj.s(28)
                    Layout.preferredHeight: rootObj.s(28)
                    running: shortcutsTabRoot.busy
                    visible: shortcutsTabRoot.busy
                    accentColor: ThemeBackend.mauve
                }
                ClickButton {
                    Layout.preferredHeight: rootObj.s(32)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonText: I18n.t("guide.shortcuts.editor.cancel", "Cancel")
                    textFontSize: rootObj.s(11)
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    onTriggered: { shortcutsTabRoot.editing = false; shortcutsTabRoot.writeError = ""; }
                }
                ClickButton {
                    Layout.preferredHeight: rootObj.s(32)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonIcon: "󰄬"
                    buttonText: I18n.t("guide.shortcuts.editor.save", "Save")
                    textFontSize: rootObj.s(11)
                    iconFontSize: rootObj.s(13)
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    enabled: !shortcutsTabRoot.busy
                    onTriggered: shortcutsTabRoot.save()
                }
            }
        }

        // ---------- liste par catégorie ----------
        Repeater {
            model: shortcutsTabRoot.categoryIds

            GuideListBox {
                id: catBox
                rootObj: shortcutsTabRoot.rootObj
                required property string modelData
                readonly property var items: shortcutsTabRoot.visibleBinds(modelData)
                visible: items.length > 0
                icon: shortcutsTabRoot.categoryIcons[modelData]
                title: shortcutsTabRoot.categoryName(modelData)
                description: I18n.t("guide.shortcuts.categories." + modelData + "_desc", "")

                Repeater {
                    model: catBox.items

                    SettingsRow {
                        id: bindRow
                        required property var modelData
                        readonly property bool isEdited: shortcutsTabRoot.editing && shortcutsTabRoot.editEntry !== null && shortcutsTabRoot.editEntry.line === modelData.line
                        rootObj: shortcutsTabRoot.rootObj
                        searchable: false
                        baseColor: isEdited ? Qt.alpha(ThemeBackend.mauve, 0.18) : Qt.alpha(ThemeBackend.surface1, 0.35)
                        icon: shortcutsTabRoot.categoryIcons[catBox.modelData]
                        iconSize: 28
                        iconFontSize: 14
                        title: shortcutsTabRoot.titleOf(modelData)
                        description: modelData.command !== "" ? modelData.command
                            : modelData.loop ? I18n.t("guide.shortcuts.loop_desc", "Generated by the loop at the end of keybinds.lua")
                            : modelData.action
                        titlePixelSize: 12
                        descriptionPixelSize: 10
                        verticalPadding: rootObj.s(8)
                        controlSpacing: rootObj.s(4)

                        Repeater {
                            model: bindRow.modelData.mods.concat([bindRow.modelData.key])
                            KeyCap {
                                required property string modelData
                                required property int index
                                Layout.alignment: Qt.AlignVCenter
                                label: index < bindRow.modelData.mods.length ? shortcutsTabRoot.modLabel(modelData) : shortcutsTabRoot.keyLabel(modelData)
                            }
                        }

                        IconButton {
                            visible: bindRow.modelData.editable === true
                            Layout.alignment: Qt.AlignVCenter
                            Layout.leftMargin: rootObj.s(6)
                            size: rootObj.s(28)
                            cornerRadius: rootObj.s(8)
                            buttonIcon: "󰏫"
                            iconFontSize: rootObj.s(14)
                            accentColor: ThemeBackend.surface0
                            textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                            onClicked: shortcutsTabRoot.startEdit(bindRow.modelData)
                        }

                        DeleteButton {
                            readonly property bool armed: shortcutsTabRoot.pendingDelete === bindRow.modelData.line
                            visible: bindRow.modelData.editable === true
                            Layout.alignment: Qt.AlignVCenter
                            size: rootObj.s(28)
                            cornerRadius: rootObj.s(8)
                            iconFontSize: rootObj.s(14)
                            buttonIcon: armed ? "󰄬" : "󰆴"
                            accentColor: armed ? ThemeBackend.red : ThemeBackend.surface0
                            textColor: armed ? ThemeBackend.crust : ThemeBackend.red
                            onClicked: shortcutsTabRoot.remove(bindRow.modelData)
                        }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.topMargin: rootObj.s(2)
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: I18n.t("guide.shortcuts.notice", "Changes are saved to keybinds.lua and applied right away. A backup is kept in keybinds.lua.bak.")
            font.family: ThemeBackend.fontFamily
            font.pixelSize: rootObj.s(10)
            color: Qt.alpha(ThemeBackend.subtext0, 0.6)
        }
    }
}
