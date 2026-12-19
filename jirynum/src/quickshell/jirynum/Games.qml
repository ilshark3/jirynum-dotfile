pragma Singleton
import QtQuick
import "../"
import Quickshell
import Quickshell.Io

// Bibliothèque de jeux Jirynum : détection automatique (Steam, Heroic, Lutris,
// applications « Game ») et jeux ajoutés à la main. Tout passe par
// scripts/system/games.py ; le résultat est mis en cache dans
// ~/.cache/jirynum/games.json, surveillé ici pour que le widget et les
// paramètres se mettent à jour ensemble.
Singleton {
    id: root

    readonly property string script: Caching.jirynumDir + "/scripts/system/games.py"
    readonly property string cachePath: Caching.cacheDir + "/games.json"

    property var games: []              // tous, y compris masqués
    property var sources: ["steam", "heroic", "lutris", "desktop"]
    property int scannedAt: 0
    property bool scanning: false
    property string lastError: ""

    readonly property var visibleGames: games.filter(g => !g.hidden)
    readonly property var recentGames: visibleGames.slice().sort((a, b) => (b.lastPlayed || 0) - (a.lastPlayed || 0) || a.name.localeCompare(b.name))

    // Image à afficher : jaquette > bannière > icône
    function coverOf(g) {
        if (!g) return "";
        let c = g.cover || "";
        if (c !== "" && !c.startsWith("http") && !c.startsWith("file:")) c = "file://" + c;
        return c;
    }
    function headerOf(g) {
        if (!g) return "";
        let c = g.header || "";
        if (c !== "" && !c.startsWith("http") && !c.startsWith("file:")) c = "file://" + c;
        return c;
    }
    function iconOf(g) {
        if (!g) return "";
        if (g.iconFile) return "file://" + g.iconFile;
        if (g.icon && g.icon.startsWith("/")) return "file://" + g.icon;
        if (g.icon) return Quickshell.iconPath(g.icon, true);
        return "";
    }

    function launch(g) {
        if (!g || !g.command) return;
        Quickshell.execDetached(["sh", "-c", g.command]);
        run(["played", g.id]);
    }

    function rescan() { run(["scan"]); }
    function add(name, command, icon, cover) { run(["add", name, command, icon || "", cover || ""]); }
    function edit(id, name, command, icon, cover) { run(["edit", id, name, command, icon || "", cover || ""]); }
    function remove(id) { run(["remove", id]); }
    function setHidden(id, hidden) { run([hidden ? "hide" : "unhide", id]); }
    function setSourceEnabled(src, on) {
        let l = sources.filter(s => s !== src);
        if (on) l.push(src);
        run(["sources", l.join(",")]);
    }

    // file d'attente : une commande à la fois
    property var queue: []
    function run(args) {
        queue = queue.concat([args]);
        if (!proc.running) next();
    }
    function next() {
        if (queue.length === 0) { scanning = false; return; }
        scanning = true;
        proc.command = ["python3", "-I", script].concat(queue[0]);
        queue = queue.slice(1);
        proc.running = true;
    }

    function apply(text) {
        try {
            let d = JSON.parse(text);
            games = d.games || [];
            sources = d.sources || [];
            scannedAt = d.scannedAt || 0;
            lastError = "";
        } catch (e) {}
    }

    Process {
        id: proc
        stdout: StdioCollector { onStreamFinished: if (text.trim() !== "") root.apply(text) }
        stderr: StdioCollector { onStreamFinished: if (text.trim() !== "") root.lastError = text.trim() }
        onExited: root.next()
    }

    // Le cache est relu dès qu'il change (autre instance, script lancé à la main…)
    FileView {
        path: root.cachePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.apply(text())
    }

    // Nouveau scan au démarrage puis toutes les 10 minutes (jeux installés entre-temps)
    Component.onCompleted: rescan()
    Timer {
        interval: 10 * 60 * 1000
        repeat: true
        running: true
        onTriggered: root.rescan()
    }

    IpcHandler {
        target: "jirynumGames"
        function rescan(): void { root.rescan(); }
        function list(): string { return root.visibleGames.map(g => g.name).join("\n"); }
        function launch(name: string): void {
            let g = root.visibleGames.find(x => x.name.toLowerCase() === name.toLowerCase());
            if (g) root.launch(g);
        }
    }
}
