#!/usr/bin/env python3
"""Lecture / modification des raccourcis Hyprland (keybinds.lua) pour Jirynum.

  keybinds.py list                                  -> JSON
  keybinds.py set <ligne> <mods> <touche> [commande] -> change un raccourci
  keybinds.py add <mods> <touche> <commande> [nom]   -> ajoute un raccourci
  keybinds.py delete <ligne>                         -> supprime un raccourci

<mods> : modificateurs séparés par "+", ex. "SUPER+SHIFT" (vide = aucun).
Chaque écriture garde une copie (keybinds.lua.bak), recharge Hyprland et
revient en arrière si Hyprland signale une erreur.
"""
import json, os, re, subprocess, sys, shutil

PATH = os.path.expanduser("~/.config/hypr/config/keybinds.lua")
BIND = re.compile(r'^(\s*)hl\.bind\((.+?),\s*(hl\.dsp\..+?)(?:,\s*(\{[^{}]*\}))?\)\s*$')
EXEC = re.compile(r'^hl\.dsp\.exec_cmd\((.+)\)$')

# Clés de traduction (guide.shortcuts.actions.<clé>) des actions connues
LABELS = {
    "jirynum msg toggle launcher": "launcher",
    "jirynum msg toggle clipboard": "clipboard",
    "jirynum msg toggle music": "music",
    "jirynum msg toggle system": "system",
    "jirynum msg toggle wallpaper": "wallpaper",
    "jirynum msg toggle calendar": "calendar",
    "jirynum msg toggle network": "network",
    "jirynum msg toggle volume": "volume",
    "jirynum msg toggle settings": "settings",
    "jirynum msg toggle games": "games",
    "jirynum msg bar autohide": "bar_autohide",
    "jirynum reload": "reload",
    "jirynum lock": "lock",
    "jirynum screenshot": "screenshot_area",
    "jirynum screenshot --edit": "screenshot_area_edit",
    "jirynum screenshot --full": "screenshot_full",
    "jirynum screenshot --full --edit": "screenshot_full_edit",
    "jirynum brightness lower": "brightness_down",
    "jirynum brightness raise": "brightness_up",
    "jirynum volume mic-toggle": "mic_mute",
    "jirynum volume mute-toggle": "mute",
    "jirynum volume lower": "volume_down",
    "jirynum volume raise": "volume_up",
    "jirynum ipc call jirynumGallery toggle": "gallery",
    "jirynum ipc call jirynumWallpaper next": "wallpaper_next",
    "jirynum ipc call jirynumWallpaper previous": "wallpaper_previous",
    "playerctl play-pause": "play_pause",
    "playerctl previous": "track_previous",
    "playerctl next": "track_next",
}
DISPATCH = [
    (r"window\.close", "window_close"),
    (r"window\.fullscreen", "window_fullscreen"),
    (r"window\.float", "window_float"),
    (r"window\.drag", "window_drag"),
    (r"window\.resize\(\)", "window_resize_mouse"),
    (r"window\.resize.*x = -", "window_shrink_width"),
    (r"window\.resize.*y = -", "window_shrink_height"),
    (r"window\.resize.*x = [1-9]", "window_grow_width"),
    (r"window\.resize.*y = [1-9]", "window_grow_height"),
    (r'window\.move.*"l"', "window_move_left"),
    (r'window\.move.*"r"', "window_move_right"),
    (r'window\.move.*"u"', "window_move_up"),
    (r'window\.move.*"d"', "window_move_down"),
    (r'focus.*"left"', "focus_left"),
    (r'focus.*"right"', "focus_right"),
    (r'focus.*"up"', "focus_up"),
    (r'focus.*"down"', "focus_down"),
]

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

def parse_keys(expr):
    """mainMod .. " + SHIFT + S"  ->  (["SUPER","SHIFT"], "S")"""
    e = expr.strip()
    parts = []
    for tok in re.split(r'\s*\.\.\s*', e):
        if tok == "mainMod":
            parts.append("SUPER")
        elif re.fullmatch(r'"[^"]*"', tok):
            parts.extend(p.strip() for p in tok[1:-1].split("+") if p.strip())
        else:
            return None
    if not parts:
        return None
    return [p.upper() for p in parts[:-1]], parts[-1]

def keys_expr(mods, key):
    mods = [m for m in mods if m]
    if mods and mods[0] == "SUPER":
        rest = mods[1:] + [key]
        return 'mainMod .. ' + lua_str(" + " + " + ".join(rest))
    return lua_str(" + ".join(mods + [key]))

def parse_cmd(arg):
    arg = arg.strip()
    if arg == "terminal":
        return "kitty", True
    m = re.fullmatch(r'"((?:[^"\\]|\\.)*)"', arg)
    if m:
        return m.group(1).replace('\\"', '"').replace("\\\\", "\\"), False
    return None, False

def read():
    with open(PATH, encoding="utf-8") as f:
        return f.read().split("\n")

