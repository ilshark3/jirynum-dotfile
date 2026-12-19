# Jirynum

Shell Wayland (Quickshell) de ilshark3.

Jirynum est un fork de **Serpantinum** 2.7.4 par ilyamiro
(https://github.com/ilyamiro/serpantinum), avec ses programmes d'aide
serpantinum-core 0.12.0, serpantinum-audio 0.4.2 et serpantinum-gamma 0.7.1
(https://github.com/ilyamiro), renommés et recompilés en jirynum-core,
jirynum-audio et jirynum-gamma (sources dans `~/.config/jirynum-helpers`).
Le tout est distribué sous licence **GNU AGPL-3.0** (voir `LICENSE.md`) :
toute version publiée de ce dossier doit rester sous cette licence.

## Organisation
- `bin/jirynum`, `bin/jirynumd` : commande et démon (liens dans `~/.local/bin`)
- `libexec/` : jirynum-core, jirynum-audio, jirynum-gamma
- `src/quickshell/` : le shell ; `src/scripts/` : scripts ; `src/assets/` : ressources
- `settings.json` : réglages
- `src/quickshell/jirynum/` : galerie de fonds reprise de l'appli jirynum-app
  (7 dispositions, Wallhaven en défilement infini, favoris, collections,
  rotation automatique, jour / nuit) — Super+Maj+W, Ctrl+Alt+N / B.

## Différences avec Serpantinum
- Nom Jirynum partout (commandes, dossiers, services D-Bus, nœuds PipeWire)
- Galerie Jirynum ajoutée
- Pas de mise à jour automatique ni de signal d'utilisation quotidien
