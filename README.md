# ColorPick — color picker de busking pour grandMA2

Plugin Lua pour **grandMA2** (console et onPC, testé sur 3.9.6x) qui crée un color picker
« une seule ligne » pensé pour le busking : on choisit des groupes, une couleur, un mode, et
la couleur part avec fondu et delay, sans toucher au programmer.

**Page des réglages :** https://edrig.github.io/gma2-busking-colorpick/ ·
**Téléchargement :** [dernière release](https://github.com/Edrig/gma2-busking-colorpick/releases/latest) ·
**Mode d'emploi complet :** [LISEZMOI.txt](LISEZMOI.txt)

## Fonctions

- **Layout 20, le picker** : jusqu'à 10 groupes en toggle (+ ALL / NONE), une rangée de
  14 couleurs, PASTEL, LOAD / GO, looks (mémoires) et HARMO.
  - Modes **UNI**, **DÉGRADÉ** (couleur A vers B, WINGS en miroir), **ODD / EVEN**, SWAP A/B.
  - **Color delay** : aucun, G→D, D→G, centre→extérieur, extérieur→centre ; CUT ou FADE.
  - **Pastel** : blanc ajouté réglable, ou mélange RGB pour les groupes sans voie blanche.
  - Projecteurs à **roue** (MAC…) gérés à part, avec leur propre RGB.
  - Les cues de dégradé / odd-even sont construites en **Blind** : le programmer n'est jamais touché.
- **Layout 21, couleurs FX** : presets bas / haut des effets et couleur des bumps.
- **Layout 22, FX par groupe** : une rangée par groupe, avec FX COLOR / FX DIM lancés par
  séquences (fondu à l'allumage et à l'extinction), formes, blocks 0/2/4/8, wings.
- **Dimmers et bumps** : `REFRESH DIM` et `REFRESH BUMP` réécrivent les séquences de dimmer et
  les bumps des groupes (niveau, preset couleur, cue « release » en Follow), réglables
  par ligne.
- **Layout 23, réglages sur la console** : un bouton par réglage, clic = modifier.
- Images des boutons générées par le plugin (noms des groupes, couleurs, paires A/B).

## Les layouts

Layouts 20 à 22 : captures sur grandMA2 onPC. Layout 23 : rendu à partir du layout et des
boutons générés par le plugin, avec les réglages d'exemple.

**Layout 20 : le picker.** Groupes, modes, delay, une rangée de couleurs, pastel, LOAD / GO, looks.

![Layout 20](docs/screenshots/layout20-picker.png)

**Layout 21 : couleurs FX.** Couleurs basse et haute des effets, couleur des bumps et strobes.

![Layout 21](docs/screenshots/layout21-fx.png)

**Layout 22 : FX par groupe.** FX COLOR / DIM, formes, blocks, wings, TOUT OFF.

![Layout 22](docs/screenshots/layout22-fx-groupes.png)

**Layout 23 : réglages sur la console.** Un bouton par réglage (`LUA "CP('REGLAGES')"`) ; sur la
console, les noms des boutons commencent par « CP ».

Colonne **PRESETS COULEUR** : retoucher un preset couleur au programmer.

1. Choisir le jeu (SATURÉ / PASTEL), puis cliquer la couleur : `Edit Preset 4.x`, le preset
   est chargé dans le programmer (en live).
2. Ajuster au programmer, puis **SAVE PRESET** : le preset est réenregistré et marqué `*`.
   FXINSTALL et REFRESH ne réécrivent plus les presets marqués `*`.
3. **RESTORE** refait le preset choisi d'après les couleurs des réglages ;
   **RESTORE TOUT** refait tous les presets marqués `*`.

![Layout 23](docs/screenshots/layout23-reglages.png)

## Installation

Télécharge **ColorPick_grandMA2.zip** dans les
[Releases](https://github.com/Edrig/gma2-busking-colorpick/releases/latest). Le zip contient
l'arborescence `gma2/plugins` + `gma2/importexport`. Le même pack est aussi dans
`dist/ColorPick_grandMA2.zip`.

**onPC**
1. Copie le contenu de `gma2/plugins/` et `gma2/importexport/` dans les dossiers du même nom
   de `C:\ProgramData\MA Lighting Technologies\grandma\gma2_V_3.x.x\`.
   Si ProgramData est sur un autre disque, c'est ce disque qu'il faut utiliser.
2. Importe `ColorPick.xml` dans le pool **Plugins**, puis lance-le : il installe les macros,
   les images et le layout 20, après avoir vérifié que les emplacements sont libres.

**Console (full / light / ultra-light)**
1. Copie le dossier `gma2` à la racine d'une clé USB.
2. Sur la console : branche la clé, puis **Backup > Select Drive >** la clé.
3. Importe `ColorPick.xml` dans le pool Plugins.
4. `LUA "CP('CONSOLE')"` copie le pack sur le disque interne (seulement ce qui manque ou a changé).
5. `ReloadPlugins`, puis lance le plugin depuis le pool.

**Setup rapide sur un show**
```
LUA "CP('AUTO')"       lit le show (groupes, séquences DIM / BUMP, effets FX) et propose les réglages
LUA "CP('RESETUP')"    construit tout : images, macros, cues de couleur, layouts FX
LUA "CP('REFRESH DIM')"  /  LUA "CP('REFRESH BUMP')"
```

## Réglages

Tout est dans `ColorPick_config.txt` (dossier `plugins`). Il y a quatre façons de le modifier :

| Où | Comment |
|---|---|
| N'importe quel navigateur | [la page des réglages](https://edrig.github.io/gma2-busking-colorpick/) : ouvrir le fichier, modifier, télécharger, copier dans `plugins`, `LUA "CP('RELOAD')"` |
| onPC (Windows) | `LUA "CP('WEB')"` : la même page s'ouvre avec les réglages et les groupes du show ; « Enregistrer pour la console », puis **OK** dans grandMA2 |
| Console | `LUA "CP('REGLAGES')"` : layout 23, un bouton par réglage |
| Console | `LUA "CP('CONFIG')"` : fenêtres de saisie (codes G1, C3, B2, LISTE…) |

Sections du fichier :

| Section | Contenu |
|---|---|
| `[general]` | fondu, delay, pastel, voie blanche, paires de couleurs, sécurité |
| `[numeros]` | macros, images, layouts 20 à 23, presets, executors réservés |
| `[groupes]` | `nom \| groupe MA2 \| séquence \| pastel \| options` (roue, rgb, blocks=2, odd=rangees), 10 au plus |
| `[couleurs]` | exactement 14 lignes `nom \| R \| G \| B \| blanc \| RGB roue` |
| `[fx]` | rangées du layout 22 : `nom \| effet couleur \| effet dimmer \| séq. couleur \| séq. dimmer \| blocks=…` |
| `[dimmers]` | `niveau`, puis `nom \| groupe ou projecteurs \| séquence(s) \| niveau=…` |
| `[bumps]` | `niveau`, `preset_couleur`, `cue_release`, `fondu_release`, `trig_release`, puis une ligne par bump avec options `niveau= preset= release= trig=` |

Après une modification, le plugin indique ce qu'il faut relancer : rien, SETUP, IMAGES + REMACRO,
FXGINSTALL, REFRESH DIM ou REFRESH BUMP.

## Commandes

Toutes se tapent dans la ligne de commande : `LUA "CP('NOM')"`.

| Commande | Rôle |
|---|---|
| *(plugin lancé depuis le pool)* | installation, puis réaffichage des boutons |
| `SETUP` · `SETUP MAC` · `SETUP 3` | cues de couleur et séquences pastel (tous les groupes ou certains) |
| `PRECALC` | cues précalculées (dégradé, odd/even), pour qu'elles partent aussi vite qu'en UNI |
| `REFRESH` · `REFRESH LED SOL` | après un changement de projecteurs dans un groupe |
| `REFRESH DIM` · `REFRESH BUMP` | réécrit les séquences de dimmer / les bumps |
| `FXINSTALL` · `FXGINSTALL` · `FXGLAYOUT` · `FXOFF` | layouts 21 et 22, réparation du 22, arrêt de tous les FX |
| `RESETUP` · `RESETUP RAPIDE` | tout refaire (avec ou sans redessiner les images) |
| `IMAGES` · `UPDATE` · `UPGRADE` · `RELAYOUT` · `REMACRO` · `LAYOUT` | images, macros et layouts |
| `AUTO` · `CONFIG` · `REGLAGES` · `WEB` · `RELOAD` | réglages |
| `CONSOLE` | console : copie le pack de la clé USB vers le disque interne |
| `DIAG` · `POOL` · `OLD` · `TIME` · `VERSION` | diagnostic (ne modifient rien) |
| `CLEANOLD` · `TRIM` | nettoyage : restes de l'ancien ColorPicker v11, pool d'images (après confirmation) |
| `PRIO` · `AB` · `UNLOCK` | priorité des pastels, SWAP A/B, déblocage après une action interrompue |

Le détail de chaque commande est dans [LISEZMOI.txt](LISEZMOI.txt).

## Sécurité

- Le plugin vérifie que ses emplacements sont libres avant d'installer. Il ne remplace que ses
  propres objets (nommés « CP … ») et refuse de toucher à un objet qui ne lui appartient pas.
- Rien n'est supprimé dans le show sans confirmation : presets, cues et séquences existants
  sont conservés.
- Les réglages sont relus et vérifiés avant d'être appliqués. L'ancien fichier est gardé en
  `ColorPick_config.bak`.
- Une seule action ColorPick à la fois : un bouton pressé pendant une action longue est ignoré.
- Les actions longues (IMAGES, RESETUP, SETUP, copie CONSOLE) écrivent leur avancement dans le
  Command Line Feedback.

## Version grandMA3 (0.4, à tester)

Dossier [`gma3/`](gma3/LISEZMOI.txt) : le même picker pour grandMA3 2.5, construit sur les
recipes.

- Une séquence par groupe. Chaque cue est une recipe line : le groupe et un preset couleur.
- Retoucher un preset ou changer un groupe : la console recuit les cues, sans rien restocker.
- **DÉGRADÉ** utilise un preset MAgic A>B.
- **ODD-EVEN** utilise le même preset, avec la colonne MAtricks XGroup 2.
- **DELAY** passe par les colonnes DelayFromX/ToX.
- **FX** utilise des phasers sur un speed master.
- Une fenêtre **RÉGLAGES** (lancer le plugin sans argument) choisit les groupes, les couleurs,
  les bumps et les numéros. Les réglages sont gardés dans le show.

- Les layouts reprennent l'implantation et le style du layout 20 grandMA2 : étiquettes à gauche et
  boutons carrés (cadre / plein, moitié A / moitié B en deux couleurs).
  - **CP PICKER** : groupes, modes, A / B, SWAP, WINGS, delay, FADE, couleurs, PASTEL, LOAD / GO,
    looks, HARMO.
  - **CP FX** : FX par groupe.
  - **CP GOBO** : GOBO, BEAM et FOCUS / ZOOM, une rangée par groupe, avec les presets du show.
- Aperçu calculé : [docs/screenshots/gma3-layouts-apercu.png](docs/screenshots/gma3-layouts-apercu.png).

Installation : copier `gma3/gma3_library` dans `C:\ProgramData\MALightingTechnology\` (onPC Windows),
`~/MALightingTechnology/` (onPC macOS) ou à la racine d'une clé USB. Importer ensuite `ColorPick` dans le pool Plugins et le lancer.

Pour tester avec Claude Code sur l'onPC, le dépôt déclare le serveur MCP
[gma3-mcp](https://github.com/bdstark/gma3-mcp) dans `.mcp.json`. Il s'installe avec
`sh tools/setup-gma3-mcp.sh` sur Mac, ou
`powershell -ExecutionPolicy Bypass -File tools\setup-gma3-mcp.ps1` sur Windows. Le script le met dans
`~/gma3-mcp` et donne les deux commandes à taper dans l'onPC. Il faut Node.js 24 ou plus récent.

## Contenu du dépôt

| Dossier / fichier | |
|---|---|
| `index.html` | la page des réglages (GitHub Pages ; fonctionne aussi hors ligne) |
| `gma2/plugins/` | `ColorPick.lua` (avec la page intégrée pour `WEB`), `ColorPick.xml`, `ColorPick_config.txt` d'exemple |
| `gma2/importexport/` | images des boutons (`cp_*.xml`, ~6 000) et police `cp_font.txt` |
| `dist/ColorPick_grandMA2.zip` | pack complet en arborescence `gma2/` |
| `src/page.html` | source de la page des réglages |
| `tools/build.py` | construit `index.html`, intègre la page au plugin, recopie la version, refait le zip |
| `VERSION` | numéro de version (semver) |
| `docs/screenshots/` | captures et rendus des layouts 20 à 23 |
| `LISEZMOI.txt` | mode d'emploi détaillé |
| `gma3/` | version grandMA3 : `gma3_library/datapools/plugins/ColorPick.{xml,lua}`, `CPGrilles.{xml,lua}` (grilles des groupes sol refaites depuis les positions 3D), masques `gma3_library/media/images/cp_*.png`, `LISEZMOI.txt` |
| `tools/gen_ma3_masks.py` | génère les images des boutons carrés MA3 |
| `tools/setup-gma3-mcp.sh` / `.ps1`, `tools/gma3-mcp.mjs`, `.mcp.json` | serveur MCP gma3 pour tester avec Claude Code sur l'onPC |

## Développement

```
python3 tools/build.py
```
À lancer après toute modification de `src/page.html`, des réglages (`CFG.KEYS`) dans
`ColorPick.lua`, de `ColorPick_config.txt` ou de `VERSION`. Le plugin vise **Lua 5.3**
(grandMA2) : vérifier la syntaxe avant de pousser.

**Publier une version** : modifier `VERSION`, lancer `tools/build.py`, pousser, puis
**Actions > Release > Run workflow** avec le tag `v` + version (ex. `v1.0.1`). La release joint
`ColorPick_grandMA2.zip` (complet) et `ColorPick_plugin_seul.zip` (mise à jour du plugin).
