hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")


-- Jirynum est installé dans ~/.local/bin : sans ça, Hyprland ne trouve ni
-- `jirynumd` (démarrage du shell) ni `jirynum` (raccourcis clavier).
do
  local home = os.getenv("HOME")
  local path = os.getenv("PATH") or ""
  if not path:find(home .. "/.local/bin", 1, true) then
    hl.env("PATH", home .. "/.local/bin:" .. path)
  end
end
