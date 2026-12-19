import QtQuick
import "../"
import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io


// Galerie plein écran, reprise de Jirynum (ilshark3/jirynum-app) :
// - sources : Local (sous-dossiers compris), Favoris, Récents, Wallhaven
// - recherche instantanée, tri, filtre de couleur (Wallhaven)
// - 7 dispositions : Arc, Bandes, Cartes, Pellicule, Vitrine, Cascade, Inclinées
//
// Clavier : ← → / molette parcourir · Entrée appliquer · Ctrl+D favori
// Ctrl+R au hasard · Ctrl+E montrer le fichier · Suppr corbeille
// Ctrl+H exclure de la rotation · Ctrl+F chercher · Tab disposition
// Page préc./suiv. saut de 10 · Échap fermer
// Wallhaven : défilement infini, la suite se charge en avançant
PanelWindow {
    id: picker

    visible: JWalls.galleryOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusiveZone: -1
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-gallery"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var cfg: JWalls.cfg
    readonly property var style: JWalls.styles[Math.max(0, Math.min(cfg.galleryStyle, JWalls.styles.length - 1))]
    readonly property real k: width / 1920

    // ---------- État ----------
    property string source: cfg.gallerySource
    property var entries: []          // [{ path, name, url?, thumb?, id?, w?, h? }]
    property int sel: 0
    property real pos: sel
    property var aspects: ({})        // clé -> largeur / hauteur
    property int colorIndex: 0
    property string status: ""
    readonly property var current: entries[sel] ?? null
    readonly property bool online: source === "wallhaven"

    property bool jump: false        // true = déplacement sans animation
    Behavior on pos {
        enabled: !picker.jump
        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
    }

    function toggle() { JWalls.galleryOpen = !JWalls.galleryOpen }

    IpcHandler {
        target: "jirynumGallery"
        function open(): void { JWalls.galleryOpen = true }
        function close(): void { JWalls.galleryOpen = false }
        function toggle(): void { picker.toggle() }
        function move(n: int): void { picker.move(n) }
        function count(): int { return picker.entries.length }
    }

    onVisibleChanged: if (visible) {
        JWalls.scan()
        search.text = ""
        status = ""
        refresh(true)
        if (online && JWalls.online.length === 0) searchOnline(1)
        keys.forceActiveFocus()
    }

    // Recalcule la liste affichée
    function refresh(selectCurrent) {
        const q = search.text.toLowerCase().trim()
        if (online) {
            entries = JWalls.online
        } else {
            let list = JWalls.entriesFor(source)
            if (q !== "") list = list.filter(e => e.name.toLowerCase().includes(q) || e.path.toLowerCase().includes(q))
            if (source === "local") list = JWalls.sortLocal(list, cfg.localSort)
            entries = list
        }
        let i = selectCurrent ? entries.findIndex(e => e.path === JWalls.currentPath) : -1
        if (i < 0) i = Math.min(sel, Math.max(0, entries.length - 1))
        jump = selectCurrent      // pas d'animation à l'ouverture
        sel = Math.max(0, i)
        jump = false
    }

    function setSource(id) {
        cfg.gallerySource = id
        source = id
        search.text = ""
        sel = 0
        if (online) searchOnline(1)
        else refresh(id === "local")
    }

    function searchOnline(page) {
        JWalls.searchWallhaven(search.text.trim(), page, colorIndex)
    }

    Connections {
        target: JWalls
        function onOnlineChanged() {
            if (!picker.online) return
            picker.entries = JWalls.online
            if (!JWalls.onlineAppended) picker.sel = 0     // nouvelle recherche : retour au début
        }
        function onLocalFilesChanged() { if (picker.visible && !picker.online) picker.refresh(false) }
    }

    // Défilement infini (Wallhaven) : charge la suite à l'approche de la fin
    onSelChanged: if (online && sel >= entries.length - 8) JWalls.loadMoreWallhaven()

    function move(delta) {
        if (entries.length === 0) return
        sel = Math.max(0, Math.min(entries.length - 1, sel + delta))
    }

    function applyCurrent() {
        const e = current
        if (!e) return
        if (online) { JWalls.fetch(e, "apply"); status = "Téléchargement…" }
        else JWalls.apply(e.path)
    }

    function favoriteCurrent() {
        const e = current
        if (!e) return
        if (online) { JWalls.fetch(e, "favorite"); status = "Ajout aux favoris…"; return }
        JWalls.toggleFavorite(e.path)
        status = JWalls.isFavorite(e.path) ? "Ajouté aux favoris" : "Retiré des favoris"
        if (source === "favorites") refresh(false)
    }

    function trashCurrent() {
        const e = current
        if (!e || online) return
        JWalls.trash(e.path)
        status = "« " + e.name + " » mis à la corbeille"
        refresh(false)
    }

    function hideCurrent() {
        const e = current
        if (!e || online) return
        JWalls.toggleHidden(e.path)
        status = JWalls.isHidden(e.path) ? "Exclu de la rotation" : "Remis dans la rotation"
    }

    function cycleStyle() {
        cfg.galleryStyle = (cfg.galleryStyle + 1) % JWalls.styles.length
    }

    // Proportions des images : regroupées et appliquées après coup
    // (les modifier pendant le calcul de la disposition créait une boucle)
    property var pendingAspects: ({})
    function setAspect(key, a) {
        pendingAspects[key] = a
        aspectTimer.restart()
    }
    Timer {
        id: aspectTimer
        interval: 16
        onTriggered: {
            picker.aspects = Object.assign({}, picker.aspects, picker.pendingAspects)
            picker.pendingAspects = {}
        }
    }

    function keyOf(e) { return e.id ?? e.path }
    function imageUrl(e) { return e.thumb ?? ("file://" + e.path) }

    // ---------- Disposition (algorithme de Jirynum) ----------
    readonly property int windowSize: 61          // cartes gardées autour de la sélection
    readonly property var layout: {
        const n = entries.length
        const out = {}
        if (n === 0 || width === 0) return out
        const s = style
        const SW = s.sw * k, SH = s.sh * k, gap = s.gap * k
        const maxW = s.w0 * k, maxH = s.h0 * k * 1.25
        const cx = width / 2, cy = height / 2 + 30
        const p = pos
        const lo = Math.max(0, Math.floor(p) - 30), hi = Math.min(n - 1, Math.ceil(p) + 30)
        const xs = {}, ws = {}, hs = {}
        let acc = 0
        for (let i = lo; i <= hi; i++) {
            const t = Math.min(Math.abs(i - p), 1)
            const e = entries[i]
            const a = aspects[keyOf(e)] ?? (e.w && e.h ? e.w / e.h : 16 / 9)
            const cw = Math.min(maxW, maxH * a), ch = cw / a
            ws[i] = cw + (SW - cw) * t
            hs[i] = ch + (SH - ch) * t
            xs[i] = acc
            acc += ws[i] + gap
        }
        const k0 = Math.max(lo, Math.min(hi, Math.floor(p))), k1 = Math.min(k0 + 1, hi)
        const f = p - k0
        const c0 = xs[k0] + ws[k0] / 2, c1 = xs[k1] + ws[k1] / 2
        const shift = cx - (c0 + (c1 - c0) * f)
        for (let i = lo; i <= hi; i++) {
            const ad = Math.abs(i - p), t = Math.min(ad, 1)
            const x = xs[i] + shift
            out[i] = {
                x: x, y: cy - hs[i] / 2 - s.rise * k * t, w: ws[i], h: hs[i], t: t, ad: ad,
                near: x + ws[i] > -60 && x < width + 60
            }
        }
        return out
    }

    // Clic dans le vide = fermeture
    MouseArea {
        anchors.fill: parent
        onClicked: JWalls.galleryOpen = false
        onWheel: wheel => picker.move(wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0 ? -1 : 1)
    }

    // ---------- Clavier ----------
    Item {
        id: keys
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier
            switch (event.key) {
            case Qt.Key_Escape:
                if (search.activeFocus && search.text !== "") { search.text = ""; keys.forceActiveFocus() }
                else JWalls.galleryOpen = false
                break
            case Qt.Key_Left: picker.move(-1); break
            case Qt.Key_Right: picker.move(1); break
            case Qt.Key_Home: picker.sel = 0; break
            case Qt.Key_End: picker.sel = Math.max(0, picker.entries.length - 1); break
            case Qt.Key_Return:
            case Qt.Key_Enter: picker.applyCurrent(); break
            case Qt.Key_Tab: picker.cycleStyle(); break
            case Qt.Key_Delete: picker.trashCurrent(); break
            case Qt.Key_PageUp: picker.move(-10); break
            case Qt.Key_PageDown: picker.move(10); break
            default:
                if (ctrl && event.key === Qt.Key_D) picker.favoriteCurrent()
                else if (ctrl && event.key === Qt.Key_R) {
                    if (picker.entries.length > 0) {
                        picker.sel = Math.floor(Math.random() * picker.entries.length)
                        picker.applyCurrent()
                    }
                }
                else if (ctrl && event.key === Qt.Key_E) { if (picker.current && !picker.online) { JWalls.reveal(picker.current.path); JWalls.galleryOpen = false } }
                else if (ctrl && event.key === Qt.Key_H) picker.hideCurrent()
                else if (ctrl && event.key === Qt.Key_F) search.forceActiveFocus()
                else if (!ctrl && event.text.length === 1 && event.text.trim() !== "") {
                    // taper au clavier = chercher
                    search.forceActiveFocus()
                    search.insert(search.cursorPosition, event.text)
                }
                else return
            }
            event.accepted = true
        }
    }

    // ---------- Cartes ----------
    // Anneau de cartes : chaque emplacement garde son image tant que son index
    // reste dans la fenêtre, donc rien ne se recharge en parcourant.
    Repeater {
        model: picker.windowSize

        Item {
            id: card
            required property int index
            readonly property int start: picker.sel - Math.floor(picker.windowSize / 2)
            readonly property int i: start + (((index - start) % picker.windowSize) + picker.windowSize) % picker.windowSize
            readonly property var entry: picker.entries[i] ?? null
            readonly property var geo: picker.layout[i] ?? null
            readonly property bool shown: entry !== null && geo !== null && geo.near
            readonly property bool selected: i === picker.sel

            visible: shown
            x: geo?.x ?? 0
            y: geo?.y ?? 0
            width: geo?.w ?? 0
            height: geo?.h ?? 0
            z: geo ? 100 - geo.ad * 10 : 0

            transform: Matrix4x4 {
                readonly property real sk: Math.tan(picker.style.skew * Math.PI / 180)
                matrix: Qt.matrix4x4(1, sk, 0, -sk * card.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            }

            ClippingRectangle {
                anchors.fill: parent
                radius: picker.style.radius * picker.k
                color: ThemeBackend.surface0

                Image {
                    anchors.fill: parent
                    source: card.shown ? picker.imageUrl(card.entry) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize.width: 960
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    onStatusChanged: if (status === Image.Ready && card.entry && implicitHeight > 0) {
                        const key = picker.keyOf(card.entry)
                        const a = implicitWidth / implicitHeight
                        if (Math.abs((picker.aspects[key] ?? 0) - a) > 0.01)
                            picker.setAspect(key, a)
                    }
                }

                // Assombrit légèrement les cartes non sélectionnées
                Rectangle {
                    anchors.fill: parent
                    color: "black"
                    opacity: (card.geo?.t ?? 1) * 0.25
                }

                // Badges : favori, exclu, fond actuel
                Row {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 8
                    spacing: 6
                    visible: card.entry !== null && (card.geo?.t ?? 1) < 0.5

                    Text {
                        visible: card.entry && !picker.online && JWalls.isHidden(card.entry.path)
                        text: "\uf070"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: 14
                        color: "white"
                        style: Text.Outline
                        styleColor: "#80000000"
                    }
                }
            }

            // Contour de la carte sélectionnée
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                radius: picker.style.radius * picker.k
                border.width: 2 * (1 - (card.geo?.t ?? 1))
                border.color: ThemeBackend.blue
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) { picker.sel = card.i; picker.favoriteCurrent(); return }
                    if (card.selected) picker.applyCurrent()
                    else picker.sel = card.i
                }
                onWheel: wheel => picker.move(wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0 ? -1 : 1)
            }
        }
    }

    // ---------- Barre d'outils ----------
    Rectangle {
        id: toolbar
        anchors.horizontalCenter: parent.horizontalCenter
        y: 200 * picker.k
        z: 2000
        width: toolRow.width + 20
        height: 60
        radius: JWalls.barRadius
        color: Qt.alpha(ThemeBackend.base, 0.9)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.surface2, 0.6)

        MouseArea { anchors.fill: parent }   // ne ferme pas la galerie

        Row {
            id: toolRow
            anchors.centerIn: parent
            spacing: 8

            // Source : un seul menu, comme dans Jirynum
            GalleryMenu {
                anchors.verticalCenter: parent.verticalCenter
                minWidth: 190
                icon: JWalls.sources.find(s => s.id === picker.source)?.icon ?? ""
                options: JWalls.sources.map(s => s.name)
                current: Math.max(0, JWalls.sources.findIndex(s => s.id === picker.source))
                onSelected: i => { if (JWalls.sources[i].id !== picker.source) picker.setSource(JWalls.sources[i].id) }
            }

            // Recherche
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 300
                height: 40
                radius: JWalls.buttonRadius
                color: Qt.alpha(ThemeBackend.surface0, 0.9)
                border.width: 1
                border.color: search.activeFocus ? ThemeBackend.blue : Qt.alpha(ThemeBackend.surface2, 0.5)

                Text {
                    id: searchIcon
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    text: "\uf002"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: 13
                    color: ThemeBackend.subtext1
                }
                TextInput {
                    id: search
                    anchors.left: searchIcon.right
                    anchors.leftMargin: 10
                    anchors.right: clearSearch.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: ThemeBackend.text
                    selectionColor: ThemeBackend.blue
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: 13
                    clip: true

                    onTextChanged: searchTimer.restart()
                    Keys.onReturnPressed: { searchTimer.stop(); picker.online ? picker.searchOnline(1) : picker.refresh(false); keys.forceActiveFocus() }
                    Keys.onTabPressed: picker.cycleStyle()
                    Keys.onEscapePressed: { if (text !== "") text = ""; keys.forceActiveFocus() }
                    Keys.onUpPressed: keys.forceActiveFocus()
                    Keys.onDownPressed: keys.forceActiveFocus()

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        text: picker.online ? "Chercher sur Wallhaven…" : "Filtrer les fonds…"
                        color: ThemeBackend.subtext1
                        font: search.font
                    }
                }
                Text {
                    id: clearSearch
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    visible: search.text !== ""
                    text: "\uf00d"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: 12
                    color: ThemeBackend.subtext1
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { search.text = ""; keys.forceActiveFocus() }
                    }
                }
                // la recherche se lance toute seule après la frappe
                Timer {
                    id: searchTimer
                    interval: picker.online ? 600 : 200
                    onTriggered: picker.online ? picker.searchOnline(1) : picker.refresh(false)
                }
            }

            // Couleur (Wallhaven)
            GalleryMenu {
                anchors.verticalCenter: parent.verticalCenter
                visible: picker.online
                icon: "\uf1fc"
                minWidth: 140
                options: JWalls.colors.map(c => c.name)
                current: picker.colorIndex
                onSelected: i => { picker.colorIndex = i; picker.searchOnline(1) }
            }

            // Tri
            GalleryMenu {
                anchors.verticalCenter: parent.verticalCenter
                visible: picker.source === "local" || picker.online
                icon: "\uf0dc"
                minWidth: 160
                options: picker.online ? JWalls.whSorts : JWalls.localSorts.map(s => s.name)
                current: picker.online ? picker.cfg.whSort : Math.max(0, JWalls.localSorts.findIndex(s => s.value === picker.cfg.localSort))
                onSelected: i => {
                    if (picker.online) { picker.cfg.whSort = i; picker.searchOnline(1) }
                    else { picker.cfg.localSort = JWalls.localSorts[i].value; picker.refresh(false) }
                }
            }

            // Disposition
            GalleryMenu {
                anchors.verticalCenter: parent.verticalCenter
                icon: "\uf00a"
                minWidth: 150
                options: JWalls.styles.map(st => st.name)
                current: picker.cfg.galleryStyle
                onSelected: i => picker.cfg.galleryStyle = i
            }

            ToolButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "\uf013"
                tooltip: "Paramètres"
                onClicked: {
                    JWalls.galleryOpen = false
                    Quickshell.execDetached(["jirynum", "settings", "wallpapers"])
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: 8
                leftPadding: 2
                text: picker.entries.length === 0 ? "0" : (picker.sel + 1) + " / " + picker.entries.length
                      + (picker.online && JWalls.onlineHasNext ? "+" : "")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: 12
                color: ThemeBackend.subtext0
            }
        }
    }

    // ---------- Boutons d'action (sous les images) ----------
    Rectangle {
        id: actions
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: captionBox.top
        anchors.bottomMargin: 14
        z: 2000
        visible: picker.current !== null
        width: actionRow.width + 20
        height: 60
        radius: JWalls.barRadius
        color: Qt.alpha(ThemeBackend.base, 0.9)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.surface2, 0.6)

        MouseArea { anchors.fill: parent }

        readonly property bool isFav: picker.current !== null && !picker.online && JWalls.isFavorite(picker.current.path)
        readonly property bool isHidden: picker.current !== null && !picker.online && JWalls.isHidden(picker.current.path)

        Row {
            id: actionRow
            anchors.centerIn: parent
            spacing: 8

            ToolButton {
                icon: "\uf053"
                tooltip: "Précédent (←)"
                enabled: picker.sel > 0
                onClicked: picker.move(-1)
            }
            ToolButton {
                icon: "\uf00c"
                text: "Appliquer"
                tooltip: "Entrée"
                accent: true
                onClicked: picker.applyCurrent()
            }
            ToolButton {
                icon: "\uf054"
                tooltip: "Suivant (→)"
                enabled: picker.sel < picker.entries.length - 1
                onClicked: picker.move(1)
            }
            ToolButton {
                icon: "\uf074"
                text: "Au hasard"
                tooltip: "Ctrl+R"
                onClicked: {
                    if (picker.entries.length === 0) return
                    picker.sel = Math.floor(Math.random() * picker.entries.length)
                    picker.applyCurrent()
                }
            }
            ToolButton {
                icon: "\uf005"
                text: actions.isFav ? "Favori" : "Ajouter aux favoris"
                tooltip: "Ctrl+D"
                active: actions.isFav
                onClicked: picker.favoriteCurrent()
            }
            ToolButton {
                visible: !picker.online
                icon: actions.isHidden ? "\uf070" : "\uf06e"
                tooltip: actions.isHidden ? "Remettre dans la rotation (Ctrl+H)" : "Exclure de la rotation (Ctrl+H)"
                active: actions.isHidden
                activeColor: ThemeBackend.red
                onClicked: picker.hideCurrent()
            }
            ToolButton {
                visible: !picker.online
                icon: "\uf07c"
                tooltip: "Montrer le fichier (Ctrl+E)"
                onClicked: { JWalls.reveal(picker.current.path); JWalls.galleryOpen = false }
            }
            ToolButton {
                visible: !picker.online
                icon: "\uf1f8"
                tooltip: "Mettre à la corbeille (Suppr)"
                danger: true
                onClicked: picker.trashCurrent()
            }
        }
    }

    // ---------- Message quand la liste est vide ----------
    Column {
        anchors.centerIn: parent
        spacing: 8
        visible: picker.entries.length === 0
        z: 1500

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: picker.online && JWalls.onlineLoading ? "Chargement…"
                : picker.online && JWalls.onlineError !== "" ? JWalls.onlineError
                : JWalls.scanning ? "Recherche des images…"
                : search.text !== "" ? "Aucun résultat pour « " + search.text + " »"
                : picker.source === "favorites" ? "Aucun favori pour l'instant"
                : picker.source === "recent" ? "Aucun fond récent"
                : "Aucune image dans " + JWalls.cfg.wallpaperDir
            font.family: ThemeBackend.fontFamily
            font.pixelSize: 18
            font.bold: true
            color: "white"
            style: Text.Outline
            styleColor: "#80000000"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: text !== ""
            text: picker.source === "favorites" && search.text === "" ? "Dans la galerie, Ctrl+D (ou clic droit) ajoute le fond sélectionné aux favoris."
                : picker.source === "recent" ? "Les fonds appliqués apparaîtront ici."
                : picker.source === "local" && !JWalls.scanning && search.text === "" ? "Télécharge des collections dans Paramètres › Fond d'écran."
                : ""
            font.family: ThemeBackend.fontFamily
            font.pixelSize: 12
            color: "white"
            style: Text.Outline
            styleColor: "#80000000"
        }
    }

    // ---------- Pied : nom de l'image ----------
    Rectangle {
        id: captionBox
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 26
        z: 2000
        visible: picker.current !== null
        width: caption.implicitWidth + 40
        height: 48
        radius: JWalls.buttonRadius + 4   // pied de 48 px : même marge visuelle
        color: Qt.alpha(ThemeBackend.base, 0.88)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.surface2, 0.6)

        Text {
            id: caption
            anchors.centerIn: parent
            readonly property var e: picker.current
            text: !e ? ""
                : (picker.status !== "" ? picker.status
                : ((!picker.online && JWalls.isFavorite(e.path)) ? "★ " : "")
                  + e.name
                  + (e.path === JWalls.currentPath ? "  ·  actuel" : "")
                  + (picker.online && e.w ? "  ·  " + e.w + "×" + e.h : "")
                  + (JWalls.downloading !== "" ? "  ·  téléchargement…" : "")
                  + (picker.online && JWalls.onlineLoading ? "  ·  chargement de la suite…" : ""))
            font.family: ThemeBackend.fontFamily
            font.pixelSize: 14
            color: ThemeBackend.text
        }

        // Le message d'état s'efface après 2 s
        Timer {
            running: picker.status !== ""
            interval: 2000
            onTriggered: picker.status = ""
        }
    }
}
