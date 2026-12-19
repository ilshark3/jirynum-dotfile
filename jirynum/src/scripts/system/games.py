#!/usr/bin/env python3
"""Bibliothèque de jeux de Jirynum.

Détecte automatiquement les jeux installés et y ajoute ceux ajoutés à la main.

  games.py scan                          -> détecte, écrit le cache, affiche le JSON
  games.py add <nom> <commande> [icône] [image]
  games.py edit <id> <nom> <commande> [icône] [image]
  games.py remove <id>                   -> supprime un jeu ajouté à la main
  games.py hide <id> | unhide <id>       -> masque / ré-affiche un jeu détecté
  games.py played <id>                   -> note la date de dernière partie
  games.py sources <steam,desktop,...>   -> sources de détection actives

Sources : Steam (natif et Flatpak), Heroic (Epic, GOG, Amazon), Lutris,
applications de la catégorie « Game » (.desktop, y compris Flatpak).
Réglages : ~/.config/jirynum/games.json ; cache : ~/.cache/jirynum/games.json
"""
import configparser, glob, json, os, re, sqlite3, sys, time, uuid

HOME = os.path.expanduser("~")
CONFIG_HOME = os.environ.get("XDG_CONFIG_HOME") or os.path.join(HOME, ".config")
CACHE_HOME = os.environ.get("XDG_CACHE_HOME") or os.path.join(HOME, ".cache")
DATA_HOME = os.environ.get("XDG_DATA_HOME") or os.path.join(HOME, ".local/share")
SETTINGS = os.path.join(CONFIG_HOME, "jirynum", "games.json")
CACHE = os.path.join(CACHE_HOME, "jirynum", "games.json")
ALL_SOURCES = ["steam", "heroic", "lutris", "desktop"]

# Outils Steam qui ne sont pas des jeux
STEAM_SKIP = re.compile(r"^(Proton|Steam Linux Runtime|Steamworks Common|SteamVR|Steam Audio)|Redistributable", re.I)
STEAM_SKIP_IDS = {"228980", "1070560", "1391110", "1628350", "1493710", "1826330", "2180100", "961940", "1245040", "1420170", "250820"}
# Lanceurs et outils classés « Game » mais qui ne sont pas des jeux
DESKTOP_SKIP = re.compile(r"^(steam|lutris|heroic|com\.heroicgameslauncher|net\.lutris|com\.valvesoftware\.Steam|bottles|com\.usebottles|itch|io\.itch|minigalaxy|gamehub|playonlinux|protonup|net\.davidotek\.pupgui2|protontricks|com\.github\.Matoking|steam-native|steam-runtime|org\.prismlauncher|discord)", re.I)


def load_settings():
    try:
        with open(SETTINGS, encoding="utf-8") as f:
            d = json.load(f)
    except Exception:
        d = {}
    d.setdefault("custom", [])
    d.setdefault("hidden", [])
    d.setdefault("played", {})
    d.setdefault("sources", ALL_SOURCES[:])
    return d


def save_settings(d):
    os.makedirs(os.path.dirname(SETTINGS), exist_ok=True)
    tmp = SETTINGS + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
    os.replace(tmp, SETTINGS)


def first_file(paths):
    for p in paths:
        for m in sorted(glob.glob(p)):
            if os.path.isfile(m):
                return m
    return ""


# ---------------- Steam ----------------
def vdf_values(text, key):
    return re.findall(r'"%s"\s+"([^"]*)"' % re.escape(key), text)


def steam_roots():
    roots = [
        os.path.join(DATA_HOME, "Steam"),
        os.path.join(HOME, ".steam/steam"),
        os.path.join(HOME, ".steam/root"),
        os.path.join(HOME, ".var/app/com.valvesoftware.Steam/.local/share/Steam"),
        os.path.join(HOME, ".var/app/com.valvesoftware.Steam/data/Steam"),
    ]
    out, seen = [], set()
    for r in roots:
        if os.path.isdir(r):
            real = os.path.realpath(r)
            if real not in seen:
                seen.add(real)
                out.append((r, "flatpak" in r or ".var/app" in r))
    return out


