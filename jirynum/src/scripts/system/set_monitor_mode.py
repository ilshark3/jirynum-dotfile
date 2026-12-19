#!/usr/bin/env python3
"""Écrit le mode (résolution@fréquence) d'un écran dans la config Hyprland.

Usage : set_monitor_mode.py <écran> <LxH@Hz> [fichier]
Cherche dans monitors.lua le bloc hl.monitor({...}) de cet écran ; à défaut,
le bloc générique (output = ""). Sans bloc correspondant, en ajoute un.
"""
import os, re, sys

name, mode = sys.argv[1], sys.argv[2]
path = sys.argv[3] if len(sys.argv) > 3 else os.path.expanduser("~/.config/hypr/config/monitors.lua")
if not re.fullmatch(r"\d+x\d+@[\d.]+", mode):
    sys.exit("mode invalide : " + mode)

text = open(path, encoding="utf-8").read() if os.path.exists(path) else ""
blocks = list(re.finditer(r"hl\.monitor\(\{.*?\}\)", text, re.S))

def output_of(block):
    m = re.search(r'output\s*=\s*"([^"]*)"', block.group(0))
    return m.group(1) if m else None

target = next((b for b in blocks if output_of(b) == name), None) \
      or next((b for b in blocks if output_of(b) == ""), None)

if target:
    body = target.group(0)
    if re.search(r'mode\s*=\s*"[^"]*"', body):
        new = re.sub(r'mode\s*=\s*"[^"]*"', f'mode = "{mode}"', body, count=1)
    else:
        new = body.replace("{", f'{{\n  mode = "{mode}",', 1)
    text = text[:target.start()] + new + text[target.end():]
else:
    text += f'\nhl.monitor({{\n  output = "{name}",\n  mode = "{mode}",\n  position = "auto",\n  scale = 1.0,\n}})\n'

tmp = path + ".tmp"
open(tmp, "w", encoding="utf-8").write(text)
os.replace(tmp, path)
print(f"{name} : {mode} -> {path}")
