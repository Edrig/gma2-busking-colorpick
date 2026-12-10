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