def scan_steam():
    games, seen = [], set()
    for root, is_flatpak in steam_roots():
        libs = {os.path.join(root, "steamapps")}
        try:
            with open(os.path.join(root, "steamapps", "libraryfolders.vdf"), encoding="utf-8", errors="replace") as f:
                for p in vdf_values(f.read(), "path"):
                    libs.add(os.path.join(p, "steamapps"))
        except OSError:
            pass
        for lib in libs:
            for acf in glob.glob(os.path.join(lib, "appmanifest_*.acf")):
                try:
                    with open(acf, encoding="utf-8", errors="replace") as f:
                        t = f.read()
                except OSError:
                    continue
                appid = (vdf_values(t, "appid") or [""])[0]
                name = (vdf_values(t, "name") or [""])[0]
                if not appid or appid in seen or appid in STEAM_SKIP_IDS or STEAM_SKIP.search(name):
                    continue
                seen.add(appid)
                cache = os.path.join(root, "appcache", "librarycache")
                cover = first_file([
                    os.path.join(cache, appid, "library_600x900.jpg"),
                    os.path.join(cache, appid, "*", "library_600x900.jpg"),
                    os.path.join(cache, appid + "_library_600x900.jpg"),
                ]) or "https://cdn.cloudflare.steamstatic.com/steam/apps/%s/library_600x900.jpg" % appid
                header = first_file([
                    os.path.join(cache, appid, "header.jpg"),
                    os.path.join(cache, appid, "*", "header.jpg"),
                    os.path.join(cache, appid + "_header.jpg"),
                ]) or "https://cdn.cloudflare.steamstatic.com/steam/apps/%s/header.jpg" % appid
                icon = first_file([os.path.join(cache, appid, "*.jpg"), os.path.join(cache, appid + "_icon.jpg")])
                steam = "flatpak run com.valvesoftware.Steam" if is_flatpak else "steam"
                games.append({
                    "id": "steam:" + appid, "name": name, "source": "steam",
                    "command": "%s steam://rungameid/%s" % (steam, appid),
                    "icon": "steam_icon_" + appid, "iconFile": icon,
                    "cover": cover, "header": header,
                })
    return games


# ---------------- Heroic ----------------
def scan_heroic():
    games = []
    for base in [os.path.join(CONFIG_HOME, "heroic"), os.path.join(HOME, ".var/app/com.heroicgameslauncher.hgl/config/heroic")]:
        if not os.path.isdir(base):
            continue
        heroic = "flatpak run com.heroicgameslauncher.hgl" if ".var/app" in base else "heroic"
        titles, covers = {}, {}
        for lib in ["store_cache/legendary_library.json", "store_cache/gog_library.json", "store_cache/nile_library.json"]:
            try:
                with open(os.path.join(base, lib), encoding="utf-8") as f:
                    d = json.load(f)
                for g in d.get("library", d.get("games", [])) if isinstance(d, dict) else d:
                    if isinstance(g, dict) and g.get("app_name"):
                        titles[g["app_name"]] = g.get("title", g["app_name"])
                        covers[g["app_name"]] = g.get("art_square") or g.get("art_cover") or ""
            except Exception:
                pass
        installed = []
        try:  # Epic (legendary)
            with open(os.path.join(base, "legendaryConfig/legendary/installed.json"), encoding="utf-8") as f:
                for app, g in json.load(f).items():
                    installed.append(("legendary", app, g.get("title", app)))
        except Exception:
            pass
        try:  # GOG
            with open(os.path.join(base, "gog_store/installed.json"), encoding="utf-8") as f:
                for g in json.load(f).get("installed", []):
                    installed.append(("gog", g.get("appName", ""), titles.get(g.get("appName", ""), g.get("appName", ""))))
        except Exception:
            pass
        try:  # Amazon (nile)
            with open(os.path.join(base, "nile_config/nile/installed.json"), encoding="utf-8") as f:
                for g in json.load(f):
                    installed.append(("nile", g.get("id", ""), titles.get(g.get("id", ""), g.get("id", ""))))
        except Exception:
            pass
        for runner, app, title in installed:
            if not app:
                continue
            games.append({
                "id": "heroic:%s:%s" % (runner, app), "name": titles.get(app, title), "source": "heroic",
                "command": "%s --no-gui --no-sandbox heroic://launch/%s/%s" % (heroic, runner, app),
                "icon": "", "iconFile": "", "cover": covers.get(app, ""), "header": "",
            })
    return games


# ---------------- Lutris ----------------
def scan_lutris():
    games = []
    for base, cmd in [(os.path.join(DATA_HOME, "lutris"), "lutris"),
                      (os.path.join(HOME, ".var/app/net.lutris.Lutris/data/lutris"), "flatpak run net.lutris.Lutris")]:
        db = os.path.join(base, "pga.db")
        if not os.path.isfile(db):
            continue
        try:
            con = sqlite3.connect("file:%s?mode=ro" % db, uri=True)
            rows = con.execute("select id, slug, name from games where installed = 1").fetchall()
            con.close()
        except Exception:
            continue
        for gid, slug, name in rows:
            cover = first_file([os.path.join(base, "coverart", slug + ".*"),
                                os.path.join(CACHE_HOME, "lutris", "coverart", slug + ".*")])
            banner = first_file([os.path.join(base, "banners", slug + ".*"),
                                 os.path.join(CACHE_HOME, "lutris", "banners", slug + ".*")])
            icon = first_file([os.path.join(DATA_HOME, "icons/hicolor/128x128/apps", "lutris_" + slug + ".png")])
            games.append({
                "id": "lutris:" + slug, "name": name, "source": "lutris",
                "command": "%s lutris:rungameid/%s" % (cmd, gid),
                "icon": "", "iconFile": icon, "cover": cover, "header": banner,
            })
    return games


