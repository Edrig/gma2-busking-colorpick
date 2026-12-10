# ColorPick — color picker grandMA2

Plugin Lua pour grandMA2 (console et onPC) : groupes en toggle, une rangée de 14 couleurs,
modes UNI / DÉGRADÉ / ODD-EVEN, color delay, pastel, looks, FX par groupe, dimmers et bumps.

**Page des réglages :** https://edrig.github.io/gma2-busking-colorpick/
Ouvre ton `ColorPick_config.txt`, modifie (aperçu du layout en direct, erreurs signalées),
télécharge le fichier et copie-le dans le dossier `plugins`, puis `LUA "CP('RELOAD')"`.
Rien n'est envoyé : tout se passe dans le navigateur.

## Contenu

| Fichier | |
|---|---|
| `index.html` | la page des réglages (fonctionne aussi hors ligne, ouverte depuis le disque) |
| `plugin/ColorPick.lua`, `plugin/ColorPick.xml` | le plugin |
| `plugin/ColorPick_config.txt` | réglages d'exemple |
| `dist/ColorPick_grandMA2.zip` | pack complet : plugin, réglages, images (`importexport/`), LISEZMOI |
| `LISEZMOI.txt` | installation (onPC, console depuis clé USB) et toutes les commandes |

## Modifier les réglages

- **Cette page**, sur n'importe quel ordinateur.
- **onPC (Windows)** : `LUA "CP('WEB')"` ouvre la même page avec les réglages du show ; « Enregistrer pour la console » puis OK dans grandMA2.
- **Console** : `LUA "CP('REGLAGES')"` (layout de boutons) ou `LUA "CP('CONFIG')"` (saisie).
