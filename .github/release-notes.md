Plugin ColorPick pour grandMA2 (console et onPC) : groupes en toggle, une rangée de 14 couleurs, modes UNI / DÉGRADÉ / ODD-EVEN, color delay, pastel, looks, FX par groupe, dimmers et bumps.

**Page des réglages :** https://edrig.github.io/gma2-busking-colorpick/

### Nouveautés 1.1.0

- Layout RÉGLAGES (23) : nouvelle colonne **PRESETS COULEUR**.
  - Clic sur une couleur : le preset est chargé dans le programmer (`Edit Preset`).
  - **SAVE PRESET** l'enregistre et le marque `*`. FXINSTALL / REFRESH ne réécrivent plus les presets marqués `*`.
  - **RESTORE** / **RESTORE TOUT** refont les presets d'après les réglages.
- Mise à jour depuis 1.0.0 : `ColorPick_plugin_seul.zip` suffit. Copier `ColorPick.lua`, faire `ReloadPlugins`, puis `LUA "CP('REGLAGES')"`.

### Fichiers

- **ColorPick_grandMA2.zip** : pack complet, à utiliser pour une première installation.
  - `gma2/plugins/` : ColorPick.lua, ColorPick.xml, ColorPick_config.txt
  - `gma2/importexport/` : ~6 000 images des boutons et la police cp_font.txt
  - `ColorPick_reglages.html` (page des réglages hors ligne) et `LISEZMOI.txt`
- **ColorPick_plugin_seul.zip** : seulement `gma2/plugins/` et le LISEZMOI, pour une mise à jour du plugin.

### Installation

- **onPC** : copier le contenu de `gma2/plugins` et `gma2/importexport` dans les dossiers du même nom de `C:\ProgramData\MA Lighting Technologies\grandma\gma2_V_3.x.x\` (sur ton PC, `D:\ProgramData\…` si ProgramData est sur D:). Importer ensuite `ColorPick.xml` dans le pool Plugins et le lancer.
- **Console** : copier le dossier `gma2` à la racine d'une clé USB, puis Select Drive sur la clé. Importer `ColorPick.xml` dans le pool Plugins, puis lancer `LUA "CP('CONSOLE')"`, qui copie le pack sur le disque interne. Faire ensuite `ReloadPlugins`.
- **Réglages** : `LUA "CP('AUTO')"` puis `LUA "CP('RESETUP')"`. Pour les modifier : `CP('WEB')` sur onPC, `CP('REGLAGES')` sur la console, ou la page en ligne.
