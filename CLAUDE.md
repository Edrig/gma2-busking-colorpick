# Dépôt gma2-busking-colorpick

Plugin Lua ColorPick pour grandMA2 (Lua 5.3) + page web des réglages (GitHub Pages).

- Commits : auteur Gaetan Noel <Edrig@users.noreply.github.com>, **aucune mention de Claude**
  (pas de Co-Authored-By, pas de lien de session).
- Après toute modification de `src/page.html`, de `CFG.KEYS` dans `ColorPick.lua` ou de
  `ColorPick_config.txt` : `python3 tools/build.py` (régénère index.html, la page intégrée
  au plugin et le zip).
- Vérifier la syntaxe du plugin en Lua 5.3 avant de pousser.
- Le plugin ne doit jamais supprimer de presets, cues ou données existants du show sans
  confirmation explicite ; seuls ses propres objets (préfixe "CP ") sont remplacés.
- Le dossier `gma2/` a la structure du dossier gma2 (plugins/, importexport/) : copiable tel
  quel sur une clé USB.
- Version : fichier `VERSION` (semver). La changer, puis `tools/build.py` la recopie dans le
  plugin (`CP_VERSION`, `LUA "CP('VERSION')"`) et la page ; tag de release = `v` + VERSION.
- Version grandMA3 dans `gma3/` (Lua 5.4, vérifier la syntaxe avec lupa.lua54) ; numéro dans
  `CP_VERSION` du plugin MA3, indépendant de `VERSION` (MA2). Mêmes règles : seuls les objets
  "CP " sont remplacés, tout passage par le programmer se fait en Preview.
- Tests MA3 sur l'onPC de l'utilisateur : serveur MCP `gma3` (bdstark/gma3-mcp, installé par
  `tools/setup-gma3-mcp.sh` ou `.ps1` dans ~/gma3-mcp, lancé par `tools/gma3-mcp.mjs` via `.mcp.json`). Avant d'agir : vérifier
  la connexion, puis réimporter le plugin ColorPick s'il a changé et lancer
  `Plugin "ColorPick" "SETUP"`. Ne jamais supprimer ni écraser d'objets du show hors "CP ".
