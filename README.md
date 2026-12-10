# ColorPick — color picker grandMA2

Plugin Lua pour grandMA2 (console et onPC) : groupes en toggle, une rangée de 14 couleurs,
modes UNI / DÉGRADÉ / ODD-EVEN, color delay, pastel, looks, FX par groupe, dimmers et bumps.

**Page des réglages :** https://edrig.github.io/gma2-busking-colorpick/
Ouvre ton `ColorPick_config.txt`, modifie (aperçu du layout en direct, erreurs signalées),
télécharge le fichier et copie-le dans le dossier `plugins`, puis `LUA "CP('RELOAD')"`.
Rien n'est envoyé : tout se passe dans le navigateur.

## Contenu

| Dossier / fichier | |
|---|---|
| `index.html` | la page des réglages (fonctionne aussi hors ligne, ouverte depuis le disque) |
| `gma2/plugins/` | le plugin : `ColorPick.lua`, `ColorPick.xml`, réglages d'exemple `ColorPick_config.txt` |
| `gma2/importexport/` | les images des boutons (`cp_*.xml`, ~6 000) et la police `cp_font.txt` |
| `dist/ColorPick_grandMA2.zip` | le même pack en un seul fichier |
| `LISEZMOI.txt` | installation et toutes les commandes |

## Installation

1. Télécharge le dépôt (**Code > Download ZIP**) ou le pack `dist/ColorPick_grandMA2.zip`.
2. **onPC** : copie le contenu de `gma2/plugins/` et `gma2/importexport/` dans
   `C:\ProgramData\MA Lighting Technologies\grandma\gma2_V_3.x.x\` (dossiers du même nom).
   **Console** : copie le dossier `gma2` à la racine d'une clé USB, Select Drive sur la clé,
   importe `ColorPick.xml` dans le pool Plugins, puis `LUA "CP('CONSOLE')"`.
3. Importe `ColorPick.xml` dans le pool Plugins et lance-le (installation).
4. Réglages : `LUA "CP('AUTO')"` pour partir du show, puis `LUA "CP('RESETUP')"`.

## Modifier les réglages

- **Cette page**, sur n'importe quel ordinateur.
- **onPC (Windows)** : `LUA "CP('WEB')"` ouvre la même page avec les réglages du show ; « Enregistrer pour la console » puis OK dans grandMA2.
- **Console** : `LUA "CP('REGLAGES')"` (layout de boutons) ou `LUA "CP('CONFIG')"` (saisie).