# ---------------- Applications « Game » ----------------
def desktop_dirs():
    dirs = [os.path.join(DATA_HOME, "applications"),
            os.path.join(DATA_HOME, "flatpak/exports/share/applications"),
            "/var/lib/flatpak/exports/share/applications"]
    for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":"):
        if d:
            dirs.append(os.path.join(d, "applications"))
    out = []
    for d in dirs:
        if os.path.isdir(d) and d not in out:
            out.append(d)
    return out


def clean_exec(cmd):
    cmd = re.sub(r"\s%[fFuUdDnNickvm]", "", cmd)
    return cmd.replace("%%", "%").strip()


def scan_desktop():
    games, seen = [], set()
    for d in desktop_dirs():
        for path in sorted(glob.glob(os.path.join(d, "**", "*.desktop"), recursive=True)):
            fid = os.path.relpath(path, d).replace("/", "-")
            if fid in seen:
                continue
            seen.add(fid)  # le premier trouvé (local) masque les suivants
            cp = configparser.RawConfigParser(strict=False, interpolation=None)
            cp.optionxform = str
            try:
                cp.read(path, encoding="utf-8")
                e = cp["Desktop Entry"]
            except Exception:
                continue
            cats = e.get("Categories", "").split(";")
            if "Game" not in cats or e.get("Type", "Application") != "Application":
                continue
            if e.get("NoDisplay", "").lower() == "true" or e.get("Hidden", "").lower() == "true":
                continue
            base = fid[:-8]
            if DESKTOP_SKIP.search(base):
                continue
            exe = e.get("Exec", "")
            m = re.search(r"steam://rungameid/(\d+)", exe)
            name = e.get("Name[fr]") or e.get("Name", base)
            games.append({
                "id": ("steam:" + m.group(1)) if m else "desktop:" + base,
                "name": name, "source": "desktop",
                "command": clean_exec(exe), "icon": e.get("Icon", ""), "iconFile": "",
                "cover": "", "header": "", "desktopId": base,
            })
    return games


# ---------------- assemblage ----------------
def scan():
    s = load_settings()
    found = {}
    scanners = {"steam": scan_steam, "heroic": scan_heroic, "lutris": scan_lutris, "desktop": scan_desktop}
    for src in ALL_SOURCES:
        if src not in s["sources"]:
            continue
        try:
            for g in scanners[src]():
                if g["id"] in found:
                    # un raccourci .desktop d'un jeu Steam : on garde l'entrée Steam (images)
                    old = found[g["id"]]
                    if not old.get("icon") and g.get("icon"):
                        old["icon"] = g["icon"]
                    continue
                found[g["id"]] = g
        except Exception as ex:
            print("source %s : %s" % (src, ex), file=sys.stderr)
    for c in s["custom"]:
        g = dict(c)
        g["source"] = "custom"
        g.setdefault("iconFile", "")
        g.setdefault("header", "")
        found[g["id"]] = g
    out = []
    for g in found.values():
        g["hidden"] = g["id"] in s["hidden"]
        g["lastPlayed"] = s["played"].get(g["id"], 0)
        out.append(g)
    out.sort(key=lambda g: g["name"].lower())
    result = {"games": out, "sources": s["sources"], "scannedAt": int(time.time())}
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    tmp = CACHE + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False)
    os.replace(tmp, CACHE)
    return result


def main():
    a = sys.argv[1:]
    cmd = a[0] if a else "scan"
    s = load_settings()
    if cmd == "scan":
        print(json.dumps(scan(), ensure_ascii=False))
        return
    if cmd == "add":
        if len(a) < 3 or not a[1].strip() or not a[2].strip():
            sys.exit("nom et commande obligatoires")
        s["custom"].append({"id": "custom:" + uuid.uuid4().hex[:10], "name": a[1].strip(), "command": a[2].strip(),
                            "icon": a[3].strip() if len(a) > 3 else "", "cover": a[4].strip() if len(a) > 4 else ""})
    elif cmd == "edit":
        for c in s["custom"]:
            if c["id"] == a[1]:
                c.update({"name": a[2].strip(), "command": a[3].strip(),
                          "icon": a[4].strip() if len(a) > 4 else "", "cover": a[5].strip() if len(a) > 5 else ""})
    elif cmd == "remove":
        s["custom"] = [c for c in s["custom"] if c["id"] != a[1]]
        s["played"].pop(a[1], None)
    elif cmd == "hide":
        if a[1] not in s["hidden"]:
            s["hidden"].append(a[1])
    elif cmd == "unhide":
        s["hidden"] = [h for h in s["hidden"] if h != a[1]]
    elif cmd == "played":
        s["played"][a[1]] = int(time.time())
    elif cmd == "sources":
        s["sources"] = [x for x in a[1].split(",") if x in ALL_SOURCES] if len(a) > 1 else []
    else:
        sys.exit(__doc__)
    save_settings(s)
    print(json.dumps(scan(), ensure_ascii=False))


if __name__ == "__main__":
    main()
