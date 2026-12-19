pragma Singleton
import QtQuick
import "../"
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland


// Gestion des fonds d'écran, reprise de l'application Jirynum (ilshark3/jirynum-app) :
// sources (dossier local, favoris, récents, Wallhaven), favoris, historique,
// rotation automatique (aléatoire sans répétition, jour / nuit),
// fond suivant / précédent, collections GitHub téléchargeables.
Singleton {
    id: root

    // Réglages de la galerie Jirynum (fichier séparé de celui de Jirynum)
    readonly property var cfg: store
    property bool galleryOpen: false
    readonly property string currentPath: Wallpaper.getWallpaperPath("") || ""
    readonly property int buttonRadius: Math.min(ThemeBackend.borderRadius, 20)
    readonly property int barRadius: buttonRadius + 10

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/jirynum/gallery.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter() }
        printErrors: false

        JsonAdapter {
            id: store
            property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
            property var favorites: []
            property var history: []
            property var hidden: []
            property int galleryStyle: 3
            property string gallerySource: "local"
            property string localSort: "name"
            property int whSort: 0
            property string whApiKey: ""
            property bool whSfwOnly: true
            property int whOrientation: 0
            property int whMinRes: 0
            property bool rotateEnabled: false
            property int rotateMinutes: 30
            property string rotateSource: "folder"
            property bool rotateShuffle: true
            property bool rotatePauseFullscreen: true
            property bool dayNightEnabled: false
            property string dayFolder: ""
            property string nightFolder: ""
            property string dayStart: "07:00"
            property string nightStart: "20:00"
        }
    }
    readonly property string cacheDir: Quickshell.env("HOME") + "/.cache/jirynum"

    // ---------- Styles de la galerie (mêmes valeurs que Jirynum) ----------
    // nom, largeur/hauteur centre, largeur/hauteur côtés, écart, inclinaison, relevé, arrondi
    readonly property var styles: [
        { name: "Arc",       w0: 640, h0: 360, sw: 200, sh: 340, gap: 16,  skew: -9, rise: 0,   radius: 14 },
        { name: "Bandes",    w0: 560, h0: 320, sw: 60,  sh: 320, gap: 10,  skew: 0,  rise: 0,   radius: 6 },
        { name: "Cartes",    w0: 600, h0: 338, sw: 420, sh: 236, gap: -90, skew: 0,  rise: 50,  radius: 22 },
        { name: "Pellicule", w0: 560, h0: 315, sw: 320, sh: 180, gap: 12,  skew: 0,  rise: 0,   radius: 4 },
        { name: "Vitrine",   w0: 960, h0: 540, sw: 180, sh: 100, gap: 24,  skew: 0,  rise: 0,   radius: 16 },
        { name: "Cascade",   w0: 600, h0: 338, sw: 300, sh: 170, gap: 20,  skew: 0,  rise: -60, radius: 14 },
        { name: "Inclinées", w0: 600, h0: 338, sw: 300, sh: 338, gap: 8,   skew: 12, rise: 0,   radius: 10 }
    ]

    readonly property var sources: [
        { id: "local", name: "Local", icon: "\uf07b" },
        { id: "favorites", name: "Favoris", icon: "\uf005" },
        { id: "recent", name: "Récents", icon: "\uf1da" },
        { id: "wallhaven", name: "Wallhaven", icon: "\uf0ac" }
    ]

    readonly property var localSorts: [
        { name: "Nom", value: "name" },
        { name: "Plus récents", value: "newest" },
        { name: "Plus anciens", value: "oldest" },
        { name: "Aléatoire", value: "random" }
    ]
    readonly property var whSorts: ["Populaires", "Plus récents", "Plus vus", "Plus aimés", "Tendances"]
    readonly property var whSortKeys: ["toplist", "date_added", "views", "favorites", "hot"]

    // Couleurs (palette imposée par Wallhaven)
    readonly property var colors: [
        { name: "Toutes", hex: "" },
        { name: "Rouge", hex: "cc0000" }, { name: "Orange", hex: "ff9900" }, { name: "Jaune", hex: "ffff00" },
        { name: "Vert", hex: "669900" }, { name: "Turquoise", hex: "66cccc" }, { name: "Bleu", hex: "0066cc" },
        { name: "Violet", hex: "663399" }, { name: "Rose", hex: "ea4c88" }, { name: "Noir", hex: "000000" },
        { name: "Blanc", hex: "ffffff" }
    ]
    readonly property var resolutions: [
        { name: "Aucune", w: 0, h: 0 }, { name: "1920 × 1080", w: 1920, h: 1080 },
        { name: "2560 × 1440", w: 2560, h: 1440 }, { name: "3840 × 2160 (4K)", w: 3840, h: 2160 }
    ]

    // Collections GitHub proposées par Jirynum (taille approximative en octets)
    readonly property var packs: [
        { repo: "dharmx/walls", size: 3132822235 },
        { repo: "vyrx-dev/Wallpapers", size: 997952366 },
        { repo: "D3Ext/aesthetic-wallpapers", size: 638714931 },
        { repo: "linuxdotexe/nordic-wallpapers", size: 688306364 },
        { repo: "orangci/walls-catppuccin-mocha", size: 413917662 },
        { repo: "DenverCoder1/minimalistic-wallpaper-collection", size: 277635804 },
        { repo: "AngelJumbo/gruvbox-wallpapers", size: 1641136872 },
        { repo: "rose-pine/wallpapers", size: 339658294 },
        { repo: "dracula/wallpaper", size: 98298798 }
    ]

    // ---------- Fichiers locaux ----------
    // [{ path, name, mtime }] : tout le dossier, sous-dossiers compris
    property var localFiles: []
    property bool scanning: false
    property var packCounts: ({})       // dossier de collection -> nombre d'images

    function scan() {
        if (scanner.running) return
        scanning = true
        scanner.buffer = []
        scanner.running = true
    }

    Process {
        id: scanner
        property var buffer: []
        command: ["find", "-L", root.cfg.wallpaperDir, "-type", "f",
            "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png",
            "-o", "-iname", "*.webp", "-o", "-iname", "*.bmp", ")",
            "-printf", "%T@\\t%p\\n"]
        stdout: SplitParser {
            onRead: line => {
                const tab = line.indexOf("\t")
                if (tab < 0) return
                const path = line.slice(tab + 1)
                scanner.buffer.push({ path: path, name: root.nameOf(path), mtime: parseFloat(line.slice(0, tab)) })
            }
        }
        onExited: {
            root.localFiles = buffer
            buffer = []
            root.scanning = false
            root.countPacks()
        }
    }

    Connections {
        target: store
        function onWallpaperDirChanged() { root.scan() }
    }
    Component.onCompleted: scan()

    function nameOf(path) {
        const base = path.slice(path.lastIndexOf("/") + 1)
        const dot = base.lastIndexOf(".")
        return dot > 0 ? base.slice(0, dot) : base
    }

    function sortLocal(list, how) {
        const out = list.slice()
        if (how === "newest") out.sort((a, b) => b.mtime - a.mtime)
        else if (how === "oldest") out.sort((a, b) => a.mtime - b.mtime)
        else if (how === "random") {
            for (let i = out.length - 1; i > 0; i--) {
                const j = Math.floor(Math.random() * (i + 1));
                [out[i], out[j]] = [out[j], out[i]]
            }
        } else out.sort((a, b) => a.name.localeCompare(b.name, undefined, { numeric: true }))
        return out
    }

    // ---------- Favoris, historique, exclusions ----------
    function isFavorite(path) { return cfg.favorites.indexOf(path) >= 0 }
    function isHidden(path) { return cfg.hidden.indexOf(path) >= 0 }

    function toggleFavorite(path) {
        cfg.favorites = isFavorite(path) ? cfg.favorites.filter(p => p !== path) : [path, ...cfg.favorites]
    }
    function toggleHidden(path) {
        cfg.hidden = isHidden(path) ? cfg.hidden.filter(p => p !== path) : [...cfg.hidden, path]
    }
    function clearHistory() { cfg.history = [] }

    // Entrées de la galerie pour les sources hors ligne
    function entriesFor(source) {
        if (source === "favorites")
            return cfg.favorites.map(p => ({ path: p, name: nameOf(p), mtime: 0 }))
        if (source === "recent")
            return cfg.history.map(p => ({ path: p, name: nameOf(p), mtime: 0 }))
        return localFiles
    }

    // ---------- Appliquer ----------
    property int historyIndex: 0     // pour « fond précédent » : position dans l'historique

    function apply(path, remember) {
        if (!path) return
        Wallpaper.setWallpaper("all", path, "")
        if (remember !== false) {
            cfg.history = [path, ...cfg.history.filter(p => p !== path)].slice(0, 100)
            historyIndex = 0
        }
        lastChange = Date.now()
    }

    // Fond précédent : remonte l'historique sans le réécrire
    function previous() {
        const h = cfg.history
        if (historyIndex + 1 >= h.length) return
        historyIndex++
        apply(h[historyIndex], false)
    }

    // ---------- Rotation ----------
    property double lastChange: Date.now()
    property var bag: []      // aléatoire : chaque image passe une fois avant de revenir

    function minutesOf(hhmm) {
        const m = /^(\d{1,2}):(\d{2})$/.exec(hhmm || "")
        return m ? Math.min(23, +m[1]) * 60 + Math.min(59, +m[2]) : 0
    }
    function isDay() {
        const d = minutesOf(cfg.dayStart), n = minutesOf(cfg.nightStart)
        const now = new Date(), t = now.getHours() * 60 + now.getMinutes()
        return d <= n ? (t >= d && t < n) : (t >= d || t < n)
    }

    function pool() {
        let list
        if (cfg.dayNightEnabled) {
            const folder = isDay() ? cfg.dayFolder : cfg.nightFolder
            list = folder ? localFiles.filter(f => f.path.startsWith(folder + "/")).map(f => f.path) : []
            if (list.length === 0) list = localFiles.map(f => f.path)
        } else if (cfg.rotateSource === "favorites") {
            list = cfg.favorites.slice()
        } else {
            list = localFiles.map(f => f.path)
        }
        return list.filter(p => !isHidden(p))
    }

    function next() {
        const list = pool()
        if (list.length === 0) return
        let pick
        if (cfg.rotateShuffle) {
            bag = bag.filter(p => list.indexOf(p) >= 0)
            if (bag.length === 0) {
                const fresh = list.filter(p => p !== root.currentPath)
                for (let i = fresh.length - 1; i > 0; i--) {
                    const j = Math.floor(Math.random() * (i + 1));
                    [fresh[i], fresh[j]] = [fresh[j], fresh[i]]
                }
                bag = fresh.length > 0 ? fresh : [list[0]]
            }
            pick = bag[0]
            bag = bag.slice(1)
        } else {
            const i = list.indexOf(root.currentPath)
            pick = list[(i + 1) % list.length]
        }
        apply(pick)
    }

    function random(list) {
        list = list ?? pool()
        if (list.length > 0) apply(list[Math.floor(Math.random() * list.length)])
    }

    property bool lastWasDay: isDay()

    Timer {
        interval: 20000
        repeat: true
        running: root.cfg.rotateEnabled || root.cfg.dayNightEnabled
        onTriggered: {
            // pas de changement pendant un jeu / une vidéo en plein écran
            if (root.cfg.rotatePauseFullscreen && (Hyprland.focusedWorkspace?.hasFullscreen ?? false)) return
            const day = root.isDay()
            const phaseChange = root.cfg.dayNightEnabled && day !== root.lastWasDay
            root.lastWasDay = day
            const due = root.cfg.rotateEnabled
                && Date.now() - root.lastChange >= Math.max(1, root.cfg.rotateMinutes) * 60000
            if (due || phaseChange) root.next()
        }
    }

    // ---------- Fichiers ----------
    function trash(path) {
        Quickshell.execDetached(["gio", "trash", path])
        localFiles = localFiles.filter(f => f.path !== path)
        cfg.favorites = cfg.favorites.filter(p => p !== path)
        cfg.history = cfg.history.filter(p => p !== path)
    }

    // Montre le fichier dans le gestionnaire de fichiers
    function reveal(path) {
        Quickshell.execDetached(["dbus-send", "--session", "--dest=org.freedesktop.FileManager1",
            "--type=method_call", "/org/freedesktop/FileManager1",
            "org.freedesktop.FileManager1.ShowItems", "array:string:file://" + path, "string:"])
    }

    // ---------- Wallhaven ----------
    property var online: []          // [{ id, path(url), thumb, name, w, h, local }]
    property bool onlineLoading: false
    property string onlineError: ""
    property int onlinePage: 1
    property bool onlineHasNext: false
    property int onlineRequest: 0

    // page > 1 = défilement infini : les résultats s'ajoutent à la suite
    property bool onlineAppended: false
    property string lastQuery: ""
    property int lastColor: 0

    function loadMoreWallhaven() {
        if (onlineLoading || !onlineHasNext) return
        searchWallhaven(lastQuery, onlinePage + 1, lastColor)
    }

    function searchWallhaven(query, page, colorIndex) {
        const req = ++onlineRequest
        onlineLoading = true
        onlineError = ""
        lastQuery = query
        lastColor = colorIndex
        const res = resolutions[Math.max(0, Math.min(cfg.whMinRes, resolutions.length - 1))]
        let w = res.w, h = res.h
        if (cfg.whOrientation === 1) [w, h] = [h, w]
        const color = colors[colorIndex] ?? colors[0]
        const sorting = cfg.whSort === 0 && query !== "" ? "relevance" : whSortKeys[cfg.whSort]
        let url = "https://wallhaven.cc/api/v1/search?q=" + encodeURIComponent(query)
            + "&sorting=" + sorting
            + "&purity=" + (cfg.whSfwOnly ? "100" : "110")
            + "&page=" + page
            + (cfg.whOrientation === 2 ? "" : cfg.whOrientation === 0 ? "&ratios=landscape" : "&ratios=portrait")
            + (w > 0 ? "&atleast=" + w + "x" + h : "")
            + (color.hex !== "" ? "&colors=" + color.hex + "&topRange=1y" : "")
            + (cfg.whApiKey !== "" ? "&apikey=" + encodeURIComponent(cfg.whApiKey) : "")

        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || req !== root.onlineRequest) return
            root.onlineLoading = false
            if (xhr.status !== 200) {
                root.onlineError = xhr.status === 429 ? "Trop de requêtes, réessaie dans un instant."
                                 : "Wallhaven ne répond pas (" + xhr.status + ")."
                if (page === 1) root.online = []
                return
            }
            try {
                const d = JSON.parse(xhr.responseText)
                const cats = { anime: " · Anime", people: " · Personnes", general: " · Général" }
                const items = d.data.map(x => ({
                    id: "wh-" + x.id,
                    url: x.path,
                    thumb: x.thumbs.large,
                    name: "Wallhaven" + (cats[x.category] ?? ""),
                    w: x.dimension_x, h: x.dimension_y,
                    path: root.cacheDir + "/wallhaven/" + x.path.slice(x.path.lastIndexOf("/") + 1)
                }))
                root.onlineAppended = page > 1
                if (page > 1) {
                    // sans doublons (le classement peut bouger entre deux pages)
                    const seen = new Set(root.online.map(e => e.id))
                    root.online = root.online.concat(items.filter(e => !seen.has(e.id)))
                } else root.online = items
                root.onlinePage = page
                root.onlineHasNext = page < (d.meta?.last_page ?? page)
            } catch (e) {
                root.onlineError = "Réponse illisible de Wallhaven."
                if (page === 1) root.online = []
            }
        }
        xhr.open("GET", url)
        xhr.send()
    }

    // Télécharge une image en ligne puis l'applique (ou la met en favori :
    // elle est alors copiée dans <dossier>/Favoris pour être gardée).
    property string downloading: ""
    function fetch(item, then) {
        downloading = item.id
        const fav = then === "favorite"
        const dest = fav ? root.cfg.wallpaperDir + "/Favoris/" + item.path.slice(item.path.lastIndexOf("/") + 1) : item.path
        downloader.dest = dest
        downloader.then = then
        downloader.command = ["sh", "-c", 'mkdir -p "$(dirname "$2")" && { [ -s "$2" ] || { curl -fsSL -o "$2.part" "$1" && mv "$2.part" "$2"; }; }',
            "sh", item.url, dest]
        downloader.running = true
    }

    Process {
        id: downloader
        property string dest
        property string then
        onExited: code => {
            root.downloading = ""
            if (code !== 0) { root.onlineError = "Téléchargement impossible."; return }
            if (then === "favorite") {
                if (!root.isFavorite(dest)) root.toggleFavorite(dest)
                root.scan()
            } else root.apply(dest)
        }
    }

    // ---------- Collections GitHub ----------
    property string packBusy: ""
    property string packStatus: ""

    function packFolder(repo) {
        const name = repo.split("/")[1]
        const earlier = packs.slice(0, packs.findIndex(p => p.repo === repo))
        return earlier.some(p => p.repo.split("/")[1].toLowerCase() === name.toLowerCase()) ? repo.replace("/", "-") : name
    }

    function countPacks() {
        const counts = {}
        for (const p of packs) {
            const prefix = root.cfg.wallpaperDir + "/" + packFolder(p.repo) + "/"
            counts[p.repo] = localFiles.filter(f => f.path.startsWith(prefix)).length
        }
        packCounts = counts
    }

    function formatSize(bytes) {
        return bytes >= 1e9 ? (bytes / 1e9).toFixed(1) + " Go" : Math.round(bytes / 1e6) + " Mo"
    }

    // Installe ou met à jour : clone superficiel, ne garde que les images (nouvelles seulement)
    function installPack(repo) {
        if (packBusy !== "") return
        packBusy = repo
        packStatus = "Téléchargement de " + repo + "…"
        packProcess.command = ["sh", "-c", `
            set -e
            tmp="$(mktemp -d)"
            trap 'rm -rf "$tmp"' EXIT
            git clone --depth 1 --quiet "https://github.com/$1.git" "$tmp/repo"
            mkdir -p "$2"
            cd "$tmp/repo"
            find . -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) | while IFS= read -r f; do
                dest="$2/$(printf '%s' "\${f#./}" | tr '/' '_')"
                [ -e "$dest" ] || mv "$f" "$dest"
            done
        `, "sh", repo, root.cfg.wallpaperDir + "/" + packFolder(repo)]
        packProcess.running = true
    }

    function uninstallPack(repo) {
        if (packBusy !== "") return
        Quickshell.execDetached(["gio", "trash", root.cfg.wallpaperDir + "/" + packFolder(repo)])
        packStatus = repo + " mis à la corbeille."
        rescanTimer.restart()
    }

    Timer { id: rescanTimer; interval: 800; onTriggered: root.scan() }

    Process {
        id: packProcess
        stderr: SplitParser { onRead: data => console.warn("collection:", data) }
        onExited: code => {
            root.packStatus = code === 0 ? root.packBusy + " installé." : "Échec du téléchargement de " + root.packBusy + "."
            root.packBusy = ""
            root.scan()
        }
    }

    // ---------- Commandes (Hyprland : Ctrl+Alt+N / Ctrl+Alt+B) ----------
    IpcHandler {
        target: "jirynumWallpaper"
        function next(): void { root.next() }
        function previous(): void { root.previous() }
        function random(): void { root.random(root.pool()) }
        function set(path: string): void { root.apply(path) }
        function current(): string { return root.currentPath }
    }
}