def entries(lines):
    out = []
    for i, line in enumerate(lines):
        m = BIND.match(line)
        if not m:
            continue
        keys = parse_keys(m.group(2))
        if keys is None:
            continue          # raccourci calculé (ex. boucle des espaces de travail)
        action = m.group(3)
        opts = m.group(4) or ""
        e = {"line": i, "editable": keys is not None, "mods": keys[0] if keys else [], "key": keys[1] if keys else m.group(2),
             "action": action, "locked": "locked = true" in opts, "repeating": "repeating = true" in opts,
             "mouse": "mouse = true" in opts, "command": "", "commandEditable": False, "label": "", "labelKey": "", "custom": False}
        ex = EXEC.match(action)
        if ex:
            cmd, is_var = parse_cmd(ex.group(1))
            if cmd is not None:
                e["command"] = cmd
                e["commandEditable"] = not is_var
                e["labelKey"] = "terminal" if is_var else LABELS.get(cmd, "")
        else:
            for pat, lab in DISPATCH:
                if re.search(pat, action):
                    e["labelKey"] = lab
                    break
        prev = lines[i - 1].strip() if i > 0 else ""
        mm = re.match(r"--\s*Jirynum\s*:\s*(.+)$", prev)
        if mm:
            e["label"] = mm.group(1).strip()
            e["custom"] = True
        out.append(e)
    # raccourcis générés par la boucle des espaces de travail (lecture seule)
    text = "\n".join(lines)
    if re.search(r'for i = 1, 10 do', text) and "msg workspace" in text:
        out.append({"line": -1, "editable": False, "mods": ["SUPER"], "key": "1…0", "label": "", "labelKey": "workspace_go",
                    "command": "", "action": "", "loop": True})
        out.append({"line": -1, "editable": False, "mods": ["SUPER", "SHIFT"], "key": "1…0", "label": "", "labelKey": "workspace_move",
                    "command": "", "action": "", "loop": True})
    return out

def opts_str(locked, repeating, mouse):
    o = []
    if mouse: o.append("mouse = true")
    if repeating: o.append("repeating = true")
    if locked: o.append("locked = true")
    return (", { " + ", ".join(o) + " }") if o else ""

def write(lines):
    shutil.copyfile(PATH, PATH + ".bak")
    tmp = PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    os.replace(tmp, PATH)
    subprocess.run(["hyprctl", "reload"], capture_output=True)
    err = subprocess.run(["hyprctl", "configerrors"], capture_output=True, text=True).stdout.strip()
    if err:
        shutil.copyfile(PATH + ".bak", PATH)
        subprocess.run(["hyprctl", "reload"], capture_output=True)
        print(json.dumps({"ok": False, "error": err}))
        sys.exit(1)
    print(json.dumps({"ok": True}))

def mods_of(s):
    return [m.strip().upper() for m in s.split("+") if m.strip()]

def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    lines = read()
    if cmd == "list":
        print(json.dumps(entries(lines), ensure_ascii=False))
    elif cmd == "set":
        i, mods, key = int(sys.argv[2]), mods_of(sys.argv[3]), sys.argv[4].strip()
        newcmd = sys.argv[5] if len(sys.argv) > 5 else None
        m = BIND.match(lines[i])
        if not m or not key:
            sys.exit("ligne invalide")
        action = m.group(3)
        if newcmd is not None and newcmd.strip() and EXEC.match(action):
            action = "hl.dsp.exec_cmd(" + lua_str(newcmd.strip()) + ")"
        opts = m.group(4)
        lines[i] = m.group(1) + "hl.bind(" + keys_expr(mods, key) + ", " + action + ((", " + opts) if opts else "") + ")"
        write(lines)
    elif cmd == "add":
        mods, key, command = mods_of(sys.argv[2]), sys.argv[3].strip(), sys.argv[4].strip()
        label = sys.argv[5].strip() if len(sys.argv) > 5 else ""
        if not key or not command:
            sys.exit("touche ou commande manquante")
        new = ["-- Jirynum : " + (label or command).replace("\n", " "),
               "hl.bind(" + keys_expr(mods, key) + ", hl.dsp.exec_cmd(" + lua_str(command) + "))"]
        # avant la boucle des espaces de travail s'il y en a une, sinon à la fin
        idx = next((k for k, l in enumerate(lines) if l.startswith("for i = 1, 10 do")), None)
        if idx is None:
            while lines and lines[-1] == "":
                lines.pop()
            lines += [""] + new + [""]
        else:
            lines[idx:idx] = new + [""]
        write(lines)
    elif cmd == "delete":
        i = int(sys.argv[2])
        if not BIND.match(lines[i]):
            sys.exit("ligne invalide")
        start = i - 1 if i > 0 and re.match(r"\s*--\s*Jirynum\s*:", lines[i - 1]) else i
        del lines[start:i + 1]
        # pas de double ligne vide laissée derrière
        if 0 < start < len(lines) and lines[start] == "" and lines[start - 1] == "":
            del lines[start]
        write(lines)
    else:
        sys.exit(__doc__)

if __name__ == "__main__":
    main()
