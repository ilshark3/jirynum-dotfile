hl.on("hyprland.start", function()
  -- Shell Jirynum (~/.config/jirynum)
  hl.exec_cmd("jirynumd start")
  -- Ancien shell Jirynum v1 (Quickshell, ~/.config/quickshell) :
  -- hl.exec_cmd("quickshell")
end)
