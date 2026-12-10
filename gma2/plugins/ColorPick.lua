-- ColorPick v3 : color picker "une seule ligne" pour grandMA2
-- Version 1.1.0 (fichier VERSION du dépôt, recopiée par tools/build.py)
-- https://github.com/Edrig/gma2-busking-colorpick
CP_VERSION = "1.1.0"
-- Show ttz_edrig_2k26 : réutilise les séquences "Colors ..." 20.101 à 20.110
-- créées par ColorPicker v11, sans images.
--
-- Groupes en toggle + une rangée de 14 couleurs + modes UNI / DÉGRADÉ / ODD-EVEN
-- + Color Delay + interrupteur PASTEL global.
--
-- MODE UNI : séquences SAT (20.101-20.110) et PAST (20.113-20.120).
--   cue jouée = n° couleur + offset du delay (0, 100, 200, 300, 400)
-- MODES DÉGRADÉ et ODD/EVEN : couleur construite dans le programmer BLIND,
--   stockée en cue TEMP_CUE de la séquence SAT, puis lancée.
--   Le programmer live n'est jamais touché.
--
-- INSTALLATION : lancer le plugin directement depuis le pool Plugins.
--   Il crée le layout (LAYOUT_ID), les macros (MBASE+1..+50) et les images
--   (IBASE+1..+94), après avoir vérifié que ces emplacements sont libres.
-- PUIS : lancer une fois l'action "SETUP" (voir plus bas).
--   Elle restocke les cues 1-14 (+ variantes de delay 101-114, 201-214...)
--   dans le nouvel ordre de couleurs, et efface les commandes d'images
--   de ColorPicker v11 sur ces cues.
--
-- Macros créées par l'installation (2 lignes : SetVar, puis  Plugin "ColorPick")
--   Groupe k     : SetVar $PK_ACT = "G<k>"
--   Couleur n    : SetVar $PK_ACT = "C<n>"   (étiquettes A / B + images)
--   Mode k       : SetVar $PK_ACT = "M<k>"   (1 UNI, 2 DÉGRADÉ, 3 ODD/EVEN)
--   Delay k      : SetVar $PK_ACT = "D<k>"   (1 None, 2 G>D, 3 D>G, 4 Centre>Ext, 5 Ext>Centre)
--   Cible A / B  : SetVar $PK_ACT = "TA" / "TB"
--   Wings 0 / 2  : SetVar $PK_ACT = "W"      (dégradé en miroir depuis le centre)
--   Direct/Load  : SetVar $PK_ACT = "L"      ; GO : SetVar $PK_ACT = "GO"
--   Pastel       : SetVar $PK_ACT = "P"
--   ALL / NONE   : SetVar $PK_ACT = "A" / "N"
--   Setup        : SetVar $PK_ACT = "SETUP"   (une seule fois, sur une copie du show)
--   Activer un groupe recharge SON mode, SON delay et marque SES couleurs A / B.

-- ===== RÉGLAGES =====
-- grp   : groupe MA2 (fixtures dans l'ordre gauche -> droite) : numéro, ou nom entre
--         guillemets ('"LED RUSH"'). 10 groupes au plus.
-- blocks: (option) projecteurs par colonne pour une grille. Ex. grille de 2 rangées x 4 :
--         groupe stocké colonne par colonne (haut, bas, haut, bas...) et blocks = 2 ->
--         dégradé et delay vont de colonne en colonne, les 2 projecteurs d'une colonne
--         ont la même valeur. Le odd/even fait alors un damier (A en haut à gauche).
-- odd   : (option, avec blocks) "rangees" = odd/even par rangée au lieu du damier.
-- sat   : séquence "Colors ..." existante ; past : séquence pastel (nouvelle)
-- wheel : MAC 250 Krypton (roue) -> pas de pastel, pas de dégradé
-- macro : macro du bouton du groupe
local GROUPS = {
  { name = "MAC Face",    grp = 3,  sat = "20.101", wheel = true },
  { name = "MAC CONTRE",  grp = 4,  sat = "20.102", wheel = true },
  -- les 6 Rush Par 1 RGBW (7 ch) dans UN groupe nommé "LED RUSH" (ordre gauche -> droite).
  -- Il reprend la séquence de LED INT (20.103) ; 20.104 / 20.105 (EXT, TOTEM) ne servent plus.
  { name = "LED RUSH",    grp = '"LED RUSH"', sat = "20.103", past = "20.113" },
  -- ParKolor 120HD RGBW (15 ch)
  -- grille HD120 de 2 rangées x 4 : groupe 12 stocké colonne par colonne
  { name = "LED NAPPAGE", grp = 12, sat = "20.106", past = "20.116", blocks = 2 },
  { name = "LED SOL",     grp = 13, sat = "20.107", past = "20.117" },
  { name = "LED LAT SOL", grp = 14, sat = "20.108", past = "20.118" },
  -- Strobes pixel (groupes "STRB A/B All Pixel") : mets rgbw = false s'ils n'ont pas de voie blanche
  { name = "STRB A",      grp = 40, sat = "20.109", past = "20.119" },
  { name = "STRB B",      grp = 41, sat = "20.110", past = "20.120" },
}

-- 14 couleurs : nom, R, G, B (%), blanc de base (%), RGB envoyé aux roues (option)
-- Sur les MAC, la grandMA2 choisit le slot de roue le plus proche du RGB.
-- CTO : pas de CTO sur la roue Krypton -> les MAC restent en Open.
local COLORS = {
  { "Blanc",     100, 100, 100, 100 },
  { "CTB",        60,  75, 100, 100, { 80, 90, 100 } },
  { "CTO",       100,  55,  10, 100, { 100, 100, 100 } },
  { "Rouge",     100,   0,   0,   0 },
  { "Orange",    100,  45,   0,   0 },
  { "Jaune",     100,  90,   0,   0 },
  { "Lime",       60, 100,   0,   0 },
  { "Vert",        0, 100,  20,   0 },
  { "Cyan",        0,  90, 100,   0 },
  { "Bleu ciel",  20,  55, 100,   0 },
  { "Bleu",        0,  10, 100,   0 },
  { "Violet",     55,  15,  90,   0 },
  { "Magenta",   100,   0,  80,   0 },
  { "Rose",      100,  25,  45,   0 },
}

local WHITE_ATTR   = "ColorRGB5"  -- voie blanche des RGBW (confirmé)
local PASTEL_W     = 50           -- % de blanc ajouté en pastel
local PASTEL_MIX   = 0.40         -- pastel d'un groupe RGB sans blanc (rgbw = false)
local DELAY_TIME   = 1            -- durée de la vague de delay (s)
local FADE_TIME    = 0.6          -- durée du fondu quand le bouton CUT / FADE est sur FADE (s)
-- séquences pastel : si l'executor prévu (past) est déjà pris, SETUP prend le premier
-- executor libre de la même page entre ces deux numéros, et le retient
local PAST_SEARCH  = { 111, 199 }
local TEMP_CUE     = 900          -- cues réservées 900 / 901 dans chaque séquence SAT

-- Cues précalculées (action PRECALC) : toutes les paires A/B, sans delay.
-- cue = base + (A-1)*14 + B
local PRE_GRAD0 = 1000   -- dégradé wings 0
local PRE_GRAD2 = 2000   -- dégradé wings 2
local PRE_ODD   = 3000   -- odd / even

-- Paires précalculées (n° de couleur : 1 Blanc, 2 CTB, 3 CTO, 4 Rouge, 5 Orange,
-- 6 Jaune, 7 Lime, 8 Vert, 9 Cyan, 10 Bleu ciel, 11 Bleu, 12 Violet,
-- 13 Magenta, 14 Rose). Les autres paires se construisent en direct.
-- Dégradés : couleurs voisines (les deux sens sont créés)
local GRAD_PAIRS = {
  { 4, 5 }, { 5, 6 }, { 4, 14 }, { 5, 14 }, { 5, 13 },        -- chauds
  { 11, 9 }, { 9, 8 }, { 11, 10 }, { 9, 10 },                 -- froids
  { 4, 13 }, { 13, 12 }, { 12, 11 }, { 13, 11 }, { 14, 12 },  -- violets
  { 8, 7 }, { 7, 6 },                                         -- verts
  { 3, 1 }, { 2, 1 }, { 3, 2 },                               -- blancs
}
-- Odd / even : contrastes (un seul sens ; l'inverse rejoue la même cue)
local ODD_PAIRS = {
  { 4, 9 }, { 11, 5 }, { 13, 8 }, { 12, 6 }, { 14, 9 }, { 12, 7 },  -- complémentaires
  { 4, 11 }, { 13, 9 }, { 3, 2 },                                    -- classiques
  { 1, 2 }, { 1, 3 }, { 1, 4 }, { 1, 5 }, { 1, 6 }, { 1, 7 }, { 1, 8 },
  { 1, 9 }, { 1, 10 }, { 1, 11 }, { 1, 12 }, { 1, 13 }, { 1, 14 },  -- blanc + couleur
}
local GRAD_SET, ODD_SET = {}, {}
for _, p in ipairs(GRAD_PAIRS) do
  GRAD_SET[p[1] .. "-" .. p[2]] = true; GRAD_SET[p[2] .. "-" .. p[1]] = true
end
for _, p in ipairs(ODD_PAIRS) do ODD_SET[p[1] .. "-" .. p[2]] = { p[1], p[2] } end
local DELAY_OFFSET = { 0, 100, 200, 300, 400 }
local MODE_NAMES   = { "UNI", "DÉGRADÉ", "ODD/EVEN" }
local DELAY_NAMES  = { "None", "G > D", "D > G", "Centre > Ext", "Ext > Centre" }

-- Numéros réservés (créés par l'installation ; doivent être libres)
local LAYOUT_ID = 20
local MBASE     = 1000   -- macros 1001-1140
local IBASE     = 1000   -- images 1001-9098
-- Layout FX COULEUR : presets 4.101-4.114 saturés, 4.115-4.128 pastel, 4.129 bump
local FX_LAYOUT_ID   = 21
local FX_PRESET_BASE = 101
local FX_LOW_PRESET  = nil          -- nil = cherché par nom ("ColorPicker lowFX")
local FX_HIGH_PRESET = nil          -- nil = cherché par nom ("ColorPicker highFX")
-- SÉCURITÉ : avant de supprimer ou de remplacer quoi que ce soit (images, macros,
-- layouts, presets, séquences pastel), le plugin vérifie par leur NOM que les objets
-- déjà présents sont bien les siens. Sinon il annule tout et affiche la liste.
-- false = ne plus vérifier (à éviter).
local SAFE = true
-- true = écrit aussi le nom de chaque groupe au-dessus de son bouton (puis LAYOUT)
local GROUP_LABELS = false

-- ===== RÉGLAGES DU FICHIER plugins/ColorPick_config.txt =====
-- Les valeurs ci-dessus sont les réglages par défaut. Si le fichier
-- ColorPick_config.txt existe à côté du plugin, ses réglages les remplacent.
-- Il se modifie à la main sur le PC, ou depuis la console avec l'action CONFIG.
-- (Tout est dans une table pour ne pas dépasser la limite de variables locales de Lua.)
local CFG = { FILE = "ColorPick_config.txt", err = nil, loaded = false }
-- FX par groupe (layout "ColorPick FX GROUPES") : rangées lues dans la section [fx]
local FXG = { rows = {} }

-- fichier de réglages : à côté du plugin (le dossier d'où il a été importé, ex. clé USB),
-- sinon dans plugins/ du lecteur courant
function CFG.paths()
  local t = {}
  local src = debug and debug.getinfo and debug.getinfo(1, 'S').source
  if src and src:sub(1, 1) == '@' then
    local d = src:sub(2):match('^(.*)[/\\][^/\\]*$')
    if d then t[#t + 1] = d .. '/' .. CFG.FILE end
  end
  local p = gma.show.getvar('PATH') .. '/plugins/' .. CFG.FILE
  if t[1] ~= p then t[#t + 1] = p end
  return t
end
-- clés USB (console : /media/sdb1/gma2/..., onPC : D:/gma2/...)
function CFG.usbPaths()
  local t, f = {}, CFG.FILE
  local P = gma.show.getvar('PATH') or ''
  if P:match('^%a:') then
    for c in ('DEFGHIJKLMNOPQRSTUVWXYZ'):gmatch('.') do
      t[#t + 1] = c .. ':/gma2/plugins/' .. f
      t[#t + 1] = c .. ':/plugins/' .. f
    end
  else
    for _, d in ipairs({ 'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h' }) do
      for _, n in ipairs({ '1', '2', '3', '4', '' }) do
        t[#t + 1] = '/media/sd' .. d .. n .. '/gma2/plugins/' .. f
      end
    end
    for _, m in ipairs({ '/media/usb', '/media/usb0', '/media/usb1', '/mnt/usb', '/mnt/usb0', '/mnt/usb1' }) do
      t[#t + 1] = m .. '/gma2/plugins/' .. f
    end
  end
  return t
end
function CFG.path()
  if CFG.used then return CFG.used end
  local main = gma.show.getvar('PATH') .. '/plugins/' .. CFG.FILE
  local list = CFG.paths()
  for _, u in ipairs(CFG.usbPaths()) do list[#list + 1] = u end
  for _, p in ipairs(list) do
    local f = io.open(p, 'r')
    if f then
      local text = f:read('*a')
      f:close()
      CFG.used = p
      if p ~= main then
        -- trouvé ailleurs (clé USB) : copié dans plugins/ du disque de la console,
        -- là où le plugin lit ses images et écrit ses réglages
        local m = io.open(main, 'r')
        local old = m and m:read('*a')
        if m then m:close() end
        if old ~= text then
          local w = io.open(main, 'w')
          if w then
            w:write(text); w:close()
            CFG.copied = p
          end
        end
        if CFG.copied or old == text then CFG.used = main end
      end
      return CFG.used
    end
  end
  return main
end
function CFG.trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function CFG.cells(s)
  local t = {}
  for x in (s .. "|"):gmatch("([^|]*)|") do t[#t + 1] = CFG.trim(x) end
  return t
end
local function num(s, lo, hi)
  local n = tonumber(((s or ""):gsub(",", ".")))
  if not n or (lo and n < lo) or (hi and n > hi) then return nil end
  return n
end

-- une ligne de groupe : nom | groupe MA2 | séquence | séquence pastel | options
function CFG.parseGroup(line)
  local c = CFG.cells(line)
  local name, grp, sat, past, opt = c[1] or "", c[2] or "", c[3] or "", c[4] or "", (c[5] or ""):lower()
  if name == "" then return nil, "nom vide" end
  if grp == "" then return nil, "groupe MA2 manquant" end
  if not sat:match("^%d+%.%d+$") then return nil, "séquence attendue au format page.executor (ex. 20.101)" end
  if past ~= "" and not past:match("^%d+%.%d+$") then return nil, "séquence pastel au format page.executor, ou vide" end
  local g = { name = name, sat = sat }
  local gn = tonumber(grp)
  if gn then g.grp = gn else g.grp = '"' .. grp:gsub('"', '') .. '"' end
  if past ~= "" then g.past = past end
  for w in opt:gmatch("[^%s,;]+") do
    if w == "roue" then g.wheel = true
    elseif w == "rgb" then g.rgbw = false
    elseif w:match("^blocks=%d+$") then g.blocks = tonumber(w:match("%d+"))
    elseif w == "odd=rangees" or w == "odd=rangées" then g.odd = "rangees"
    else return nil, 'option inconnue "' .. w .. '" (roue, rgb, blocks=2, odd=rangees)' end
  end
  if g.wheel then g.past = nil end
  return g
end
function CFG.groupLine(g)
  local opt = {}
  if g.wheel then opt[#opt + 1] = "roue" end
  if g.rgbw == false then opt[#opt + 1] = "rgb" end
  if g.blocks then opt[#opt + 1] = "blocks=" .. g.blocks end
  if g.odd == "rangees" then opt[#opt + 1] = "odd=rangees" end
  local grp = type(g.grp) == "number" and tostring(g.grp) or tostring(g.grp):gsub('"', '')
  return g.name .. " | " .. grp .. " | " .. g.sat .. " | " .. (g.past or "") .. " | " .. table.concat(opt, " ")
end

-- une ligne de couleur : nom | R | G | B | blanc | RGB pour les roues (option, "80 90 100")
function CFG.parseColor(line)
  local c = CFG.cells(line)
  if (c[1] or "") == "" then return nil, "nom vide" end
  local col = { c[1] }
  for k = 2, 5 do
    local v = num(c[k], 0, 100)
    if not v then return nil, "R, G, B et blanc : nombres de 0 à 100" end
    col[k] = v
  end
  if (c[6] or "") ~= "" then
    local w = {}
    for x in c[6]:gmatch("[^%s]+") do w[#w + 1] = num(x, 0, 100) end
    if #w ~= 3 then return nil, 'RGB des roues : 3 nombres, ex. "80 90 100"' end
    col[6] = w
  end
  return col
end
function CFG.colorLine(c)
  local s = c[1] .. " | " .. c[2] .. " | " .. c[3] .. " | " .. c[4] .. " | " .. c[5]
  if c[6] then s = s .. " | " .. c[6][1] .. " " .. c[6][2] .. " " .. c[6][3] end
  return s
end

-- réglages simples : clé du fichier -> { section, nom, min, max }
CFG.KEYS = {
  { "general", "fade",             "FADE_TIME", 0, 60,  "durée du fondu CUT / FADE (s)" },
  { "general", "delay",            "DELAY_TIME", 0, 60, "durée de la vague de delay (s)" },
  { "general", "pastel_blanc",     "PASTEL_W", 0, 100,  "% de blanc ajouté en pastel" },
  { "general", "pastel_rgb",       "PASTEL_MIX", 0, 1,  "pastel des groupes sans blanc (0 à 1)" },
  { "general", "voie_blanche",     "WHITE_ATTR", nil, nil, "attribut de la voie blanche" },
  { "general", "noms_au_dessus",   "GROUP_LABELS", "bool", nil, "nom écrit au-dessus des groupes (oui / non)" },
  { "general", "securite",         "SAFE", "bool", nil, "vérifier les objets avant de les remplacer (oui / non)" },
  { "general", "paires",           "PAIR_COLORS", nil, nil, "couleurs des boutons à 2 couleurs (liste, ou toutes)" },
  { "general", "cache_paires",     "PAIR_CACHE", 0, 6000, "images de paires gardées au pool en plus des précalculées (0 = aucune)" },
  { "numeros", "macros",           "MBASE", 0, 9000,    "macros MACROS+1 à MACROS+140" },
  { "numeros", "images",           "IBASE", 0, 90000,   "images IMAGES+1 à IMAGES+8098 (plus avec 9 ou 10 groupes)" },
  { "numeros", "layout",           "LAYOUT_ID", 1, 9999, "layout principal" },
  { "numeros", "layout_fx",        "FX_LAYOUT_ID", 1, 9999, "layout FX" },
  { "numeros", "layout_fx_groupes", "FXG_LAYOUT", 1, 9999, "layout FX par groupe (macros MACROS+141 à +253)" },
  { "numeros", "layout_reglages",  "UI_LAYOUT", 1, 9999, "layout RÉGLAGES (réglages sur la console, macros MACROS+261 à +390)" },
  { "numeros", "presets_fx",       "FX_PRESET_BASE", 1, 9000, "presets couleur 4.x à 4.x+30" },
  { "numeros", "preset_lowfx",     "FX_LOW_PRESET", "opt", nil, "preset bas des effets (vide = cherché par nom)" },
  { "numeros", "preset_highfx",    "FX_HIGH_PRESET", "opt", nil, "preset haut des effets (vide = cherché par nom)" },
  { "numeros", "executors_pastel", "PAST_SEARCH", "range", nil, "executors libres pour les pastels (ex. 111-199)" },
  { "fx",      "sequences_color",  "FXG_SEQC", "range", nil, "séquences FX COLOR créées par FXGINSTALL (une ligne du pool)" },
  { "fx",      "sequences_dimmer", "FXG_SEQD", "range", nil, "séquences FX DIM créées par FXGINSTALL (une autre ligne)" },
  { "fx",      "executors_fx",     "FXG_EXEC", "range", nil, "executors libres (page des groupes) où poser ces séquences" },
  { "fx",      "fondu_fx",         "FXG_FADE", 0, 60,   "fondu au départ et à l'arrêt des FX (s)" },
  { "fx",      "effet_modele_color", "FXG_MODC", 1, 9999, "effet copié pour créer un FX COLOR absent" },
  { "fx",      "effet_modele_dimmer", "FXG_MODD", 1, 9999, "effet copié pour créer un FX DIM absent" },
  { "dimmers", "niveau",           "DIM_LEVEL", 0, 100, "niveau du dimmer stocké en cue 1 (%, 100 = Full)" },
  { "bumps",   "niveau",           "BUMP_LEVEL", 0, 100, "niveau du dimmer en cue 1 (%, 100 = Full)" },
  { "bumps",   "preset_couleur",   "BUMP_PRESET", "preset", nil, "preset couleur en cue 1 (ex. 4.129 ; vide = pas de couleur)" },
  { "bumps",   "cue_release",      "BUMP_RELCUE", "bool", nil, "cue 2 \"release\" : dimmer + couleur en Release (oui / non)" },
  { "bumps",   "fondu_release",    "BUMP_REL", 0, 60, "fondu de la cue release (s)" },
  { "bumps",   "trig_release",     "BUMP_TRIG", "enum", { "follow", "go" }, "départ de la cue release (follow = enchaîne tout de suite, go = attend un Go)" },
}
-- sections dont les réglages sont écrits avec leurs lignes (et pas en tête du fichier)
CFG.LATE = { fx = true, dimmers = true, bumps = true }

-- séquences de dimmer / bump des groupes : nom | groupe MA2 | séquence(s) | projecteur modèle
local REF = { dims = {}, bumps = {} }
-- options d'une ligne (4e colonne) : niveau=80 preset=4.130 preset=non release=1.5 release=non trig=go
function CFG.parseRefOpts(s)
  local o = {}
  for t in (s or ""):lower():gmatch("[^%s;]+") do
    local k, v = t:match("^([%w_]+)=(.+)$")
    if not k then
      if not t:match("^%d+$") then return nil, 'option "' .. t .. '" : niveau=80, preset=4.130, release=1.5, release=non, trig=go' end
      -- ancien format : numéro du projecteur modèle, ignoré
    elseif k == "niveau" then
      local n = num(v, 0, 100); if not n then return nil, "niveau : 0 à 100" end; o.level = n
    elseif k == "preset" then
      if v == "non" or v == "-" then o.preset = false
      else
        local pt, pn = v:match("^(%d+)%.(%d+)$")
        if not pt then pn = v:match("^(%d+)$"); pt = pn and "4" end
        if not pn then return nil, "preset : ex. preset=4.130, ou preset=non" end
        o.preset = pt .. "." .. pn
      end
    elseif k == "release" then
      if v == "non" then o.relcue = false
      else local n = num(v, 0, 60); if not n then return nil, "release : fondu en s (0 à 60), ou release=non" end; o.rel = n; o.relcue = true end
    elseif k == "trig" then
      if v ~= "follow" and v ~= "go" then return nil, "trig : follow ou go" end; o.trig = v
    else return nil, 'option inconnue "' .. k .. '" (niveau, preset, release, trig)' end
  end
  return o
end
function CFG.refOptsText(o)
  local t = {}
  if o.level then t[#t + 1] = "niveau=" .. o.level end
  if o.preset ~= nil then t[#t + 1] = "preset=" .. (o.preset or "non") end
  if o.relcue == false then t[#t + 1] = "release=non" elseif o.rel then t[#t + 1] = "release=" .. o.rel end
  if o.trig then t[#t + 1] = "trig=" .. o.trig end
  return table.concat(t, " ")
end
function CFG.parseRef(line)
  local c = CFG.cells(line)
  local x = { name = c[1] or "", grp = c[2] or "", seqs = {} }
  if x.name == "" then return nil, "nom vide" end
  local o, e = CFG.parseRefOpts(c[4]); if not o then return nil, e end
  x.opt = o
  for v in (c[3] or ""):gmatch("[^%s,;+]+") do
    local n = tonumber(v)
    if not n or n % 1 ~= 0 then return nil, "séquence : numéro(s), ex. 208 ou 208 209" end
    x.seqs[#x.seqs + 1] = math.floor(n)
  end
  if #x.seqs == 0 then return nil, "au moins une séquence" end
  return x
end
function CFG.refLine(x)
  local o = CFG.refOptsText(x.opt or {})
  return x.name .. " | " .. x.grp .. " | " .. table.concat(x.seqs, " ") .. (o ~= "" and (" | " .. o) or "")
end

-- une rangée de FX : nom | effet couleur | effet dimmer | séquence couleur | séquence dimmer
function CFG.parseFx(line)
  local c = CFG.cells(line)
  local name = c[1] or ""
  if name == "" then return nil, "nom vide" end
  if name:find('[,:"]') then return nil, 'nom sans virgule, deux-points ni guillemet' end
  local r = { name = name }
  for k, w in ipairs({ "c", "d" }) do
    local v = c[k + 1] or ""
    if v ~= "" then
      local n = num(v, 1, 9999)
      if not n or n % 1 ~= 0 then return nil, "effet : numéro du pool Effects, ou vide" end
      r[w] = math.floor(n)
    end
  end
  if not r.c and not r.d then return nil, "il faut au moins un effet (couleur ou dimmer)" end
  for o in (c[6] or ""):lower():gmatch("[^%s,;]+") do
    local b = o:match("^blocks=([%d/]+)$")
    if not b then return nil, 'option inconnue "' .. o .. '" (blocks=0/2/4/8)' end
    r.blocks = {}
    for x in b:gmatch("%d+") do
      local v = tonumber(x)
      if v > 8 then return nil, "blocks : valeurs de 0 à 8" end
      r.blocks[#r.blocks + 1] = v
    end
    if #r.blocks < 1 or #r.blocks > 4 then return nil, "blocks : 1 à 4 valeurs, ex. blocks=0/2/4/8" end
  end
  for k, w in ipairs({ "ec", "ed" }) do
    local v = c[k + 3] or ""
    if v ~= "" then
      local n = num(v, 1, 99999)
      if not n or n % 1 ~= 0 then return nil, "séquence : numéro (ex. 400), ou vide" end
      if not r[w:sub(2)] then return nil, "séquence donnée pour un effet vide" end
      r[w] = math.floor(n)
    end
  end
  return r
end
function CFG.fxLine(r)
  return r.name .. " | " .. (r.c or "") .. " | " .. (r.d or "") .. " | " .. (r.ec or "") .. " | " .. (r.ed or "")
    .. (r.blocks and (" | blocks=" .. table.concat(r.blocks, "/")) or "")
end

-- lit le texte du fichier ; renvoie { values, groups, colors } ou nil, "ligne N : erreur"
function CFG.parse(text)
  local r = { values = {}, groups = {}, colors = {}, fx = {}, dims = {}, bumps = {} }
  local section, n = nil, 0
  local byKey = {}
  for _, k in ipairs(CFG.KEYS) do byKey[k[1] .. "." .. k[2]] = k end
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    n = n + 1
    line = CFG.trim(line:gsub("\r", ""))
    local function bad(m) return nil, "ligne " .. n .. " : " .. m end
    if line == "" or line:sub(1, 1) == "#" then
      -- commentaire
    elseif line:match("^%[.+%]$") then
      section = line:sub(2, -2):lower():gsub("é", "e")
      if section ~= "general" and section ~= "numeros" and section ~= "groupes" and section ~= "couleurs" and section ~= "fx"
        and section ~= "dimmers" and section ~= "bumps" then
        return bad("section inconnue [" .. section .. "]")
      end
    elseif section == "groupes" then
      local g, e = CFG.parseGroup(line)
      if not g then return bad(e) end
      r.groups[#r.groups + 1] = g
    elseif section == "couleurs" then
      local c, e = CFG.parseColor(line)
      if not c then return bad(e) end
      r.colors[#r.colors + 1] = c
    elseif (section == "dimmers" or section == "bumps") and line:find("|", 1, true) then
      local x, e = CFG.parseRef(line)
      if not x then return bad(e) end
      local t = section == "dimmers" and r.dims or r.bumps
      t[#t + 1] = x
    elseif section == "fx" and line:find("|", 1, true) then
      local x, e = CFG.parseFx(line)
      if not x then return bad(e) end
      r.fx[#r.fx + 1] = x
    elseif section then
      local key, val = line:match("^([%w_]+)%s*=%s*(.-)%s*$")
      if not key then return bad('attendu "clé = valeur"') end
      local k = byKey[section .. "." .. key:lower()]
      if not k then return bad('réglage inconnu "' .. key .. '"') end
      val = CFG.trim((val:gsub("^#.*$", ""):gsub("%s#.*$", "")))
      local v
      if k[4] == "bool" then
        local l = val:lower()
        if l == "oui" or l == "true" or l == "1" then v = true
        elseif l == "non" or l == "false" or l == "0" then v = false
        else return bad(key .. " : oui ou non") end
      elseif k[4] == "opt" then
        if val == "" then v = false else v = num(val, 1, 9999); if not v then return bad(key .. " : numéro de preset, ou vide") end end
      elseif k[4] == "preset" then
        if val == "" or val:lower() == "non" then v = false
        else
          local pt, pn = val:match("^(%d+)%.(%d+)$")
          if not pt then pn = val:match("^(%d+)$"); pt = pn and "4" end
          if not pn then return bad(key .. " : preset, ex. 4.129, ou vide") end
          v = pt .. "." .. pn
        end
      elseif k[4] == "enum" then
        v = val:lower()
        local okv = false
        for _, e in ipairs(k[5]) do if e == v then okv = true end end
        if not okv then return bad(key .. " : " .. table.concat(k[5], " ou ")) end
      elseif k[4] == "range" then
        local a, b = val:match("^(%d+)%s*%-%s*(%d+)$")
        if not a or tonumber(a) > tonumber(b) then return bad(key .. " : intervalle, ex. 111-199") end
        v = { tonumber(a), tonumber(b) }
      elseif k[4] == nil then
        if val == "" then return bad(key .. " : valeur vide") end
        v = val
      else
        v = num(val, k[4], k[5])
        if not v then return bad(key .. " : nombre de " .. k[4] .. " à " .. k[5]) end
      end
      r.values[k[3]] = v
    else
      return bad("réglage hors section ([general], [numeros], [groupes], [couleurs], [fx], [dimmers], [bumps])")
    end
  end
  if #r.groups > 10 then return nil, "10 groupes au plus" end
  local names = {}
  for _, g in ipairs(r.groups) do
    if names[g.name] then return nil, 'deux groupes s\'appellent "' .. g.name .. '"' end
    names[g.name] = true
  end
  if #r.fx > 8 then return nil, "[fx] : 8 rangées au plus" end
  local fxn = {}
  for _, x in ipairs(r.fx) do
    if fxn[x.name] then return nil, '[fx] : deux rangées s\'appellent "' .. x.name .. '"' end
    fxn[x.name] = true
  end
  if #r.colors > 0 and #r.colors ~= 14 then return nil, "il faut exactement 14 couleurs (" .. #r.colors .. " trouvées)" end
  return r
end

-- texte complet du fichier à partir des réglages en cours
function CFG.text(v, groups, colors, fx, dims, bumps)
  fx = fx or FXG.rows
  dims, bumps = dims or REF.dims, bumps or REF.bumps
  local out = {
    "# ColorPick - réglages",
    "# Lignes \"clé = valeur\" ; une ligne qui commence par # est un commentaire.",
    "# Se modifie ici, ou depuis la console : LUA \"CP('CONFIG')\".",
    "# Après une modification à la main : LUA \"CP('RELOAD')\".",
  }
  local sec
  local function line(k)
    local x = v[k[3]]
    local s
    if k[4] == "bool" then s = x and "oui" or "non"
    elseif k[4] == "opt" or k[4] == "preset" then s = x and tostring(x) or ""
    elseif k[4] == "range" then s = x[1] .. "-" .. x[2]
    else s = tostring(x) end
    out[#out + 1] = string.format("%-17s = %-8s # %s", k[2], s, k[6])
  end
  for _, k in ipairs(CFG.KEYS) do
    if not CFG.LATE[k[1]] then
      if k[1] ~= sec then
        sec = k[1]
        out[#out + 1] = ""
        out[#out + 1] = "[" .. sec .. "]"
      end
      line(k)
    end
  end
  out[#out + 1] = ""
  out[#out + 1] = "[groupes]"
  out[#out + 1] = "# nom du bouton | groupe MA2 (numéro ou nom) | séquence | séquence pastel | options"
  out[#out + 1] = "# options : roue (pas de pastel ni de dégradé), rgb (pas de voie blanche),"
  out[#out + 1] = "#           blocks=2 (grille rangée colonne par colonne), odd=rangees"
  out[#out + 1] = "# Projecteurs du groupe rangés de gauche à droite. 10 groupes au plus."
  for _, g in ipairs(groups) do out[#out + 1] = CFG.groupLine(g) end
  out[#out + 1] = ""
  out[#out + 1] = "[couleurs]"
  out[#out + 1] = "# nom | R | G | B | blanc (0 à 100) | RGB envoyé aux roues (option, ex. 80 90 100)"
  out[#out + 1] = "# Exactement 14 couleurs. Après un changement : IMAGES, REMACRO puis SETUP."
  for _, c in ipairs(colors) do out[#out + 1] = CFG.colorLine(c) end
  out[#out + 1] = ""
  out[#out + 1] = "[fx]"
  out[#out + 1] = "# FX par groupe (layout FX GROUPES, action FXGINSTALL)"
  for _, k in ipairs(CFG.KEYS) do if k[1] == "fx" then line(k) end end
  out[#out + 1] = "# nom | effet couleur | effet dimmer | séquence couleur | séquence dimmer | options"
  out[#out + 1] = "# option : blocks=0/2/4/8 (1 à 4 valeurs ; par défaut 0/2/3)"
  out[#out + 1] = "# séquences vides = créées par FXGINSTALL (sequences_color / _dimmer). 8 rangées au plus."
  for _, x in ipairs(fx) do out[#out + 1] = CFG.fxLine(x) end
  for _, sec in ipairs({ { "dimmers", dims }, { "bumps", bumps } }) do
    out[#out + 1] = ""
    out[#out + 1] = "[" .. sec[1] .. "]"
    if sec[1] == "dimmers" then
      out[#out + 1] = "# REFRESH DIM : réécrit la cue 1 de chaque séquence : le groupe au niveau choisi, rien d'autre"
    else
      out[#out + 1] = "# REFRESH BUMP : cue 1 = groupe au niveau + preset couleur ; cue 2 \"release\" = dimmer + couleur en Release"
    end
    for _, k in ipairs(CFG.KEYS) do if k[1] == sec[1] then line(k) end end
    out[#out + 1] = "# nom | groupe MA2 OU liste de projecteurs (ex. 211,216) | séquence(s) | options de la ligne"
    out[#out + 1] = sec[1] == "dimmers" and "# options : niveau=80"
      or "# options (remplacent les réglages ci-dessus pour cette ligne) : niveau=80 preset=4.130 preset=non release=1.5 release=non trig=go"
    for _, x in ipairs(sec[2]) do out[#out + 1] = CFG.refLine(x) end
  end
  return table.concat(out, "\n") .. "\n"
end

-- valeurs par défaut (celles écrites plus haut) puis fichier
CFG.cur = { FADE_TIME = FADE_TIME, DELAY_TIME = DELAY_TIME, PASTEL_W = PASTEL_W, PASTEL_MIX = PASTEL_MIX,
  WHITE_ATTR = WHITE_ATTR, GROUP_LABELS = GROUP_LABELS, SAFE = SAFE, MBASE = MBASE, IBASE = IBASE,
  LAYOUT_ID = LAYOUT_ID, FX_LAYOUT_ID = FX_LAYOUT_ID, FX_PRESET_BASE = FX_PRESET_BASE,
  FX_LOW_PRESET = FX_LOW_PRESET or false, FX_HIGH_PRESET = FX_HIGH_PRESET or false, PAST_SEARCH = PAST_SEARCH,
  -- couleurs qui ont des images de bouton à deux couleurs ("toutes", ou une liste :
  -- les autres paires montrent la couleur A). 10 couleurs = ~3 300 images au lieu de 6 000.
  PAIR_COLORS = "toutes",
  -- pool d'images MA2 limité à 100 Mo (~6 400 images) : seules les paires précalculées
  -- restent au pool ; les autres s'importent à l'affichage, au plus PAIR_CACHE images
  -- (les moins récemment affichées ressortent du pool, leurs fichiers restent sur le disque)
  PAIR_CACHE = 1200,
  FXG_LAYOUT = 22, UI_LAYOUT = 23, FXG_SEQC = { 400, 415 }, FXG_SEQD = { 416, 431 }, FXG_EXEC = { 121, 199 }, FXG_FADE = 1, FXG_MODC = 54, FXG_MODD = 55,
  DIM_LEVEL = 100, BUMP_LEVEL = 100, BUMP_PRESET = "4.129", BUMP_RELCUE = true, BUMP_REL = 0.6, BUMP_TRIG = "follow" }
do
  local ok, f = pcall(io.open, CFG.path(), 'r')
  if ok and f then
    local text = f:read('*a')
    f:close()
    local r, e = CFG.parse(text)
    if r then
      CFG.loaded = true
      for k, x in pairs(r.values) do CFG.cur[k] = x end
      if #r.groups > 0 then GROUPS = r.groups end
      if #r.colors > 0 then COLORS = r.colors end
      FXG.rows = r.fx
      REF.dims, REF.bumps = r.dims, r.bumps
    else
      CFG.err = CFG.FILE .. " : " .. e .. "\nLes réglages par défaut du plugin sont utilisés."
    end
  end
  if CFG.copied then
    gma.feedback("ColorPick : réglages lus sur " .. CFG.copied .. ", copiés dans " .. tostring(CFG.used))
  end
  local c = CFG.cur
  FADE_TIME, DELAY_TIME, PASTEL_W, PASTEL_MIX = c.FADE_TIME, c.DELAY_TIME, c.PASTEL_W, c.PASTEL_MIX
  WHITE_ATTR, GROUP_LABELS, SAFE = c.WHITE_ATTR, c.GROUP_LABELS, c.SAFE
  MBASE, IBASE, LAYOUT_ID, FX_LAYOUT_ID, FX_PRESET_BASE = c.MBASE, c.IBASE, c.LAYOUT_ID, c.FX_LAYOUT_ID, c.FX_PRESET_BASE
  FX_LOW_PRESET, FX_HIGH_PRESET = c.FX_LOW_PRESET or nil, c.FX_HIGH_PRESET or nil
  PAST_SEARCH = c.PAST_SEARCH
  FXG.LAYOUT, FXG.SEQ, FXG.EXEC, FXG.FADE = c.FXG_LAYOUT, { c = c.FXG_SEQC, d = c.FXG_SEQD }, c.FXG_EXEC, c.FXG_FADE
  FXG.MODEL = { c = math.floor(c.FXG_MODC), d = math.floor(c.FXG_MODD) }
end
-- ====================

for i, g in ipairs(GROUPS) do g.macro = MBASE + i end   -- 1001-1010
local ALL_MACRO     = MBASE + 11
local NONE_MACRO    = MBASE + 12
local COLOR_MACROS  = {}
for n = 1, #COLORS do COLOR_MACROS[n] = MBASE + 20 + n end   -- 1021-1034
local PASTEL_MACRO  = MBASE + 40
local MODE_MACROS   = { MBASE + 41, MBASE + 42, MBASE + 43 }
local DELAY_MACROS  = { MBASE + 44, MBASE + 45, MBASE + 46, MBASE + 47, MBASE + 48 }
local TARGET_MACROS = { MBASE + 49, MBASE + 50 }  -- A, B
local WINGS_MACRO   = MBASE + 51                  -- dégradé en wings 2 / 0
local LOAD_MACRO    = MBASE + 52                  -- DIRECT / LOAD
local GO_MACRO      = MBASE + 53                  -- GO (mode LOAD)
local FADE_MACRO    = MBASE + 54                  -- CUT / FADE
local SWAPAB_MACRO  = MBASE + 55                  -- échange A / B des groupes
local MLAST         = MBASE + 55
-- Looks (mémoires) et paire harmonieuse : macros MBASE+131..140
local NLOOK = 8
local XM = { LOOK = {}, STORE = MBASE + 139, HARM = MBASE + 140, FIRST = MBASE + 131, LAST = MBASE + 140 }
for k = 1, NLOOK do XM.LOOK[k] = MBASE + 130 + k end

-- ===== Layout FX COULEUR (2 couleurs pour un effet de couleur) =====
-- Les effets de couleur du show doivent utiliser les presets
-- "ColorPicker lowFX" / "ColorPicker highFX" comme valeurs basse / haute.
-- Le plugin copie la couleur choisie dans ces presets : l'effet suit en direct.
local FX1_MACROS, FX2_MACROS = {}, {}
for n = 1, 14 do FX1_MACROS[n] = MBASE + 60 + n; FX2_MACROS[n] = MBASE + 80 + n end  -- 1061-1074, 1081-1094
local FX_SWAP_MACRO  = MBASE + 95
local FX_PAST_MACRO  = MBASE + 96
-- 3e ligne : couleur des bumps / strobes -> preset "ColorPicker bump" (4.129)
-- à utiliser comme couleur dans tes executors de bump et de strobe
local FX_BUMP_PRESET = FX_PRESET_BASE + 28
local FX3_MACROS = {}
for n = 1, 14 do FX3_MACROS[n] = MBASE + 100 + n end   -- 1101-1114
local FX_MLAST       = MBASE + 114

-- Images : vide / pleine, saturé / pastel ; "display" = celles du layout
local USE_IMAGES = true
-- Images avec texte : fichiers cp_<n>.xml du pack ColorPick_images, à mettre
-- dans importexport ; l'installation / RELAYOUT les importe.
-- Couleurs : vide / A / B, en saturé et en pastel ; "display" = celles du layout
local IMG = { satEmpty = IBASE + 1, satFull = IBASE + 21, pasEmpty = IBASE + 41,
              pasFull = IBASE + 61, display = IBASE + 81,
              satB = IBASE + 301, pasB = IBASE + 321 }

-- Images d'état des autres boutons (vide = inactif, plein = actif)
-- modèles : IBASE+201.. (3 par bouton : off, on, focus) ; affichées : IBASE+121..IBASE+143
local STATE_TPL  = IBASE + 201
local STATE_DISP = IBASE + 121
-- (IMG_LAST : fin des images de groupe à deux couleurs, voir PAIR plus bas)
-- boutons de groupe dans la couleur en cours : IBASE+501 + (groupe-1)*42 + (couleur-1)*3 + état
local GRPCOL = IBASE + 501
-- boutons de groupe à DEUX couleurs (dégradé / odd-even), avec le nom du groupe :
-- seules les paires précalculées sont importées à l'avance ; les autres arrivent à
-- l'affichage (cache, voir PAIR.fetch) : le pool d'images de la grandMA2 est limité à
-- 100 Mo (~6 400 images de bouton). Un bloc par groupe à partir
-- de IBASE+1001 : paires odd/even (A < B), puis dégradés A > B (pas pour les groupes
-- à roue). 3 images par paire : off, on, focus.
-- images affichées du layout FX : ligne 1 = IBASE+401.., ligne 2 = IBASE+421.., SWAP = IBASE+147
local FX_DISP1, FX_DISP2, FX_DISP3 = IBASE + 401, IBASE + 421, IBASE + 441
-- emplacement affiché de chaque bouton
local SLOT = {}
for i = 1, #GROUPS do SLOT[MBASE + i] = { "group", STATE_DISP + i - 1 } end
for k = 1, 3 do SLOT[MBASE + 40 + k] = { "mode", STATE_DISP + 9 + k } end
for k = 1, 5 do SLOT[MBASE + 43 + k] = { "delay", STATE_DISP + 12 + k } end
SLOT[MBASE + 49] = { "ab", STATE_DISP + 18 }
SLOT[MBASE + 50] = { "ab", STATE_DISP + 19 }
SLOT[MBASE + 40] = { "pastel", STATE_DISP + 20 }
SLOT[MBASE + 11] = { "util", STATE_DISP + 21 }   -- ALL
SLOT[MBASE + 12] = { "util", STATE_DISP + 22 }   -- NONE
SLOT[MBASE + 51] = { "mode", STATE_DISP + 23 }   -- WINGS
SLOT[MBASE + 52] = { "load", STATE_DISP + 24 }   -- DIRECT / LOAD
SLOT[MBASE + 53] = { "go",   STATE_DISP + 25 }   -- GO
SLOT[MBASE + 95] = { "util", STATE_DISP + 26 }   -- SWAP (layout FX)
SLOT[MBASE + 96] = { "pastel", STATE_DISP + 27 } -- PASTEL (layout FX)
SLOT[MBASE + 54] = { "delay", STATE_DISP + 28 }  -- CUT / FADE
SLOT[MBASE + 55] = { "util", IBASE + 150, IBASE + 288 }  -- SWAP A/B (modèles 288-290)
-- 2e bloc (looks, STORE, HARMO) : affichées IBASE+151..160, modèles IBASE+341.. (3 par bouton)
for k = 1, NLOOK + 2 do SLOT[MBASE + 130 + k] = { "look", IBASE + 150 + k, IBASE + 341 + (k - 1) * 3 } end
-- ====================

local gma = gma
local concat = table.concat
local NG, NC = #GROUPS, #COLORS
local PAIR = { ok = {}, base = {}, pos = {}, list = {} }
do
  -- couleurs des paires (réglage "paires"), dans l'ordre de COLORS
  local want, all = {}, tostring(CFG.cur.PAIR_COLORS or ""):lower()
  for w in all:gmatch("[^,]+") do want[CFG.trim(w)] = true end
  for n, c in ipairs(COLORS) do
    if all:match("^%s*toutes%s*$") or want[c[1]:lower()] then
      PAIR.list[#PAIR.list + 1] = n
      PAIR.pos[n] = #PAIR.list
    end
  end
  local NP = #PAIR.list
  PAIR.NP, PAIR.NODD, PAIR.NGRAD = NP, NP * (NP - 1) // 2, NP * (NP - 1)
  local id = IBASE + 1001
  for i, g in ipairs(GROUPS) do
    PAIR.base[i] = id
    id = id + PAIR.NODD * 3 + (g.wheel and 0 or PAIR.NGRAD * 3)
  end
  PAIR.last = id - 1
end
-- jusqu'où effacer / vérifier : au moins 8098 (images des anciennes versions)
local IMG_LAST = math.max(IBASE + 8098, PAIR.last)
-- FX par groupe : 14 boutons par rangée (au plus), 8 rangées + TOUT OFF
--   macros MBASE+141 à MBASE+253, images après celles des paires (jamais supprimées
--   par RELAYOUT / UPDATE / TRIM) : 40 modèles + 113 affichées
FXG.MAX, FXG.NK = 8, 14
FXG.M = MBASE + 141
FXG.MOFF = FXG.M + FXG.MAX * FXG.NK            -- TOUT OFF
FXG.I = IMG_LAST + 101
FXG.DISP = FXG.I + 40
FXG.ILAST = FXG.DISP + FXG.MAX * FXG.NK         -- affichée de TOUT OFF
-- première image (état 0) d'une paire ; mode 2 = dégradé A > B, sinon odd/even.
-- nil si une des deux couleurs n'a pas d'images de paire
function PAIR.id(i, m, a, b)
  local NP = PAIR.NP
  a, b = PAIR.pos[a], PAIR.pos[b]
  if not a or not b then return nil end
  if m == 2 then
    return PAIR.base[i] + (PAIR.NODD + (a - 1) * (NP - 1) + (b < a and b - 1 or b - 2)) * 3
  end
  if a > b then a, b = b, a end
  return PAIR.base[i] + ((a - 1) * (2 * NP - a) // 2 + (b - a - 1)) * 3
end
assert(NG <= 10, "ColorPick : 10 groupes au plus dans GROUPS")

-- ---------- variables ----------
-- Tout l'état vit en mémoire Lua : lire ou écrire une variable ne coûte rien.
-- Sur la console, chaque gma.show.setvar / getvar prend ~30 ms : on n'en fait
-- donc plus pendant un clic. L'état est sauvé dans UNE seule variable du show
-- ($PK_S, liste de valeurs dans l'ordre de STATE_KEYS), écrite par un SetVar
-- ajouté à la ligne de commande des boutons. Il est relu une fois au chargement.
-- (L'état "en attente" du mode LOAD n'est pas sauvé : il est perdu au rechargement.)
local V = {}
local STATE_KEYS = { "PK_MODE", "PK_DELAY", "PK_TGT", "PK_WINGS", "PK_FOCUS", "PK_PASTEL",
  "PK_LOAD", "PK_QPASTEL", "PK_PRECALC", "PK_FX1", "PK_FX2", "PK_FX3", "PK_FXP",
  "PK_FXLO", "PK_FXHI", "PK_TIME" }
local STATE_EXTRA = { "PK_FADE", "PK_LK", "PK_LCUR", "PK_PAST" }   -- clés ajoutées ensuite : toujours À LA FIN de la liste
for i = 1, NG do
  for _, k in ipairs({ "SEL", "A", "B", "M", "D", "W", "T" }) do
    STATE_KEYS[#STATE_KEYS + 1] = "PK_" .. k .. i
  end
end
for _, k in ipairs(STATE_EXTRA) do STATE_KEYS[#STATE_KEYS + 1] = k end
local loaded, dirty = false, false

local function loadState()
  loaded = true
  local s = gma.show.getvar("PK_S")
  if s then
    local vals = {}
    for v in (tostring(s) .. ","):gmatch("([^,]*),") do vals[#vals + 1] = v end
    -- une sauvegarde plus courte (version précédente) est acceptée : le reste est vide
    if vals[1] == "v2" and #vals >= #STATE_KEYS + 1 - #STATE_EXTRA and #vals <= #STATE_KEYS + 1 then
      for i, k in ipairs(STATE_KEYS) do V[k] = vals[i + 1] or "" end
      return
    end
  end
  -- première fois avec cette version : reprend les anciennes variables une par une
  for _, k in ipairs(STATE_KEYS) do
    local v = gma.show.getvar(k)
    V[k] = (v == nil) and "" or tostring(v)
  end
  dirty = true
end

local function getv(n)
  if not loaded then loadState() end
  return V[n] or ""
end
local function setv(n, v)
  if not loaded then loadState() end
  v = tostring(v)
  if (V[n] or "") == v then return end
  V[n] = v
  dirty = true
end
-- commande qui sauve l'état (nil si rien n'a changé)
local function saveCmd()
  if not dirty then return nil end
  dirty = false
  local vals = { "v2" }
  for i, k in ipairs(STATE_KEYS) do vals[i + 1] = V[k] or "" end
  return 'SetVar $PK_S="' .. concat(vals, ",") .. '"'
end
local function geti(n, d) return tonumber(getv(n)) or d end

-- noms de variables par groupe, construits une seule fois
local K = { SEL = {}, A = {}, Q = {}, QF = {}, QT = {}, T = {}, B = {}, M = {} }
for i = 1, NG do
  K.SEL[i] = "PK_SEL" .. i; K.A[i] = "PK_A" .. i; K.Q[i] = "PK_Q" .. i
  K.QF[i] = "PK_QF" .. i; K.QT[i] = "PK_QT" .. i; K.T[i] = "PK_T" .. i
  K.B[i] = "PK_B" .. i; K.M[i] = "PK_M" .. i
end

-- ---------- envoi des commandes ----------
local MAX_LINE = 900   -- longueur max d'une ligne de commande chaînée

-- envoie une liste de commandes chaînées par " ; ", en aussi peu de lignes que possible
local function sendList(list)
  local n = #list
  if n == 0 then return end
  local first, len = 1, 0
  for i = 1, n do
    local l = #list[i] + 3
    if i > first and len + l > MAX_LINE then
      gma.cmd(concat(list, " ; ", first, i - 1))
      first, len = i, 0
    end
    len = len + l
  end
  gma.cmd(concat(list, " ; ", first, n))
end

-- cmd() envoie tout de suite, sauf pendant une session BLIND : les commandes
-- sont alors mises en file et envoyées ensemble par closeBlind().
-- Plusieurs cues construites dans la même action = un seul Blind On / Off.
local QUEUE = nil
local function cmd(c)
  if QUEUE then QUEUE[#QUEUE + 1] = c else gma.cmd(c) end
end
-- journal de progression dans le Command Line Feedback, au plus une ligne toutes les
-- PLOG_EVERY secondes (heure réelle) : "ColorPick IMAGES : 1200 / 6050 (20 %) - 95 s"
local PLOG_EVERY = 15
local function plogStart(tag, total)
  local p = { tag = tag, total = total, t0 = os.time(), last = os.time() }
  gma.feedback(string.format("ColorPick %s : début (%d)", tag, total))
  return p
end
local function plog(p, done, force)
  local t = os.time()
  if not force and t - p.last < PLOG_EVERY then return end
  p.last = t
  local pc = p.total > 0 and math.floor(done * 100 / p.total) or 0
  gma.feedback(string.format("ColorPick %s : %d / %d (%d %%) - %d s", p.tag, done, p.total, pc, t - p.t0))
end
local function openBlind()
  if not QUEUE then QUEUE = { "Blind On" } end
end
local function closeBlind()
  local q = QUEUE
  QUEUE = nil
  if q and #q > 1 then
    q[#q + 1] = "Blind Off"
    sendList(q)
  end
end

-- sortie de l'action en cours : la LUMIÈRE (fire) part en premier, seule,
-- dès qu'elle est calculée ; les images des boutons (show) partent ensuite.
local FIRE = {}
local function fire(c) FIRE[#FIRE + 1] = c end
local function flushFire()
  local f = FIRE
  FIRE = {}
  sendList(f)
end
local OUT, nOut = {}, 0
local POST = {}   -- commandes à envoyer après les boutons (sauvegarde d'un look)
-- envoie les images des boutons, la sauvegarde de l'état et "extra", en une fois
local function flushOut(extra)
  local n = nOut
  local o = OUT
  OUT, nOut = {}, 0
  o[#o + 1] = saveCmd()
  if FXG.save then o[#o + 1] = FXG.save() end
  for _, c in ipairs(POST) do o[#o + 1] = c end
  POST = {}
  if extra then o[#o + 1] = extra end
  sendList(o)
  return n
end

-- ---------- état courant / en attente (mode LOAD) ----------
-- État courant (sur scène) : $PK_A/B/M/D/W<i>
-- État en attente (LOAD)   : $PK_QA/QB/QM/QD/QW<i>, $PK_Q<i> = 1,
--                            $PK_QF<i> = commandes à envoyer au GO
local FIELDS = { A = 0, B = 0, M = 1, D = 1, W = 0 }

local function isSel(i)     return getv(K.SEL[i]) == "1" end
local function isLoad()     return getv("PK_LOAD") == "1" end
local function isPending(i) return getv(K.Q[i]) == "1" end

local function getS(i, k)
  if isLoad() and isPending(i) then return geti("PK_Q" .. k .. i, FIELDS[k]) end
  return geti("PK_" .. k .. i, FIELDS[k])
end

local function ensurePending(i)
  if isPending(i) then return end
  for k, d in pairs(FIELDS) do setv("PK_Q" .. k .. i, geti("PK_" .. k .. i, d)) end
  setv(K.Q[i], 1)
end

local function setS(i, k, v)
  if isLoad() then ensurePending(i); setv("PK_Q" .. k .. i, v)
  else setv("PK_" .. k .. i, v) end
end

-- pastel en vigueur (en LOAD : celui qui partira au GO)
local function pastelState()
  if isLoad() then return getv("PK_QPASTEL") == "1" end
  return getv("PK_PASTEL") == "1"
end

-- ---------- affichage des boutons ----------
-- On ne renvoie à la console QUE les images qui changent. L'image affichée de
-- chaque bouton est mémorisée en Lua (plus de variables $PK_V... dans le show).
-- Après un rechargement du plugin, le premier clic réaffiche tout une fois.
local SHOWN = {}        -- [image affichée] = image modèle copiée dessus
local dirtyAll = true   -- vrai = rafraîchir les deux layouts

local function show(src, dst)
  if SHOWN[dst] == src then return end
  SHOWN[dst] = src
  nOut = nOut + 1
  OUT[nOut] = "Copy Image " .. src .. " At Image " .. dst .. " /m"
end

-- oublie l'affichage mémorisé (après réimport des images / du layout)
local INSTALLED = {}     -- [macro] = ce layout est-il installé ? (vérifié une fois)
local function resetDisplayCache()
  SHOWN = {}
  dirtyAll = true
  INSTALLED = {}
  PAIR.ok = {}
  PAIR.scanned = false        -- le cache des paires sera relu au prochain besoin
end
-- images d'état : modèle + 0 = off, 1 = on, 2 = focus
local TPL, DST = {}, {}
for macro, sl in pairs(SLOT) do
  DST[macro] = sl[2]
  TPL[macro] = sl[3] or (STATE_TPL + (sl[2] - STATE_DISP) * 3)
end
local function state(macro, st) show(TPL[macro] + st, DST[macro]) end

-- boutons de groupe : image d'état, ou image dans la couleur du groupe
local GB = { DST = {}, TPL = {}, COL = {} }   -- boutons de groupe
for i, g in ipairs(GROUPS) do
  GB.DST[i] = DST[g.macro]
  GB.TPL[i] = TPL[g.macro]
  GB.COL[i] = GRPCOL + (i - 1) * 42 - 3      -- + couleur * 3 + état
end

local function refreshMain()
  PAIR.tick = PAIR.tick + 1
  local f = geti("PK_FOCUS", 0)
  local load = isLoad()
  local p = pastelState()
  local mode, delay = geti("PK_MODE", 1), geti("PK_DELAY", 1)
  local tgt, wings = geti("PK_TGT", 1), geti("PK_WINGS", 0)
  local pending = false
  -- groupes : le bouton prend la ou les couleurs actuellement SUR SCÈNE du groupe
  for i = 1, NG do
    local st = (f == i and 2) or (isSel(i) and 1) or 0
    local a = geti(K.A[i], 0)
    if a == 0 then
      show(GB.TPL[i] + st, GB.DST[i])
    else
      local b, m = geti(K.B[i], 0), geti(K.M[i], 1)
      if m > 1 and b > 0 and b ~= a and not (m == 2 and GROUPS[i].wheel) then
        -- deux couleurs : dégradé A > B ou rayures odd / even, avec le nom (image déjà au pool)
        -- image absente du pool (pas encore importée) : bouton d'une couleur, sans erreur
        -- paire sans images (couleur hors réglage "paires") : bouton de la couleur A
        local id = PAIR.id(i, m, a, b)
        if id and not PAIR.ok[id] then PAIR.ok[id] = gma.show.getobj.handle('Image ' .. id) ~= nil end
        if id and not PAIR.ok[id] and PAIR.fetch then PAIR.ok[id] = PAIR.fetch(id) end   -- cache : import
        if id and PAIR.ok[id] then PAIR.touch(id); show(id + st, GB.DST[i]) else show(GB.COL[i] + a * 3 + st, GB.DST[i]) end
      else
        show(GB.COL[i] + a * 3 + st, GB.DST[i])
      end
    end
    if isPending(i) then pending = true end
  end
  state(ALL_MACRO, 1)
  state(SWAPAB_MACRO, 1)
  state(NONE_MACRO, 1)
  state(PASTEL_MACRO, p and 1 or 0)
  state(LOAD_MACRO, load and 1 or 0)
  state(GO_MACRO, pending and 1 or 0)
  for k = 1, #MODE_MACROS do state(MODE_MACROS[k], mode == k and 1 or 0) end
  for k = 1, #DELAY_MACROS do state(DELAY_MACROS[k], delay == k and 1 or 0) end
  state(WINGS_MACRO, wings == 2 and 1 or 0)
  state(FADE_MACRO, getv("PK_FADE") == "1" and 1 or 0)
  -- looks : anneau = vide, plein = enregistré, anneau intérieur = look en cours
  local bits, cur = getv("PK_LK"), geti("PK_LCUR", 0)
  for k = 1, NLOOK do
    local has = bits:sub(k, k) == "1"
    state(XM.LOOK[k], (not has and 0) or (cur == k and 2) or 1)
  end
  state(XM.STORE, getv("PK_STORE") == "1" and 1 or 0)
  state(XM.HARM, 1)

  local fa = f > 0 and getS(f, "A") or 0
  local fb = (f > 0 and mode > 1) and getS(f, "B") or 0
  local empty = p and IMG.pasEmpty or IMG.satEmpty
  local fullA = p and IMG.pasFull or IMG.satFull
  local fullB = p and IMG.pasB or IMG.satB
  -- A / B : prennent la couleur A / B du groupe focus (plein = cible active)
  for k = 1, 2 do
    local m = TARGET_MACROS[k]
    local on = tgt == k
    local c = (k == 2 and fb > 0) and fb or fa
    if c > 0 then
      show((on and (k == 1 and fullA or fullB) or empty) + c - 1, DST[m])
    else
      state(m, on and 1 or 0)
    end
  end
  local disp = IMG.display - 1
  for n = 1, NC do
    local src = (n == fa and fullA) or (n == fb and fullB) or empty
    show(src + n - 1, disp + n)
  end
end

local function refreshFX()
  local c1, c2, c3 = geti("PK_FX1", 0), geti("PK_FX2", 0), geti("PK_FX3", 0)
  local p = getv("PK_FXP") == "1"
  local full = (p and IMG.pasFull or IMG.satFull) - 1
  local empty = (p and IMG.pasEmpty or IMG.satEmpty) - 1
  for n = 1, NC do
    show((n == c1 and full or empty) + n, FX_DISP1 + n - 1)
    show((n == c2 and full or empty) + n, FX_DISP2 + n - 1)
    show((n == c3 and full or empty) + n, FX_DISP3 + n - 1)
  end
  state(FX_SWAP_MACRO, 1)
  state(FX_PAST_MACRO, p and 1 or 0)
end

local function installed(macro, name)
  local v = INSTALLED[macro]
  if v == nil then
    local h = gma.show.getobj.handle('Macro 1.' .. macro)
    local l = h and tostring(gma.show.getobj.label(h) or "")
    v = (l and (not SAFE or l:sub(1, 3) == "CP " or l:sub(1, #name) == name)) or false
    -- seul le "oui" est retenu : au chargement du show (Execute on Load) les macros
    -- peuvent ne pas être encore lisibles, un "non" mémorisé bloquerait le layout
    if v then INSTALLED[macro] = v end
  end
  return v
end

-- which = "fx" : seul le layout FX a pu changer ; sinon seul le layout principal.
-- Après une installation ou un rechargement : les deux.
local function refresh(which)
  if USE_IMAGES then
    local all = dirtyAll
    dirtyAll = false
    -- on n'écrit dans les images d'un layout que s'il est installé (sa 1re macro est
    -- bien celle de ColorPick) : jamais sur des images qui seraient à quelqu'un d'autre
    if (all or (which ~= "fx" and which ~= "fxg")) and installed(MBASE + 1, GROUPS[1].name) then refreshMain() end
    if (all or which == "fx") and installed(MBASE + 61, "FX1 ") then refreshFX() end
    if (all or which == "fxg") and FXG.rows[1] and installed(FXG.M, "CP FX ") then FXG.refresh() end
  end
end

-- ---------- valeurs de couleur ----------
-- pastel : RGBW -> RGB inchangé + blanc ; RGB seul -> RGB remonté vers 100
local function mix(v) return math.floor(v + (100 - v) * PASTEL_MIX + 0.5) end

local function rgbOf(g, n, pastel)
  local c = COLORS[n]
  if g.wheel then
    local w = c[6]
    if w then return w[1], w[2], w[3] end
    return c[2], c[3], c[4]
  end
  if pastel and g.rgbw == false then return mix(c[2]), mix(c[3]), mix(c[4]) end
  return c[2], c[3], c[4]
end

local function whiteOf(n, pastel)
  local w = COLORS[n][5] or 0
  if pastel and PASTEL_W > w then w = PASTEL_W end
  return w
end

local function hasWhite(g) return not g.wheel and g.rgbw ~= false end

local WHITE_CMD = 'Attribute "' .. WHITE_ATTR .. '" At '

-- couleur n sur la sélection
-- Projecteurs à ROUE (MAC 250 Krypton) : ils n'ont pas d'attributs ColorRGB, donc
-- "Attribute ColorRGB1 At ..." ne fait rien. On leur applique un gel (swatchbook) :
-- la grandMA2 choisit la couleur de la roue la plus proche, comme avec le color picker.
-- Gels créés une fois dans un swatchbook "ColorPick" (sans rien supprimer).
local GEL = { BOOK = "ColorPick", done = false }
function GEL.name(n) return n .. "-" .. COLORS[n][1] end
function GEL.ref(n) return '"' .. GEL.BOOK .. '"."' .. GEL.name(n) .. '"' end
-- à appeler en BLIND, avant de sélectionner les projecteurs (le programmer blind est vidé)
function GEL.ensure()
  if GEL.done then return end
  GEL.done = true
  cmd("ClearAll")
  local handle = gma.show.getobj.handle
  if not handle('Gel "' .. GEL.BOOK .. '"') then cmd('Store Gel "' .. GEL.BOOK .. '"') end
  for n, c in ipairs(COLORS) do
    local w = c[6] or { c[2], c[3], c[4] }
    if not handle('Gel ' .. GEL.ref(n)) then cmd('Store Gel ' .. GEL.ref(n)) end
    cmd('Assign Gel ' .. GEL.ref(n) .. ' /color="' .. w[1] .. ' ' .. w[2] .. ' ' .. w[3] .. '"')
  end
end

local function setColor(g, n, pastel)
  if g.wheel then
    cmd('At Gel ' .. GEL.ref(n))
    return
  end
  local r, gr, b = rgbOf(g, n, pastel)
  cmd('Attribute "ColorRGB1" At ' .. r)
  cmd('Attribute "ColorRGB2" At ' .. gr)
  cmd('Attribute "ColorRGB3" At ' .. b)
  if hasWhite(g) then cmd(WHITE_CMD .. whiteOf(n, pastel)) end
end

-- dégradé A -> B sur la sélection (LED uniquement)
-- wings = 2 : dégradé en miroir depuis le centre (A aux bords, B au centre)
local function setGradient(g, a, b, pastel, wings)
  if g.blocks then cmd("MAtricksBlocks " .. g.blocks) end
  if wings == 2 then cmd("MAtricksWings 2") end
  local r1, g1, b1 = rgbOf(g, a, pastel)
  local r2, g2, b2 = rgbOf(g, b, pastel)
  cmd('Attribute "ColorRGB1" At ' .. r1 .. " Thru " .. r2)
  cmd('Attribute "ColorRGB2" At ' .. g1 .. " Thru " .. g2)
  cmd('Attribute "ColorRGB3" At ' .. b1 .. " Thru " .. b2)
  if hasWhite(g) then
    cmd(WHITE_CMD .. whiteOf(a, pastel) .. " Thru " .. whiteOf(b, pastel))
  end
end

-- couleur à deux teintes : mode 2 = dégradé, mode 3 = odd / even
local function setPair(g, mode, a, b, pastel, wings)
  if mode == 2 then
    setGradient(g, a, b, pastel, wings)
  elseif g.blocks and g.blocks > 1 and g.odd ~= "rangees" then
    -- grille stockée colonne par colonne : damier. Le motif se répète toutes les
    -- 2 colonnes (2 x blocks projecteurs) ; case (colonne, rangée) paire -> A, impaire -> B
    local k = g.blocks
    local p = 2 * k
    for slot = 1, p do
      local col, row = math.floor((slot - 1) / k) + 1, (slot - 1) % k + 1
      cmd("MAtricksInterleave " .. slot .. "." .. p)
      setColor(g, ((col + row) % 2 == 0) and a or b, pastel)
    end
  else
    cmd("MAtricksInterleave 1.2"); setColor(g, a, pastel)
    cmd("MAtricksInterleave 2.2"); setColor(g, b, pastel)
  end
end

-- vague de delay sur la sélection : delay individuel posé sur chaque attribut de
-- couleur (un "At Delay" sans attribut ne touche que le dimmer)
local function applyDelay(g, d)
  if d == 1 then return end
  local t = DELAY_TIME
  -- G > D / D > G : rampe simple ; centre / extérieur : rampe en V sur tout le groupe
  -- ("t Thru 0 Thru t"), sans MAtricks Wings (avec Wings, les cues 301-414 ne
  -- prenaient pas le fondu FADE)
  local range = ({ [2] = "0 Thru " .. t, [3] = t .. " Thru 0",
                   [4] = t .. " Thru 0 Thru " .. t, [5] = "0 Thru " .. t .. " Thru 0" })[d]
  if g.blocks then cmd("MAtricksBlocks " .. g.blocks) end
  cmd('Attribute "ColorRGB1" At Delay ' .. range)
  cmd('Attribute "ColorRGB2" At Delay ' .. range)
  cmd('Attribute "ColorRGB3" At Delay ' .. range)
  if hasWhite(g) then cmd('Attribute "' .. WHITE_ATTR .. '" At Delay ' .. range) end
  cmd("MAtricksReset")
end

-- construit en BLIND et stocke dans exec/cue (sans lancer) ; build(g, ...) pose
-- les valeurs. Les commandes partent au prochain closeBlind().
local function buildCue(g, exec, cue, d, name, build, ...)
  openBlind()
  local target = "Cue " .. cue .. " Executor " .. exec
  if g.wheel then GEL.ensure() end
  cmd("ClearAll")
  cmd("Group " .. g.grp)
  build(g, ...)
  cmd("MAtricksReset")
  applyDelay(g, d)
  cmd("Store " .. target .. " /overwrite /noconfirm")
  cmd("Label " .. target .. ' "' .. name .. '"')
  cmd("Assign " .. target .. ' /cmd=""')
  -- changement de couleur instantané (la vague de delay reste par fixture)
  cmd("Assign " .. target .. " /fade=0 /delay=0")
  cmd("ClearAll")
end

-- ---------- lecture ----------
-- Mode DIRECT : chaque clic part tout de suite.
-- Mode LOAD   : les clics préparent (cues construites en Blind à l'avance),
--               GO envoie tout en une seule ligne -> changement instantané.

-- Goto de la cue sur la séquence SAT + pastel (Goto ou Off).
-- Le temps de fondu de la cue est réglé juste avant : 0 (CUT) ou FADE_TIME (FADE).
local function gotoCue(g, cue, pastel)
  local fade = " /fade=" .. (getv("PK_FADE") == "1" and FADE_TIME or 0)
  local c = "Cue " .. cue .. " Executor " .. g.sat
  local s = "Assign " .. c .. fade .. " ; Goto " .. c
  if g.past then
    if pastel then
      c = "Cue " .. cue .. " Executor " .. g.past
      s = s .. " ; Assign " .. c .. fade .. " ; Goto " .. c
    else
      s = s .. " ; Off Executor " .. g.past
    end
  end
  return s
end

-- prépare le groupe i : construit la cue si besoin ; renvoie les commandes
-- de déclenchement et la cue temporaire utilisée
local function prepareGroup(i)
  local a = getS(i, "A")
  if a == 0 then return nil end
  local g = GROUPS[i]
  local b = getS(i, "B")
  local mode, d, w = getS(i, "M"), getS(i, "D"), getS(i, "W")
  if b == 0 then b = a end
  if g.wheel and mode == 2 then mode = 1 end      -- pas de dégradé sur une roue
  if mode > 1 and a == b then mode = 1 end        -- A = B : simple couleur
  local pastel = pastelState() and not g.wheel

  if mode == 1 then return gotoCue(g, a + DELAY_OFFSET[d], pastel) end

  -- cue précalculée disponible (pas de delay) : simple Goto, comme en UNI
  if d == 1 and getv("PK_PRECALC") == "1" then
    if mode == 2 then
      if GRAD_SET[a .. "-" .. b] then
        return gotoCue(g, (w == 2 and PRE_GRAD2 or PRE_GRAD0) + (a - 1) * NC + b, pastel)
      end
    else
      local p = ODD_SET[a .. "-" .. b] or ODD_SET[b .. "-" .. a]
      if p then return gotoCue(g, PRE_ODD + (p[1] - 1) * NC + p[2], pastel) end
    end
  end

  -- cue temporaire : on construit dans celle qui n'est PAS sur scène (900 / 901)
  local temp = (geti(K.T[i], TEMP_CUE) == TEMP_CUE) and (TEMP_CUE + 1) or TEMP_CUE
  buildCue(g, g.sat, temp, d, "ColorPick temp", setPair, mode, a, b, pastel, w)
  return gotoCue(g, temp, false), temp
end

-- DIRECT : part à la fin de l'action ; LOAD : mis de côté pour le GO
local function applyGroup(i)
  local out, temp = prepareGroup(i)
  if not out then return end
  if isLoad() then
    ensurePending(i)
    setv(K.QF[i], out)
    setv(K.QT[i], temp or "")
  else
    fire(out)
    if temp then setv(K.T[i], temp) end
  end
end

-- GO : envoie tout ce qui est chargé, d'un coup, puis l'enregistre comme courant
local function goLoaded()
  for i = 1, NG do
    if isPending(i) then
      local f = getv(K.QF[i])
      if f ~= "" then fire(f) end
      for k in pairs(FIELDS) do setv("PK_" .. k .. i, getv("PK_Q" .. k .. i)) end
      local t = getv(K.QT[i])
      if t ~= "" then setv(K.T[i], t) end
      setv(K.Q[i], 0); setv(K.QF[i], ""); setv(K.QT[i], "")
    end
  end
  setv("PK_PASTEL", getv("PK_QPASTEL") == "1" and 1 or 0)
end

local function clearLoaded()
  for i = 1, NG do setv(K.Q[i], 0); setv(K.QF[i], ""); setv(K.QT[i], "") end
end

-- ---------- sécurité : ne toucher qu'aux objets de ColorPick ----------
local function labelOf(obj)
  local h = gma.show.getobj.handle(obj)
  if not h then return nil end
  return tostring(gma.show.getobj.label(h) or "")
end
local function starts(l, p) return p ~= nil and l:sub(1, #p) == p end
-- ajoute à "out" (6 au plus) les objets présents dans la plage qui ne sont PAS à ColorPick
local function foreign(out, kind, from, to, mine)
  if not SAFE then return end
  for id = from, to do
    if #out >= 6 then return end
    local l = labelOf(kind .. id)
    if l and not mine(l, id) then out[#out + 1] = kind .. id .. ' "' .. l .. '"' end
  end
end
-- vrai (et message) s'il y a des objets étrangers : l'action doit s'arrêter
local function refuse(out, what)
  if #out == 0 then return false end
  gma.gui.msgbox('ColorPick', what .. " annulé, rien n'a été modifié.\n"
    .. "Ces emplacements contiennent autre chose que ColorPick :\n\n" .. concat(out, '\n')
    .. '\n\nDéplace-les, ou change les numéros réservés (CONFIG, code NUM, ou ColorPick_config.txt).')
  return true
end
local function mineImage(l)
  local p = l:sub(1, 3):lower()
  return p == "cp " or p == "cp_"
end
local function mineLayout(name) return function(l) return starts(l, name) end end

-- ---------- précalcul des paires utiles ----------
-- SETUP / PRECALC limités à certains groupes : "SETUP MAC" (groupes à roue),
-- "SETUP 1 2" (numéros de ligne des groupes) ou "SETUP LED SOL" (nom du bouton)
CFG.only = nil
function CFG.sel()
  local t = {}
  for i, g in ipairs(GROUPS) do
    if not CFG.only or CFG.only[i] then t[#t + 1] = g end
  end
  return t
end
function CFG.parseOnly(arg)
  arg = CFG.trim(arg)
  local only, n = {}, 0
  local up = arg:upper()
  if up == "MAC" or up == "ROUE" then
    for i, g in ipairs(GROUPS) do if g.wheel then only[i] = true; n = n + 1 end end
  else
    for i, g in ipairs(GROUPS) do
      if g.name:upper() == up then only[i] = true; n = n + 1 end
    end
    if n == 0 then
      for x in arg:gmatch("[^%s,;]+") do
        local k = tonumber(x)
        if k and GROUPS[k] then only[k] = true; n = n + 1 end
      end
    end
  end
  if n == 0 then return nil end
  return only
end
function CFG.onlyText()
  if not CFG.only then return "" end
  local t = {}
  for _, g in ipairs(CFG.sel()) do t[#t + 1] = g.name end
  return "\nGroupes concernés : " .. concat(t, ", ") .. "\n"
end

-- liste des cues précalculées des groupes choisis : { groupe, cue, mode, wings, A, B }
function CFG.pairJobs()
  local jobs, total = {}, 0
  local function add(g, base, mode, w, a, b)
    jobs[#jobs + 1] = { g, base + (a - 1) * NC + b, mode, w, a, b }
    total = total + (g.past and 2 or 1)
  end
  for _, g in ipairs(CFG.sel()) do
    for _, p in ipairs(ODD_PAIRS) do add(g, PRE_ODD, 3, 0, p[1], p[2]) end
    if not g.wheel then
      for _, k in ipairs({ { PRE_GRAD0, 0 }, { PRE_GRAD2, 2 } }) do
        for _, p in ipairs(GRAD_PAIRS) do
          add(g, k[1], 2, k[2], p[1], p[2]); add(g, k[1], 2, k[2], p[2], p[1])
        end
      end
    end
  end
  return jobs, total
end

local function precalc()
  local jobs, total = CFG.pairJobs()
  if not gma.gui.confirm("ColorPick PRECALC",
    "Créer " .. total .. " cues (paires utiles en dégradé et odd/even) ?\n" .. CFG.onlyText()
    .. "Dans les séquences de couleur et pastel, les cues 1000 à 3196 seront REMPLACÉES.\nCompter quelques minutes.") then return end
  setv("PK_PRECALC", 0)
  local bar = gma.gui.progress.start("ColorPick PRECALC")
  gma.gui.progress.setrange(bar, 0, #jobs)
  local pl = plogStart("PRECALC", #jobs)
  for idx, j in ipairs(jobs) do
    local g, cue, mode, w, a, b = j[1], j[2], j[3], j[4], j[5], j[6]
    local nm = COLORS[a][1] .. (mode == 3 and " / " or (w == 2 and " <> " or " > ")) .. COLORS[b][1]
    buildCue(g, g.sat, cue, 1, nm, setPair, mode, a, b, false, w)
    closeBlind()
    if g.past then
      buildCue(g, g.past, cue, 1, nm .. " P", setPair, mode, a, b, true, w)
      closeBlind()
    end
    if idx % 20 == 0 then gma.gui.progress.set(bar, idx); plog(pl, idx) end
  end
  gma.gui.progress.stop(bar)
  setv("PK_PRECALC", 1)
  gma.feedback("ColorPick : PRECALC terminé (" .. total .. " cues)")
end

-- ---------- setup : restocke toutes les cues UNI ----------
local function setup()
  local out = {}
  -- les séquences de couleur doivent bien être les séquences "Colors ..." du color picker
  -- (sinon les executors ne sont pas ceux prévus : on ne touche à rien)
  for _, g in ipairs(CFG.sel()) do
    if SAFE and #out < 6 then
      local l = labelOf('Executor ' .. g.sat)
      if not l then out[#out + 1] = 'Executor ' .. g.sat .. ' : vide'
      elseif not starts(l, "Colors ") then out[#out + 1] = 'Executor ' .. g.sat .. ' "' .. l .. '" (attendu : Colors ...)' end
    end
  end
  if refuse(out, 'SETUP') then return end
  -- séquences pastel : executor libre ou déjà à ColorPick ; s'il est pris, on en cherche
  -- un libre sur la même page (jamais un executor occupé)
  local taken, newPast, moved = {}, {}, {}
  for _, g in ipairs(GROUPS) do
    taken[g.sat] = true
    if g.past then taken[g.past] = true end
  end
  local function mineOrFree(e)
    local l = labelOf('Executor ' .. e)
    return (not l) or starts(l, "Pastel ")
  end
  for i, g in ipairs(GROUPS) do
    newPast[i] = g.past or ""
    if (not CFG.only or CFG.only[i]) and g.past and SAFE and not mineOrFree(g.past) then
      local page = g.past:match("^(%d+)%.")
      local found
      -- d'abord une séquence pastel de ce groupe déjà créée par un SETUP précédent
      for n = PAST_SEARCH[1], PAST_SEARCH[2] do
        local e = page .. "." .. n
        if not taken[e] and labelOf('Executor ' .. e) == "Pastel " .. g.name then found = e; break end
      end
      -- sinon le premier executor vide
      if not found then
        for n = PAST_SEARCH[1], PAST_SEARCH[2] do
          local e = page .. "." .. n
          if not taken[e] and not gma.show.getobj.handle('Executor ' .. e) then found = e; break end
        end
      end
      if not found then
        out[#out + 1] = 'Executor ' .. g.past .. ' "' .. tostring(labelOf('Executor ' .. g.past)) .. '" (aucun executor libre de remplacement)'
      else
        taken[found] = true
        newPast[i] = found
        moved[#moved + 1] = g.name .. " : " .. g.past .. " (occupé) -> " .. found
      end
    end
  end
  if refuse(out, 'SETUP') then return end
  local ok = gma.gui.confirm("ColorPick SETUP",
    CFG.onlyText() .. "Dans les séquences de couleur (" .. GROUPS[1].sat .. " à " .. GROUPS[NG].sat .. "), les cues 1-14, 101-114, 201-214,\n"
    .. "301-314 et 401-414 seront REMPLACÉES. Les autres cues ne sont pas touchées.\n"
    .. "Les séquences pastel seront créées sur des executors libres."
    .. (#moved > 0 and ("\n\nExecutors pastel déplacés :\n" .. concat(moved, "\n")) or "")
    .. "\n\nContinuer ?")
  if not ok then return end
  for i, g in ipairs(GROUPS) do if g.past then g.past = newPast[i] end end
  setv("PK_PAST", concat(newPast, ";"))
  local bar = gma.gui.progress.start("ColorPick SETUP")
  gma.gui.progress.setrange(bar, 0, #CFG.sel() * #DELAY_OFFSET * NC)
  local done = 0
  local pl = plogStart("SETUP", #CFG.sel() * #DELAY_OFFSET * NC)
  for _, g in ipairs(CFG.sel()) do
    plog(pl, done)
    for d, off in ipairs(DELAY_OFFSET) do
      for n, c in ipairs(COLORS) do
        local nm = c[1] .. (d > 1 and (" " .. DELAY_NAMES[d]) or "")
        buildCue(g, g.sat, n + off, d, nm, setColor, n, false)
        closeBlind()
        if g.past then
          buildCue(g, g.past, n + off, d, nm .. " P", setColor, n, true)
          closeBlind()
        end
        done = done + 1
        gma.gui.progress.set(bar, done)
        plog(pl, done)
      end
    end
    if g.past then
      cmd("Label Executor " .. g.past .. ' "Pastel ' .. g.name .. '"')
      -- priorité NORMALE (LTP) : la séquence pastel passe devant la séquence de couleur
      -- parce qu'elle part juste après elle ; les bumps / strobes en priorité High
      -- passent devant les deux (en High, le pastel bloquait les bumps)
      cmd("Assign Executor " .. g.past .. " /priority=normal")
      cmd("Assign Executor " .. g.past .. " /ooo=off")   -- comme les séquences de couleur : pas de "Off on Overridden"
    end
  end
  gma.gui.progress.stop(bar)
  gma.feedback("ColorPick : SETUP terminé")
end

-- ---------- installation : images, macros, layout ----------
local XML_HEAD = '<?xml version="1.0" encoding="utf-8"?><MA xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns="http://schemas.malighting.de/grandma2/xml/MA" xsi:schemaLocation="http://schemas.malighting.de/grandma2/xml/MA http://schemas.malighting.de/grandma2/xml/3.7.0/MA.xsd" major_vers="1" minor_vers="0" stream_vers="0"><Info datetime="2026-11-06T23:30:00" showfile="ColorPick" />'

local driveDone = false
local function mainDrive()
  if driveDone then return end
  driveDone = true
  gma.cmd('SelectDrive 1')
end

-- ---------- console : pack sur clé USB -> disque interne ----------
-- Sur une console, le plugin et le pack sont lus sur la clé USB (lecteur sélectionné),
-- mais tout est importé / écrit sur le disque interne (SelectDrive 1). Cette copie met
-- sur le disque interne ce qui manque ou a changé : plugin, réglages, police, images.
-- Les fichiers du disque interne qui ne viennent pas du pack ne sont pas touchés.
function CFG.fsize(path)
  local f = io.open(path, 'rb')
  if not f then return nil end
  local n = f:seek('end'); f:close()
  return n
end
function CFG.copyFile(a, b)
  local f = io.open(a, 'rb'); if not f then return false end
  local d = f:read('*a'); f:close()
  local w = io.open(b, 'wb'); if not w then return false end
  w:write(d); w:close()
  return true
end
function CFG.toInternal(ask)
  local src = gma.show.getvar('PATH')
  mainDrive()
  local dst = gma.show.getvar('PATH')
  if not src or not dst or src == dst then
    if ask then gma.gui.msgbox('ColorPick CONSOLE', 'Le lecteur sélectionné est déjà le disque interne (' .. tostring(dst) .. ') : rien à copier.\n\n'
      .. "Pour installer depuis une clé USB : sélectionne la clé (Backup > Select Drive), puis relance LUA \"CP('CONSOLE')\".") end
    return 0
  end
  local files = {}
  for _, n in ipairs({ 'ColorPick.lua', 'ColorPick.xml', CFG.FILE }) do files[#files + 1] = 'plugins/' .. n end
  files[#files + 1] = 'importexport/cp_font.txt'
  for id = IBASE + 1, IMG_LAST + 3 do files[#files + 1] = 'importexport/cp_' .. id .. '.xml' end
  if ask and not gma.gui.confirm('ColorPick CONSOLE', 'Copier le pack ColorPick de la clé\n' .. src .. '\nvers le disque interne\n' .. dst
    .. '\n\n(plugin, réglages, police, images ; seulement ce qui manque ou a changé.\nLes réglages internes différents sont gardés en ColorPick_config.bak)') then return 0 end
  local pl = plogStart("CONSOLE copie", #files)
  local n, fail = 0, 0
  for i, rel in ipairs(files) do
    local a, b = src .. '/' .. rel, dst .. '/' .. rel
    local sa = CFG.fsize(a)
    if sa and sa ~= CFG.fsize(b) then
      if rel == 'plugins/' .. CFG.FILE and CFG.fsize(b) then CFG.copyFile(b, (b:gsub('%.txt$', '.bak'))) end
      if CFG.copyFile(a, b) then n = n + 1 else fail = fail + 1 end
    end
    if i % 200 == 0 then plog(pl, i); gma.sleep(0.001) end
  end
  plog(pl, #files, true)
  gma.feedback('ColorPick CONSOLE : ' .. n .. ' fichier(s) copié(s) sur le disque interne' .. (fail > 0 and (', ' .. fail .. ' en échec') or ''))
  if ask then
    gma.gui.msgbox('ColorPick CONSOLE', n .. ' fichier(s) copié(s) de la clé vers le disque interne' .. (fail > 0 and (' (' .. fail .. ' en échec)') or '')
      .. '.\nLe disque interne reste sélectionné : la clé peut être retirée.\n\nEnsuite : ReloadPlugins, puis le plugin depuis le pool (installation)\nou AUTO / RESETUP.')
  end
  return n
end

local function writeFile(folder, name, content)
  mainDrive()         -- même disque que l'import qui suit (pas la clé USB)
  local path = gma.show.getvar('PATH') .. '/' .. folder .. '/' .. name
  local f = io.open(path, 'w')
  if not f then return false end
  f:write(content); f:close()
  return path
end

local function xmlEsc(s)
  return (s:gsub('&', '&amp;'):gsub('"', '&quot;'):gsub('<', '&lt;'):gsub('>', '&gt;'))
end

local IMG_RANGES = {
  { IBASE + 1, IBASE + 14 }, { IBASE + 21, IBASE + 34 }, { IBASE + 41, IBASE + 54 },
  { IBASE + 61, IBASE + 74 }, { IBASE + 81, IBASE + 94 }, { IBASE + 121, IBASE + 149 },
  { IBASE + 150, IBASE + 160 }, { IBASE + 341, IBASE + 370 }, { IBASE + 288, IBASE + 290 },
  { IBASE + 201, IBASE + 287 }, { IBASE + 301, IBASE + 314 }, { IBASE + 321, IBASE + 334 },
  { IBASE + 501, IBASE + 500 + #GROUPS * 42 },
}
-- (images de paires : seulement les précalculées à l'import, voir PAIR.pinned ;
--  les autres arrivent par le cache, à l'affichage)

-- importe les images du pack (fichiers cp_<n>.xml dans importexport),
-- en lignes de commande chaînées (beaucoup plus rapide qu'un Import par appel)
-- onlyMissing : n'importe que les images absentes du pool (mise à niveau rapide)
-- Les fichiers sont écrits / cherchés dans le dossier du show (variable PATH), sur le
-- disque interne. La commande Import, elle, lit le lecteur SÉLECTIONNÉ : on sélectionne
-- donc le disque interne avant d'importer (sinon "Error #23: FILE NOT FOUND").

-- ---------- cache des images de paires (boutons de groupe à deux couleurs) ----------
-- Le pool d'images MA2 est limité à 100 Mo (~6 400 images de bouton). Restent au pool :
-- les images de base et les paires précalculées (PAIR.pinned). Une autre paire est
-- importée de importexport/cp_<n>.xml au moment de l'afficher (après l'envoi de la
-- lumière) ; au-delà de PAIR.CAP images, les paires affichées le moins récemment
-- ressortent du pool (seulement des images "CP ..." de la plage de ColorPick).
PAIR.CAP = math.floor(tonumber(CFG.cur.PAIR_CACHE) or 1200)
PAIR.lru, PAIR.n, PAIR.tick, PAIR.scanned, PAIR.file = {}, 0, 0, false, {}

-- paires précalculées de chaque groupe : 1re image (état 0), triées
function PAIR.pinned()
  if PAIR.pin then return PAIR.pin end
  local set, list = {}, {}
  local function add(id) if id and not set[id] then set[id] = true; list[#list + 1] = id end end
  for i, g in ipairs(GROUPS) do
    for _, p in ipairs(ODD_PAIRS) do add(PAIR.id(i, 3, p[1], p[2])) end
    if not g.wheel then
      for _, p in ipairs(GRAD_PAIRS) do add(PAIR.id(i, 2, p[1], p[2])); add(PAIR.id(i, 2, p[2], p[1])) end
    end
  end
  table.sort(list)
  PAIR.pin, PAIR.pinset = list, set
  return list
end

-- toutes les paires possibles (1re image), groupe par groupe
function PAIR.each(fn)
  for i = 1, NG do
    local last = (i < NG) and (PAIR.base[i + 1] - 1) or PAIR.last
    for id = PAIR.base[i], last, 3 do fn(id) end
  end
end

-- paires non précalculées déjà au pool (au premier besoin après un chargement)
function PAIR.scan()
  if PAIR.scanned then return end
  PAIR.scanned = true
  PAIR.pinned()
  local h = gma.show.getobj.handle
  PAIR.lru, PAIR.n = {}, 0
  PAIR.each(function(id)
    if not PAIR.pinset[id] and h('Image ' .. id) then PAIR.lru[id] = 0; PAIR.n = PAIR.n + 3 end
  end)
end

function PAIR.hasFile(id)
  local f = PAIR.file[id]
  if f == nil then
    local fh = io.open(gma.show.getvar('PATH') .. '/importexport/cp_' .. id .. '.xml', 'r')
    f = fh ~= nil
    if fh then fh:close() end
    PAIR.file[id] = f
  end
  return f
end

function PAIR.touch(id) if PAIR.lru[id] then PAIR.lru[id] = PAIR.tick end end

-- retire du pool les paires affichées le moins récemment, jusqu'au plafond
-- (jamais une paire précalculée, ni une paire affichée dans ce même clic)
function PAIR.evict()
  if PAIR.n <= PAIR.CAP then return end
  local old = {}
  for id, t in pairs(PAIR.lru) do if t < PAIR.tick then old[#old + 1] = id end end
  table.sort(old, function(x, y) return PAIR.lru[x] < PAIR.lru[y] end)
  local h, label = gma.show.getobj.handle, gma.show.getobj.label
  for _, id in ipairs(old) do
    if PAIR.n <= PAIR.CAP then break end
    local hd = h('Image ' .. id)
    if hd == nil or mineImage(tostring(label(hd) or "")) then
      if hd then nOut = nOut + 1; OUT[nOut] = 'Delete Image ' .. id .. ' Thru ' .. (id + 2) .. ' /nc' end
      PAIR.lru[id] = nil; PAIR.ok[id] = nil; PAIR.n = PAIR.n - 3
    end
  end
end

-- paire absente du pool : l'importer maintenant (3 images : off, on, focus)
function PAIR.fetch(id)
  if not USE_IMAGES or PAIR.CAP < 3 or not PAIR.hasFile(id) then return false end
  PAIR.scan()
  mainDrive()
  for s = 0, 2 do
    nOut = nOut + 1
    OUT[nOut] = 'Import "cp_' .. (id + s) .. '.xml" Image ' .. (id + s)
  end
  PAIR.lru[id] = PAIR.tick
  PAIR.n = PAIR.n + 3
  PAIR.evict()
  return true
end

local function createImages(onlyMissing)
  local dir = gma.show.getvar('PATH') .. '/importexport/'
  local list, missing = {}, 0
  local function add(id)
    if onlyMissing and gma.show.getobj.handle('Image ' .. id) then return end
    local f = io.open(dir .. 'cp_' .. id .. '.xml', 'r')
    if f then
      f:close()
      list[#list + 1] = 'Import "cp_' .. id .. '.xml" Image ' .. id
    else
      missing = missing + 1
    end
  end
  for _, r in ipairs(IMG_RANGES) do
    for id = r[1], r[2] do add(id) end
  end
  for _, id in ipairs(PAIR.pinned()) do
    for s = 0, 2 do add(id + s) end
  end
  if #list > 0 then mainDrive() end
  if #list > 0 then gma.feedback("ColorPick IMAGES import : " .. #list .. " images (la console ne répond plus pendant l'import)") end
  local t0 = os.time()
  sendList(list)
  if #list > 0 then gma.feedback("ColorPick IMAGES import : fini en " .. (os.time() - t0) .. " s") end
  if missing > 0 then
    gma.gui.msgbox('ColorPick', missing .. ' fichiers image cp_*.xml introuvables dans importexport.\nCopie le contenu du pack ColorPick_images, puis relance RELAYOUT.')
  end
end

-- supprime puis réimporte toutes les images
local function reimportImages()
  if not USE_IMAGES then return end
  cmd('Delete Image ' .. (IBASE + 1) .. ' Thru ' .. IMG_LAST .. ' /nc')
  local ok, err = pcall(createImages)
  if not ok then gma.feedback('ColorPick images : ' .. tostring(err)) end
end

-- macro à 1 ligne : appel direct de CP() (ou du plugin s'il n'est pas chargé)
local COLLECT = nil   -- table = createMacro note seulement les noms attendus (vérification)
local function createMacro(id, name, act, r, g, b)
  if COLLECT then COLLECT[id] = name; return end
  -- nom préfixé "CP " : c'est à lui que le plugin reconnaît ses macros
  local xml = XML_HEAD .. '<Macro index="0" name="' .. xmlEsc('CP ' .. name) .. '">'
    .. '<Macroline index="0"><text>' .. xmlEsc('LUA "if CP then CP(\'' .. act .. '\') else gma.show.setvar(\'PK_ACT\', \'' .. act .. '\') gma.cmd(\'Plugin ColorPick\') end"') .. '</text></Macroline>'
    .. '</Macro></MA>'
  local path = writeFile('macros', 'cp_tmp_macro.xml', xml)
  mainDrive()
  cmd('Import "cp_tmp_macro.xml" Macro 1.' .. id)
  gma.sleep(0.05)
  if path then os.remove(path) end
  if r then cmd('Appearance Macro 1.' .. id .. ' /r=' .. r .. ' /g=' .. g .. ' /b=' .. b) end
end

local function createMacros()
  for i, g in ipairs(GROUPS) do createMacro(g.macro, g.name, 'G' .. i, 90, 70, 0) end
  createMacro(ALL_MACRO, 'ALL', 'A', 40, 40, 40)
  createMacro(NONE_MACRO, 'NONE', 'N', 40, 40, 40)
  for n, c in ipairs(COLORS) do createMacro(COLOR_MACROS[n], c[1], 'C' .. n, c[2], c[3], c[4]) end
  createMacro(PASTEL_MACRO, 'PASTEL', 'P', 100, 40, 80)
  for k, m in ipairs(MODE_MACROS) do createMacro(m, MODE_NAMES[k], 'M' .. k, 20, 60, 90) end
  for k, m in ipairs(DELAY_MACROS) do createMacro(m, DELAY_NAMES[k], 'D' .. k, 20, 70, 30) end
  createMacro(TARGET_MACROS[1], 'A', 'TA', 80, 80, 80)
  createMacro(TARGET_MACROS[2], 'B', 'TB', 80, 80, 80)
  createMacro(WINGS_MACRO, 'WINGS', 'W', 20, 60, 90)
  createMacro(LOAD_MACRO, 'LOAD', 'L', 100, 50, 0)
  createMacro(GO_MACRO, 'GO', 'GO', 100, 15, 15)
  createMacro(FADE_MACRO, 'CUT FADE', 'F', 20, 70, 30)
  createMacro(SWAPAB_MACRO, 'SWAP A/B', 'AB', 45, 45, 45)
  for k = 1, NLOOK do createMacro(XM.LOOK[k], 'LOOK ' .. k, 'K' .. k, 75, 45, 100) end
  createMacro(XM.STORE, 'STORE LOOK', 'ST', 100, 15, 15)
  createMacro(XM.HARM, 'HARMONIE', 'H', 100, 60, 85)
end

local createFXMacros   -- défini plus bas (layout FX)
-- nom attendu de chaque macro de ColorPick (sans rien créer)
local function macroNames()
  COLLECT = {}
  createMacros(); createFXMacros()
  local t = COLLECT
  COLLECT = nil
  return t
end
-- macros étrangères dans les plages de ColorPick (fx = aussi celles du layout FX)
local function foreignMacros(out, main, fx)
  if not SAFE then return end
  local names = macroNames()
  -- à nous : nom "CP ..." (ou, macros d'une version précédente, le nom attendu sans préfixe)
  local mine = function(l, id) return starts(l, "CP ") or starts(l, names[id]) end
  if main then
    foreign(out, 'Macro 1.', MBASE + 1, MLAST, mine)
    foreign(out, 'Macro 1.', XM.FIRST, XM.LAST, mine)
  end
  if fx then foreign(out, 'Macro 1.', MBASE + 61, FX_MLAST, mine) end
end
local function recreateMacros()
  cmd('Delete Macro 1.' .. (MBASE + 1) .. ' Thru 1.' .. MLAST .. ' /nc')
  cmd('Delete Macro 1.' .. XM.FIRST .. ' Thru 1.' .. XM.LAST .. ' /nc')
  createMacros()
  -- layout FX installé : ses macros sont refaites aussi
  if gma.show.getobj.handle('Macro 1.' .. (MBASE + 61)) then
    cmd('Delete Macro 1.' .. (MBASE + 61) .. ' Thru 1.' .. FX_MLAST .. ' /nc')
    createFXMacros()
  end
end

local function layoutButton(x, y, macro, name, imageId, w, h)
  if not imageId and USE_IMAGES and SLOT[macro] then imageId = SLOT[macro][2] end
  local img = '<image />'
  local ftype = 'Pool icon'
  if imageId then
    img = '<image name="CP"><No>8</No><No>' .. imageId .. '</No></image>'
    ftype = 'Simple'
  end
  return '<LayoutCObject font_size="Small" center_x="' .. x .. '" center_y="' .. y .. '" size_h="' .. (h or 1) .. '" size_w="' .. (w or 1) .. '" background_color="3c3c3c" border_color="5a5a5a" icon="None" show_id="0" show_name="' .. (imageId and '0' or '1') .. '" show_type="0" function_type="' .. ftype .. '" select_group="1" image_size="Fit">'
    .. img .. '<CObject name="' .. xmlEsc(name) .. '"><No>13</No><No>1</No><No>' .. macro .. '</No></CObject></LayoutCObject>'
end

local function layoutText(x, y, text, w, h)
  return '<LayoutElement text_align_flags="18" center_x="' .. x .. '" center_y="' .. y .. '" size_h="' .. (h or 1) .. '" size_w="' .. (w or 3) .. '" background_color="00000000" border_color="00000000" icon="None" text="' .. xmlEsc(text) .. '" show_id="1" show_name="1" show_type="1" show_dimmer_bar="Off" show_dimmer_value="Off" select_group="1"><image /></LayoutElement>'
end

-- Cadre commun aux layouts 20 et 21 : un élément invisible dans le coin bas-droit
-- (là où se trouve GO / HARMO sur le layout 20). Les deux layouts ont ainsi la même
-- étendue : avec "Zoom to Fit" dans deux vues de même taille, ils ont la même échelle
-- et leurs colonnes de couleurs tombent l'une sous l'autre.
local FRAME_X, FRAME_Y = NC + 3, 4.5
local function layoutFrame(t)
  t[#t + 1] = '<LayoutElement text_align_flags="18" center_x="' .. FRAME_X .. '" center_y="' .. FRAME_Y
    .. '" size_h="1" size_w="1" background_color="00000000" border_color="00000000" icon="None" text="" show_id="0" show_name="0" show_type="0" show_dimmer_bar="Off" show_dimmer_value="Off" select_group="1"><image /></LayoutElement>'
end

-- écrit le XML du layout (boutons o, textes t) et l'importe à la place de l'ancien
local function importLayout(id, name, o, t)
  local xml = XML_HEAD .. '<Group index="0" name="' .. name .. '"><LayoutData index="0" marker_visible="true" background_color="000000" visible_grid_h="0" visible_grid_w="0" snap_grid_h="0.5" snap_grid_w="0.5" default_gauge="Filled &amp; Symbol" subfixture_view_mode="DMX Layer"><CObjects>'
    .. concat(o) .. '</CObjects><Texts>' .. concat(t) .. '</Texts></LayoutData></Group></MA>'
  local path = writeFile('importexport', 'cp_tmp_layout.xml', xml)
  if not path then
    gma.gui.msgbox('ColorPick', "Impossible d'écrire le fichier du layout dans importexport.")
    return false
  end
  -- l'ancien layout n'est supprimé qu'une fois le nouveau prêt
  local out = {}
  foreign(out, 'Layout ', id, id, mineLayout(name))
  if refuse(out, 'Layout ' .. id) then os.remove(path); return false end
  if gma.show.getobj.handle('Layout ' .. id) then cmd('Delete Layout ' .. id .. ' /nc') end
  mainDrive()
  cmd('Import "cp_tmp_layout.xml" Layout ' .. id)
  gma.sleep(0.05)
  os.remove(path)
  cmd('Label Layout ' .. id .. ' "' .. name .. '"')
  return true
end

local function createLayout()
  local dy = 0
  local o, t = {}, {}
  -- ligne 1 : groupes
  t[#t + 1] = layoutText(-2, 0, 'GROUPES')
  for i, g in ipairs(GROUPS) do
    o[#o + 1] = layoutButton(i - 1, 0, g.macro, g.name)
    -- nom au-dessus du bouton (option)
    if GROUP_LABELS then t[#t + 1] = layoutText(i - 1, -0.75, g.name, 1, 0.5) end
  end
  o[#o + 1] = layoutButton(NG + 0.5, 0, ALL_MACRO, 'ALL')
  o[#o + 1] = layoutButton(NG + 1.5, 0, NONE_MACRO, 'NONE')
  -- ligne 2 : mode, A/B, delay
  local y = 1.5 + dy
  t[#t + 1] = layoutText(-2, y, 'MODE')
  for k, m in ipairs(MODE_MACROS) do o[#o + 1] = layoutButton(k - 1, y, m, MODE_NAMES[k]) end
  o[#o + 1] = layoutButton(3.5, y, TARGET_MACROS[1], 'A')
  o[#o + 1] = layoutButton(4.5, y, TARGET_MACROS[2], 'B')
  o[#o + 1] = layoutButton(5.5, y, SWAPAB_MACRO, 'SWAP A/B')
  o[#o + 1] = layoutButton(6.5, y, WINGS_MACRO, 'WINGS')
  t[#t + 1] = layoutText(8, y, 'DELAY', 2)
  for k, m in ipairs(DELAY_MACROS) do o[#o + 1] = layoutButton(8.5 + k, y, m, DELAY_NAMES[k]) end
  o[#o + 1] = layoutButton(15, y, FADE_MACRO, 'CUT FADE')
  -- ligne 3 : couleurs + pastel
  y = 3 + dy
  t[#t + 1] = layoutText(-2, y, 'COULEUR')
  for n, c in ipairs(COLORS) do
    o[#o + 1] = layoutButton(n - 1, y, COLOR_MACROS[n], c[1], USE_IMAGES and (IMG.display + n - 1) or nil)
  end
  o[#o + 1] = layoutButton(NC + 0.5, y, PASTEL_MACRO, 'PASTEL')
  o[#o + 1] = layoutButton(NC + 2, y, LOAD_MACRO, 'LOAD')
  o[#o + 1] = layoutButton(NC + 3, y, GO_MACRO, 'GO')
  -- ligne 4 : looks (mémoires) + paire harmonieuse
  y = 4.5 + dy
  t[#t + 1] = layoutText(-2, y, 'LOOKS')
  for k = 1, NLOOK do o[#o + 1] = layoutButton(k - 1, y, XM.LOOK[k], 'LOOK ' .. k) end
  o[#o + 1] = layoutButton(NLOOK + 0.5, y, XM.STORE, 'STORE')
  o[#o + 1] = layoutButton(NLOOK + 2.5, y, XM.HARM, 'HARMO')
  layoutFrame(t)
  return importLayout(LAYOUT_ID, 'ColorPick', o, t)
end

-- vérifie qu'une plage d'objets est libre ; renvoie le premier occupé
local function firstUsed(kind, from, to)
  for id = from, to do
    if gma.show.getobj.handle(kind .. id) then return id end
  end
  return nil
end

local function install()
  local busy = firstUsed('Macro 1.', MBASE + 1, MLAST) or firstUsed('Macro 1.', XM.FIRST, XM.LAST)
  local busyImg = USE_IMAGES and firstUsed('Image ', IBASE + 1, IMG_LAST) or nil
  local busyLay = gma.show.getobj.handle('Layout ' .. LAYOUT_ID)
  if busy or busyImg or busyLay then
    gma.gui.msgbox('ColorPick',
      'Emplacements déjà occupés :\n'
      .. (busy and ('- Macro 1.' .. busy .. '\n') or '')
      .. (busyImg and ('- Image ' .. busyImg .. '\n') or '')
      .. (busyLay and ('- Layout ' .. LAYOUT_ID .. '\n') or '')
      .. '\nChange les numéros réservés (CONFIG, code NUM, ou ColorPick_config.txt), ou libère-les.')
    return
  end
  if not gma.gui.confirm('ColorPick - installation',
    'Créer :\n- Layout ' .. LAYOUT_ID .. '\n- Macros ' .. (MBASE + 1) .. ' à ' .. MLAST .. ' et ' .. XM.FIRST .. ' à ' .. XM.LAST
    .. (USE_IMAGES and ('\n- Images ' .. (IBASE + 1) .. ' à ' .. IMG_LAST) or '')) then return end
  CFG.toInternal(false)      -- console : pack de la clé USB copié sur le disque interne
  if USE_IMAGES then createImages() end
  createMacros()
  createLayout()
  resetDisplayCache()
  refresh()
  flushOut()
  gma.gui.msgbox('ColorPick', 'Installé : ouvre le Layout ' .. LAYOUT_ID .. '.\n\nPour réordonner les cues des séquences 20.101-20.110,\nlance ensuite SETUP (SetVar $PK_ACT = "SETUP" puis Plugin "ColorPick").')
end

-- ---------- layout FX COULEUR ----------
-- Presets lowFX / highFX : cherchés par nom en UN seul passage sur le pool,
-- une seule fois par session (relancer le plugin depuis le pool pour rechercher).
local fxScanned = false
local function fxPresets()
  local lo = FX_LOW_PRESET or tonumber(getv("PK_FXLO"))
  local hi = FX_HIGH_PRESET or tonumber(getv("PK_FXHI"))
  if (lo and hi) or fxScanned then return lo, hi end
  fxScanned = true
  local handle, label = gma.show.getobj.handle, gma.show.getobj.label
  for id = 1, 999 do
    local h = handle('Preset 4.' .. id)
    if h then
      local name = label(h)
      if not lo and name == "ColorPicker lowFX" then lo = id; setv("PK_FXLO", id)
      elseif not hi and name == "ColorPicker highFX" then hi = id; setv("PK_FXHI", id) end
      if lo and hi then break end
    end
  end
  return lo, hi
end

-- presets lowFX / highFX introuvables : le plugin les crée lui-même (4.130 / 4.131,
-- copies du preset blanc) si ces emplacements sont libres
local FX_LOW_NEW, FX_HIGH_NEW = FX_PRESET_BASE + 29, FX_PRESET_BASE + 30
local function createFxTargets()
  local lo, hi = fxPresets()
  local handle = gma.show.getobj.handle
  if not handle('Preset 4.' .. FX_PRESET_BASE) then return lo, hi end
  local function make(id, name, var)
    if handle('Preset 4.' .. id) then return nil end
    cmd('Copy Preset 4.' .. FX_PRESET_BASE .. ' At Preset 4.' .. id .. ' /nc')
    cmd('Label Preset 4.' .. id .. ' "' .. name .. '"')
    setv(var, id)
    return id
  end
  lo = lo or make(FX_LOW_NEW, "ColorPicker lowFX", "PK_FXLO")
  hi = hi or make(FX_HIGH_NEW, "ColorPicker highFX", "PK_FXHI")
  return lo, hi
end

-- couleur n -> preset lowFX (row 1), highFX (row 2) ou bump (row 3)
local function fxSet(row, n)
  local dst = FX_BUMP_PRESET
  if row ~= 3 then
    local lo, hi = fxPresets()
    if not (lo and hi) then lo, hi = createFxTargets() end
    dst = (row == 1) and lo or hi
    if not dst then
      gma.gui.msgbox('ColorPick', 'Presets "ColorPicker lowFX" / "highFX" introuvables, et impossible de les créer\n(lance FXINSTALL, ou libère les presets 4.' .. FX_LOW_NEW .. ' / 4.' .. FX_HIGH_NEW .. ').\nOu règle preset_lowfx / preset_highfx dans ColorPick_config.txt (ou CONFIG, code NUM).')
      return
    end
  end
  local src = FX_PRESET_BASE + n - 1 + (getv("PK_FXP") == "1" and NC or 0)
  fire('Copy Preset 4.' .. src .. ' At Preset 4.' .. dst .. ' /o /nc')
  setv("PK_FX" .. row, n)
end

-- presets couleur retouchés au programmer (layout RÉGLAGES, SAVE PRESET) : liste dans
-- la variable du show $PK_PMOD (",103,117,") ; FXINSTALL / REFRESH ne les écrasent plus
CFG.PM = {}
function CFG.PM.list()
  local t = {}
  for id in tostring(gma.show.getvar('PK_PMOD') or ""):gmatch("%d+") do t[tonumber(id)] = true end
  return t
end
function CFG.PM.set(id, on)
  local t = CFG.PM.list()
  t[id] = on or nil
  local ids = {}
  for k in pairs(t) do ids[#ids + 1] = k end
  table.sort(ids)
  gma.show.setvar('PK_PMOD', #ids > 0 and ("," .. table.concat(ids, ",") .. ",") or "")
end
function CFG.PM.id(n, p) return FX_PRESET_BASE + n - 1 + (p and NC or 0) end
-- crée les presets couleur (tous les groupes) en Blind : 14 saturés + 14 pastel
-- only = { [id] = true } : seulement ceux-là, même retouchés (RESTORE)
local function createFXPresets(only)
  local kept, mod = {}, CFG.PM.list()
  for _, p in ipairs({ false, true }) do
    for n, c in ipairs(COLORS) do
      local id = FX_PRESET_BASE + n - 1 + (p and NC or 0)
      if (only and not only[id]) or (not only and mod[id] and gma.show.getobj.handle('Preset 4.' .. id)) then
        if not only then kept[#kept + 1] = '4.' .. id end
      else
      openBlind()
      GEL.ensure()
      cmd("ClearAll")
      for _, g in ipairs(GROUPS) do
        cmd("Group " .. g.grp)
        setColor(g, n, p and not g.wheel)   -- MAC : pas de pastel sur la roue
      end
      cmd("Store Preset 4." .. id .. " /o /nc")
      cmd('Label Preset 4.' .. id .. ' "CP ' .. c[1] .. (p and ' pastel' or '') .. '"')
      cmd("ClearAll")
      closeBlind()
      end
    end
  end
  if #kept > 0 then
    gma.feedback("ColorPick : presets retouchés à la main gardés (" .. table.concat(kept, ", ") .. ") ; RESTORE sur le layout RÉGLAGES pour les refaire")
  end
  -- preset de couleur des bumps / strobes : créé en blanc s'il n'existe pas
  if not gma.show.getobj.handle('Preset 4.' .. FX_BUMP_PRESET) then
    cmd('Copy Preset 4.' .. FX_PRESET_BASE .. ' At Preset 4.' .. FX_BUMP_PRESET .. ' /nc')
    cmd('Label Preset 4.' .. FX_BUMP_PRESET .. ' "ColorPicker bump"')
  end
end

CFG.PM.rebuild = function(only) createFXPresets(only) end
createFXMacros = function()
  for n, c in ipairs(COLORS) do
    createMacro(FX1_MACROS[n], 'FX1 ' .. c[1], 'X' .. n)
    createMacro(FX2_MACROS[n], 'FX2 ' .. c[1], 'Y' .. n)
    createMacro(FX3_MACROS[n], 'BUMP ' .. c[1], 'Z' .. n)
  end
  createMacro(FX_SWAP_MACRO, 'SWAP', 'S')
  createMacro(FX_PAST_MACRO, 'PASTEL FX', 'Q')
end

local function createFXLayout()
  local o, t = {}, {}
  t[#t + 1] = layoutText(-2, 0, 'COULEUR 1')
  t[#t + 1] = layoutText(-2, 1.5, 'COULEUR 2')
  t[#t + 1] = layoutText(-2, 3.25, 'BUMP / STRB')
  for n, c in ipairs(COLORS) do
    o[#o + 1] = layoutButton(n - 1, 0, FX1_MACROS[n], c[1], USE_IMAGES and (FX_DISP1 + n - 1) or nil)
    o[#o + 1] = layoutButton(n - 1, 1.5, FX2_MACROS[n], c[1], USE_IMAGES and (FX_DISP2 + n - 1) or nil)
    o[#o + 1] = layoutButton(n - 1, 3.25, FX3_MACROS[n], c[1], USE_IMAGES and (FX_DISP3 + n - 1) or nil)
  end
  o[#o + 1] = layoutButton(NC + 0.5, 0, FX_SWAP_MACRO, 'SWAP')
  o[#o + 1] = layoutButton(NC + 0.5, 1.5, FX_PAST_MACRO, 'PASTEL')
  layoutFrame(t)
  return importLayout(FX_LAYOUT_ID, 'ColorPick FX', o, t)
end

-- les images affichées du layout FX doivent exister avant l'import du layout
-- (supprimer une image vide les boutons du layout qui l'utilisent)
local function fxDisplayImages()
  if not USE_IMAGES then return end
  local list = {}
  for n = 1, NC do
    local src = 'Copy Image ' .. (IMG.satEmpty + n - 1) .. ' At Image '
    list[#list + 1] = src .. (FX_DISP1 + n - 1) .. ' /m'
    list[#list + 1] = src .. (FX_DISP2 + n - 1) .. ' /m'
    list[#list + 1] = src .. (FX_DISP3 + n - 1) .. ' /m'
  end
  sendList(list)
end

local function fxInstall()
  fxScanned = false
  local lo, hi = fxPresets()
  -- rien d'étranger dans les presets, les macros et le layout FX
  local out = {}
  foreign(out, 'Preset 4.', FX_PRESET_BASE, FX_PRESET_BASE + 2 * NC - 1, function(l) return starts(l, "CP ") end)
  foreign(out, 'Preset 4.', FX_BUMP_PRESET, FX_BUMP_PRESET, function(l) return starts(l, "ColorPicker bump") end)
  foreignMacros(out, false, true)
  foreign(out, 'Layout ', FX_LAYOUT_ID, FX_LAYOUT_ID, mineLayout('ColorPick FX'))
  if USE_IMAGES then foreign(out, 'Image ', FX_DISP1, FX_DISP3 + NC - 1, mineImage) end
  if refuse(out, 'FXINSTALL') then return end
  local msg = 'Créer le layout FX ' .. FX_LAYOUT_ID .. ', les macros ' .. (MBASE + 61) .. '-' .. FX_MLAST
    .. ' et les presets 4.' .. FX_PRESET_BASE .. '-4.' .. FX_BUMP_PRESET .. ' ?'
    .. '\n\nPresets de l\'effet : lowFX = ' .. (lo and ('4.' .. lo) or ('sera créé en 4.' .. FX_LOW_NEW))
    .. ', highFX = ' .. (hi and ('4.' .. hi) or ('sera créé en 4.' .. FX_HIGH_NEW))
  if not gma.gui.confirm('ColorPick FX', msg) then return end
  createFXPresets()
  createFxTargets()
  fxDisplayImages()
  cmd('Delete Macro 1.' .. (MBASE + 61) .. ' Thru 1.' .. FX_MLAST .. ' /nc')
  createFXMacros()
  createFXLayout()
  resetDisplayCache()
end

-- ---------- FX PAR GROUPE : layout "ColorPick FX GROUPES" ----------
-- Une rangée par ligne de la section [fx] : deux effets du pool (couleur, dimmer),
-- chacun dans sa séquence (cue 1 = l'effet, créée par FXGINSTALL ou donnée dans le
-- fichier), lancée par Go / Off Sequence ... Fade (fondu à l'allumage et à l'extinction).
-- Les réglages (forme, blocks, wings) se font sur les effets du pool, rangée par
-- rangée : Assign Form / Assign /blocks / Assign /wings, comme les séquences 105-111.
-- Rien n'est supprimé hors de ce que FXGINSTALL a lui-même créé.
-- boutons d'une rangée, dans l'ordre (texte, couleur) ; 14e = TOUT OFF
FXG.KINDS = {
  { "COLOR", { 100, 30, 60 } }, { "DIM", { 100, 85, 30 } },
  { "SIN", { 30, 75, 100 } }, { "PHASE 1", { 30, 75, 100 } }, { "BUMP", { 30, 75, 100 } },
  { "FLYOUT 1", { 30, 75, 100 } }, { "FLYOUT 2", { 30, 75, 100 } },
  { "WINGS 0", { 75, 45, 100 } }, { "WINGS 2", { 75, 45, 100 } },
  { "RST", { 45, 45, 45 } }, { "TOUT OFF", { 100, 15, 15 } },
}
for v = 0, 8 do FXG.KINDS[12 + v] = { "BLOCK " .. v, { 30, 85, 40 } } end   -- 12 à 20
FXG.FORMS  = { "8", "13", "17", "21.1", "21.2" }   -- Sin, Phase 1, Bump, Flyout 21.1, Flyout 21.2
FXG.BLOCKS = { 0, 2, 3 }                           -- par défaut ; option blocks=0/2/4/8 par rangée
FXG.WINGS  = { 0, 2 }
-- boutons d'une rangée : 1 COLOR, 2 DIM, 3-7 formes, 8-11 blocks (jusqu'à 4), 12-13 wings, 14 RST
FXG.X = { 0, 1, 2.5, 3.5, 4.5, 5.5, 6.5, 8, 9, 10, 11, 12.5, 13.5, 15 }   -- colonnes du layout
function FXG.blk(r) return FXG.rows[r].blocks or FXG.BLOCKS end
-- modèle d'image (FXG.KINDS) du bouton k de la rangée r ; nil = pas de bouton
function FXG.kind(r, k)
  if k <= 7 then return k end
  if k <= 11 then
    local v = FXG.blk(r)[k - 7]
    return v and (12 + v) or nil
  end
  if k <= 13 then return k - 4 end
  return 10
end
function FXG.macro(r, k) return FXG.M + (r - 1) * FXG.NK + k - 1 end
function FXG.disp(r, k) return FXG.DISP + (r - 1) * FXG.NK + k - 1 end
function FXG.tpl(j, st) return FXG.I + (j - 1) * 2 + st end

-- état : $PK_X = "nom:couleur:dimmer:forme:blocks:wings:exec couleur:exec dimmer,..."
-- (rangées repérées par leur nom : l'ordre du fichier peut changer)
function FXG.load()
  if FXG.S then return end
  FXG.S = {}
  local s = gma.show.getvar("PK_X")
  if not s then return end
  for item in (tostring(s) .. ","):gmatch("([^,]*),") do
    local t = {}
    for x in (item .. ":"):gmatch("([^:]*):") do t[#t + 1] = x end
    if #t >= 8 and t[1] ~= "" then
      FXG.S[t[1]] = { c = tonumber(t[2]) or 0, d = tonumber(t[3]) or 0, f = tonumber(t[4]) or 1,
        b = tonumber(t[5]) or 1, w = tonumber(t[6]) or 1,
        ec = t[7] ~= "" and t[7] or nil, ed = t[8] ~= "" and t[8] or nil }
    end
  end
end
function FXG.st(r)
  FXG.load()
  local name = FXG.rows[r].name
  local s = FXG.S[name]
  if not s then s = { c = 0, d = 0, f = 1, b = 1, w = 1 }; FXG.S[name] = s end
  return s
end
function FXG.save()
  if not FXG.dirty or not FXG.S then return nil end
  FXG.dirty = false
  local t = {}
  for name, s in pairs(FXG.S) do
    t[#t + 1] = concat({ name, s.c, s.d, s.f, s.b, s.w, s.ec or "", s.ed or "" }, ":")
  end
  table.sort(t)
  return 'SetVar $PK_X="' .. concat(t, ",") .. '"'
end
-- séquence de l'effet w ("c" / "d") de la rangée r : celle du fichier, sinon celle créée
function FXG.exec(r, w)
  local row = FXG.rows[r]
  local sq = row["e" .. w] or tonumber(FXG.st(r)["e" .. w] or "")
  return sq
end
-- même commande sur les deux effets de la rangée
function FXG.each(r, f)
  local row = FXG.rows[r]
  for _, w in ipairs({ "c", "d" }) do if row[w] then fire(f(row[w])) end end
end
function FXG.form(r, k)
  FXG.each(r, function(e) return 'Assign Form ' .. FXG.FORMS[k] .. ' Effect ' .. e end)
  FXG.st(r).f = k; FXG.dirty = true
end
function FXG.blocks(r, k)
  local v = FXG.blk(r)[k]
  if not v then return end
  FXG.each(r, function(e) return 'Assign Effect ' .. e .. ' /blocks=' .. v end)
  FXG.st(r).b = k; FXG.dirty = true
end
function FXG.wings(r, k)
  FXG.each(r, function(e) return 'Assign /wings=' .. FXG.WINGS[k] .. ' Effect ' .. e end)
  FXG.st(r).w = k; FXG.dirty = true
end
function FXG.reset(r) FXG.blocks(r, 1); FXG.form(r, 1); FXG.wings(r, 1) end
-- marche / arrêt de l'effet w ; on = nil : inverse
function FXG.run(r, w, on)
  local row, s = FXG.rows[r], FXG.st(r)
  if not row[w] then return end
  local ex = FXG.exec(r, w)
  if not ex then
    gma.gui.msgbox('ColorPick FX', row.name .. ' : pas de séquence pour cet effet.\nLance FXGINSTALL (LUA "CP(\'FXGINSTALL\')").')
    return
  end
  if on == nil then on = s[w] ~= 1 end
  fire((on and 'Go Sequence ' or 'Off Sequence ') .. ex .. ' Fade ' .. FXG.FADE)
  s[w] = on and 1 or 0
  FXG.dirty = true
end

function FXG.refresh()
  if FXG.img == nil then FXG.img = gma.show.getobj.handle('Image ' .. FXG.I) ~= nil end
  if not FXG.img then return end
  for r = 1, math.min(#FXG.rows, FXG.MAX) do
    local row, s = FXG.rows[r], FXG.st(r)
    for k = 1, FXG.NK do
      local j = FXG.kind(r, k)
      if j then
        local st
        if k == 1 then st = row.c and s.c or 0
        elseif k == 2 then st = row.d and s.d or 0
        elseif k <= 7 then st = s.f == k - 2 and 1 or 0
        elseif k <= 11 then st = s.b == k - 7 and 1 or 0
        elseif k <= 13 then st = s.w == k - 11 and 1 or 0
        else st = 1 end
        show(FXG.tpl(j, st), FXG.disp(r, k))
      end
    end
  end
  show(FXG.tpl(11, 1), FXG.ILAST)
end

function FXG.macros()
  for r = 1, math.min(#FXG.rows, FXG.MAX) do
    local row = FXG.rows[r]
    for k = 1, FXG.NK do
      local j = FXG.kind(r, k)
      if j then createMacro(FXG.macro(r, k), 'FX ' .. row.name .. ' ' .. FXG.KINDS[j][1], 'E' .. (r * 100 + k)) end
    end
  end
  createMacro(FXG.MOFF, 'FX TOUT OFF', 'FXOFF', 100, 15, 15)
end

function FXG.layout(img)
  local o, t = {}, {}
  for _, h in ipairs({ { 0.5, "FX" }, { 4.5, "FORME" }, { 9.5, "BLOCKS" }, { 13, "WINGS" } }) do
    t[#t + 1] = layoutText(h[1], 0, h[2], 2, 0.6)
  end
  for r = 1, math.min(#FXG.rows, FXG.MAX) do
    local row = FXG.rows[r]
    t[#t + 1] = layoutText(-2, r, row.name)
    for k = 1, FXG.NK do
      local j = FXG.kind(r, k)
      if j then
        o[#o + 1] = layoutButton(FXG.X[k], r, FXG.macro(r, k), row.name .. ' ' .. FXG.KINDS[j][1], img and FXG.disp(r, k) or nil)
      end
    end
  end
  o[#o + 1] = layoutButton(15, 0, FXG.MOFF, 'TOUT OFF', img and FXG.ILAST or nil)
  return importLayout(FXG.LAYOUT, 'ColorPick FX GROUPES', o, t)
end

-- ---------- génération des images sur la console ----------
-- Action IMAGES : le plugin redessine lui-même toutes les images des boutons à partir
-- de GROUPS et COLORS (noms de groupes, couleurs), les écrit dans importexport
-- (cp_<n>.xml) puis les réimporte. Il lui faut le fichier de police cp_font.txt
-- (dans importexport, fourni avec le pack).
-- Dessin sur 64 x 64, réduit en 48 x 48 (BMP 16 couleurs), mêmes numéros que le pack.
-- (dans une fonction à part : Lua limite un fichier à 200 variables locales)
local generateImages = (function()
  local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min
  local char = string.char
  local N = 64 * 64

  -- textes des boutons d'état, dans l'ordre des images IBASE+201.. (3 par bouton)
  -- { genre, texte inactif, texte actif }
  local KIND = { group = { 100, 75, 0 }, mode = { 30, 75, 100 }, delay = { 30, 85, 40 },
    ab = { 100, 100, 100 }, pastel = { 100, 70, 90 }, util = { 45, 45, 45 },
    load = { 100, 50, 0 }, go = { 100, 15, 15 }, look = { 75, 45, 100 }, harm = { 100, 60, 85 } }
  local function buttons()
    local b = {}
    for _, g in ipairs(GROUPS) do b[#b + 1] = { "group", g.name, g.name } end
    while #b < 10 do b[#b + 1] = { "group", "", "" } end   -- 10 emplacements de groupe
    for _, t in ipairs({ "UNI", "DÉGRADÉ", "ODD EVEN" }) do b[#b + 1] = { "mode", t, t } end
    for _, t in ipairs({ "AUCUN", "G→D", "D→G", "C→EXT", "EXT→C" }) do b[#b + 1] = { "delay", t, t } end
    b[#b + 1] = { "ab", "A", "A" }; b[#b + 1] = { "ab", "B", "B" }
    b[#b + 1] = { "pastel", "PASTEL", "PASTEL" }
    b[#b + 1] = { "util", "ALL", "ALL" }; b[#b + 1] = { "util", "NONE", "NONE" }
    b[#b + 1] = { "mode", "WINGS 0", "WINGS 2" }
    b[#b + 1] = { "load", "DIRECT", "LOAD" }
    b[#b + 1] = { "go", "GO", "GO" }
    b[#b + 1] = { "util", "SWAP", "SWAP" }
    b[#b + 1] = { "pastel", "PASTEL", "PASTEL" }
    b[#b + 1] = { "delay", "CUT", "FADE" }
    return b
  end
  -- 2e bloc : IBASE+341.. (modèles) et IBASE+151.. (affichées) ; 4e valeur = affichée pleine
  local function buttons2()
    local b = {}
    for k = 1, NLOOK do b[k] = { "look", "L" .. k, "L" .. k } end
    b[#b + 1] = { "go", "STORE", "STORE" }
    b[#b + 1] = { "harm", "HARMO", "HARMO", true }
    return b
  end

  -- ----- police : masques alpha des lettres, dessinés à 30 px -----
  local FONT, FONT_R = nil, 30
  local function loadFont()
    if FONT then return true end
    local f = io.open(gma.show.getvar('PATH') .. '/importexport/cp_font.txt', 'r')
    if not f then return false end
    local t = {}
    for line in f:lines() do
      local cp, adv, x0, y0, w, h, hex = line:match("^(%d+) ([%d%.]+) (%-?%d+) (%-?%d+) (%d+) (%d+) ?(%x*)")
      if cp then
        local a = {}
        for i = 1, #hex do a[i] = tonumber(hex:sub(i, i), 16) / 15 end
        t[tonumber(cp)] = { adv = tonumber(adv), x0 = tonumber(x0), y0 = tonumber(y0),
          w = tonumber(w), h = tonumber(h), a = a }
      end
    end
    f:close()
    if not t[63] then return false end
    FONT = t
    return true
  end

  -- texte UTF-8 -> liste de lettres (glyphes)
  local function glyphs(s)
    local out, i, n = {}, 1, #s
    while i <= n do
      local c = s:byte(i)
      local cp, len
      if c < 0x80 then cp, len = c, 1
      elseif c < 0xE0 then cp, len = c & 0x1F, 2
      elseif c < 0xF0 then cp, len = c & 0x0F, 3
      else cp, len = c & 0x07, 4 end
      for k = 1, len - 1 do cp = (cp << 6) | ((s:byte(i + k) or 0x80) & 0x3F) end
      out[#out + 1] = FONT[cp] or FONT[63]
      i = i + len
    end
    return out
  end
  local function width(gl, size)
    local w = 0
    for i = 1, #gl do w = w + gl[i].adv end
    return w * size / FONT_R
  end

  local function blank()
    local a = {}
    for p = 1, N do a[p] = 0 end
    return a
  end

  -- dessine une ligne dans le masque A (coin haut gauche x, y ; taille en px)
  local function drawLine(A, gl, x, y, size)
    local k = size / FONT_R
    for i = 1, #gl do
      local g = gl[i]
      if g.w > 0 then
        local gx, gy = x + g.x0 * k, y + g.y0 * k
        local w, h, a = g.w, g.h, g.a
        for ty = max(floor(gy), 0), min(floor(gy + h * k), 63) do
          for tx = max(floor(gx), 0), min(floor(gx + w * k), 63) do
            local sum = 0
            for sy = 0, 3 do
              local v = floor((ty + (sy + 0.5) / 4 - gy) / k)
              if v >= 0 and v < h then
                local row = v * w + 1
                for sx = 0, 3 do
                  local u = floor((tx + (sx + 0.5) / 4 - gx) / k)
                  if u >= 0 and u < w then sum = sum + a[row + u] end
                end
              end
            end
            if sum > 0 then
              local p = ty * 64 + tx + 1
              A[p] = min(1, A[p] + sum / 16)
            end
          end
        end
      end
      x = x + g.adv * k
    end
  end

  -- plus grande taille (et découpe en 1 ou 2 lignes) qui tient dans le cercle de rayon rin
  local function fit(text, cy, rin, maxsize)
    local words = {}
    for w in text:gmatch("%S+") do words[#words + 1] = w end
    local cands = { { text } }
    for k = 1, #words - 1 do
      cands[#cands + 1] = { concat(words, " ", 1, k), concat(words, " ", k + 1, #words) }
    end
    local best, bestSize = nil, 0
    for _, lines in ipairs(cands) do
      local gls = {}
      for i, l in ipairs(lines) do gls[i] = glyphs(l) end
      for size = maxsize, 7, -1 do
        local lh, ok = size + 1, true
        local tot = #lines * lh
        for i = 1, #lines do
          local ytop = cy - tot / 2 + (i - 1) * lh
          local dy = max(math.abs(ytop - 32), math.abs(ytop + lh - 1 - 32))
          if dy >= rin or width(gls[i], size) / 2 > sqrt(rin * rin - dy * dy) then ok = false; break end
        end
        if ok then
          if size > bestSize then best, bestSize = gls, size end
          break
        end
      end
    end
    if not best then best, bestSize = { glyphs(text) }, 7 end
    return best, bestSize
  end

  -- masque du texte centré dans le rond (+ lettre "coin" A / B au-dessus), mis en cache
  local TEXTS = {}
  local function textMask(text, rin, maxsize, corner)
    local key = text .. "|" .. rin .. "|" .. maxsize .. "|" .. (corner or "")
    local A = TEXTS[key]
    if A then return A end
    A = blank()
    local cy = 32
    if corner then
      local gl = glyphs(corner)
      drawLine(A, gl, 32 - width(gl, 13) / 2, 7, 13)
      cy = 38
    end
    local lines, size = fit(text, cy, rin, maxsize)
    local lh = size + 1
    local y = cy - #lines * lh / 2
    for i = 1, #lines do
      drawLine(A, lines[i], 32 - width(lines[i], size) / 2, y - 0.5, size)
      y = y + lh
    end
    TEXTS[key] = A
    return A
  end

  -- contour du texte (épaisseur r px) : pour le nom blanc bordé de noir
  local OUTL = {}
  local function outline(A, r)
    local O = OUTL[A]
    if O then return O end
    O = blank()
    local n = floor(r + 1)
    for y = 0, 63 do
      for x = 0, 63 do
        local a = A[y * 64 + x + 1]
        if a > 0 then
          for dy = -n, n do
            local yy = y + dy
            if yy >= 0 and yy < 64 then
              for dx = -n, n do
                local xx = x + dx
                if xx >= 0 and xx < 64 then
                  local c = r + 0.5 - sqrt(dx * dx + dy * dy)
                  if c > 0 then
                    if c > 1 then c = 1 end
                    local q = yy * 64 + xx + 1
                    if a * c > O[q] then O[q] = a * c end
                  end
                end
              end
            end
          end
        end
      end
    end
    OUTL[A] = O
    return O
  end

  -- masques des ronds : disque de rayon R, ou anneau entre Ri et Ro (bords lissés)
  local SHAPES = {}
  local function ring(Ro, Ri)
    local key = Ro .. "|" .. (Ri or 0)
    local A = SHAPES[key]
    if A then return A end
    A = {}
    for y = 0, 63 do
      for x = 0, 63 do
        local dx, dy = x + 0.5 - 32, y + 0.5 - 32
        local d = sqrt(dx * dx + dy * dy)
        local c = max(0, min(1, Ro + 0.5 - d))
        if Ri then c = c - max(0, min(1, Ri + 0.5 - d)) end
        A[y * 64 + x + 1] = max(0, c)
      end
    end
    SHAPES[key] = A
    return A
  end

  -- ----- couleurs -----
  local function rgb(c) return { floor(c[1] * 2.55 + 0.5), floor(c[2] * 2.55 + 0.5), floor(c[3] * 2.55 + 0.5) } end
  local function pastelOf(c) return { c[1] + (100 - c[1]) * 0.5, c[2] + (100 - c[2]) * 0.5, c[3] + (100 - c[3]) * 0.5 } end
  local function inkOf(c)
    if 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3] > 140 then return { 0, 0, 0 } end
    return { 255, 255, 255 }
  end
  local function mixc(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
  end
  local BLACK, WHITE = { 0, 0, 0 }, { 255, 255, 255 }

  -- palette de 16 couleurs + recherche de la plus proche (avec mémoire)
  local function palette(list)
    local pal = { memo = {} }
    for i = 1, 16 do
      local c = list[i] or BLACK
      pal[i] = { floor(c[1] + 0.5), floor(c[2] + 0.5), floor(c[3] + 0.5) }
    end
    return pal
  end
  local function nearest(pal, r, g, b)
    local key = (r // 4 << 12) | (g // 4 << 6) | b // 4   -- (// : sans appel de fonction)
    local i = pal.memo[key]
    if i then return i end
    local best = 1e9
    for k = 1, 16 do
      local c = pal[k]
      local dr, dg, db = c[1] - r, c[2] - g, c[3] - b
      local d = dr * dr * 3 + dg * dg * 6 + db * db
      if d < best then best, i = d, k - 1 end
    end
    pal.memo[key] = i
    return i
  end

  -- ----- composition : fond (couleur par colonne x) dans le masque M, puis calques -----
  -- layers : { { masque, couleur }, ... } du dessous vers le dessus. Renvoie les index de palette.
  local IDX = {}
  local function compose(pal, fill, M, layers)
    local fillIdx = {}
    for x = 1, 64 do local c = fill[x]; fillIdx[x] = nearest(pal, c[1], c[2], c[3]) end
    local black = nearest(pal, 0, 0, 0)
    local nl = #layers
    -- (optimisé : masques des calques sortis des tables une fois pour toutes)
    local LM = {}
    for l = 1, nl do LM[l] = layers[l][1] end
    local L1, L2, L3 = LM[1], LM[2], LM[3]
    for y = 0, 63 do
      local base = y * 64
      for x = 1, 64 do
        local p = base + x
        local m = M[p]
        local plain
        if nl == 0 then plain = true
        elseif nl == 1 then plain = L1[p] <= 0
        elseif nl == 2 then plain = L1[p] <= 0 and L2[p] <= 0
        elseif nl == 3 then plain = L1[p] <= 0 and L2[p] <= 0 and L3[p] <= 0
        else
          plain = true
          for l = 1, nl do if LM[l][p] > 0 then plain = false; break end end
        end
        if plain and m == 0 then IDX[p] = black
        elseif plain and m == 1 then IDX[p] = fillIdx[x]
        else
          local c = fill[x]
          local r, g, b = c[1] * m, c[2] * m, c[3] * m
          for l = 1, nl do
            local a = layers[l][1][p]
            if a > 0 then
              local lc = layers[l][2]
              r, g, b = r + (lc[1] - r) * a, g + (lc[2] - g) * a, b + (lc[3] - b) * a
            end
          end
          IDX[p] = nearest(pal, r, g, b)
        end
      end
    end
    return IDX
  end

  -- ----- fichier : BMP 4 bits -> base64 -> XML d'image grandMA2 -----
  local B64 = {}
  do
    local abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
    for i = 1, 64 do B64[i - 1] = abc:sub(i, i) end
  end
  local function b64(s)
    local out, n, len = {}, 0, #s
    for i = 1, len - 2, 3 do
      local a, b, c = s:byte(i, i + 2)
      local v = (a << 16) | (b << 8) | c
      n = n + 1
      out[n] = B64[v >> 18] .. B64[(v >> 12) & 63] .. B64[(v >> 6) & 63] .. B64[v & 63]
    end
    local rem = len % 3
    if rem == 1 then
      local v = s:byte(len) << 16
      n = n + 1; out[n] = B64[v >> 18] .. B64[(v >> 12) & 63] .. '=='
    elseif rem == 2 then
      local a, b = s:byte(len - 1, len)
      local v = (a << 16) | (b << 8)
      n = n + 1; out[n] = B64[v >> 18] .. B64[(v >> 12) & 63] .. B64[(v >> 6) & 63] .. '='
    end
    return concat(out)
  end
  local function le32(v) return char(v & 255, (v >> 8) & 255, (v >> 16) & 255, (v >> 24) & 255) end
  -- sortie 48 x 48 : 24 octets par ligne
  local BMP_HEAD = "BM" .. le32(14 + 40 + 64 + 1152) .. le32(0) .. le32(14 + 40 + 64)
    .. le32(40) .. le32(48) .. le32(48) .. char(1, 0, 4, 0) .. le32(0) .. le32(1152)
    .. le32(2835) .. le32(2835) .. le32(16) .. le32(0)
  local XML_IMG = XML_HEAD:gsub('<Info [^>]*/>', '<Info datetime="2026-11-11T00:00:00" showfile="ColorPick" />')
  local DIR
  -- réduction 64 -> 48 par moyenne de surface : 3 pixels de sortie pour 4 d'entrée
  -- (poids 3/4 + 1/4, 1/2 + 1/2, 1/4 + 3/4 sur chaque axe)
  local TAP = {}
  for o = 0, 47 do
    local q, r = o // 3 * 4, o % 3
    TAP[o] = ({ { q, 0.75, q + 1, 0.25 }, { q + 1, 0.5, q + 2, 0.5 }, { q + 2, 0.25, q + 3, 0.75 } })[r + 1]
  end
  local SMALL = {}
  -- (optimisé : taps à plat ; si les 4 pixels sources ont la même couleur — la plupart
  --  des cas, aplats — la couleur est reprise telle quelle, sans moyenne ni recherche)
  local TA, TWA, TB, TWB = {}, {}, {}, {}
  for o = 0, 47 do local t = TAP[o]; TA[o], TWA[o], TB[o], TWB[o] = t[1], t[2], t[3], t[4] end
  local PR, PG, PB = {}, {}, {}
  local function shrink(pal, idx)
    for k = 1, 16 do local c = pal[k]; PR[k - 1], PG[k - 1], PB[k - 1] = c[1], c[2], c[3] end
    local o = 0
    for y = 0, 47 do
      local ya, yb, wya, wyb = TA[y] * 64 + 1, TB[y] * 64 + 1, TWA[y], TWB[y]
      for x = 0, 47 do
        local xa, xb = TA[x], TB[x]
        local i1, i2, i3, i4 = idx[ya + xa], idx[ya + xb], idx[yb + xa], idx[yb + xb]
        o = o + 1
        if i1 == i2 and i1 == i3 and i1 == i4 then
          SMALL[o] = i1
        else
          local wxa, wxb = TWA[x], TWB[x]
          local w1, w2, w3, w4 = wya * wxa, wya * wxb, wyb * wxa, wyb * wxb
          SMALL[o] = nearest(pal,
            PR[i1] * w1 + PR[i2] * w2 + PR[i3] * w3 + PR[i4] * w4,
            PG[i1] * w1 + PG[i2] * w2 + PG[i3] * w3 + PG[i4] * w4,
            PB[i1] * w1 + PB[i2] * w2 + PB[i3] * w3 + PB[i4] * w4)
        end
      end
    end
    return SMALL
  end
  local function save(id, name, pal, idx)
    idx = shrink(pal, idx)
    local parts = { BMP_HEAD }
    for i = 1, 16 do local c = pal[i]; parts[#parts + 1] = char(c[3], c[2], c[1], 0) end
    local row = {}
    for y = 47, 0, -1 do
      local base = y * 48
      for k = 1, 24 do row[k] = char((idx[base + 2 * k - 1] << 4) | idx[base + 2 * k]) end
      parts[#parts + 1] = concat(row)
    end
    local f = io.open(DIR .. 'cp_' .. id .. '.xml', 'w')
    if not f then error("écriture impossible : " .. DIR .. 'cp_' .. id .. '.xml') end
    f:write(XML_IMG, '<UserImage index="0" name="', xmlEsc(name),
      '" hasTransparency="false" width="48" height="48"><Image>', b64(concat(parts)), '</Image></UserImage></MA>')
    f:close()
  end

  -- ----- les trois sortes de boutons -----
  local function solid(c)
    local f = {}
    for x = 1, 64 do f[x] = c end
    return f
  end
  local PALS = {}
  -- rond d'une couleur : mode 0 = cercle + texte blanc, 1 = disque plein, 2 = disque + anneau (focus)
  local function round(id, name, text, mode, col, corner)
    local c = rgb(col)
    local key = mode .. "|" .. c[1] .. "|" .. c[2] .. "|" .. c[3]
    if mode == 0 then
      local pal = PALS[key]
      if not pal then
        pal = palette({ BLACK, mixc(BLACK, c, 0.25), mixc(BLACK, c, 0.5), mixc(BLACK, c, 0.75), c,
          mixc(BLACK, WHITE, 0.2), mixc(BLACK, WHITE, 0.4), mixc(BLACK, WHITE, 0.6), mixc(BLACK, WHITE, 0.8), WHITE })
        PALS[key] = pal
      end
      save(id, name, pal, compose(pal, solid(c), ring(30, 27.5), { { textMask(text, 25, 15, nil), WHITE } }))
    else
      local ink = inkOf(c)
      local pal = PALS[key]
      if not pal then
        pal = palette({ BLACK, mixc(BLACK, c, 0.2), mixc(BLACK, c, 0.4), mixc(BLACK, c, 0.6), mixc(BLACK, c, 0.8), c,
          mixc(c, ink, 0.2), mixc(c, ink, 0.4), mixc(c, ink, 0.6), mixc(c, ink, 0.8), ink, WHITE })
        PALS[key] = pal
      end
      local layers = {}
      if mode == 2 then layers[1] = { ring(27, 25), ink } end
      local rin = (mode == 2) and 22.5 or 25
      layers[#layers + 1] = { textMask(text, rin, corner and 12 or 15, corner), ink }
      save(id, name, pal, compose(pal, solid(c), ring(30), layers))
    end
  end
  -- rond à deux couleurs avec le nom : kind "grad" (fondu A > B) ou "odd" (rayures) ; st 0 / 1 / 2
  local function pair(id, name, text, ca, cb, kind, st)
    local fill, list = {}, { BLACK, WHITE, mixc(BLACK, WHITE, 0.33), mixc(BLACK, WHITE, 0.66) }
    if kind == "grad" then
      local steps = {}
      for k = 0, 8 do steps[k] = mixc(ca, cb, (k + 0.5) / 9); list[#list + 1] = steps[k] end
      for _, k in ipairs({ 1, 4, 7 }) do list[#list + 1] = mixc(BLACK, steps[k], 0.5) end
      for x = 1, 64 do fill[x] = steps[max(0, min(8, floor((x - 0.5 - 2) / 60 * 9)))] end
    else
      for _, t in ipairs({ 1, 0.66, 0.33 }) do
        list[#list + 1] = mixc(BLACK, ca, t); list[#list + 1] = mixc(BLACK, cb, t)
      end
      for x = 1, 64 do fill[x] = (floor((x - 0.5 - 2) / 10) % 2 == 0) and ca or cb end
    end
    local pal = palette(list)
    local T = textMask(text, 21.5, 14, nil)
    local layers = {}
    if st == 2 then
      layers[1] = { ring(27, 22), BLACK }
      layers[2] = { ring(25.5, 23.5), WHITE }
    end
    layers[#layers + 1] = { outline(T, 1.7), BLACK }
    layers[#layers + 1] = { T, WHITE }
    save(id, name, pal, compose(pal, fill, st == 0 and ring(30, 23) or ring(30), layers))
  end

  -- ----- FX par groupe : modèles off / on des boutons (28 images) -----
  FXG.draw = function()
    if not loadFont() then
      return nil, "Fichier de police introuvable : importexport/cp_font.txt (fourni avec le pack)."
    end
    mainDrive()       -- écrire sur le disque d'où les images seront importées
    DIR = gma.show.getvar('PATH') .. '/importexport/'
    TEXTS, OUTL, PALS = {}, {}, {}
    local ok, err = pcall(function()
      for j, kd in ipairs(FXG.KINDS) do
        round(FXG.tpl(j, 0), "CP FXG " .. kd[1] .. " off", kd[1], 0, kd[2])
        round(FXG.tpl(j, 1), "CP FXG " .. kd[1] .. " on", kd[1], 1, kd[2])
      end
    end)
    TEXTS, OUTL, PALS = {}, {}, {}
    if not ok then return nil, tostring(err) end
    return #FXG.KINDS * 2
  end

  -- ----- tout générer : renvoie le nombre d'images -----
  return function()
    if not loadFont() then
      return nil, "Fichier de police introuvable : importexport/cp_font.txt (fourni avec le pack)."
    end
    mainDrive()       -- écrire sur le disque d'où les images seront importées
    DIR = gma.show.getvar('PATH') .. '/importexport/'
    TEXTS, OUTL, PALS = {}, {}, {}
    local count, total = 0, 7 * NC + 4 * (30 + NLOOK + 2) + NG * NC * 3 + (PAIR.last - IBASE - 1000)
    local bar = gma.gui.progress.start("ColorPick : images")
    gma.gui.progress.setrange(bar, 0, total)
    local pl = plogStart("IMAGES dessin", total)
    local function tick()
      count = count + 1
      if count % 50 == 0 then gma.gui.progress.set(bar, count); plog(pl, count); gma.sleep(0.001) end
    end
    local STN = { [0] = "off", "on", "focus" }

    local ok, err = pcall(function()
      -- couleurs : vide / A / B, saturé et pastel, + image affichée
      for n, c in ipairs(COLORS) do
        local nm, col = c[1], { c[2], c[3], c[4] }
        local p = pastelOf(col)
        round(IMG.satEmpty + n - 1, "CP " .. nm .. " vide", nm, 0, col); tick()
        round(IMG.satFull + n - 1, "CP " .. nm .. " A", nm, 1, col, "A"); tick()
        round(IMG.satB + n - 1, "CP " .. nm .. " B", nm, 1, col, "B"); tick()
        round(IMG.pasEmpty + n - 1, "CP " .. nm .. " pastel vide", nm, 0, p); tick()
        round(IMG.pasFull + n - 1, "CP " .. nm .. " pastel A", nm, 1, p, "A"); tick()
        round(IMG.pasB + n - 1, "CP " .. nm .. " pastel B", nm, 1, p, "B"); tick()
        round(IMG.display + n - 1, "CP bouton " .. nm, nm, 0, col); tick()
      end
      -- boutons d'état : off / on / focus + image affichée
      for j, b in ipairs(buttons()) do
        local col, off, on = KIND[b[1]], b[2], b[3]
        local id = STATE_TPL + (j - 1) * 3
        round(id, "CP " .. on .. " off", off, 0, col); tick()
        round(id + 1, "CP " .. on .. " on", on, 1, col); tick()
        round(id + 2, "CP " .. on .. " focus", on, 2, col); tick()
        if b[1] == "util" then round(STATE_DISP + j - 1, "CP etat " .. on, on, 1, col)
        else round(STATE_DISP + j - 1, "CP etat " .. on, off, 0, col) end
        tick()
      end
      -- SWAP A/B (layout principal) : modèles IBASE+288.., affichée IBASE+150
      for st = 0, 2 do round(IBASE + 288 + st, "CP SWAP A/B " .. STN[st], "SWAP A/B", st, KIND.util); tick() end
      round(IBASE + 150, "CP etat SWAP A/B", "SWAP A/B", 1, KIND.util); tick()
      for j, b in ipairs(buttons2()) do
        local col, off, on = KIND[b[1]], b[2], b[3]
        local id = IBASE + 341 + (j - 1) * 3
        round(id, "CP " .. on .. " off", off, 0, col); tick()
        round(id + 1, "CP " .. on .. " on", on, 1, col); tick()
        round(id + 2, "CP " .. on .. " focus", on, 2, col); tick()
        round(IBASE + 150 + j, "CP etat " .. on, b[4] and on or off, b[4] and 1 or 0, col); tick()
      end
      -- groupes : une couleur
      local RGB = {}
      for i, g in ipairs(GROUPS) do
        for n, c in ipairs(COLORS) do
          local col = { c[2], c[3], c[4] }
          RGB[n] = rgb(col)
          local id = GRPCOL + (i - 1) * 42 + (n - 1) * 3
          for st = 0, 2 do
            round(id + st, "CP " .. g.name .. " " .. c[1] .. " " .. STN[st], g.name, st, col); tick()
          end
        end
      end
      -- groupes : deux couleurs (odd/even pour tous, dégradés sauf groupes à roue)
      for i, g in ipairs(GROUPS) do
        for _, a in ipairs(PAIR.list) do
          for _, b in ipairs(PAIR.list) do
            if a < b then
              local id = PAIR.id(i, 3, a, b)
              for st = 0, 2 do
                pair(id + st, "CP " .. g.name .. " " .. COLORS[a][1] .. "/" .. COLORS[b][1] .. " " .. STN[st],
                  g.name, RGB[a], RGB[b], "odd", st); tick()
              end
            end
            if a ~= b and not g.wheel then
              local id = PAIR.id(i, 2, a, b)
              for st = 0, 2 do
                pair(id + st, "CP " .. g.name .. " " .. COLORS[a][1] .. ">" .. COLORS[b][1] .. " " .. STN[st],
                  g.name, RGB[a], RGB[b], "grad", st); tick()
              end
            end
          end
        end
      end
    end)
    gma.gui.progress.stop(bar)
    plog(pl, count, true)
    TEXTS, OUTL, PALS = {}, {}, {}
    if not ok then return nil, tostring(err) end
    return count
  end
end)()

-- ---------- actions ----------
-- Chaque action renvoie "fx" si seul le layout FX est à rafraîchir.
local ACT = {}   -- actions exactes
local NUM = {}   -- actions <lettre><numéro>

-- maintenance : images / macros / layout recréés, puis affichage complet
local function rebuild(question, images, macros)
  local fx = (images or macros) and gma.show.getobj.handle('Macro 1.' .. (MBASE + 61)) ~= nil
  -- avant de supprimer quoi que ce soit : tout ce qui sera remplacé doit être à ColorPick
  local out = {}
  if images == true and USE_IMAGES then foreign(out, 'Image ', IBASE + 1, IMG_LAST, mineImage) end
  if macros then foreignMacros(out, true, fx) end
  foreign(out, 'Layout ', LAYOUT_ID, LAYOUT_ID, mineLayout('ColorPick'))
  if fx then foreign(out, 'Layout ', FX_LAYOUT_ID, FX_LAYOUT_ID, mineLayout('ColorPick FX')) end
  if refuse(out, 'Mise à jour') then return end
  if question and not gma.gui.confirm('ColorPick', question) then return end
  if images then CFG.toInternal(false) end
  if images == "missing" then
    if USE_IMAGES then                      -- seulement les images absentes du pool
      local ok, err = pcall(createImages, true)
      if not ok then gma.feedback('ColorPick images : ' .. tostring(err)) end
    end
  elseif images then
    reimportImages()
  end
  if macros then recreateMacros() end
  createLayout()            -- le layout pointe vers les nouvelles macros
  -- supprimer des images ou des macros vide les boutons du layout FX : il est refait aussi
  if fx then
    if images then fxDisplayImages() end
    createFXLayout()
  end
  resetDisplayCache()
end
ACT.RELAYOUT = function()
  rebuild('Recréer le Layout ' .. LAYOUT_ID .. ' et les images ' .. (IBASE + 1) .. ' à ' .. IMG_LAST .. ' ?', true, false)
end
ACT.UPDATE = function()
  rebuild('Mise à jour : réimporter les images, recréer les macros et le layout ?', true, true)
end
ACT.REMACRO = function()
  rebuild('Recréer les macros ' .. (MBASE + 1) .. ' à ' .. MLAST .. ' (et celles du layout FX) ?', false, true)
end
ACT.LAYOUT = function() rebuild(nil, false, false) end
-- UPGRADE : après une mise à jour du plugin, sans tout réimporter
ACT.UPGRADE = function()
  rebuild('Mise à niveau : importer les images manquantes, recréer les macros et les layouts ?', "missing", true)
end
-- IMAGES : redessine toutes les images d'après GROUPS / COLORS, puis les réimporte
ACT.IMAGES = function()
  local out = {}
  if USE_IMAGES then foreign(out, 'Image ', IBASE + 1, IMG_LAST, mineImage) end
  if refuse(out, 'IMAGES') then return end
  if not gma.gui.confirm('ColorPick', 'Redessiner toutes les images des boutons (noms de groupes et couleurs\n'
    .. 'des réglages), puis les réimporter et recréer les layouts ?\nCompter plusieurs minutes.') then return end
  local t = os.clock()
  local n, err = generateImages()
  if not n then
    gma.gui.msgbox('ColorPick', "Images non générées :\n" .. tostring(err))
    return
  end
  gma.feedback(string.format("ColorPick : %d images dessinées en %.0f s", n, os.clock() - t))
  rebuild(nil, true, false)
end

ACT.SETUP = setup
-- PRIO : remet les séquences pastel (nommées "Pastel ...") en priorité normale, sans
-- toucher à leurs cues ; les bumps / strobes en High repassent devant le pastel
ACT.PRIO = function()
  local n = 0
  for _, g in ipairs(GROUPS) do
    if g.past and starts(labelOf('Executor ' .. g.past) or "", "Pastel ") then
      cmd("Assign Executor " .. g.past .. " /priority=normal")
      n = n + 1
    end
  end
  gma.feedback("ColorPick : " .. n .. " séquences pastel en priorité normale")
end
-- REFRESH : après une modification du CONTENU d'un groupe (projecteurs ajoutés,
-- retirés ou dans un autre ordre), restocke les cues de couleur qui contiennent les
-- projecteurs : UNI + delays (1-14, 101-414), cues précalculées si PRECALC a été fait,
-- séquences pastel, presets couleur du layout FX. Puis réenvoie la couleur en cours.
-- "REFRESH" = tous les groupes ; "REFRESH LED SOL", "REFRESH 3 4", "REFRESH MAC".
ACT.REFRESH = function()
  local out, list = {}, CFG.sel()
  -- uniquement des séquences / presets déjà à ColorPick
  for _, g in ipairs(list) do
    local l = labelOf('Executor ' .. g.sat)
    if not l then out[#out + 1] = 'Executor ' .. g.sat .. ' : vide (lance SETUP)'
    elseif SAFE and not starts(l, "Colors ") then out[#out + 1] = 'Executor ' .. g.sat .. ' "' .. l .. '" (attendu : Colors ...)' end
    if g.past then
      l = labelOf('Executor ' .. g.past)
      if not l then out[#out + 1] = 'Executor ' .. g.past .. ' : vide (lance SETUP)'
      elseif SAFE and not starts(l, "Pastel ") then out[#out + 1] = 'Executor ' .. g.past .. ' "' .. l .. '" (attendu : Pastel ...)' end
    end
  end
  local fx = gma.show.getobj.handle('Preset 4.' .. FX_PRESET_BASE) ~= nil
  if fx then foreign(out, 'Preset 4.', FX_PRESET_BASE, FX_PRESET_BASE + 2 * NC - 1, mineImage) end
  if refuse(out, 'REFRESH') then return end
  local pre = getv("PK_PRECALC") == "1"
  local jobs, nPre = {}, 0
  if pre then jobs, nPre = CFG.pairJobs() end
  local nUni = 0
  for _, g in ipairs(list) do nUni = nUni + #DELAY_OFFSET * NC * (g.past and 2 or 1) end
  if not gma.gui.confirm("ColorPick REFRESH",
    "Mettre à jour les cues de couleur avec le contenu actuel des groupes ?\n" .. CFG.onlyText()
    .. "\n- " .. nUni .. " cues UNI / delay (1-14, 101-414)"
    .. (pre and ("\n- " .. nPre .. " cues précalculées (1000-3196)") or "")
    .. (fx and ("\n- presets couleur FX 4." .. FX_PRESET_BASE .. " à 4." .. (FX_PRESET_BASE + 2 * NC - 1) .. " (tous les groupes)") or "")
    .. "\n\nLes autres cues et les réglages des séquences ne sont pas touchés.") then return end
  local bar = gma.gui.progress.start("ColorPick REFRESH")
  gma.gui.progress.setrange(bar, 0, #list * #DELAY_OFFSET * NC + #jobs)
  local done = 0
  for _, g in ipairs(list) do
    for d, off in ipairs(DELAY_OFFSET) do
      for n, c in ipairs(COLORS) do
        local nm = c[1] .. (d > 1 and (" " .. DELAY_NAMES[d]) or "")
        buildCue(g, g.sat, n + off, d, nm, setColor, n, false)
        closeBlind()
        if g.past then
          buildCue(g, g.past, n + off, d, nm .. " P", setColor, n, true)
          closeBlind()
        end
        done = done + 1
        if done % 10 == 0 then gma.gui.progress.set(bar, done) end
      end
    end
  end
  for _, j in ipairs(jobs) do
    local g, cue, mode, w, a, b = j[1], j[2], j[3], j[4], j[5], j[6]
    local nm = COLORS[a][1] .. (mode == 3 and " / " or (w == 2 and " <> " or " > ")) .. COLORS[b][1]
    buildCue(g, g.sat, cue, 1, nm, setPair, mode, a, b, false, w)
    closeBlind()
    if g.past then
      buildCue(g, g.past, cue, 1, nm .. " P", setPair, mode, a, b, true, w)
      closeBlind()
    end
    done = done + 1
    if done % 20 == 0 then gma.gui.progress.set(bar, done) end
  end
  if fx then createFXPresets() end
  for _, g in ipairs(list) do
    if g.past then cmd("Assign Executor " .. g.past .. " /priority=normal") end
  end
  gma.gui.progress.stop(bar)
  -- la couleur en cours de chaque groupe est renvoyée avec les nouveaux projecteurs
  -- (cue temporaire refaite si besoin)
  for i, g in ipairs(GROUPS) do
    if (not CFG.only or CFG.only[i]) and geti(K.A[i], 0) > 0 then
      local f, temp = prepareGroup(i)
      if f then
        fire(f)
        if temp then setv(K.T[i], temp) end
      end
    end
  end
  gma.feedback("ColorPick : REFRESH terminé" .. CFG.onlyText():gsub("\n", " "))
end
ACT.PRECALC = precalc
ACT.PRECALC_ON = function() setv("PK_PRECALC", 1) end   -- si la variable a été perdue
-- TIME : affiche le temps de chaque étape d'un clic dans le Command Line Feedback
ACT.TIME = function() setv("PK_TIME", getv("PK_TIME") == "1" and 0 or 1) end

-- layout FX
ACT.FXINSTALL = fxInstall
ACT.FXLAYOUT = function()
  local out = {}
  foreign(out, 'Layout ', FX_LAYOUT_ID, FX_LAYOUT_ID, mineLayout('ColorPick FX'))
  if USE_IMAGES then foreign(out, 'Image ', FX_DISP1, FX_DISP3 + NC - 1, mineImage) end
  if refuse(out, 'FXLAYOUT') then return end
  fxDisplayImages(); createFXLayout(); resetDisplayCache()
end
NUM.X = function(n) if COLORS[n] then fxSet(1, n) end return "fx" end
NUM.Y = function(n) if COLORS[n] then fxSet(2, n) end return "fx" end
NUM.Z = function(n) if COLORS[n] then fxSet(3, n) end return "fx" end

-- RESETUP : tout refaire depuis les réglages, avec une seule confirmation
-- (images redessinées, macros et layouts 20 / 21, cues de couleur, précalculées si
-- utilisées, layout 21, layout 22). Les vérifications de chaque étape restent : une
-- étape qui trouverait un objet étranger s'arrête et le dit, les suivantes continuent.
local function resetup(noImages)
  local pre = getv("PK_PRECALC") == "1"
  local steps = {}
  if not noImages then
    steps[1] = { "IMAGES", "images des boutons redessinées et réimportées (plusieurs minutes)" }
  end
  steps[#steps + 1] = { "REMACRO", "macros et layouts 20 / 21 recréés" }
  steps[#steps + 1] = { "SETUP", "cues de couleur et séquences pastel" }
  if pre then steps[#steps + 1] = { "PRECALC", "cues précalculées (dégradé, odd/even)" } end
  steps[#steps + 1] = { "FXINSTALL", "layout 21 : couleurs FX et bump" }
  if #FXG.rows > 0 then steps[#steps + 1] = { "FXGINSTALL", "layout 22 : FX par groupe (effets / séquences manquants créés)" } end
  local txt = {}
  for i, st in ipairs(steps) do txt[#txt + 1] = i .. ". " .. st[1] .. " : " .. st[2] end
  if not gma.gui.confirm('ColorPick RESETUP', 'Tout refaire depuis les réglages (' .. tostring(CFG.used or CFG.FILE) .. ') ?\n\n'
    .. concat(txt, '\n') .. '\n\nRien d\'étranger au plugin n\'est supprimé. Compter 10 à 20 minutes.') then return end
  local confirm = gma.gui.confirm
  gma.gui.confirm = function() return true end      -- une seule confirmation pour tout
  local res = {}
  for i, st in ipairs(steps) do
    gma.feedback('ColorPick RESETUP ' .. i .. '/' .. #steps .. ' : ' .. st[1] .. ' - début')
    local t0 = os.time()
    local ok, e = pcall(ACT[st[1]])
    local dt = ' (' .. (os.time() - t0) .. ' s)'
    res[#res + 1] = st[1] .. (ok and ' : fait' or (' : ERREUR ' .. tostring(e))) .. dt
    gma.feedback('ColorPick RESETUP ' .. i .. '/' .. #steps .. ' : ' .. st[1] .. (ok and ' - fini' or ' - ERREUR') .. dt)
  end
  gma.gui.confirm = confirm
  resetDisplayCache()
  gma.gui.msgbox('ColorPick RESETUP', concat(res, '\n')
    .. '\n\nEnsuite, si les sections [dimmers] / [bumps] sont remplies :\nREFRESH DIM et REFRESH BUMP.')
end
ACT.RESETUP = function() resetup(false) end
-- CONSOLE : copie le pack (plugin, réglages, images) de la clé USB sélectionnée vers le disque interne
ACT.CONSOLE = function() CFG.toInternal(true) end
ACT.COPIE = ACT.CONSOLE
-- même chose sans redessiner les images (les images déjà dans le show sont gardées)
ACT["RESETUP RAPIDE"] = function() resetup(true) end

-- REFRESH DIM / REFRESH BUMP : réécrit la cue 1 de chaque séquence de dimmer / bump
-- avec le groupe (ou la liste de projecteurs) au niveau choisi, en Blind. Store /overwrite :
-- la cue ne contient plus que ces projecteurs. Bumps : + preset couleur, + cue 2 "release".
-- Réglages de la section, remplacés ligne par ligne par les options (niveau=, preset=...)
function CFG.refOpts(kind, x)
  local c, o = CFG.cur, x.opt or {}
  local r = { level = o.level or (kind == "DIM" and c.DIM_LEVEL or c.BUMP_LEVEL) }
  if kind == "BUMP" then
    if o.preset ~= nil then r.preset = o.preset else r.preset = c.BUMP_PRESET end
    if o.relcue ~= nil then r.relcue = o.relcue else r.relcue = c.BUMP_RELCUE end
    r.rel = o.rel or c.BUMP_REL
    r.trig = o.trig or c.BUMP_TRIG
  end
  return r
end
function CFG.fmtNum(n) local s = string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", ""); return s end
function CFG.refDesc(kind, r)
  local t = (r.level >= 100 and "Full" or (CFG.fmtNum(r.level) .. " %"))
  if kind == "BUMP" then
    t = t .. (r.preset and (" + Preset " .. r.preset) or " (sans couleur)")
    t = t .. (r.relcue and (", release " .. r.trig .. " " .. CFG.fmtNum(r.rel) .. " s") or ", sans cue release")
  end
  return t
end
local function refRefresh(kind, list)
  if #list == 0 then
    gma.gui.msgbox('ColorPick REFRESH ' .. kind, 'Aucune ligne dans la section [' .. (kind == "DIM" and "dimmers" or "bumps")
      .. '] de ' .. CFG.FILE .. '.\nUne ligne par groupe :  nom | groupe MA2 (ou projecteurs 201,202) | séquence(s)')
    return
  end
  local handle = gma.show.getobj.handle
  local out, todo, lines = {}, {}, {}
  for _, x in ipairs(list) do
    local sel, what
    if x.grp:match("^[%d%s,;+]+$") and x.grp:match("%d[%s,;+]+%d") then
      local fx, missing = {}, {}
      for v in x.grp:gmatch("%d+") do
        fx[#fx + 1] = v
        if not handle('Fixture ' .. v) then missing[#missing + 1] = v end
      end
      if #missing > 0 then
        out[#out + 1] = x.name .. ' : projecteur(s) ' .. concat(missing, ', ') .. ' introuvable(s)'
      else
        sel, what = 'Fixture ' .. concat(fx, ' + '), 'projecteurs ' .. concat(fx, ', ')
      end
    else
      local g = x.grp:match("^%d+$") and x.grp or ('"' .. x.grp .. '"')
      if x.grp == "" or x.grp == "?" or not handle('Group ' .. g) then
        out[#out + 1] = x.name .. ' : groupe MA2 "' .. x.grp .. '" introuvable'
      else
        sel, what = 'Group ' .. g, 'groupe ' .. x.grp
      end
    end
    if sel then
      for _, sq in ipairs(x.seqs) do
        if not handle('Sequence ' .. sq) then
          out[#out + 1] = x.name .. ' : séquence ' .. sq .. ' introuvable'
        else
          local r = CFG.refOpts(kind, x)
          if r.preset and not handle('Preset ' .. r.preset) then
            out[#out + 1] = x.name .. ' : preset ' .. r.preset .. ' introuvable'
          else
            todo[#todo + 1] = { sel = sel, sq = sq, r = r }
            lines[#lines + 1] = string.format('%s : Sequence %d "%s" : %s, %s', x.name, sq,
              tostring(labelOf('Sequence ' .. sq) or ""), what, CFG.refDesc(kind, r))
          end
        end
      end
    end
  end
  if #todo == 0 then
    gma.gui.msgbox('ColorPick REFRESH ' .. kind, 'À compléter dans ' .. CFG.FILE .. ' (rien n\'a été modifié) :\n\n' .. concat(out, '\n'))
    return
  end
  local skip = #out > 0 and ('\n\nLignes ignorées (à compléter dans ' .. CFG.FILE .. ') :\n' .. concat(out, '\n')) or ''
  local what = kind == "BUMP"
    and 'Réécrire ces bumps ?\ncue 1 : groupe au niveau + preset couleur ; cue 2 "release" : dimmer + couleur en Release\n\n'
    or 'Réécrire la cue 1 de ces séquences : le groupe au niveau indiqué, rien d\'autre ?\n\n'
  if not gma.gui.confirm('ColorPick REFRESH ' .. kind, what
    .. concat(lines, '\n')
    .. '\n\nLe contenu actuel de ces cues est remplacé (Store /overwrite).' .. skip) then return end
  openBlind()
  for _, t in ipairs(todo) do
    local c1, c2 = "Cue 1 Sequence " .. t.sq, "Cue 2 Sequence " .. t.sq
    local r = t.r
    cmd("ClearAll")
    cmd(t.sel)
    cmd(r.level >= 100 and "At Full" or ("At " .. CFG.fmtNum(r.level)))
    if kind == "BUMP" and r.preset then
      -- "At Preset" applique le preset couleur à la sélection (lien vers le preset dans la cue)
      cmd(t.sel)
      cmd("At Preset " .. r.preset)
    end
    cmd("Store " .. c1 .. " /overwrite /noconfirm")
    cmd("Assign " .. c1 .. " /fade=0 /delay=0")
    if kind == "BUMP" and r.relcue then
      -- cue 2 "release" (comme la séquence 208 d'origine) : dimmer + couleur en Release,
      -- départ Follow (aussitôt) ou Go, fondu r.rel s
      cmd("ClearAll")
      cmd(t.sel)
      cmd('Release PresetType "Dimmer"')
      cmd('Release PresetType "Color"')
      cmd("Store " .. c2 .. " /overwrite /noconfirm")
      cmd("Label " .. c2 .. ' "release"')
      cmd("Assign " .. c2 .. " /fade=" .. CFG.fmtNum(r.rel) .. " /delay=0 /trig=" .. r.trig)
    end
  end
  cmd("ClearAll")
  closeBlind()
  gma.feedback('ColorPick REFRESH ' .. kind .. ' : ' .. #todo .. ' séquence(s) réécrites')
end
ACT["REFRESH DIM"] = function() refRefresh("DIM", REF.dims) end
ACT["REFRESH BUMP"] = function() refRefresh("BUMP", REF.bumps) end
ACT["REFRESH DIMMER"] = ACT["REFRESH DIM"]
ACT["REFRESH BUMPS"] = ACT["REFRESH BUMP"]

-- FX par groupe : E<rangée><bouton>, ex. E103 = rangée 1, bouton 3 (SIN) ; voir FXG.kind
NUM.E = function(n)
  local r, k = math.floor(n / 100), n % 100
  if not FXG.rows[r] or r > FXG.MAX then return "fxg" end
  if k == 1 then FXG.run(r, "c")
  elseif k == 2 then FXG.run(r, "d")
  elseif k <= 7 then FXG.form(r, k - 2)
  elseif k <= 11 then FXG.blocks(r, k - 7)
  elseif k <= 13 then FXG.wings(r, k - 11)
  elseif k == 14 then FXG.reset(r) end
  return "fxg"
end
-- TOUT OFF : arrête tous les FX des rangées (les réglages restent)
ACT.FXOFF = function()
  for r = 1, math.min(#FXG.rows, FXG.MAX) do
    for _, w in ipairs({ "c", "d" }) do
      if FXG.rows[r][w] and FXG.exec(r, w) then FXG.run(r, w, false) end
    end
  end
  return "fxg"
end

-- effets créés par copie : "Effect 130 (copie de 54) -> Group 13"
function FXG.copyText(copies)
  local t = {}
  for _, c in ipairs(copies) do
    t[#t + 1] = 'Effect ' .. c.dst .. ' "' .. c.name .. '" (copie de ' .. c.src .. ')'
      .. (c.grp and (' -> Group ' .. tostring(c.grp)) or '')
  end
  return concat(t, '\n')
end
-- rangées et effets, pour la confirmation (nom de chaque effet tel qu'il est au pool)
function FXG.summary()
  local t = {}
  for r = 1, math.min(#FXG.rows, FXG.MAX) do
    local row, e = FXG.rows[r], {}
    for _, w in ipairs({ "c", "d" }) do
      if row[w] then
        local l = labelOf('Effect ' .. row[w])
        e[#e + 1] = 'Effect ' .. row[w] .. (l and (' "' .. l .. '"') or (' (à créer, copie de ' .. FXG.MODEL[w] .. ')'))
      end
    end
    t[#t + 1] = row.name .. ' : ' .. concat(e, ' + ')
  end
  return concat(t, '\n')
end
-- images (redessinées), macros et layout 22 ; ne touche ni aux effets ni aux séquences
function FXG.ui()
  -- images : modèles dessinés ici, affichées = copies (avant l'import du layout)
  local img = USE_IMAGES
  if img then
    local n, err = FXG.draw()
    if not n then
      img = false
      gma.gui.msgbox('ColorPick FX', 'Images non créées (boutons avec leur nom) :\n' .. tostring(err))
    else
      -- le layout 22 d'abord : tant qu'il utilise les images, elles ne se suppriment pas,
      -- et une image réimportée ou recopiée par-dessus se mélange à l'ancienne
      local l = {}
      if gma.show.getobj.handle('Layout ' .. FXG.LAYOUT) then
        l[#l + 1] = 'Delete Layout ' .. FXG.LAYOUT .. ' /nc'
      end
      l[#l + 1] = 'Delete Image ' .. FXG.I .. ' Thru ' .. FXG.ILAST .. ' /nc'
      for j = 1, #FXG.KINDS do
        for st = 0, 1 do
          local id = FXG.tpl(j, st)
          l[#l + 1] = 'Import "cp_' .. id .. '.xml" Image ' .. id
        end
      end
      for r = 1, math.min(#FXG.rows, FXG.MAX) do
        for k = 1, FXG.NK do
          local j = FXG.kind(r, k)
          if j then l[#l + 1] = 'Copy Image ' .. FXG.tpl(j, 0) .. ' At Image ' .. FXG.disp(r, k) .. ' /m' end
        end
      end
      l[#l + 1] = 'Copy Image ' .. FXG.tpl(11, 1) .. ' At Image ' .. FXG.ILAST .. ' /m'
      mainDrive()
      sendList(l)
    end
  end
  cmd('Delete Macro 1.' .. FXG.M .. ' Thru 1.' .. FXG.MOFF .. ' /nc')
  FXG.macros()
  FXG.layout(img)
  return img
end
-- aucune rangée FX : explique pourquoi (fichier absent, ancien, en erreur)
function FXG.noRows()
  local where
  if CFG.err then
    where = 'Le fichier de réglages a une erreur :\n' .. CFG.err
  elseif CFG.loaded then
    where = 'Fichier lu :\n' .. tostring(CFG.used) .. '\nIl n\'a pas de section [fx] (ancienne version ?) : remplace-le par celui du zip.'
  else
    where = 'Aucun ' .. CFG.FILE .. ' trouvé (ni à côté du plugin, ni sur la clé USB). Copie-le dans :\n'
      .. gma.show.getvar('PATH') .. '/plugins/'
  end
  gma.gui.msgbox('ColorPick FX', 'Aucune rangée FX par groupe.\n\n' .. where
    .. '\n\nPuis LUA "CP(\'RELOAD\')" et FXGINSTALL.')
end
-- FXGLAYOUT : répare le layout 22 (images, macros, boutons) sans toucher aux effets,
-- aux séquences ni aux réglages en cours
ACT.FXGLAYOUT = function()
  if #FXG.rows == 0 then FXG.noRows(); return end
  local out = {}
  foreign(out, 'Macro 1.', FXG.M, FXG.MOFF, function(l) return starts(l, "CP ") end)
  if USE_IMAGES then foreign(out, 'Image ', FXG.I, FXG.ILAST, mineImage) end
  foreign(out, 'Layout ', FXG.LAYOUT, FXG.LAYOUT, mineLayout('ColorPick FX GROUPES'))
  if refuse(out, 'FXGLAYOUT') then return end
  if not gma.gui.confirm('ColorPick FX GROUPES', 'Refaire le layout ' .. FXG.LAYOUT .. ' : images ' .. FXG.I .. ' à ' .. FXG.ILAST
    .. ', macros ' .. FXG.M .. ' à ' .. FXG.MOFF .. ' ?\n\nEffets, séquences et réglages en cours ne sont pas touchés.') then return end
  FXG.ui()
  FXG.img = nil
  resetDisplayCache()
  return "fxg"
end
-- FXGINSTALL : executors des effets (s'il en manque), macros, images et layout FX GROUPES
ACT.FXGINSTALL = function()
  local rows = FXG.rows
  if #rows == 0 then FXG.noRows(); return end
  local handle = gma.show.getobj.handle
  local out, missing = {}, {}
  -- 1. effets absents : copiés depuis les effets modèles (54 / 55), la sélection des
  --    projecteurs reste à faire à la main (Take Selection)
  local copies = {}
  FXG.newEff = {}
  for _, row in ipairs(rows) do
    for _, w in ipairs({ "c", "d" }) do
      local e = row[w]
      if e and not handle('Effect ' .. e) and not FXG.newEff[e] then
        local src = FXG.MODEL[w]
        if not handle('Effect ' .. src) then
          missing[#missing + 1] = row.name .. ' : Effect ' .. e .. ' (modèle Effect ' .. src .. ' introuvable)'
        else
          local g
          for _, x in ipairs(GROUPS) do if x.name == row.name then g = x.grp end end
          copies[#copies + 1] = { src = src, dst = e,
            name = (w == "c" and 'FX COLOR ' or 'FX DIM ') .. row.name, grp = g }
          FXG.newEff[e] = src
        end
      end
    end
  end
  if #missing > 0 then
    gma.gui.msgbox('ColorPick FX', "Effets introuvables, rien n'a été modifié :\n\n" .. concat(missing, '\n')
      .. '\n\nRègle effet_modele_color / effet_modele_dimmer dans [fx], ou crée les effets à la main.')
    return
  end
  -- 2. rien d'étranger dans les macros, images et layout réservés
  foreign(out, 'Macro 1.', FXG.M, FXG.MOFF, function(l) return starts(l, "CP ") end)
  if USE_IMAGES then foreign(out, 'Image ', FXG.I, FXG.ILAST, mineImage) end
  foreign(out, 'Layout ', FXG.LAYOUT, FXG.LAYOUT, mineLayout('ColorPick FX GROUPES'))
  -- 3. séquences : celles du fichier, sinon celles déjà créées (même nom), sinon une
  --    libre de la plage sequences_fx ; chacune posée sur un executor libre
  local page = (GROUPS[1] and GROUPS[1].sat:match("^(%d+)%.")) or "20"
  local takenS, takenE, plan, list = {}, {}, {}, {}
  for _, g in ipairs(GROUPS) do takenE[g.sat] = true; if g.past then takenE[g.past] = true end end
  for _, row in ipairs(rows) do
    if row.ec then takenS[row.ec] = true end
    if row.ed then takenS[row.ed] = true end
  end
  local function freeExec(want)
    for n = FXG.EXEC[1], FXG.EXEC[2] do        -- déjà posée par un FXGINSTALL précédent
      local e = page .. "." .. n
      if not takenE[e] and labelOf('Executor ' .. e) == want then return e, false end
    end
    for n = FXG.EXEC[1], FXG.EXEC[2] do
      local e = page .. "." .. n
      if not takenE[e] and not handle('Executor ' .. e) then return e, true end
    end
  end
  for r, row in ipairs(rows) do
    for _, w in ipairs({ "c", "d" }) do
      local given = row[w] and row["e" .. w]
      if given and not handle('Sequence ' .. given) then
        -- séquence donnée dans [fx] mais absente du show : créée à ce numéro
        local want = 'CP FX ' .. row.name .. (w == "c" and ' COLOR' or ' DIM')
        local ex, newEx = freeExec(want)
        if not ex then
          out[#out + 1] = row.name .. ' : aucun executor libre en ' .. page .. '.' .. FXG.EXEC[1] .. '-' .. FXG.EXEC[2]
        else
          takenE[ex] = true
          plan[#plan + 1] = { r = r, w = w, sq = given, ex = ex, newEx = newEx, name = want, eff = row[w], new = true, keep = true }
          list[#list + 1] = 'Sequence ' .. given .. ' (Effect ' .. row[w] .. ') -> Executor ' .. ex .. '  ' .. want
        end
      end
      if row[w] and not row["e" .. w] then
        local want = 'CP FX ' .. row.name .. (w == "c" and ' COLOR' or ' DIM')
        local sq = tonumber(FXG.st(r)["e" .. w] or "")
        if sq and (takenS[sq] or labelOf('Sequence ' .. sq) ~= want) then sq = nil end
        if not sq then
          for n = FXG.SEQ[w][1], FXG.SEQ[w][2] do
            if not takenS[n] and labelOf('Sequence ' .. n) == want then sq = n; break end
          end
        end
        local new = false
        if not sq then
          for n = FXG.SEQ[w][1], FXG.SEQ[w][2] do
            if not takenS[n] and not handle('Sequence ' .. n) then sq = n; new = true; break end
          end
        end
        local ex, newEx = freeExec(want)
        if not sq then
          out[#out + 1] = row.name .. ' : aucune séquence libre de ' .. FXG.SEQ[w][1] .. ' à ' .. FXG.SEQ[w][2]
        elseif not ex then
          out[#out + 1] = row.name .. ' : aucun executor libre en ' .. page .. '.' .. FXG.EXEC[1] .. '-' .. FXG.EXEC[2]
        else
          takenS[sq] = true; takenE[ex] = true
          plan[#plan + 1] = { r = r, w = w, sq = sq, ex = ex, newEx = newEx, name = want, eff = row[w], new = new }
          if new or newEx then
            list[#list + 1] = 'Sequence ' .. sq .. (new and ' (Effect ' .. row[w] .. ')' or '')
              .. ' -> Executor ' .. ex .. '  ' .. want
          end
        end
      end
    end
  end
  if refuse(out, 'FXGINSTALL') then return end
  local msg = 'Créer le layout ' .. FXG.LAYOUT .. ' "ColorPick FX GROUPES" (' .. math.min(#rows, FXG.MAX) .. ' rangées),\n'
    .. 'les macros ' .. FXG.M .. ' à ' .. FXG.MOFF
    .. (USE_IMAGES and (' et les images ' .. FXG.I .. ' à ' .. FXG.ILAST) or '') .. ' ?'
    .. '\n\nRangées :\n' .. FXG.summary()
    .. (#list > 0 and ('\n\nNouvelles séquences (cue 1 = l\'effet) :\n' .. concat(list, '\n')) or '')
    .. (#copies > 0 and ('\n\nNouveaux effets (copies, sélection à refaire) :\n' .. FXG.copyText(copies)) or '')
    .. '\n\nChaque rangée est remise à RST (Sin, Block 0, Wings 0).'
    .. '\nLes séquences, macros et layouts FX existants ne sont pas touchés.'
  if not gma.gui.confirm('ColorPick FX GROUPES', msg) then return end
  -- effets absents : copies des modèles, nommées
  for _, c in ipairs(copies) do
    cmd('Copy Effect ' .. c.src .. ' At Effect ' .. c.dst .. ' /nc')
    cmd('Label Effect ' .. c.dst .. ' "' .. c.name .. '"')
  end
  -- séquences : une cue avec l'effet du pool (en Blind, rien ne sort)
  for _, p in ipairs(plan) do
    if p.new then
      openBlind()
      cmd("ClearAll")
      cmd("Effect " .. p.eff)
      cmd("Store Cue 1 Sequence " .. p.sq .. " /overwrite /noconfirm")
      cmd("Label Sequence " .. p.sq .. ' "' .. p.name .. '"')
      cmd("ClearAll")
      closeBlind()
    end
    if p.newEx then
      cmd("Assign Sequence " .. p.sq .. " At Executor " .. p.ex)
      cmd("Assign Executor " .. p.ex .. " /ooo=off")   -- une couleur choisie après ne coupe pas le FX
    end
    FXG.st(p.r)["e" .. p.w] = tostring(p.sq)
    FXG.dirty = true
  end
  FXG.ui()
  for r = 1, math.min(#rows, FXG.MAX) do FXG.reset(r) end
  FXG.img = nil
  resetDisplayCache()
  gma.gui.msgbox('ColorPick FX', 'Installé : ouvre le Layout ' .. FXG.LAYOUT .. '.'
    .. '\n\nTOUT OFF : LUA "CP(\'FXOFF\')" (aussi en bouton sur le layout).'
    .. (#copies > 0 and ('\n\nEffets créés : ils ont encore les projecteurs du modèle.\n'
      .. 'Pour chacun : sélectionne le groupe, ouvre l\'effet, Take Selection.\n\n' .. FXG.copyText(copies)) or ''))
  return "fxg"
end
ACT.Q = function()        -- pastel FX : bascule et recopie les couleurs en cours
  setv("PK_FXP", getv("PK_FXP") == "1" and 0 or 1)
  for row = 1, 3 do
    local c = geti("PK_FX" .. row, 0)
    if c > 0 then fxSet(row, c) end
  end
  return "fx"
end
ACT.S = function()        -- échange les couleurs 1 et 2
  local c1, c2 = geti("PK_FX1", 0), geti("PK_FX2", 0)
  if c1 > 0 and c2 > 0 then fxSet(1, c2); fxSet(2, c1) end
  return "fx"
end

-- layout principal
ACT.GO = function() if isLoad() then goLoaded() end end
ACT.L = function()
  if isLoad() then
    clearLoaded()                       -- retour en DIRECT : on oublie le chargé
    setv("PK_LOAD", 0)
  else
    setv("PK_QPASTEL", getv("PK_PASTEL") == "1" and 1 or 0)
    setv("PK_LOAD", 1)
  end
end
NUM.G = function(n)       -- groupe : toggle ; l'activer recharge son mode / delay / wings
  if not GROUPS[n] then return end
  if isSel(n) then
    setv(K.SEL[n], 0)
    if geti("PK_FOCUS", 0) == n then setv("PK_FOCUS", 0) end
  else
    setv(K.SEL[n], 1)
    setv("PK_FOCUS", n)
    setv("PK_MODE", getS(n, "M"))
    setv("PK_DELAY", getS(n, "D"))
    setv("PK_WINGS", getS(n, "W"))
    setv("PK_TGT", 1)
  end
end
NUM.C = function(n)       -- couleur sur les groupes sélectionnés
  if not COLORS[n] then return end
  local any = false
  for i = 1, NG do if isSel(i) then any = true; break end end
  if not any then
    gma.feedback("ColorPick : aucun groupe sélectionné - appuie d'abord sur un bouton de groupe (ou ALL)")
    return
  end
  local mode, tgt = geti("PK_MODE", 1), geti("PK_TGT", 1)
  local delay, wings = geti("PK_DELAY", 1), geti("PK_WINGS", 0)
  for i = 1, NG do
    if isSel(i) then
      setS(i, "M", mode)
      setS(i, "D", delay)
      setS(i, "W", wings)
      if mode == 1 or tgt == 1 then setS(i, "A", n) end
      if mode == 1 or tgt == 2 then setS(i, "B", n) end
      if getS(i, "B") == 0 then setS(i, "B", n) end
      applyGroup(i)
    end
  end
  if mode ~= 1 then setv("PK_TGT", tgt == 1 and 2 or 1) end
  setv("PK_LCUR", 0)        -- l'état ne correspond plus au look rappelé
end
NUM.M = function(n)
  if MODE_NAMES[n] then setv("PK_MODE", n); setv("PK_TGT", 1) end
end
NUM.D = function(n)
  if DELAY_OFFSET[n] then setv("PK_DELAY", n) end
end
-- SWAP A/B : échange les deux couleurs des groupes sélectionnés (tous les groupes à
-- deux couleurs si aucun n'est sélectionné), puis les renvoie
ACT.AB = function()
  local any = false
  for i = 1, NG do if isSel(i) then any = true; break end end
  for i = 1, NG do
    if not any or isSel(i) then
      local a, b = getS(i, "A"), getS(i, "B")
      if a > 0 and b > 0 and a ~= b then
        setS(i, "A", b); setS(i, "B", a)
        applyGroup(i)
      end
    end
  end
  setv("PK_LCUR", 0)
end
ACT.W = function()        -- bascule wings 0 / 2 et réapplique aux groupes sélectionnés
  local w = geti("PK_WINGS", 0) == 2 and 0 or 2
  setv("PK_WINGS", w)
  for i = 1, NG do
    if isSel(i) then setS(i, "W", w); applyGroup(i) end
  end
  setv("PK_LCUR", 0)
end
-- ---------- looks : mémoires de l'état complet (tous les groupes) ----------
-- Un look = pastel + (A, B, mode, delay, wings) de chaque groupe, tel qu'il est SUR SCÈNE.
-- Sauvé dans $PK_L<k> ; $PK_LK = looks enregistrés ("10110000"), $PK_LCUR = look en cours.
local LOOKS = {}
local function loadLook(k)
  local lk = LOOKS[k]
  if lk == nil then
    lk = false
    local s = gma.show.getvar("PK_L" .. k)
    if s then
      local v = {}
      for x in (tostring(s) .. ","):gmatch("([^,]*),") do v[#v + 1] = tonumber(x) or 0 end
      if #v == 1 + NG * 5 then
        lk = { p = v[1] }
        for i = 1, NG do
          local o = (i - 1) * 5 + 1
          lk[i] = { v[o + 1], v[o + 2], v[o + 3], v[o + 4], v[o + 5] }
        end
      end
    end
    LOOKS[k] = lk
  end
  return lk
end

local function storeLook(k)
  local lk = { p = getv("PK_PASTEL") == "1" and 1 or 0 }
  local vals = { lk.p }
  for i = 1, NG do
    local g = { geti("PK_A" .. i, 0), geti("PK_B" .. i, 0), geti("PK_M" .. i, 1), geti("PK_D" .. i, 1), geti("PK_W" .. i, 0) }
    lk[i] = g
    for j = 1, 5 do vals[#vals + 1] = g[j] end
  end
  LOOKS[k] = lk
  POST[#POST + 1] = 'SetVar $PK_L' .. k .. '="' .. concat(vals, ",") .. '"'
  local bits = getv("PK_LK")
  bits = bits .. string.rep("0", NLOOK - #bits)
  setv("PK_LK", bits:sub(1, k - 1) .. "1" .. bits:sub(k + 1))
end

-- rappelle le look : part tout de suite (CUT ou FADE), ou se charge pour le GO en LOAD.
-- Les groupes sans couleur dans le look ne sont pas touchés.
local function recallLook(k)
  local lk = loadLook(k)
  if not lk then return end
  local load = isLoad()
  local pkey = load and "PK_QPASTEL" or "PK_PASTEL"
  local pchg = (getv(pkey) == "1") ~= (lk.p == 1)
  setv(pkey, lk.p)
  for i = 1, NG do
    local g = lk[i]
    if g[1] > 0 then
      setS(i, "A", g[1]); setS(i, "B", g[2]); setS(i, "M", g[3]); setS(i, "D", g[4]); setS(i, "W", g[5])
      applyGroup(i)
    elseif pchg then                      -- le pastel change : ce groupe est réappliqué tel quel
      if load and getS(i, "A") > 0 then ensurePending(i) end
      applyGroup(i)
    end
  end
  local f = geti("PK_FOCUS", 0)
  if f > 0 then
    setv("PK_MODE", getS(f, "M")); setv("PK_DELAY", getS(f, "D")); setv("PK_WINGS", getS(f, "W"))
  end
  setv("PK_LCUR", k)
end

-- POOL : inventaire du pool d'images (lecture seule, ne modifie rien).
-- Le pool MA2 est limité à 100 Mo : compte les images de ColorPick (attendues ou
-- restes d'anciennes versions) et liste toutes les AUTRES images du show, pour
-- repérer ce qui prend la place (fonds de layout, photos, images d'un autre plugin).
ACT.POOL = function()
  local handle, label = gma.show.getobj.handle, gma.show.getobj.label
  local F = gma.feedback
  local pin = {}
  for _, id in ipairs(PAIR.pinned()) do for s = 0, 2 do pin[id + s] = true end end
  -- zone de base (IMAGES+1 à +1000 : boutons, modèles, affichages des 2 layouts) et
  -- paires précalculées : permanentes
  -- (+ images du layout FX GROUPES, après les paires)
  local function expected(n) return pin[n] or (n > IBASE and n <= IBASE + 1000) or (n >= FXG.I and n <= FXG.ILAST) end
  -- images importées depuis importexport (pour compter les vraies absentes : la zone
  -- de base a des numéros inutilisés, et ses images d'affichage sont des copies)
  local function imported(n)
    if pin[n] then return true end
    for _, r in ipairs(IMG_RANGES) do
      if n >= r[1] and n <= r[2] then return true end
    end
    return false
  end
  local absent = {}
  local function inPairs(n) return n >= IBASE + 1001 and n <= PAIR.last end
  local want = #PAIR.pinned() * 3
  for _, r in ipairs(IMG_RANGES) do want = want + math.max(0, r[2] - r[1] + 1) end
  local total, mine, extra, others, missing, cached = 0, 0, 0, {}, 0, 0
  local last = math.max(IMG_LAST + 2000, 20000)
  for n = 1, last do
    local h = handle('Image ' .. n)
    if h then
      total = total + 1
      local l = tostring(label(h) or "")
      if mineImage(l) then
        mine = mine + 1
        if not expected(n) then
          if inPairs(n) then cached = cached + 1 else extra = extra + 1 end
        end
      else
        others[#others + 1] = { n, l }
      end
    elseif imported(n) then
      missing = missing + 1
      absent[#absent + 1] = n
    end
    if n % 2000 == 0 then gma.sleep(0.01) end   -- laisse respirer la console
  end
  F("ColorPick POOL : " .. total .. " images dans le show (numéros 1 à " .. last .. ")")
  F("  ColorPick : " .. mine .. " images (" .. want .. " permanentes avec les réglages actuels, "
    .. missing .. " absentes ; " .. cached .. " paires en cache, plafond " .. PAIR.CAP
    .. " ; " .. extra .. " en trop : restes d'anciennes versions)")
  if #absent > 0 then
    local t = {}
    for k = 1, math.min(#absent, 60) do t[k] = absent[k] end
    F("  Images de ColorPick absentes : " .. concat(t, ", ") .. (#absent > 60 and " ..." or "")
      .. "  (LUA \"CP('UPGRADE')\" les importe, si leurs fichiers cp_<n>.xml sont dans importexport)")
  end
  F("  Autres images du show : " .. #others)
  for k, o in ipairs(others) do
    if k > 400 then F("  ... (" .. (#others - 400) .. " autres)"); break end
    F("    Image " .. o[1] .. '  "' .. o[2] .. '"')
  end
  gma.gui.msgbox('ColorPick - pool d\'images',
    total .. " images dans le show.\n\n"
    .. "ColorPick : " .. mine .. " (permanentes : " .. want .. ", absentes : " .. missing .. ")\n"
    .. "Paires en cache : " .. cached .. " (plafond " .. PAIR.CAP .. ")   restes d'anciennes versions : " .. extra .. "\n"
    .. ((cached > PAIR.CAP or extra > 0) and "-> LUA \"CP('TRIM')\" libère la place.\n" or "")
    .. "Autres images : " .. #others .. "\n\n"
    .. "Le pool d'images MA2 est limité à 100 Mo au total.\n"
    .. "La liste des autres images (numéro et nom) est dans le Command Line Feedback :\n"
    .. "cherche les grosses (photos, fonds de layout, images d'un autre plugin).\n\n"
    .. "Rien n'a été modifié.")
end

-- OLD : inventaire de ce qui ressemble à l'ancien ColorPicker (v11) dans le show.
-- LECTURE SEULE : ne supprime ni ne modifie rien. Liste dans le Command Line Feedback,
-- par type d'objet, ce dont le nom évoque un color picker, en marquant ce que ColorPick
-- utilise encore (à garder). Sert à décider ensemble quoi supprimer.
ACT.OLD = function()
  local F = gma.feedback
  local function looks(l)
    l = l:lower()
    return l:find("colo", 1, true) or l:find("pick", 1, true) or l:find("couleur", 1, true)
      or l:find("lowfx", 1, true) or l:find("highfx", 1, true)
  end
  -- regroupe les numéros consécutifs au nom semblable (chiffres retirés)
  local function grouped(items)
    local out, cur = {}, nil
    for _, it in ipairs(items) do
      local stem = it[2]:gsub("%d+", "#")
      if cur and it[1] == cur.b + 1 and stem == cur.stem and it[3] == cur.tag then
        cur.b, cur.last, cur.n = it[1], it[2], cur.n + 1
      else
        cur = { a = it[1], b = it[1], first = it[2], last = it[2], stem = stem, n = 1, tag = it[3] }
        out[#out + 1] = cur
      end
    end
    return out
  end
  local function report(title, prefix, items)
    if #items == 0 then F("  " .. title .. " : rien"); return 0 end
    F("  " .. title .. " :")
    for _, g in ipairs(grouped(items)) do
      local num = prefix .. g.a .. (g.b > g.a and (" à " .. g.b) or "")
      local nm = '"' .. g.first .. '"' .. (g.n > 1 and (' ... "' .. g.last .. '" (' .. g.n .. ')') or "")
      F("    " .. num .. "  " .. nm .. (g.tag ~= "" and ("   <- " .. g.tag) or ""))
    end
    return #items
  end
  local CPM = function(n) return (n >= MBASE + 1 and n <= MBASE + 55) or (n >= MBASE + 61 and n <= FX_MLAST)
    or (n >= XM.FIRST and n <= XM.LAST) or (n >= FXG.M and n <= FXG.MOFF) end
  F("ColorPick OLD : inventaire (rien n'est modifié)")
  local total = 0
  -- layouts
  local items = {}
  for n = 1, 300 do
    local l = labelOf('Layout ' .. n)
    if l and (looks(l) or n == 5) then
      items[#items + 1] = { n, l, (n == LAYOUT_ID or n == FX_LAYOUT_ID or n == FXG.LAYOUT) and "ColorPick : GARDER" or "" }
    end
  end
  total = total + report("Layouts", "Layout ", items)
  -- macros
  items = {}
  for n = 1, 10000 do
    local l = labelOf('Macro 1.' .. n)
    if l and (looks(l) or CPM(n)) and not CPM(n) then items[#items + 1] = { n, l, "" } end
    if n % 2000 == 0 then gma.sleep(0.01) end
  end
  total = total + report("Macros (hors macros de ColorPick " .. (MBASE + 1) .. "-" .. XM.LAST .. ")", "Macro ", items)
  -- executors de la page 20 et séquences "Colors"
  local used = {}
  for _, g in ipairs(GROUPS) do
    if g.sat then used[g.sat] = true end
    if g.past then used[g.past] = true end
  end
  items = {}
  for n = 1, 199 do
    local e = "20." .. n
    local l = labelOf('Executor ' .. e)
    if l and (looks(l) or l:find("Pastel", 1, true)) then
      items[#items + 1] = { n, l, used[e] and "ColorPick : GARDER" or "" }
    end
  end
  total = total + report("Executors page 20", "Executor 20.", items)
  items = {}
  for n = 1, 3000 do
    local l = labelOf('Sequence ' .. n)
    if l and looks(l) then items[#items + 1] = { n, l, "" } end
  end
  total = total + report("Séquences (vérifier : celles des executors à GARDER servent à ColorPick)", "Sequence ", items)
  -- presets couleur
  items = {}
  local lo, hi = tonumber(getv("PK_FXLO")), tonumber(getv("PK_FXHI"))
  for n = 1, 2000 do
    local l = labelOf('Preset 4.' .. n)
    if l and (looks(l) or l:sub(1, 3) == "CP ") then
      local keep = (n == lo or n == hi or n == FX_BUMP_PRESET or (n >= FX_PRESET_BASE and n <= FX_PRESET_BASE + 30))
      items[#items + 1] = { n, l, keep and "ColorPick (layout FX) : GARDER" or "" }
    end
  end
  total = total + report("Presets couleur", "Preset 4.", items)
  -- images qui ne sont pas à ColorPick
  items = {}
  for n = 1, 20000 do
    local h = gma.show.getobj.handle('Image ' .. n)
    if h then
      local l = tostring(gma.show.getobj.label(h) or "")
      if not mineImage(l) then items[#items + 1] = { n, l, "" } end
    end
    if n % 2000 == 0 then gma.sleep(0.01) end
  end
  total = total + report("Images (toutes celles qui ne sont pas à ColorPick)", "Image ", items)
  gma.gui.msgbox('ColorPick - ancien color picker',
    total .. " objets listés dans le Command Line Feedback (layouts, macros, executors,\n"
    .. "séquences, presets couleur, images).\n\n"
    .. "Ceux marqués GARDER servent à ColorPick.\n"
    .. "Envoie la liste : on décide ensemble quoi supprimer.\n\n"
    .. "Rien n'a été modifié.")
end

-- CLEANOLD : supprime les restes de l'ancien ColorPicker v11, après confirmation.
-- Seulement des objets reconnus par leur nom, jamais ce que ColorPick utilise :
--   Layout 5 "Color Picker" ; macros "lowFX ..." / "highFX ..." / "Delete Color Picker"
--   (hors macros de ColorPick) ; executors de la page 20 "Colors ..." / "Pastel ..."
--   qui ne sont plus dans les groupes de ColorPick ; images du v11 (noms "... Empty",
--   "... Full", "LED INT/EXT/TOTEM/SIDE ...", "lowFX/highFX ..." ; pas les images
--   "off_", "on_", "wing_", "Block_"... encore utilisées). Les séquences ne sont PAS touchées : leurs
--   propriétés sont affichées pour préparer l'étape suivante.
local OLDV11 = {
  -- (pas "off_", "on_", "wing_", "Block_", ".1_", "1s_" : encore utilisées sur un layout)
  img = { "Empty", "Full", "^LED INT ", "^LED EXT ", "^LED TOTEM ", "^LED SIDE ", "^lowFX ", "^highFX " },
}
function OLDV11.isImg(l)
  if l:find("Empty", 1, true) or l:find("Full", 1, true) then
    return l:match("^[%a ]+ Empty") or l:match("^[%a ]+ Full")
  end
  for _, p in ipairs(OLDV11.img) do
    if p:sub(1, 1) == "^" and l:find(p) then return true end
  end
  return false
end
ACT.CLEANOLD = function()
  local F = gma.feedback
  local handle, label = gma.show.getobj.handle, gma.show.getobj.label
  local function lab(o) local h = handle(o); return h and tostring(label(h) or "") or nil end
  local list, shown = {}, {}
  local function add(cmdline, what) list[#list + 1] = cmdline; shown[#shown + 1] = what end
  -- layout 5 du v11
  for n = 1, 300 do
    local l = lab('Layout ' .. n)
    if l == "Color Picker" and n ~= LAYOUT_ID and n ~= FX_LAYOUT_ID and n ~= FXG.LAYOUT then
      add('Delete Layout ' .. n .. ' /nc', 'Layout ' .. n .. ' "' .. l .. '"')
    end
  end
  -- macros du v11
  local CPM = function(n) return (n >= MBASE + 1 and n <= MBASE + 55) or (n >= MBASE + 61 and n <= FX_MLAST)
    or (n >= XM.FIRST and n <= XM.LAST) or (n >= FXG.M and n <= FXG.MOFF) end
  for n = 1, 10000 do
    local l = not CPM(n) and lab('Macro 1.' .. n)
    if l and (l:find("^lowFX ") or l:find("^highFX ") or l == "Delete Color Picker") then
      add('Delete Macro 1.' .. n .. ' /nc', 'Macro ' .. n .. ' "' .. l .. '"')
    end
    if n % 2000 == 0 then gma.sleep(0.01) end
  end
  -- executors de la page 20 qui ne servent plus
  local used = {}
  for _, g in ipairs(GROUPS) do
    if g.sat then used[g.sat] = true end
    if g.past then used[g.past] = true end
  end
  for n = 101, 199 do
    local e = "20." .. n
    local l = lab('Executor ' .. e)
    if l and not used[e] and (l:find("^Colors ") or l:find("^Pastel ")) then
      add('Delete Executor ' .. e .. ' /nc', 'Executor ' .. e .. ' "' .. l .. '"')
    end
  end
  -- images du v11 (jamais celles de ColorPick)
  local nImg, a, b, la, lb = 0, nil, nil, nil, nil
  local function flushImg()
    if a then
      add('Delete Image ' .. a .. (b > a and (' Thru ' .. b) or '') .. ' /nc',
        'Image ' .. a .. (b > a and (' à ' .. b .. ' "' .. la .. '" ... "' .. lb .. '"') or (' "' .. la .. '"')))
    end
  end
  for n = 1, 20000 do
    local h = handle('Image ' .. n)
    local l = h and tostring(label(h) or "")
    if l and not mineImage(l) and OLDV11.isImg(l) then
      nImg = nImg + 1
      if b and n == b + 1 then b, lb = n, l else flushImg(); a, b, la, lb = n, n, l, l end
    end
    if n % 2000 == 0 then gma.sleep(0.01) end
  end
  flushImg()
  F("ColorPick CLEANOLD : à supprimer (" .. #list .. " commandes, dont " .. nImg .. " images) :")
  for _, w in ipairs(shown) do F("    " .. w) end
  -- propriétés d'une séquence et d'un executor (pour l'étape des séquences)
  pcall(function()
    local P = gma.show.property
    for _, o in ipairs({ 'Sequence 41', 'Executor 20.101', 'Executor 20.104' }) do
      local h = handle(o)
      if h and P then
        local t = {}
        for k = 0, P.amount(h) - 1 do t[#t + 1] = tostring(P.name(h, k)) .. "=" .. tostring(P.get(h, k)) end
        F("  propriétés " .. o .. " : " .. concat(t, " | "))
      end
    end
  end)
  if #list == 0 then
    gma.gui.msgbox('ColorPick CLEANOLD', "Aucun reste de l'ancien ColorPicker trouvé.")
    return
  end
  if not gma.gui.confirm('ColorPick CLEANOLD',
      "Supprimer les restes de l'ancien ColorPicker ?\n\n"
      .. #list .. " suppressions (dont " .. nImg .. " images) : la liste exacte est dans le\n"
      .. "Command Line Feedback. Les séquences ne sont pas touchées.\n\n"
      .. "Conseil : enregistre une copie du show avant (Backup > Save Show As).") then
    F("ColorPick CLEANOLD : annulé, rien n'a été supprimé.")
    return
  end
  sendList(list)
  F("ColorPick CLEANOLD : terminé.")
  gma.gui.msgbox('ColorPick CLEANOLD', #list .. " suppressions faites (dont " .. nImg .. " images).\n"
    .. "Les séquences \"Colors ...\" restent : prochaine étape.")
end

-- TRIM : allège le pool. Retire les images de ColorPick qui n'ont pas besoin d'y
-- rester : paires non précalculées (elles reviennent à l'affichage, par le cache) et
-- restes d'anciennes versions. Seulement des images "CP ..." de la plage de ColorPick
-- (IMAGES+1 à la fin des paires), après confirmation. Les fichiers de importexport ne
-- sont pas touchés. Puis importe les images permanentes qui manquent.
ACT.TRIM = function()
  local handle, label = gma.show.getobj.handle, gma.show.getobj.label
  local keep = {}
  for _, id in ipairs(PAIR.pinned()) do for s = 0, 2 do keep[id + s] = true end end
  local del, runs = 0, {}
  local a, b = nil, nil
  -- jamais la zone de base (IMAGES+1 à +1000) : seulement les paires et au-delà
  for n = IBASE + 1001, IMG_LAST do
    local h = not keep[n] and handle('Image ' .. n)
    if h and mineImage(tostring(label(h) or "")) then
      del = del + 1
      if b and n == b + 1 then b = n else
        if a then runs[#runs + 1] = { a, b } end
        a, b = n, n
      end
    end
    if n % 2000 == 0 then gma.sleep(0.01) end
  end
  if a then runs[#runs + 1] = { a, b } end
  if del == 0 then
    createImages(true)
    gma.gui.msgbox('ColorPick TRIM', "Rien à retirer : le pool ne contient que les images permanentes de ColorPick.")
    return
  end
  if not gma.gui.confirm('ColorPick TRIM',
      "Retirer " .. del .. " images de ColorPick du pool ?\n\n"
      .. "Ce sont les boutons à deux couleurs non précalculés (ils reviennent tout seuls\n"
      .. "quand ils s'affichent) et des restes d'anciennes versions.\n"
      .. "Seulement des images \"CP ...\" des numéros " .. (IBASE + 1001) .. " à " .. IMG_LAST .. ".\n"
      .. "Les fichiers de importexport ne sont pas touchés.") then return end
  local list = {}
  for _, r in ipairs(runs) do
    list[#list + 1] = 'Delete Image ' .. r[1] .. (r[2] > r[1] and (' Thru ' .. r[2]) or '') .. ' /nc'
  end
  sendList(list)
  resetDisplayCache()
  createImages(true)        -- images permanentes absentes (import refusé quand le pool était plein)
  gma.feedback("ColorPick TRIM : " .. del .. " images retirées du pool (" .. #list .. " commandes)")
  gma.gui.msgbox('ColorPick TRIM', del .. " images retirées du pool.\n"
    .. "Les autres boutons à deux couleurs s'importeront à l'affichage (au plus "
    .. PAIR.CAP .. " images en cache, réglage cache_paires).")
end

-- DIAG : affiche dans le Command Line Feedback ce que le plugin voit (dépannage)
ACT.DIAG = function()
  local function lab(o)
    local h = gma.show.getobj.handle(o)
    return h and ('"' .. tostring(gma.show.getobj.label(h) or "") .. '"') or "absent"
  end
  local F = gma.feedback
  F("ColorPick " .. tostring(CP_VERSION) .. " DIAG ---------------- show : " .. tostring(gma.show.getvar("SHOWFILE")))
  F("réglages : " .. tostring(CFG.used or "aucun fichier trouvé") .. (CFG.copied and (" (copié depuis " .. CFG.copied .. ")") or "")
    .. " ; PATH = " .. tostring(gma.show.getvar('PATH')) .. " ; rangées FX : " .. #FXG.rows)
  F("Macro " .. (MBASE + 1) .. " " .. lab('Macro 1.' .. (MBASE + 1)) .. " -> layout principal "
    .. (installed(MBASE + 1, GROUPS[1].name) and "reconnu" or "NON reconnu"))
  F("Macro " .. (MBASE + 61) .. " " .. lab('Macro 1.' .. (MBASE + 61)) .. " -> layout FX "
    .. (installed(MBASE + 61, "FX1 ") and "reconnu" or "NON reconnu"))
  F("Layout " .. LAYOUT_ID .. " " .. lab('Layout ' .. LAYOUT_ID) .. " ; Layout " .. FX_LAYOUT_ID .. " " .. lab('Layout ' .. FX_LAYOUT_ID))
  F("LOAD=" .. getv("PK_LOAD") .. " MODE=" .. geti("PK_MODE", 1) .. " CIBLE=" .. geti("PK_TGT", 1)
    .. " FADE=" .. getv("PK_FADE") .. " PRECALC=" .. getv("PK_PRECALC") .. " images=" .. tostring(USE_IMAGES))
  for i, g in ipairs(GROUPS) do
    F(string.format("%d %s : sel=%s A=%d B=%d M=%d | seq %s %s | pastel %s %s | image %s",
      i, g.name, isSel(i) and "OUI" or "non", getS(i, "A"), getS(i, "B"), getS(i, "M"),
      g.sat, lab('Executor ' .. g.sat), tostring(g.past or "-"), g.past and lab('Executor ' .. g.past) or "",
      lab('Image ' .. GB.DST[i])))
  end
  F("Image " .. (IBASE + 1) .. " " .. lab('Image ' .. (IBASE + 1)) .. " ; paire " .. PAIR.base[1] .. " " .. lab('Image ' .. PAIR.base[1])
    .. " ; derniere " .. PAIR.last .. " " .. lab('Image ' .. PAIR.last))
  -- pool d'images : combien, à qui, et la taille de quelques-unes
  local cp, other, firstOther = 0, 0, {}
  for id = 1, 12000 do
    local h = gma.show.getobj.handle('Image ' .. id)
    if h then
      local l = tostring(gma.show.getobj.label(h) or "")
      if l:sub(1, 3) == "CP " then cp = cp + 1
      else
        other = other + 1
        if #firstOther < 6 then firstOther[#firstOther + 1] = id .. ' "' .. l .. '"' end
      end
    end
  end
  F("Pool images : " .. cp .. " de ColorPick, " .. other .. " autres" .. (other > 0 and (" (ex. " .. table.concat(firstOther, ", ") .. ")") or ""))
  local P = gma.show.property
  for _, id in ipairs({ IBASE + 1, PAIR.base[1], GB.DST[1] }) do
    local h = gma.show.getobj.handle('Image ' .. id)
    if h and P and P.amount then
      local t = {}
      for k = 0, P.amount(h) - 1 do t[#t + 1] = tostring(P.name(h, k)) .. "=" .. tostring(P.get(h, k)) end
      F("Image " .. id .. " : " .. table.concat(t, " "))
    end
  end
  -- test d'une copie : le bouton du groupe 1 reçoit l'image Blanc du groupe
  local before = lab('Image ' .. GB.DST[1])
  gma.cmd("Copy Image " .. (GB.COL[1] + 3) .. " At Image " .. GB.DST[1] .. " /m")
  F("Test copie Image " .. (GB.COL[1] + 3) .. " -> " .. GB.DST[1] .. " : avant " .. before .. " / après " .. lab('Image ' .. GB.DST[1]))
  SHOWN[GB.DST[1]] = nil
  F("ColorPick DIAG fin ----------------")
end
-- LOOKS : relit les looks $PK_L1..8 du show (après des SetVar tapés ou collés à la
-- main) et rallume les boutons des looks présents
ACT.LOOKS = function()
  local bits, n = {}, 0
  for k = 1, NLOOK do
    LOOKS[k] = nil
    local ok = loadLook(k) and true or false
    bits[k] = ok and "1" or "0"
    if ok then n = n + 1 end
  end
  setv("PK_LK", concat(bits))
  gma.feedback("ColorPick : " .. n .. " looks chargés")
end
-- STORE : arme l'enregistrement ; le prochain clic sur un look l'enregistre
ACT.ST = function() setv("PK_STORE", getv("PK_STORE") == "1" and 0 or 1) end
NUM.K = function(n)
  if n < 1 or n > NLOOK or n ~= math.floor(n) then return end
  if getv("PK_STORE") == "1" then
    storeLook(n)
    setv("PK_STORE", 0)
    setv("PK_LCUR", n)
  else
    recallLook(n)
  end
end

-- ---------- paire harmonieuse ----------
-- HARMO tire une paire au hasard pour les groupes sélectionnés :
--   DÉGRADÉ  : deux couleurs voisines (GRAD_PAIRS), dans un sens au hasard
--   ODD/EVEN : deux couleurs complémentaires (début de ODD_PAIRS)
--   UNI      : l'une ou l'autre liste ; les groupes prennent A, B, A, B...
-- Ce sont les paires précalculées par PRECALC : elles partent en simple Goto.
local HARM = { {}, {}, {} }
for _, p in ipairs(GRAD_PAIRS) do HARM[2][#HARM[2] + 1] = p; HARM[1][#HARM[1] + 1] = p end
for k = 1, math.min(9, #ODD_PAIRS) do HARM[3][#HARM[3] + 1] = ODD_PAIRS[k]; HARM[1][#HARM[1] + 1] = ODD_PAIRS[k] end
pcall(math.randomseed, os.time())
ACT.H = function()
  local mode = geti("PK_MODE", 1)
  local delay, wings = geti("PK_DELAY", 1), geti("PK_WINGS", 0)
  local list = HARM[mode] or HARM[1]
  local idx = math.random(#list)
  if idx == HARM.last and #list > 1 then idx = idx % #list + 1 end   -- jamais deux fois la même
  HARM.last = idx
  local a, b = list[idx][1], list[idx][2]
  if math.random() < 0.5 then a, b = b, a end
  local k = 0
  for i = 1, NG do
    if isSel(i) then
      k = k + 1
      setS(i, "M", mode); setS(i, "D", delay); setS(i, "W", wings)
      if mode == 1 then
        local c = (k % 2 == 1) and a or b
        setS(i, "A", c); setS(i, "B", c)
      else
        setS(i, "A", a); setS(i, "B", b)
      end
      applyGroup(i)
    end
  end
  if k > 0 then setv("PK_LCUR", 0) end
end

-- CUT / FADE : changement de couleur sec ou en fondu (FADE_TIME), pour les clics suivants
ACT.F = function() setv("PK_FADE", getv("PK_FADE") == "1" and 0 or 1) end
ACT.TA = function() setv("PK_TGT", 1) end
ACT.TB = function() setv("PK_TGT", 2) end
ACT.P = function()        -- pastel global : réapplique tous les groupes
  if isLoad() then
    setv("PK_QPASTEL", pastelState() and 0 or 1)
    for i = 1, NG do if getS(i, "A") > 0 then ensurePending(i) end end
  else
    setv("PK_PASTEL", getv("PK_PASTEL") == "1" and 0 or 1)
  end
  for i = 1, NG do applyGroup(i) end
  setv("PK_LCUR", 0)
end
ACT.A = function() for i = 1, NG do setv(K.SEL[i], 1) end end
ACT.N = function()
  for i = 1, NG do setv(K.SEL[i], 0) end
  setv("PK_FOCUS", 0)
end

-- ---------- réglages : RELOAD et CONFIG ----------
-- RELOAD : relit le plugin (et donc plugins/ColorPick_config.txt) sans réimporter.
function CFG.reload()
  local src = debug and debug.getinfo and debug.getinfo(1, 'S').source
  local path = (src and src:sub(1, 1) == '@') and src:sub(2) or (gma.show.getvar('PATH') .. '/plugins/ColorPick.lua')
  local f, e = loadfile(path)
  if not f then return false, tostring(e) end
  local ok, e2 = pcall(f)
  if not ok then return false, tostring(e2) end
  return true
end
ACT.RELOAD = function()
  local ok, e = CFG.reload()
  if ok then gma.feedback("ColorPick " .. tostring(CP_VERSION) .. " : plugin et réglages rechargés")
  else gma.gui.msgbox('ColorPick', "Rechargement impossible :\n" .. e .. "\n\nRéimporte le plugin dans le pool.") end
end

local function FXG_LAYOUT_TXT() return tostring(FXG.LAYOUT or 22) end
-- ce qu'il faut relancer après un changement de réglages
function CFG.todo(changed)
  local t = {}
  if changed.names or changed.colors then
    t[#t + 1] = "- IMAGES puis REMACRO : boutons et macros des groupes / couleurs"
  end
  if changed.groups or changed.colors then
    t[#t + 1] = "- SETUP, puis PRECALC et FXINSTALL si tu les utilises"
    if changed.count then t[#t + 1] = "- les looks enregistrés sont à refaire" end
  elseif changed.setup then
    t[#t + 1] = "- SETUP (et PRECALC si tu l'utilises) : delay / pastel dans les cues"
  end
  if changed.nums then
    t[#t + 1] = "- numéros changés : relance le plugin depuis le pool pour installer aux"
    t[#t + 1] = "  nouveaux numéros ; les anciens objets restent, supprime-les à la main"
  end
  if changed.fx then t[#t + 1] = "- FXGINSTALL : rangées FX (layout " .. FXG_LAYOUT_TXT() .. ")" end
  if changed.dims then t[#t + 1] = "- REFRESH DIM : réécrire les séquences de dimmer" end
  if changed.bumps then t[#t + 1] = "- REFRESH BUMP : réécrire les bumps" end
  if #t == 0 then t[1] = "- rien : c'est appliqué tout de suite" end
  return concat(t, "\n")
end

-- écrit le fichier de réglages ; renvoie true ou false, erreur
function CFG.write(text)
  local f = io.open(CFG.path(), 'w')
  if not f then return false, "écriture impossible : " .. CFG.path() end
  f:write(text); f:close()
  return true
end

-- AUTO : lit le show (groupes, séquences DIM / BUMP, effets FX COLOR / FX DIM) et prépare
-- un fichier de réglages pré-rempli, ColorPick_config_auto.txt, à côté du fichier actuel.
-- Rien n'est modifié dans le show. Les sections vides sont remplies directement ; ailleurs,
-- les trouvailles sont ajoutées en commentaires "#+ ..." (enlever "#+ " pour les activer).
-- Le fichier proposé remplace les réglages seulement après confirmation (ancien gardé en .bak).
CFG.AUTO_STOP = { dim = 1, dimmer = 1, dimmers = 1, bump = 1, bumps = 1, seq = 1, sequ = 1, fx = 1,
  ["<<"] = 1, [">>"] = 1, ["<>"] = 1, all = 1, tout = 1, tous = 1, ["-"] = 1, ["/"] = 1 }
function CFG.autoWords(label)
  local t = {}
  for w in tostring(label or ""):lower():gsub("[_%-/|()%[%]]", " "):gmatch("%S+") do
    if not CFG.AUTO_STOP[w] then t[#t + 1] = w end
  end
  return t
end
-- groupe dont le nom partage le plus de mots avec le libellé (nil si aucun ou égalité)
function CFG.autoGuess(label, groups)
  local words, best, bs, tie = CFG.autoWords(label), nil, 0, false
  if #words == 0 then return nil end
  for _, g in ipairs(groups) do
    local gw, sc = {}, 0
    for _, w in ipairs(CFG.autoWords(g.label)) do gw[w] = true end
    for _, w in ipairs(words) do if gw[w] then sc = sc + 1 end end
    if sc > bs then best, bs, tie = g, sc, false elseif sc == bs and sc > 0 then tie = true end
  end
  if tie then return nil end
  return best
end
function CFG.autoScan()
  local handle, lab = gma.show.getobj.handle, gma.show.getobj.label
  local function scan(kind, max)
    local t = {}
    for n = 1, max do
      local h = handle(kind .. ' ' .. n)
      if h then t[#t + 1] = { n = n, label = tostring(lab(h) or "") } end
    end
    return t
  end
  return { groups = scan('Group', 999), seqs = scan('Sequence', 2000), effects = scan('Effect', 999) }
end
function CFG.autoInsert(text, sec, lines)
  if #lines == 0 then return text end
  local a = text:find("\n%[" .. sec .. "%]\n")
  if not a then return text .. "\n" .. table.concat(lines, "\n") .. "\n" end
  local b = text:find("\n\n%[", a + 2)
  local block = table.concat(lines, "\n")
  if not b then return text:gsub("\n*$", "") .. "\n" .. block .. "\n" end
  return text:sub(1, b) .. block .. "\n" .. text:sub(b + 1)
end
ACT.AUTO = function()
  local handle = gma.show.getobj.handle
  gma.feedback("ColorPick AUTO : lecture du show...")
  local t0 = os.time()
  local S = CFG.autoScan()
  gma.feedback(string.format("ColorPick AUTO : %d groupes, %d séquences, %d effets lus en %d s",
    #S.groups, #S.seqs, #S.effects, os.time() - t0))
  local rep, add = {}, { groupes = {}, fx = {}, dimmers = {}, bumps = {} }
  -- groupes : ceux de la config qui n'existent plus, et les autres groupes du show
  local used, usedE, bad = {}, {}, {}
  for _, g in ipairs(GROUPS) do
    usedE[g.sat] = true; if g.past then usedE[g.past] = true end
    local gn = tostring(g.grp):gsub('"', '')
    if handle('Group ' .. g.grp) then used[gn] = true else bad[#bad + 1] = g.name .. " (groupe " .. gn .. ")" end
  end
  local page = (GROUPS[1] and GROUPS[1].sat:match("^(%d+)%.")) or "20"
  local function freeE(lo, hi)
    for n = lo, hi do
      local e = page .. "." .. n
      if not usedE[e] and not handle('Executor ' .. e) then usedE[e] = true; return e end
    end
    return "?"
  end
  local ng = 0
  for _, g in ipairs(S.groups) do
    if not used[tostring(g.n)] and not used[g.label] and ng < 40 then
      ng = ng + 1
      add.groupes[#add.groupes + 1] = string.format("#+ %s | %d | %s |  | ", g.label ~= "" and g.label or ("Groupe " .. g.n), g.n, freeE(101, 110))
    end
  end
  if #add.groupes > 0 then
    table.insert(add.groupes, 1, "# Groupes du show pas encore dans ColorPick (enlever \"#+ \" pour en ajouter un ; séquence page.executor libre proposée, \"?\" = à choisir) :")
  end
  if #bad > 0 then
    table.insert(add.groupes, 1, "# ATTENTION, groupe introuvable dans le show : " .. table.concat(bad, ", "))
  end
  rep[#rep + 1] = string.format("Groupes : %d dans les réglages (%d introuvable(s)%s), %d autres proposés en commentaire",
    #GROUPS, #bad, #bad > 0 and (" : " .. table.concat(bad, ", ")) or "", ng)
  -- dimmers / bumps : séquences dont le nom contient DIM / BUMP
  local known = { dimmers = {}, bumps = {} }
  for _, x in ipairs(REF.dims) do for _, q in ipairs(x.seqs) do known.dimmers[q] = true end end
  for _, x in ipairs(REF.bumps) do for _, q in ipairs(x.seqs) do known.bumps[q] = true end end
  local fxSeq = {}
  for _, r in ipairs(FXG.rows) do if r.ec then fxSeq[r.ec] = true end; if r.ed then fxSeq[r.ed] = true end end
  local newRef = { dimmers = {}, bumps = {} }
  for _, q in ipairs(S.seqs) do
    local l = q.label:lower()
    local kind = (l:find("bump", 1, true) and "bumps") or ((l:match("%f[%w]dim") and not l:match("%f[%w]fx%f[%W]")) and "dimmers") or nil
    if kind and not known[kind][q.n] and not fxSeq[q.n] and not known.dimmers[q.n] and not known.bumps[q.n] then
      local g = CFG.autoGuess(q.label, S.groups)
      local x = { name = q.label:gsub("[|#]", " "), grp = g and tostring(g.n) or "?", seqs = { q.n }, opt = {} }
      newRef[kind][#newRef[kind] + 1] = x
    end
  end
  local lists = { dimmers = REF.dims, bumps = REF.bumps }
  local saved = { dims = REF.dims, bumps = REF.bumps }
  local fill = {}
  for _, k in ipairs({ "dimmers", "bumps" }) do
    local n, guessed = #newRef[k], 0
    for _, x in ipairs(newRef[k]) do if x.grp ~= "?" then guessed = guessed + 1 end end
    if #lists[k] == 0 and n > 0 then
      fill[k] = newRef[k]     -- section vide : remplie directement
      rep[#rep + 1] = string.format("[%s] : %d séquence(s) ajoutée(s), groupe trouvé pour %d (\"?\" = à compléter)", k, n, guessed)
    else
      for _, x in ipairs(newRef[k]) do add[k][#add[k] + 1] = "#+ " .. CFG.refLine(x) end
      if n > 0 then table.insert(add[k], 1, "# Autres séquences " .. (k == "dimmers" and "DIM" or "BUMP") .. " du show (enlever \"#+ \" pour les ajouter) :") end
      rep[#rep + 1] = string.format("[%s] : %d dans les réglages, %d autre(s) proposée(s) en commentaire", k, #lists[k], n)
    end
  end
  -- FX : effets "FX COLOR <nom>" / "FX DIM <nom>"
  local fxk, eff = {}, {}
  for _, r in ipairs(FXG.rows) do fxk[r.name:lower()] = true; if r.c then eff[r.c] = true end; if r.d then eff[r.d] = true end end
  local pairs_, order = {}, {}
  for _, e in ipairs(S.effects) do
    local w, nm = e.label:match("^[Ff][Xx]%s+(%a+)%s+(.+)$")
    w = w and w:upper()
    if (w == "COLOR" or w == "DIM") and not eff[e.n] then
      nm = CFG.trim(nm:gsub('[,:"|#]', " "))
      if not pairs_[nm] then pairs_[nm] = {}; order[#order + 1] = nm end
      pairs_[nm][w == "COLOR" and "c" or "d"] = pairs_[nm][w == "COLOR" and "c" or "d"] or e.n
    end
  end
  local newFx = {}
  for _, nm in ipairs(order) do
    if not fxk[nm:lower()] then newFx[#newFx + 1] = { name = nm, c = pairs_[nm].c, d = pairs_[nm].d } end
  end
  local fxRows = FXG.rows
  if #FXG.rows == 0 and #newFx > 0 then
    fxRows = {}
    for i = 1, math.min(8, #newFx) do fxRows[i] = newFx[i] end
    rep[#rep + 1] = string.format("[fx] : %d rangée(s) ajoutée(s) depuis les effets FX COLOR / FX DIM", #fxRows)
  else
    for _, r in ipairs(newFx) do add.fx[#add.fx + 1] = "#+ " .. CFG.fxLine(r) end
    if #newFx > 0 then table.insert(add.fx, 1, "# Autres effets FX COLOR / FX DIM du show (enlever \"#+ \" pour les ajouter) :") end
    rep[#rep + 1] = string.format("[fx] : %d rangée(s), %d autre(s) proposée(s) en commentaire", #FXG.rows, #newFx)
  end
  -- texte proposé
  REF.dims, REF.bumps = fill.dimmers or REF.dims, fill.bumps or REF.bumps
  local ok, text = pcall(CFG.text, CFG.cur, GROUPS, COLORS, fxRows)
  REF.dims, REF.bumps = saved.dims, saved.bumps
  if not ok then gma.gui.msgbox('ColorPick AUTO', "Erreur : " .. tostring(text)); return end
  text = text:gsub("^# ColorPick %- réglages", "# ColorPick - réglages (proposés par AUTO le " .. os.date("%d/%m/%Y %H:%M") .. ")")
  for _, k in ipairs({ "groupes", "fx", "dimmers", "bumps" }) do text = CFG.autoInsert(text, k, add[k]) end
  local chk, e = CFG.parse(text)
  if not chk then gma.gui.msgbox('ColorPick AUTO', "Fichier proposé invalide (" .. e .. ") : rien n'a été écrit."); return end
  local main = CFG.path()
  local autoPath = main:gsub("[^/\\]+$", "") .. "ColorPick_config_auto.txt"
  local f = io.open(autoPath, 'w')
  if f then f:write(text); f:close() end
  local msg = table.concat(rep, "\n") .. "\n\nFichier proposé : " .. autoPath
  if not gma.gui.confirm('ColorPick AUTO', msg .. "\n\nRemplacer les réglages actuels par ce fichier ?\n(l'ancien est gardé dans ColorPick_config.bak ; rien n'est modifié dans le show)") then
    gma.gui.msgbox('ColorPick AUTO', "Réglages inchangés.\nRelis / modifie " .. autoPath .. ",\npuis renomme-le en " .. CFG.FILE .. " et lance RELOAD.")
    return
  end
  local old = io.open(main, 'r')
  if old then
    local o = old:read('*a'); old:close()
    local b = io.open(main:gsub("%.txt$", "") .. ".bak", 'w')
    if b then b:write(o); b:close() end
  end
  local w, we = CFG.write(text)
  if not w then gma.gui.msgbox('ColorPick AUTO', we); return end
  local rok, re = CFG.reload()
  gma.gui.msgbox('ColorPick AUTO', "Réglages enregistrés" .. (rok and " et rechargés." or (" ; rechargement impossible : " .. tostring(re)))
    .. "\n\nÀ compléter : les \"?\" (groupes non devinés) dans [dimmers] / [bumps].\n"
    .. "Ensuite : REFRESH DIM, REFRESH BUMP, FXGINSTALL ; RESETUP si des groupes ont changé.")
end

-- CONFIG : modifie les réglages depuis la console (fenêtres de saisie), les enregistre
-- dans plugins/ColorPick_config.txt et recharge le plugin.
ACT.CONFIG = function()
  if not gma.textinput then
    gma.gui.msgbox('ColorPick', "Pas de saisie de texte disponible : modifie plugins/" .. CFG.FILE .. " puis RELOAD.")
    return
  end
  local v = {}
  for k, x in pairs(CFG.cur) do v[k] = x end
  local groups, colors = {}, {}
  for i, g in ipairs(GROUPS) do groups[i] = CFG.parseGroup(CFG.groupLine(g)) end
  for i, c in ipairs(COLORS) do colors[i] = CFG.parseColor(CFG.colorLine(c)) end
  local fx, dims, bumps = {}, {}, {}
  for i, r in ipairs(FXG.rows) do fx[i] = CFG.parseFx(CFG.fxLine(r)) end
  for i, x in ipairs(REF.dims) do dims[i] = CFG.parseRef(CFG.refLine(x)) end
  for i, x in ipairs(REF.bumps) do bumps[i] = CFG.parseRef(CFG.refLine(x)) end
  local changed, any = {}, false
  local function ask(title, val)
    local r = gma.textinput(title, val)
    if r == nil then return nil end
    return CFG.trim(tostring(r))
  end
  local function err(m) gma.gui.msgbox('ColorPick CONFIG', m) end
  gma.gui.msgbox('ColorPick CONFIG', "Codes à taper ensuite :\n\n"
    .. "G1 à G" .. #groups .. " : modifier un groupe      G+ : ajouter un groupe\n"
    .. "C1 à C14 : modifier une couleur\n"
    .. "FADE, DELAY, BLANC : fondu, delay, blanc du pastel\n"
    .. "NUM : numéros réservés (macros, images, layouts, presets...)\n"
    .. "F1 à F" .. math.max(#fx, 1) .. " : rangée FX (layout 22)      F+ : ajouter\n"
    .. "D1 à D" .. math.max(#dims, 1) .. " : séquence de dimmer      D+ : ajouter\n"
    .. "B1 à B" .. math.max(#bumps, 1) .. " : bump                   B+ : ajouter\n"
    .. "DIM : niveau des dimmers     BUMP : réglages communs des bumps\n"
    .. "LISTE : voir les lignes actuelles      (\"-\" dans une ligne = la supprimer)\n"
    .. "Rien (Entrée) : terminer et enregistrer")
  while true do
    local code = ask("ColorPick CONFIG : code ? (vide = fini)", "")
    if not code or code == "" then break end
    code = code:upper()
    local gi, ci = tonumber(code:match("^G(%d+)$")), tonumber(code:match("^C(%d+)$"))
    if gi and groups[gi] then
      local l = ask("Groupe " .. gi .. " : nom | groupe | séquence | pastel | options   (- = supprimer)", CFG.groupLine(groups[gi]))
      if l == "-" then
        if #groups > 1 then
          table.remove(groups, gi); changed.groups = true; changed.names = true; changed.count = true; any = true
        else err("Il faut garder au moins un groupe.") end
      elseif l and l ~= "" then
        local g, e = CFG.parseGroup(l)
        if g then
          if g.name ~= groups[gi].name then changed.names = true end
          groups[gi] = g; changed.groups = true; any = true
        else err("Groupe " .. gi .. " : " .. e) end
      end
    elseif code == "G+" then
      if #groups >= 10 then err("10 groupes au plus.") else
        local l = ask("Nouveau groupe : nom | groupe | séquence | pastel | options", "NOUVEAU | 1 | 20.111 |  | ")
        if l and l ~= "" then
          local g, e = CFG.parseGroup(l)
          if g then
            groups[#groups + 1] = g; changed.groups = true; changed.names = true; changed.count = true; any = true
          else err("Nouveau groupe : " .. e) end
        end
      end
    elseif ci and colors[ci] then
      local l = ask("Couleur " .. ci .. " : nom | R | G | B | blanc | RGB roue (option)", CFG.colorLine(colors[ci]))
      if l and l ~= "" then
        local c, e = CFG.parseColor(l)
        if c then colors[ci] = c; changed.colors = true; any = true else err("Couleur " .. ci .. " : " .. e) end
      end
    elseif code == "FADE" or code == "DELAY" or code == "BLANC" then
      local key = ({ FADE = "FADE_TIME", DELAY = "DELAY_TIME", BLANC = "PASTEL_W" })[code]
      local lim = ({ FADE = 60, DELAY = 60, BLANC = 100 })[code]
      local l = ask(({ FADE = "Durée du fondu FADE (s)", DELAY = "Durée de la vague de delay (s)", BLANC = "% de blanc ajouté en pastel" })[code], tostring(v[key]))
      if l and l ~= "" then
        local x = num(l, 0, lim)
        if x then
          v[key] = x; any = true
          if code ~= "FADE" then changed.setup = true end
        else err(code .. " : nombre de 0 à " .. lim) end
      end
    elseif code == "NUM" then
      for _, k in ipairs(CFG.KEYS) do
        if k[1] == "numeros" then
          local x = v[k[3]]
          local cur = (k[4] == "opt" and (x and tostring(x) or "")) or (k[4] == "range" and (x[1] .. "-" .. x[2])) or tostring(x)
          local l = ask(k[2] .. " : " .. k[6], cur)
          if l == nil then break end
          if l ~= cur then
            local r, e = CFG.parse("[numeros]\n" .. k[2] .. " = " .. l)
            if r then v[k[3]] = r.values[k[3]]; changed.nums = true; any = true
            else err(k[2] .. " : " .. e:gsub("^ligne %d+ : ", "")) end
          end
        end
      end
    elseif code == "LISTE" or code == "L" then
      local t = { "GROUPES" }
      for i, g in ipairs(groups) do t[#t + 1] = "G" .. i .. "  " .. CFG.groupLine(g) end
      t[#t + 1] = ""; t[#t + 1] = "FX"
      for i, r in ipairs(fx) do t[#t + 1] = "F" .. i .. "  " .. CFG.fxLine(r) end
      t[#t + 1] = ""; t[#t + 1] = "DIMMERS (niveau " .. v.DIM_LEVEL .. " %)"
      for i, x in ipairs(dims) do t[#t + 1] = "D" .. i .. "  " .. CFG.refLine(x) end
      t[#t + 1] = ""; t[#t + 1] = string.format("BUMPS (niveau %s %%, preset %s, release %s %s s %s)", v.BUMP_LEVEL,
        v.BUMP_PRESET or "aucun", v.BUMP_RELCUE and "oui" or "non", v.BUMP_REL, v.BUMP_TRIG)
      for i, x in ipairs(bumps) do t[#t + 1] = "B" .. i .. "  " .. CFG.refLine(x) end
      gma.gui.msgbox('ColorPick CONFIG', table.concat(t, "\n"))
    elseif code:match("^[FDB]%d+$") or code == "F+" or code == "D+" or code == "B+" then
      local kind, idx = code:sub(1, 1), tonumber(code:match("%d+"))
      local list = ({ F = fx, D = dims, B = bumps })[kind]
      local flag = ({ F = "fx", D = "dims", B = "bumps" })[kind]
      local fmt = kind == "F" and "nom | effet couleur | effet dimmer | séq. couleur | séq. dimmer | blocks=0/2/4/8"
        or "nom | groupe OU projecteurs 211,216 | séquence(s) | options"
      local opts = kind == "B" and "   options : niveau=80 preset=4.130 preset=non release=1.5 release=non trig=go"
        or (kind == "D" and "   option : niveau=80" or "")
      local parse = kind == "F" and CFG.parseFx or CFG.parseRef
      local lineOf = kind == "F" and CFG.fxLine or CFG.refLine
      if idx and not list[idx] then
        err("Il n'y a que " .. #list .. " ligne(s) " .. kind .. " (" .. kind .. "1 à " .. kind .. #list .. ").")
      elseif not idx and kind == "F" and #list >= 8 then
        err("8 rangées FX au plus.")
      else
        local cur = idx and lineOf(list[idx])
          or (kind == "F" and "NOUVEAU | 54 | 55 |  | " or (kind == "D" and "NOUVEAU | 1 | 10" or "NOUVEAU | 1 | 208"))
        local l = ask((idx and (kind .. idx) or "Nouvelle ligne") .. " : " .. fmt .. opts .. (idx and "   (- = supprimer)" or ""), cur)
        if l == "-" and idx then
          table.remove(list, idx); changed[flag] = true; any = true
        elseif l and l ~= "" and l ~= cur then
          local x, e = parse(l)
          if x then
            if idx then list[idx] = x else list[#list + 1] = x end
            changed[flag] = true; any = true
          else err((idx and (kind .. idx) or "Nouvelle ligne") .. " : " .. e) end
        end
      end
    elseif code == "DIM" or code == "BUMP" then
      local sec = code == "DIM" and "dimmers" or "bumps"
      for _, k in ipairs(CFG.KEYS) do
        if k[1] == sec then
          local x = v[k[3]]
          local cur = (k[4] == "bool" and (x and "oui" or "non")) or ((k[4] == "preset" or k[4] == "opt") and (x and tostring(x) or "")) or tostring(x)
          local l = ask(k[2] .. " : " .. k[6], cur)
          if l == nil then break end
          if l ~= cur then
            local r, e = CFG.parse("[" .. sec .. "]\n" .. k[2] .. " = " .. l)
            if r then v[k[3]] = r.values[k[3]]; changed[code == "DIM" and "dims" or "bumps"] = true; any = true
            else err(k[2] .. " : " .. e:gsub("^ligne %d+ : ", "")) end
          end
        end
      end
    elseif code:match("^G%d+$") then
      err("Il n'y a que " .. #groups .. " groupes (G1 à G" .. #groups .. ").")
    else
      err('Code inconnu : "' .. code .. '"')
    end
  end
  if not any then
    if not CFG.loaded and gma.gui.confirm('ColorPick CONFIG', "Aucun changement.\n\nCréer quand même le fichier de réglages plugins/" .. CFG.FILE
        .. "\navec les valeurs actuelles (pour les modifier sur le PC) ?") then
      local ok, e = CFG.write(CFG.text(v, groups, colors, fx, dims, bumps))
      if not ok then err(e) end
    end
    return
  end
  local text = CFG.text(v, groups, colors, fx, dims, bumps)
  local r, e = CFG.parse(text)
  if not r then err("Réglages refusés : " .. e); return end
  if not gma.gui.confirm('ColorPick CONFIG', "Enregistrer dans plugins/" .. CFG.FILE .. " et recharger le plugin ?\n\nEnsuite :\n" .. CFG.todo(changed)) then return end
  local ok, e2 = CFG.write(text)
  if not ok then err(e2); return end
  local rok, e3 = CFG.reload()
  if rok then
    gma.gui.msgbox('ColorPick CONFIG', "Réglages enregistrés et appliqués.\n\nÀ faire maintenant :\n" .. CFG.todo(changed))
  else
    gma.gui.msgbox('ColorPick CONFIG', "Réglages enregistrés, mais rechargement impossible :\n" .. e3 .. "\n\nRéimporte le plugin dans le pool.")
  end
end

-- ---------- RÉGLAGES sur la console : layout de boutons ----------
-- LUA "CP('REGLAGES')" crée le layout RÉGLAGES (23 par défaut) : un bouton par réglage
-- et par ligne (groupes, couleurs, rangées FX, dimmers, bumps), libellé = valeur actuelle.
-- Un clic ouvre la saisie, vérifie, enregistre le fichier, recharge le plugin et met le
-- bouton à jour. Des boutons d'action lancent RELOAD, SETUP, REFRESH DIM...
CFG.UI = { FIRST = MBASE + 261, LAST = MBASE + 390 }
function CFG.UI.val(k)
  local x = CFG.cur[k[3]]
  if k[4] == "bool" then return x and "oui" or "non" end
  if k[4] == "range" then return type(x) == "table" and (x[1] .. "-" .. x[2]) or tostring(x or "") end
  if k[4] == "preset" or k[4] == "opt" then return x and tostring(x) or "-" end
  return tostring(x)
end
function CFG.UI.items()
  local it, U = {}, CFG.UI
  local function add(sec, id, label, r, g, b) it[#it + 1] = { sec = sec, id = id, label = label, col = { r or 30, g or 30, b or 35 } } end
  for _, k in ipairs(CFG.KEYS) do
    if k[1] ~= "fx" and k[1] ~= "dimmers" and k[1] ~= "bumps" then add(k[1], "k:" .. k[1] .. "." .. k[2], k[2] .. " = " .. U.val(k)) end
  end
  for i, g in ipairs(GROUPS) do add("groupes", "g:" .. i, "G" .. i .. " " .. g.name .. " > " .. tostring(g.grp):gsub('"', '') .. " (" .. g.sat .. ")", 90, 70, 0) end
  if #GROUPS < 10 then add("groupes", "+g", "+ groupe", 20, 50, 20) end
  for i, c in ipairs(COLORS) do add("couleurs", "c:" .. i, "C" .. i .. " " .. c[1], c[2], c[3], c[4]) end
  for _, k in ipairs(CFG.KEYS) do if k[1] == "fx" then add("fx", "k:fx." .. k[2], k[2] .. " = " .. U.val(k)) end end
  for i, r in ipairs(FXG.rows) do add("fx", "f:" .. i, "F" .. i .. " " .. r.name .. " (" .. (r.c or "-") .. "/" .. (r.d or "-") .. ")", 20, 60, 90) end
  if #FXG.rows < FXG.MAX then add("fx", "+f", "+ rangée FX", 20, 50, 20) end
  for _, k in ipairs(CFG.KEYS) do if k[1] == "dimmers" then add("dimmers", "k:dimmers." .. k[2], k[2] .. " = " .. U.val(k)) end end
  for i, x in ipairs(REF.dims) do add("dimmers", "d:" .. i, "D" .. i .. " " .. x.name .. " > " .. table.concat(x.seqs, " "), 70, 70, 70) end
  add("dimmers", "+d", "+ dimmer", 20, 50, 20)
  for _, k in ipairs(CFG.KEYS) do if k[1] == "bumps" then add("bumps", "k:bumps." .. k[2], k[2] .. " = " .. U.val(k)) end end
  for i, x in ipairs(REF.bumps) do add("bumps", "b:" .. i, "B" .. i .. " " .. x.name .. " > " .. table.concat(x.seqs, " "), 100, 40, 80) end
  add("bumps", "+b", "+ bump", 20, 50, 20)
  -- presets couleur : EDIT (dans le programmer), SAVE, RESTORE ; * = retouché à la main
  local past = tostring(gma.show.getvar('PK_PPAST') or "") == "1"
  local mod, cur = CFG.PM.list(), tonumber(gma.show.getvar('PK_PEDIT') or "")
  add("presets", "q:jeu", "jeu : " .. (past and "PASTEL" or "SATURÉ"), 100, 40, 80)
  for n, c in ipairs(COLORS) do
    local id = CFG.PM.id(n, past)
    add("presets", "q:" .. n, (id == cur and "> " or "") .. "4." .. id .. " " .. c[1] .. (mod[id] and " *" or ""), c[2], c[3], c[4])
  end
  add("presets", "q:save", "SAVE PRESET" .. (cur and (" 4." .. cur) or ""), 20, 70, 30)
  add("presets", "q:restore", "RESTORE" .. (cur and (" 4." .. cur) or ""), 90, 50, 0)
  add("presets", "q:restoreall", "RESTORE TOUT (*)", 90, 50, 0)
  for _, a in ipairs({ "RELOAD", "SETUP", "IMAGES", "REMACRO", "FXGINSTALL", "REFRESH DIM", "REFRESH BUMP", "AUTO", "REGLAGES" }) do
    add("actions", "a:" .. a, a, 100, 15, 15)
  end
  return it
end
CFG.UI.COLS = { { "general", "numeros" }, { "groupes", "dimmers" }, { "couleurs" }, { "fx" }, { "bumps" }, { "presets" }, { "actions" } }
CFG.UI.TITLES = { general = "GÉNÉRAL", numeros = "NUMÉROS", groupes = "GROUPES", couleurs = "COULEURS", fx = "FX PAR GROUPE",
  dimmers = "DIMMERS", bumps = "BUMPS", presets = "PRESETS COULEUR", actions = "APPLIQUER" }
-- (re)crée macros et layout ; les ids des boutons sont gardés pour savoir si un simple
-- changement de libellé suffit
function CFG.UI.build(ask)
  local U, it = CFG.UI, CFG.UI.items()
  if U.FIRST + #it - 1 > U.LAST then gma.gui.msgbox('ColorPick RÉGLAGES', 'Trop de lignes (' .. #it .. ' boutons, ' .. (U.LAST - U.FIRST + 1) .. ' au plus).'); return end
  local L = CFG.cur.UI_LAYOUT
  local out = {}
  foreign(out, 'Macro 1.', U.FIRST, U.LAST, function(l) return starts(l, "CP ") end)
  foreign(out, 'Layout ', L, L, mineLayout('ColorPick RÉGLAGES'))
  if refuse(out, 'RÉGLAGES') then return end
  if ask and not gma.gui.confirm('ColorPick RÉGLAGES', 'Créer le layout ' .. L .. ' "ColorPick RÉGLAGES" et les macros ' .. U.FIRST .. ' à ' .. (U.FIRST + #it - 1)
    .. ' ?\n\nUn bouton par réglage : clic = modifier, enregistré tout de suite dans ' .. CFG.FILE .. '.') then return end
  cmd('Delete Macro 1.' .. U.FIRST .. ' Thru 1.' .. U.LAST .. ' /nc')
  local ids, o, t = {}, {}, {}
  local pos = {}
  for i, x in ipairs(it) do
    ids[i] = x.id
    createMacro(U.FIRST + i - 1, x.label, 'UI ' .. x.id, x.col[1], x.col[2], x.col[3])
    pos[x.sec] = pos[x.sec] or {}
    pos[x.sec][#pos[x.sec] + 1] = i
  end
  for c, secs in ipairs(U.COLS) do
    local X, y = (c - 1) * 4.5, 0
    for _, sec in ipairs(secs) do
      if pos[sec] then
        t[#t + 1] = layoutText(X, y, U.TITLES[sec], 4, 0.7)
        y = y + 1
        for _, i in ipairs(pos[sec]) do
          o[#o + 1] = '<LayoutCObject font_size="Small" center_x="' .. X .. '" center_y="' .. y .. '" size_h="0.9" size_w="4.2" background_color="3c3c3c" border_color="5a5a5a" icon="None" show_id="0" show_name="1" show_type="0" function_type="Pool icon" select_group="1" image_size="Fit"><image /><CObject name="' .. xmlEsc(it[i].label) .. '"><No>13</No><No>1</No><No>' .. (U.FIRST + i - 1) .. '</No></CObject></LayoutCObject>'
          y = y + 1
        end
        y = y + 0.5
      end
    end
  end
  importLayout(L, 'ColorPick RÉGLAGES', o, t)
  gma.show.setvar("PK_UI", table.concat(ids, ","))
  return true
end
-- après un changement : libellés seulement si les mêmes boutons, sinon tout refaire
function CFG.UI.sync(old)
  local U, it = CFG.UI, CFG.UI.items()
  local ids = {}
  for i, x in ipairs(it) do ids[i] = x.id end
  if table.concat(ids, ",") ~= tostring(gma.show.getvar("PK_UI") or "") or not gma.show.getobj.handle('Layout ' .. CFG.cur.UI_LAYOUT) then return U.build(false) end
  -- seulement les boutons dont le libellé a changé (old = libellés d'avant)
  for i, x in ipairs(it) do
    if not old or old[i] ~= x.label then cmd('Label Macro 1.' .. (U.FIRST + i - 1) .. ' "' .. ('CP ' .. x.label):gsub('"', "'") .. '"') end
  end
end
-- enregistre : mut(v, groups, colors, fx, dims, bumps) modifie les copies et renvoie les
-- drapeaux de CFG.todo, ou nil + message
function CFG.UI.save(mut)
  local v = {}
  for k, x in pairs(CFG.cur) do v[k] = x end
  local groups, colors, fx, dims, bumps = {}, {}, {}, {}, {}
  for i, g in ipairs(GROUPS) do groups[i] = CFG.parseGroup(CFG.groupLine(g)) end
  for i, c in ipairs(COLORS) do colors[i] = CFG.parseColor(CFG.colorLine(c)) end
  for i, r in ipairs(FXG.rows) do fx[i] = CFG.parseFx(CFG.fxLine(r)) end
  for i, x in ipairs(REF.dims) do dims[i] = CFG.parseRef(CFG.refLine(x)) end
  for i, x in ipairs(REF.bumps) do bumps[i] = CFG.parseRef(CFG.refLine(x)) end
  local changed, e = mut(v, groups, colors, fx, dims, bumps)
  if not changed then if e then gma.gui.msgbox('ColorPick RÉGLAGES', e) end; return end
  local text = CFG.text(v, groups, colors, fx, dims, bumps)
  local r, pe = CFG.parse(text)
  if not r then gma.gui.msgbox('ColorPick RÉGLAGES', 'Refusé : ' .. pe); return end
  local old = {}
  for i, x in ipairs(CFG.UI.items()) do old[i] = x.label end
  local ok, we = CFG.write(text)
  if not ok then gma.gui.msgbox('ColorPick RÉGLAGES', we); return end
  local rok, re = CFG.reload()
  if not rok then gma.gui.msgbox('ColorPick RÉGLAGES', 'Enregistré, mais rechargement impossible :\n' .. tostring(re)); return end
  -- le rechargement a créé un nouveau plugin (nouvelles listes) : c'est lui qui met à jour les boutons
  if CP_UISYNC then CP_UISYNC(old) else CFG.UI.sync(old) end
  gma.feedback('ColorPick RÉGLAGES : enregistré. Ensuite : ' .. CFG.todo(changed):gsub("\n", " "))
end
CFG.UI.FLAG = { general = "setup", numeros = "nums", fx = "fx", dimmers = "dims", bumps = "bumps" }
function CFG.UI.edit(id)
  if not gma.textinput then gma.gui.msgbox('ColorPick', "Pas de saisie de texte disponible sur cette console."); return end
  local function ask(title, val) local r = gma.textinput(title, val); return r and CFG.trim(tostring(r)) end
  local kind, rest = id:match("^(%+?%a):?(.*)$")
  if kind == "q" then return CFG.UI.preset(rest) end
  if kind == "a" then
    local f = ACT[rest]
    if f then return f() end
    return
  end
  if kind == "k" then
    local key
    for _, k in ipairs(CFG.KEYS) do if k[1] .. "." .. k[2] == rest then key = k end end
    if not key then return end
    local cur = CFG.UI.val(key); if cur == "-" then cur = "" end
    local l = ask(key[2] .. " : " .. key[6], cur)
    if l == nil or l == cur then return end
    return CFG.UI.save(function(v)
      local r, e = CFG.parse("[" .. key[1] .. "]\n" .. key[2] .. " = " .. l)
      if not r then return nil, key[2] .. " : " .. e:gsub("^ligne %d+ : ", "") end
      v[key[3]] = r.values[key[3]]
      local fl = { [CFG.UI.FLAG[key[1]] or "x"] = true }
      if key[2] == "noms_au_dessus" or key[2] == "paires" then fl.names = true end
      if key[2] == "fade" then fl = { x = true } end
      return fl
    end)
  end
  -- lignes : g c f d b (index) ou +g +f +d +b (ajout)
  local L = kind:gsub("%+", "")
  local idx = tonumber(rest)
  local spec = ({
    g = { "groupes", "nom | groupe | séquence | pastel | options", CFG.groupLine, CFG.parseGroup, "NOUVEAU | 1 | 20.1 |  | " },
    c = { "couleurs", "nom | R | G | B | blanc | RGB roue", CFG.colorLine, CFG.parseColor },
    f = { "fx", "nom | effet couleur | effet dimmer | séq. couleur | séq. dimmer | blocks=0/2/4/8", CFG.fxLine, CFG.parseFx, "NOUVEAU | 54 | 55 |  | " },
    d = { "dims", "nom | groupe OU projecteurs 211,216 | séquence(s) | niveau=80", CFG.refLine, CFG.parseRef, "NOUVEAU | 1 | 10" },
    b = { "bumps", "nom | groupe OU projecteurs | séquence(s) | niveau=80 preset=4.130 release=1.5 trig=go", CFG.refLine, CFG.parseRef, "NOUVEAU | 1 | 208" },
  })[L]
  if not spec then return end
  local cur = {
    g = GROUPS, c = COLORS, f = FXG.rows, d = REF.dims, b = REF.bumps }
  local line = idx and cur[L][idx] and spec[3](cur[L][idx]) or spec[5]
  if not line then return end
  local canDel = idx and L ~= "c" and not (L == "g" and #GROUPS <= 1)
  local l = ask((idx and (L:upper() .. idx) or "Nouvelle ligne") .. " : " .. spec[2] .. (canDel and "   (- = supprimer)" or ""), line)
  if l == nil or l == "" or (idx and l == line) then return end
  return CFG.UI.save(function(v, groups, colors, fx, dims, bumps)
    local list = ({ g = groups, c = colors, f = fx, d = dims, b = bumps })[L]
    local fl = ({ g = { groups = true, names = true }, c = { colors = true }, f = { fx = true }, d = { dims = true }, b = { bumps = true } })[L]
    if l == "-" then
      if not canDel then return nil, "Cette ligne ne peut pas être supprimée." end
      table.remove(list, idx)
      if L == "g" then fl.count = true end
      return fl
    end
    local x, e = spec[4](l)
    if not x then return nil, (idx and (L:upper() .. idx) or "Nouvelle ligne") .. " : " .. e end
    if idx then list[idx] = x else list[#list + 1] = x; if L == "g" then fl.count = true end end
    return fl
  end)
end
ACT.VERSION = function() gma.gui.msgbox('ColorPick', 'ColorPick ' .. tostring(CP_VERSION) .. '\nhttps://github.com/Edrig/gma2-busking-colorpick') end
-- presets couleur au programmer : EDIT charge le preset dans le programmer (live, on voit
-- le résultat), on ajuste, SAVE PRESET le réenregistre et le marque « retouché » (* : gardé
-- par FXINSTALL / REFRESH) ; RESTORE le refait d'après les couleurs des réglages.
function CFG.UI.preset(what)
  local sync = function() if CP_UISYNC then CP_UISYNC() else CFG.UI.sync() end end
  local cur = tonumber(gma.show.getvar('PK_PEDIT') or "")
  if what == "jeu" then
    gma.show.setvar('PK_PPAST', tostring(gma.show.getvar('PK_PPAST') or "") == "1" and "0" or "1")
    return sync()
  end
  local n = tonumber(what)
  if n and COLORS[n] then
    local id = CFG.PM.id(n, tostring(gma.show.getvar('PK_PPAST') or "") == "1")
    if not gma.show.getobj.handle('Preset 4.' .. id) then
      gma.gui.msgbox('ColorPick PRESETS', 'Preset 4.' .. id .. ' absent : lance FXINSTALL pour créer les presets couleur.')
      return
    end
    cmd('ClearAll')
    cmd('Edit Preset 4.' .. id)
    gma.show.setvar('PK_PEDIT', tostring(id))
    gma.feedback('ColorPick PRESETS : preset 4.' .. id .. ' dans le programmer. Ajuste, puis SAVE PRESET (ou ClearAll pour abandonner).')
    return sync()
  end
  if what == "save" then
    if not cur then gma.gui.msgbox('ColorPick PRESETS', "Choisis d'abord un preset (bouton couleur), ajuste-le, puis SAVE PRESET."); return end
    if not gma.gui.confirm('ColorPick PRESETS', 'Enregistrer le programmer dans le preset 4.' .. cur .. ' (remplace son contenu) ?\n\n'
      .. 'Il sera marqué * : FXINSTALL et REFRESH ne l\'écraseront plus (RESTORE pour revenir aux réglages).') then return end
    cmd('Store Preset 4.' .. cur .. ' /overwrite /noconfirm')
    cmd('ClearAll')
    CFG.PM.set(cur, true)
    gma.show.setvar('PK_PEDIT', "")
    gma.feedback('ColorPick PRESETS : preset 4.' .. cur .. ' enregistré (retouché)')
    return sync()
  end
  if what == "restore" or what == "restoreall" then
    local only, list = {}, {}
    if what == "restore" then
      if not cur then gma.gui.msgbox('ColorPick PRESETS', "Choisis d'abord le preset (bouton couleur), puis RESTORE."); return end
      only[cur] = true; list[1] = '4.' .. cur
    else
      for id in pairs(CFG.PM.list()) do only[id] = true; list[#list + 1] = '4.' .. id end
      table.sort(list)
      if #list == 0 then gma.gui.msgbox('ColorPick PRESETS', "Aucun preset retouché."); return end
    end
    if not gma.gui.confirm('ColorPick PRESETS', 'Refaire ' .. table.concat(list, ', ') .. ' d\'après les couleurs des réglages ?\n(les retouches faites au programmer sont perdues)') then return end
    cmd('ClearAll')
    CFG.PM.rebuild(only)
    for id in pairs(only) do CFG.PM.set(id, false) end
    gma.show.setvar('PK_PEDIT', "")
    gma.feedback('ColorPick PRESETS : ' .. table.concat(list, ', ') .. ' refaits d\'après les réglages')
    return sync()
  end
end
ACT.REGLAGES = function() CFG.UI.build(true) end
CP_UISYNC = function(old) CFG.UI.sync(old) end
setmetatable(ACT, { __index = function(_, k)
  if type(k) == "string" and k:sub(1, 3) == "UI " then return function() return CFG.UI.edit(k:sub(4)) end end
end })

-- ---------- WEB : la page de réglages ouverte depuis la console (onPC Windows) ----------
-- LUA "CP('WEB')" écrit la page dans importexport avec les réglages actuels et la liste des
-- groupes du show, l'ouvre dans le navigateur, puis attend : la page enregistre
-- ColorPick_config-<jeton>.txt dans Téléchargements ; OK dans grandMA2 le lit, le vérifie,
-- garde l'ancien en ColorPick_config.bak, l'enregistre et recharge le plugin.
CFG.WEB = {}
function CFG.WEB.json(v)
  local s = tostring(v or ""):gsub('[%c"\\<>&]', function(c)
    if c == '"' then return '\\"' elseif c == '\\' then return '\\\\' elseif c == '\n' then return '\\n'
    elseif c == '\r' then return '' elseif c == '\t' then return '\\t' end
    return string.format('\\u%04x', c:byte())
  end)
  return '"' .. s .. '"'
end
function CFG.WEB.dirs()
  local dirs, seen = {}, {}
  local function add(d)
    if not d or d == "" or d == "nil" then return end
    d = tostring(d):gsub('\\', '/'):gsub('/+$', '')
    if not seen[d:lower()] then seen[d:lower()] = true; dirs[#dirs + 1] = d end
  end
  add(gma.show.getvar('PK_DOWNLOADS'))
  local env = os.getenv or function() return nil end
  local prof = env('USERPROFILE') or env('HOME')
  if prof then add(prof .. '/Downloads') end
  if CFG.WEB.htmlDir then add(CFG.WEB.htmlDir) end          -- dossier de la page écrite
  local path = tostring(gma.show.getvar('PATH') or "")
  add(path .. '/importexport')
  -- même dossier gma2_V_x.x.x sous ProgramData (ProgramData déplacé sur un autre disque)
  local ver = path:gsub('\\', '/'):match('/(gma2_V_[^/]+)')
  local pd = env('ProgramData') or env('PROGRAMDATA')
  if ver and pd then add(pd .. '/MA Lighting Technologies/grandma/' .. ver .. '/importexport') end
  return dirs
end
function CFG.WEB.files(token)
  local list = {}
  local base = 'ColorPick_config-' .. token
  for _, d in ipairs(CFG.WEB.dirs()) do
    -- le navigateur ajoute " (1)", " (2)"... si le fichier existe déjà : le plus récent gagne
    for n = 20, 1, -1 do list[#list + 1] = d .. '/' .. base .. ' (' .. n .. ').txt' end
    list[#list + 1] = d .. '/' .. base .. '.txt'
  end
  return list
end
function CFG.WEB.diff(a, b)
  local ch = {}
  for k, x in pairs(b.values) do
    local y = a.values[k]
    if type(x) == "table" and type(y) == "table" then x, y = table.concat(x, "-"), table.concat(y, "-") end
    if x ~= y then
      for _, key in ipairs(CFG.KEYS) do
        if key[3] == k then
          local f = CFG.UI.FLAG[key[1]]; if f then ch[f] = true end
          if key[2] == "fade" then ch.setup = nil end
        end
      end
    end
  end
  local function lines(list, fn) local t = {}; for i, x in ipairs(list) do t[i] = fn(x) end; return table.concat(t, "\n") end
  if lines(a.groups, CFG.groupLine) ~= lines(b.groups, CFG.groupLine) then
    ch.groups = true
    if #a.groups ~= #b.groups then ch.count = true end
    if lines(a.groups, function(g) return g.name end) ~= lines(b.groups, function(g) return g.name end) then ch.names = true end
  end
  if lines(a.colors, CFG.colorLine) ~= lines(b.colors, CFG.colorLine) then ch.colors = true end
  if lines(a.fx, CFG.fxLine) ~= lines(b.fx, CFG.fxLine) then ch.fx = true end
  if lines(a.dims, CFG.refLine) ~= lines(b.dims, CFG.refLine) then ch.dims = true end
  if lines(a.bumps, CFG.refLine) ~= lines(b.bumps, CFG.refLine) then ch.bumps = true end
  return ch
end
ACT.WEB = function()
  local handle, lab = gma.show.getobj.handle, gma.show.getobj.label
  local J = CFG.WEB.json
  local token = os.date("%Y%m%d-%H%M%S")
  -- réglages actuels : le fichier tel qu'il est (commentaires compris), sinon les valeurs en mémoire
  local cur
  local f = io.open(CFG.path(), 'r')
  if f then cur = f:read('*a'); f:close() end
  local before = cur and CFG.parse(cur)
  if not before then
    cur = CFG.text(CFG.cur, GROUPS, COLORS)
    before = CFG.parse(cur)
  end
  local groups = {}
  for n = 1, 999 do
    local h = handle('Group ' .. n)
    if h then groups[#groups + 1] = '{"id":' .. n .. ',"name":' .. J(lab(h)) .. '}' end
  end
  local data = '{"token":' .. J(token) .. ',"show":' .. J(gma.show.getvar('SHOWFILE')) .. ',"config":' .. J(cur)
    .. ',"groups":[' .. table.concat(groups, ',') .. ']}'
  local html = CFG.WEB.HTML:gsub('/%*SESSION%*/null/%*FIN%*/', function() return data end)
  local path = writeFile('importexport', 'ColorPick_reglages.html', html)
  if not path then gma.gui.msgbox('ColorPick WEB', "Impossible d'écrire la page dans importexport."); return end
  CFG.WEB.htmlDir = path:gsub('[/\\][^/\\]*$', '')
  local opened = false
  if package.config:sub(1, 1) == '\\' and os.execute and not path:find('[^%w%s%-%._/:\\]') then
    local ok, r = pcall(os.execute, 'start "" "' .. path:gsub('/', '\\') .. '"')
    opened = ok and (r == 0 or r == true)
  end
  local msg = (opened and "La page des réglages est ouverte dans le navigateur."
      or ("Ouvre cette page dans Chrome ou Edge :\n" .. path))
    .. "\n\nModifie, appuie sur « Enregistrer pour la console » (fichier ColorPick_config-" .. token .. ".txt\n"
    .. "dans Téléchargements), puis sur OK ici. Annuler : rien n'est changé."
  while gma.gui.confirm('ColorPick WEB - en attente des réglages', msg) do
    local text, from
    for _, p in ipairs(CFG.WEB.files(token)) do
      local h = io.open(p, 'r')
      if h then text = h:read('*a'); h:close(); from = p; break end
    end
    if not text and gma.textinput then
      -- pas trouvé : on demande où il est (dossier ou fichier), une fois par OK
      local where = gma.textinput("ColorPick WEB : fichier introuvable. Dossier ou chemin du fichier ? (vide = chercher encore)", "")
      where = where and CFG.trim(tostring(where)):gsub('^"(.*)"$', '%1') or ""
      if where ~= "" then
        where = where:gsub('\\', '/'):gsub('/+$', '')
        local cand = where:match('%.txt$') and { where } or { where .. '/ColorPick_config-' .. token .. '.txt' }
        for _, p in ipairs(cand) do
          local h = io.open(p, 'r')
          if h then text = h:read('*a'); h:close(); from = p end
        end
        if text and not where:match('%.txt$') then gma.show.setvar('PK_DOWNLOADS', where) end
      end
    end
    if not text then
      msg = "Fichier ColorPick_config-" .. token .. ".txt pas encore trouvé. Dossiers regardés :\n- "
        .. table.concat(CFG.WEB.dirs(), "\n- ")
        .. "\n\nAppuie sur « Enregistrer pour la console » dans la page, puis OK.\n"
        .. "Autre dossier : SetVar $PK_DOWNLOADS = \"D:/chemin\""
    else
      local after, e = CFG.parse(text)
      if not after then
        msg = "Réglages refusés (" .. tostring(e) .. ").\nCorrige dans la page, enregistre à nouveau, puis OK."
      else
        local ch = CFG.WEB.diff(before, after)
        if not gma.gui.confirm('ColorPick WEB', "Appliquer les réglages de\n" .. from .. " ?\n\n(l'ancien fichier est gardé dans ColorPick_config.bak)\n\nEnsuite :\n" .. CFG.todo(ch)) then
          msg = "Pas appliqué. Modifie et enregistre à nouveau, puis OK ; ou Annuler."
        else
          if cur then
            local b = io.open(CFG.path():gsub('%.txt$', '') .. '.bak', 'w')
            if b then b:write(cur); b:close() end
          end
          local ok, we = CFG.write(text)
          if not ok then gma.gui.msgbox('ColorPick WEB', we); return end
          for _, p in ipairs(CFG.WEB.files(token)) do os.remove(p) end
          os.remove(path)
          local rok, re = CFG.reload()
          if rok and CP_UISYNC and gma.show.getobj.handle('Layout ' .. CFG.cur.UI_LAYOUT) then CP_UISYNC() end
          gma.gui.msgbox('ColorPick WEB', (rok and "Réglages enregistrés et appliqués." or ("Enregistrés, mais rechargement impossible :\n" .. tostring(re)))
            .. "\n\nÀ faire maintenant :\n" .. CFG.todo(ch))
          return
        end
      end
    end
  end
  os.remove(path)
  gma.feedback("ColorPick WEB : annulé, réglages inchangés")
end
CFG.WEB.HTML = [=====[<!doctype html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Réglages ColorPick</title>
<meta name="claude:search" content="Éditeur des réglages du plugin ColorPick pour grandMA2. On ouvre le fichier ColorPick_config.txt, on modifie groupes, couleurs, rangées FX, dimmers et bumps dans des tableaux, et on télécharge le fichier prêt à copier dans le dossier plugins. Un aperçu montre les boutons du layout avec les couleurs choisies. Sorte de panneau de configuration ou formulaire de setup pour pupitre lumière.">
<meta name="claude:viewport-fit-sides" content="cover">
<style>
/* VOICE work
   IDEA le panneau de setup d'un pupitre : onglets de sections, grilles de cellules éditables
   PICTURE l'aperçu du layout 20 (une seule rangée de couleurs), cliquable
   COLOUR blanc, encre graphite, vermillon pour l'action et les erreurs, les 14 couleurs du show
   TYPE polices système (page utilisable hors ligne), mono pour le fichier
   LAYOUT titre + actions en haut, aperçu pleine largeur, onglets, tableau ; téléphone : tout empilé */
:root{color-scheme:light dark;--bg:light-dark(#ffffff,#121315);--ink:light-dark(#16181b,#e9eaec);--soft:light-dark(#5d636b,#a3a8af);--line:light-dark(#e2e4e7,#2c2f34);--panel:light-dark(#f6f7f8,#1a1c1f);--acc:light-dark(#d9432b,#ff6a4d);--ok:light-dark(#1d7a4c,#53c48a);--btn:light-dark(#22252a,#2a2d32)}
:root[data-theme=light]{color-scheme:light}:root[data-theme=dark]{color-scheme:dark}
*{box-sizing:border-box;min-width:0}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.5 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;overflow-x:clip}
.band{padding-block:clamp(18px,3vw,36px);padding-left:max(5vw,16px,env(safe-area-inset-left,0px));padding-right:max(5vw,16px,env(safe-area-inset-right,0px))}
.wrap{max-width:1240px;margin:0 auto}
header .wrap{display:flex;flex-wrap:wrap;gap:16px 24px;align-items:end;justify-content:space-between}
.links{flex-basis:100%;margin:0;font-size:14px;color:var(--soft)}
.links a{color:var(--ink)}
.chg{font-size:13px;color:var(--soft);align-self:center}
h1{font-size:clamp(30px,4vw,44px);line-height:1.05;letter-spacing:-.02em;margin:0}
.sub{color:var(--soft);margin:6px 0 0;max-width:60ch}
.acts{display:flex;flex-wrap:wrap;gap:8px}
button,.file{font:inherit;font-size:15px;border:1px solid var(--line);background:var(--bg);color:var(--ink);border-radius:8px;padding:9px 14px;cursor:pointer;min-height:42px;display:inline-flex;align-items:center;gap:6px}
button:hover,.file:hover{border-color:var(--soft)}
button:focus-visible,input:focus-visible,select:focus-visible,.file:focus-within{outline:2px solid var(--acc);outline-offset:2px}
button.main{background:var(--acc);border-color:var(--acc);color:#fff;font-weight:600}
button.ghost{border-color:transparent;color:var(--soft)}
.file input{position:absolute;opacity:0;width:1px;height:1px}
.prev{background:var(--btn);color:#fff;border-radius:12px;padding:14px;overflow-x:auto}
.prev .row{display:grid;grid-template-columns:72px minmax(0,1fr);gap:8px;align-items:center;margin:6px 0}
.prev .lab{font-size:11px;font-weight:600;color:#aeb2b8;text-align:right}
.prev .cells{display:flex;flex-wrap:nowrap;gap:4px}
.prev .rows{min-width:max-content}
.prev .b{flex:none;width:58px;height:40px;border-radius:6px;background:#3c3c3c;border:1px solid #5a5a5a;color:#e9eaec;font-size:10px;line-height:1.1;display:flex;align-items:flex-end;justify-content:center;text-align:center;padding:3px 2px;overflow:hidden;overflow-wrap:normal;cursor:pointer;font-family:inherit}
.prev .b.on{border-color:#ffb020;box-shadow:inset 0 0 0 2px #ffb020}
.prev .b.c{font-weight:600}
.prev .gap{width:14px}
.legend{color:var(--soft);font-size:13px;margin:8px 0 0}
nav{position:sticky;top:env(safe-area-inset-top,0px);z-index:3;background:var(--bg);border-bottom:1px solid var(--line)}
nav .wrap{display:flex;gap:2px;overflow-x:auto}
nav button{flex:none;border:0;border-bottom:3px solid transparent;border-radius:0;background:none;white-space:nowrap;padding:12px 12px 9px;color:var(--soft)}
nav button[aria-selected=true]{color:var(--ink);border-bottom-color:var(--acc);font-weight:600}
nav .n{font-size:12px;background:var(--panel);border-radius:9px;padding:0 6px;color:var(--soft)}
nav .bad{background:var(--acc);color:#fff}
.sec h2{font-size:22px;margin:0 0 4px;letter-spacing:-.01em}
.sec .hint{color:var(--soft);margin:0 0 16px;max-width:75ch;font-size:15px}
.keys{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,330px),1fr));gap:10px 24px;margin-bottom:20px}
.key{display:grid;gap:3px}
.key label{font-weight:600;font-size:14px}
.key small{color:var(--soft);font-size:13px;line-height:1.35}
input,select{font:inherit;font-size:16px;color:var(--ink);background:var(--bg);border:1px solid var(--line);border-radius:6px;padding:7px 9px;width:100%;min-height:40px}
input[type=color]{padding:2px;width:44px;height:40px;cursor:pointer}
input.err{border-color:var(--acc);background:color-mix(in srgb,var(--acc) 8%,var(--bg))}
.scroll{overflow-x:auto;border:1px solid var(--line);border-radius:10px}
table.ed{border-collapse:collapse;width:100%;min-width:640px}
table.ed th{text-align:left;font-size:13px;font-weight:600;color:var(--soft);padding:8px 6px;background:var(--panel);border-bottom:1px solid var(--line);white-space:nowrap}
table.ed td{padding:5px 6px;border-bottom:1px solid var(--line);vertical-align:middle}
table.ed tr:last-child td{border-bottom:0}
table.ed td.num{width:78px}table.ed td.grp{width:150px}table.ed td.mv{width:64px;white-space:nowrap}table.ed td.idx{width:34px;color:var(--soft);font-size:13px;text-align:center}
table.ed td.x{width:44px}
.x button,.mv button{min-height:36px;padding:4px 10px}
.mv button{padding:4px 8px}
.mv button+button{margin-left:4px}
button:disabled{opacity:.3;cursor:default}
.add{margin-top:10px}
.msgs{margin:0;padding:0;list-style:none;display:grid;gap:4px}
.msgs li{font-size:14px;padding:6px 10px;border-radius:6px;background:color-mix(in srgb,var(--acc) 10%,var(--bg));border-left:3px solid var(--acc)}
.okmsg{color:var(--ok);font-size:14px;margin:0}
.out{display:grid;grid-template-columns:minmax(0,1fr);gap:12px}
pre{margin:0;background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:14px;font:13px/1.5 ui-monospace,Consolas,Menlo,monospace;max-height:520px;overflow:auto;white-space:pre}
.toast{position:fixed;left:50%;bottom:calc(20px + env(safe-area-inset-bottom,0px));transform:translateX(-50%);background:var(--ink);color:var(--bg);padding:10px 16px;border-radius:8px;font-size:15px;z-index:9}
.drop{outline:3px dashed var(--acc);outline-offset:-10px}
footer{color:var(--soft);font-size:13px}
@media(max-width:600px){table.ed{font-size:14px}.prev .b{width:46px;height:36px;font-size:9px}.prev .row{grid-template-columns:52px minmax(0,1fr)}}
</style>

<header class="band"><div class="wrap">
  <div><h1>Réglages ColorPick</h1>
  <p class="sub">Ouvre ton <b>ColorPick_config.txt</b>, modifie, puis télécharge le fichier et copie-le dans <b>plugins</b>. Sur la console : <code>ReloadPlugins</code> ou <code>LUA "CP('RELOAD')"</code>.</p></div>
  <div class="acts">
    <label class="file" id="openL">Ouvrir un fichier…<input type="file" id="open" accept=".txt,text/plain"></label>
    <button class="main" id="dl">Télécharger ColorPick_config.txt</button>
    <button id="cp">Copier le texte</button>
    <span class="chg" id="chg"></span>
    <button class="ghost" id="reset">Revenir au fichier ouvert</button>
  </div>
  <p class="links" id="links"><a href="https://github.com/Edrig/gma2-busking-colorpick">Le plugin sur GitHub</a> · <a href="https://github.com/Edrig/gma2-busking-colorpick/raw/main/dist/ColorPick_grandMA2.zip">Télécharger le pack complet (zip)</a> · <a href="https://github.com/Edrig/gma2-busking-colorpick/blob/main/LISEZMOI.txt">Mode d'emploi</a></p>
</div></header>

<section class="band" style="padding-top:0"><div class="wrap">
  <div class="prev" id="prev" aria-label="Aperçu du layout ColorPick"></div>
  <p class="legend" id="leg"></p>
</div></section>

<nav><div class="wrap" id="tabs" role="tablist"></div></nav>
<main class="band"><div class="wrap" id="panel"></div></main>
<footer class="band"><div class="wrap">ColorPick 1.1.0 · Les modifications restent dans ce navigateur jusqu'au prochain fichier ouvert. Rien n'est envoyé nulle part.</div></footer>
<div class="toast" id="toast" hidden></div>

<script>
{
const SESSION = /*SESSION*/null/*FIN*/;   // rempli par CP('WEB') sur la console : réglages actuels + groupes du show
const DEFAULT = SESSION ? SESSION.config : "# ColorPick - réglages\n# Lignes \"clé = valeur\" ; une ligne qui commence par # est un commentaire.\n# Se modifie ici, ou depuis la console : LUA \"CP('CONFIG')\".\n# Après une modification à la main : LUA \"CP('RELOAD')\".\n\n[general]\nfade              = 0.6      # durée du fondu CUT / FADE (s)\ndelay             = 1        # durée de la vague de delay (s)\npastel_blanc      = 50       # % de blanc ajouté en pastel\npastel_rgb        = 0.4      # pastel des groupes sans blanc (0 à 1)\nvoie_blanche      = ColorRGB5 # attribut de la voie blanche\nnoms_au_dessus    = non      # nom écrit au-dessus des groupes (oui / non)\nsecurite          = oui      # vérifier les objets avant de les remplacer (oui / non)\npaires            = toutes   # couleurs des boutons à 2 couleurs : toutes, ou une liste (ex. Blanc, Rouge, Bleu)\ncache_paires      = 1200     # images de paires gardées au pool en plus des précalculées (pool MA2 : 100 Mo)\n\n[numeros]\nmacros            = 1000     # macros MACROS+1 à MACROS+140\nimages            = 1000     # images IMAGES+1 à IMAGES+8098 (plus avec 9 ou 10 groupes)\nlayout            = 20       # layout principal\nlayout_fx         = 21       # layout FX\nlayout_fx_groupes = 22       # layout FX par groupe (macros MACROS+141 à +253)\nlayout_reglages   = 23       # layout RÉGLAGES (réglages sur la console, macros MACROS+261 à +390)\npresets_fx        = 101      # presets couleur 4.x à 4.x+30\npreset_lowfx      =          # preset bas des effets (vide = cherché par nom)\npreset_highfx     =          # preset haut des effets (vide = cherché par nom)\nexecutors_pastel  = 111-199  # executors libres pour les pastels (ex. 111-199)\n\n[groupes]\n# nom du bouton | groupe MA2 (numéro ou nom) | séquence | séquence pastel | options\n# options : roue (pas de pastel ni de dégradé), rgb (pas de voie blanche),\n#           blocks=2 (grille rangée colonne par colonne), odd=rangees\n# Projecteurs du groupe rangés de gauche à droite. 10 groupes au plus.\nMAC Face | 3 | 20.101 |  | roue\nMAC CONTRE | 4 | 20.102 |  | roue\nLED RUSH | LED RUSH | 20.103 | 20.113 | \nLED NAPPAGE | 12 | 20.106 | 20.116 | blocks=2\nLED SOL | 13 | 20.107 | 20.117 | \nLED LAT SOL | 14 | 20.108 | 20.118 | \nSTRB A | 40 | 20.109 | 20.119 | \nSTRB B | 41 | 20.110 | 20.120 | \n\n[couleurs]\n# nom | R | G | B | blanc (0 à 100) | RGB envoyé aux roues (option, ex. 80 90 100)\n# Exactement 14 couleurs. Après un changement : IMAGES, REMACRO puis SETUP.\nBlanc | 100 | 100 | 100 | 100\nCTB | 60 | 75 | 100 | 100 | 80 90 100\nCTO | 100 | 55 | 10 | 100 | 100 100 100\nRouge | 100 | 0 | 0 | 0\nOrange | 100 | 45 | 0 | 0\nJaune | 100 | 90 | 0 | 0\nLime | 60 | 100 | 0 | 0\nVert | 0 | 100 | 20 | 0\nCyan | 0 | 90 | 100 | 0\nBleu ciel | 20 | 55 | 100 | 0\nBleu | 0 | 10 | 100 | 0\nViolet | 55 | 15 | 90 | 0\nMagenta | 100 | 0 | 80 | 0\nRose | 100 | 25 | 45 | 0\n\n[fx]\n# FX par groupe : layout FX GROUPES, installé par LUA \"CP('FXGINSTALL')\"\nsequences_color   = 400-415  # séquences FX COLOR créées par FXGINSTALL (une ligne du pool)\nsequences_dimmer  = 416-431  # séquences FX DIM créées par FXGINSTALL (une autre ligne)\nexecutors_fx      = 121-199  # executors libres (page des groupes) où poser ces séquences\nfondu_fx          = 1        # fondu au départ et à l'arrêt des FX (s)\neffet_modele_color = 54     # effet copié pour créer un FX COLOR absent\neffet_modele_dimmer = 55    # effet copié pour créer un FX DIM absent\n# nom | effet couleur | effet dimmer | séquence couleur | séquence dimmer | options\n# option : blocks=0/2/4/8 (1 à 4 valeurs ; par défaut 0/2/3)\n# Effet absent du pool : FXGINSTALL le crée (copie du modèle), puis Take Selection à la\n# main avec le groupe. Colonne vide = pas de bouton pour cet effet.\n# Séquences vides = créées par FXGINSTALL : COLOR sur la ligne 400 / DIM sur la ligne 416 8 rangées au plus.\nLED RUSH | 54 | 55 | 400 | 416\nLED NAPPAGE | 128 | 144 | 402 | 418 | blocks=0/2/4/8\nLED SOL | 129 | 145 | 403 | 419\nLED LAT SOL | 130 | 146 | 404 | 420\nSTRB A+B | 131 | 147 | 405 | 421\n\n[dimmers]\n# REFRESH DIM : réécrit la cue 1 de chaque séquence : le groupe au niveau choisi, rien d'autre\nniveau            = 100      # niveau du dimmer stocké en cue 1 (%, 100 = Full)\n# nom | groupe MA2 OU liste de projecteurs (ex. 211,216) | séquence(s) | options de la ligne\n# options : niveau=80\nHD120 GRILL | 12 | 10\nLED SIDE | 14 | 11\nLED SOL EXT | 28 | 267\nLED SOL INT | 29 | 211\n\n[bumps]\n# REFRESH BUMP : cue 1 = groupe au niveau + preset couleur ; cue 2 \"release\" = dimmer + couleur en Release\nniveau            = 100      # niveau du dimmer en cue 1 (%, 100 = Full)\npreset_couleur    = 4.129    # preset couleur en cue 1 (ex. 4.129 ; vide = pas de couleur)\ncue_release       = oui      # cue 2 \"release\" : dimmer + couleur en Release (oui / non)\nfondu_release     = 0.6      # fondu de la cue release (s)\ntrig_release      = follow   # départ de la cue release (follow = enchaîne tout de suite, go = attend un Go)\n# nom | groupe MA2 OU liste de projecteurs (ex. 211,216) | séquence(s) | options de la ligne\n# options (remplacent les réglages ci-dessus pour cette ligne) : niveau=80 preset=4.130 preset=non release=1.5 release=non trig=go\nGRILL JARDIN | 201,202,205,206 | 208\nGRILL COUR | 203,204,207,208 | 209\nSOL EXT | 28 | 270\nSOL INT | 29 | 271\nLAT SOL | 14 | 213\n";
const KEYS = [{"s":"general","k":"fade","t":"num","min":0,"max":60,"d":"durée du fondu CUT / FADE (s)"},{"s":"general","k":"delay","t":"num","min":0,"max":60,"d":"durée de la vague de delay (s)"},{"s":"general","k":"pastel_blanc","t":"num","min":0,"max":100,"d":"% de blanc ajouté en pastel"},{"s":"general","k":"pastel_rgb","t":"num","min":0,"max":1,"d":"pastel des groupes sans blanc (0 à 1)"},{"s":"general","k":"voie_blanche","t":"str","d":"attribut de la voie blanche"},{"s":"general","k":"noms_au_dessus","t":"bool","d":"nom écrit au-dessus des groupes (oui / non)"},{"s":"general","k":"securite","t":"bool","d":"vérifier les objets avant de les remplacer (oui / non)"},{"s":"general","k":"paires","t":"str","d":"couleurs des boutons à 2 couleurs (liste, ou toutes)"},{"s":"general","k":"cache_paires","t":"num","min":0,"max":6000,"d":"images de paires gardées au pool en plus des précalculées (0 = aucune)"},{"s":"numeros","k":"macros","t":"num","min":0,"max":9000,"d":"macros MACROS+1 à MACROS+140"},{"s":"numeros","k":"images","t":"num","min":0,"max":90000,"d":"images IMAGES+1 à IMAGES+8098 (plus avec 9 ou 10 groupes)"},{"s":"numeros","k":"layout","t":"num","min":1,"max":9999,"d":"layout principal"},{"s":"numeros","k":"layout_fx","t":"num","min":1,"max":9999,"d":"layout FX"},{"s":"numeros","k":"layout_fx_groupes","t":"num","min":1,"max":9999,"d":"layout FX par groupe (macros MACROS+141 à +253)"},{"s":"numeros","k":"layout_reglages","t":"num","min":1,"max":9999,"d":"layout RÉGLAGES (réglages sur la console, macros MACROS+261 à +390)"},{"s":"numeros","k":"presets_fx","t":"num","min":1,"max":9000,"d":"presets couleur 4.x à 4.x+30"},{"s":"numeros","k":"preset_lowfx","t":"opt","d":"preset bas des effets (vide = cherché par nom)"},{"s":"numeros","k":"preset_highfx","t":"opt","d":"preset haut des effets (vide = cherché par nom)"},{"s":"numeros","k":"executors_pastel","t":"range","d":"executors libres pour les pastels (ex. 111-199)"},{"s":"fx","k":"sequences_color","t":"range","d":"séquences FX COLOR créées par FXGINSTALL (une ligne du pool)"},{"s":"fx","k":"sequences_dimmer","t":"range","d":"séquences FX DIM créées par FXGINSTALL (une autre ligne)"},{"s":"fx","k":"executors_fx","t":"range","d":"executors libres (page des groupes) où poser ces séquences"},{"s":"fx","k":"fondu_fx","t":"num","min":0,"max":60,"d":"fondu au départ et à l'arrêt des FX (s)"},{"s":"fx","k":"effet_modele_color","t":"num","min":1,"max":9999,"d":"effet copié pour créer un FX COLOR absent"},{"s":"fx","k":"effet_modele_dimmer","t":"num","min":1,"max":9999,"d":"effet copié pour créer un FX DIM absent"},{"s":"dimmers","k":"niveau","t":"num","min":0,"max":100,"d":"niveau du dimmer stocké en cue 1 (%, 100 = Full)"},{"s":"bumps","k":"niveau","t":"num","min":0,"max":100,"d":"niveau du dimmer en cue 1 (%, 100 = Full)"},{"s":"bumps","k":"preset_couleur","t":"preset","d":"preset couleur en cue 1 (ex. 4.129 ; vide = pas de couleur)"},{"s":"bumps","k":"cue_release","t":"bool","d":"cue 2 \"release\" : dimmer + couleur en Release (oui / non)"},{"s":"bumps","k":"fondu_release","t":"num","min":0,"max":60,"d":"fondu de la cue release (s)"},{"s":"bumps","k":"trig_release","t":"enum","d":"départ de la cue release (follow = enchaîne tout de suite, go = attend un Go)","list":["follow","go"]}];
const FNAME = SESSION ? `ColorPick_config-${SESSION.token}.txt` : 'ColorPick_config.txt';
const DRAFT = SESSION ? 'cp-config-draft-' + SESSION.token : 'cp-config-draft';
const SECS = [
  {id:'general',t:'Général'},{id:'numeros',t:'Numéros'},{id:'groupes',t:'Groupes'},{id:'couleurs',t:'Couleurs'},
  {id:'fx',t:'FX par groupe'},{id:'dimmers',t:'Dimmers'},{id:'bumps',t:'Bumps'},{id:'fichier',t:'Fichier'}];
const HINT = {
  general:'Temps, pastel et comportement général. Fade : immédiat. Delay et pastel : relancer SETUP.',
  numeros:"Emplacements réservés dans le show. Après un changement, relancer le plugin depuis le pool ; les anciens objets restent.",
  groupes:"Un bouton de groupe (en toggle) par ligne, 10 au plus, projecteurs rangés de gauche à droite. Options : roue (MAC sans pastel ni dégradé), rgb (pas de voie blanche), blocks=2, odd=rangees. Après un changement : IMAGES, REMACRO, SETUP.",
  couleurs:"Exactement 14 couleurs, valeurs de 0 à 100. RGB roue : ce qui est envoyé aux projecteurs à roue (optionnel). Après un changement : IMAGES, REMACRO, SETUP.",
  fx:"Rangées du layout 22, 8 au plus. Effet absent du pool : FXGINSTALL le crée. Séquences vides : créées par FXGINSTALL. Après un changement : FXGINSTALL.",
  dimmers:"REFRESH DIM réécrit la cue 1 de chaque séquence : le groupe (ou les projecteurs listés, ex. 211,216) au niveau choisi, rien d'autre.",
  bumps:"REFRESH BUMP : cue 1 = groupe au niveau + preset couleur ; cue 2 « release » = dimmer + couleur en Release. Une case vide dans une ligne = réglage commun.",
  fichier:"Le fichier tel qu'il sera enregistré."};
let S, orig = DEFAULT, tab = 'groupes';
const $ = s => document.querySelector(s);
const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const cells = l => l.split('|').map(s => s.trim());

function parse(text){
  const st = {v:{}, extra:{}, groups:[], colors:[], fx:[], dims:[], bumps:[]};
  for (const k of KEYS) st.v[k.s+'.'+k.k] = null;   // null = absent du fichier : valeur par défaut du plugin
  let sec = null;
  for (let raw of text.split(/\r?\n/)){
    const line = raw.trim();
    if (!line || line[0] === '#') continue;
    const m = line.match(/^\[(.+)\]$/);
    if (m){ sec = m[1].toLowerCase().replace('é','e'); continue; }
    const kv = !line.includes('|') && line.match(/^([\w_]+)\s*=\s*(.*?)\s*(?:#.*)?$/);
    if (kv){ const id = sec+'.'+kv[1]; if (id in st.v) st.v[id] = kv[2]; else (st.extra[sec] = st.extra[sec]||[]).push(line); continue; }
    const c = cells(line);
    if (sec === 'groupes') st.groups.push({name:c[0]||'',grp:c[1]||'',sat:c[2]||'',past:c[3]||'',opt:c[4]||''});
    else if (sec === 'couleurs') st.colors.push({name:c[0]||'',r:c[1]||'0',g:c[2]||'0',b:c[3]||'0',w:c[4]||'0',wheel:c[5]||''});
    else if (sec === 'fx') st.fx.push({name:c[0]||'',c:c[1]||'',d:c[2]||'',sc:c[3]||'',sd:c[4]||'',opt:(c[5]||'').replace(/^blocks=/,'')});
    else if (sec === 'dimmers' || sec === 'bumps'){
      const o = {}; for (const t of (c[3]||'').toLowerCase().split(/[\s;]+/)){ const p = t.match(/^(\w+)=(.+)$/); if (p) o[p[1]] = p[2]; }
      (sec === 'dimmers' ? st.dims : st.bumps).push({name:c[0]||'',grp:c[1]||'',seqs:(c[2]||''),niveau:o.niveau||'',preset:o.preset||'',release:o.release||'',trig:o.trig||''});
    }
  }
  return st;
}
const pad = (s, n) => s + ' '.repeat(Math.max(1, n - s.length));
function textOf(st){ const keep = S; S = st; try { return text(); } finally { S = keep; } }   // texte normalisé d'un état
function text(){
  const o = ['# ColorPick - réglages','# Lignes "clé = valeur" ; une ligne qui commence par # est un commentaire.',
    '# Se modifie ici, ou depuis la console : LUA "CP(\'CONFIG\')".','# Après une modification à la main : LUA "CP(\'RELOAD\')".'];
  const keys = s => { for (const k of KEYS.filter(k => k.s === s && S.v[k.s+'.'+k.k] !== null)) o.push(pad(pad(k.k, 17) + ' = ' + S.v[s+'.'+k.k], 28) + ' # ' + k.d); for (const l of S.extra[s]||[]) o.push(l); };
  o.push('', '[general]'); keys('general');
  o.push('', '[numeros]'); keys('numeros');
  o.push('', '[groupes]', '# nom du bouton | groupe MA2 (numéro ou nom) | séquence | séquence pastel | options',
    '# options : roue (pas de pastel ni de dégradé), rgb (pas de voie blanche),', '#           blocks=2 (grille rangée colonne par colonne), odd=rangees',
    '# Projecteurs du groupe rangés de gauche à droite. 10 groupes au plus.');
  for (const g of S.groups) o.push([g.name,g.grp,g.sat,g.past,g.opt].join(' | '));
  o.push('', '[couleurs]', '# nom | R | G | B | blanc (0 à 100) | RGB envoyé aux roues (option, ex. 80 90 100)', '# Exactement 14 couleurs. Après un changement : IMAGES, REMACRO puis SETUP.');
  for (const c of S.colors) o.push([c.name,c.r,c.g,c.b,c.w].concat(c.wheel.trim() ? [c.wheel.trim()] : []).join(' | '));
  o.push('', '[fx]', '# FX par groupe : layout FX GROUPES, installé par LUA "CP(\'FXGINSTALL\')"'); keys('fx');
  o.push('# nom | effet couleur | effet dimmer | séquence couleur | séquence dimmer | options', '# option : blocks=0/2/4/8 (1 à 4 valeurs ; par défaut 0/2/3). Colonne vide = pas de bouton / créé par FXGINSTALL.');
  for (const r of S.fx) o.push([r.name,r.c,r.d,r.sc,r.sd].join(' | ') + (r.opt.trim() ? ' | blocks=' + r.opt.trim() : ''));
  const ref = (s, list, bump) => {
    o.push('', '['+s+']', bump ? '# REFRESH BUMP : cue 1 = groupe au niveau + preset couleur ; cue 2 "release" = dimmer + couleur en Release'
      : "# REFRESH DIM : réécrit la cue 1 de chaque séquence : le groupe au niveau choisi, rien d'autre");
    keys(s);
    o.push('# nom | groupe MA2 OU liste de projecteurs (ex. 211,216) | séquence(s) | options de la ligne',
      bump ? '# options (remplacent les réglages ci-dessus pour cette ligne) : niveau=80 preset=4.130 preset=non release=1.5 release=non trig=go' : '# options : niveau=80');
    for (const x of list){
      const op = [];
      if (x.niveau.trim()) op.push('niveau=' + x.niveau.trim());
      if (bump){ if (x.preset.trim()) op.push('preset=' + x.preset.trim()); if (x.release.trim()) op.push('release=' + x.release.trim()); if (x.trig) op.push('trig=' + x.trig); }
      o.push([x.name,x.grp,x.seqs.trim()].join(' | ') + (op.length ? ' | ' + op.join(' ') : ''));
    }
  };
  ref('dimmers', S.dims, false); ref('bumps', S.bumps, true);
  return o.join('\n') + '\n';
}

// ---- vérifications (mêmes règles que le plugin) ----
const isNum = (v, a, b) => v !== '' && !isNaN(+v) && +v >= a && +v <= b;
function check(){
  const e = {}, add = (sec, id, m) => (e[sec] = e[sec] || []).push({id, m});
  for (const k of KEYS){
    if (S.v[k.s+'.'+k.k] === null) continue;
    const v = String(S.v[k.s+'.'+k.k]).trim(), id = 'k-'+k.s+'-'+k.k;
    if (k.t === 'num' && !isNum(v, k.min, k.max)) add(k.s, id, `${k.k} : nombre de ${k.min} à ${k.max}`);
    if (k.t === 'bool' && !/^(oui|non)$/i.test(v)) add(k.s, id, `${k.k} : oui ou non`);
    if (k.t === 'range' && !/^\d+\s*-\s*\d+$/.test(v)) add(k.s, id, `${k.k} : plage, ex. 111-199`);
    if (k.t === 'preset' && v && !/^\d+(\.\d+)?$/.test(v) && v.toLowerCase() !== 'non') add(k.s, id, `${k.k} : ex. 4.129, ou vide`);
    if (k.t === 'enum' && !k.list.includes(v.toLowerCase())) add(k.s, id, `${k.k} : ${k.list.join(' ou ')}`);
  }
  if (S.groups.length > 10) add('groupes', '', '10 groupes au plus');
  S.groups.forEach((g, i) => {
    if (!g.name.trim()) add('groupes', `g-${i}-name`, `G${i+1} : nom vide`);
    if (!g.grp.trim()) add('groupes', `g-${i}-grp`, `G${i+1} : groupe MA2 manquant`);
    if (!/^\d+\.\d+$/.test(g.sat.trim())) add('groupes', `g-${i}-sat`, `G${i+1} : séquence au format page.executor (ex. 20.101)`);
    if (g.past.trim() && !/^\d+\.\d+$/.test(g.past.trim())) add('groupes', `g-${i}-past`, `G${i+1} : pastel au format page.executor, ou vide`);
    for (const w of g.opt.toLowerCase().split(/[\s,;]+/).filter(Boolean)) if (!/^(roue|rgb|blocks=\d+|odd=rangees|odd=rangées)$/.test(w)) add('groupes', `g-${i}-opt`, `G${i+1} : option inconnue « ${w} »`);
  });
  if (S.colors.length !== 14) add('couleurs', '', `14 couleurs exactement (il y en a ${S.colors.length})`);
  S.colors.forEach((c, i) => {
    if (!c.name.trim()) add('couleurs', `c-${i}-name`, `C${i+1} : nom vide`);
    for (const f of ['r','g','b','w']) if (!isNum(String(c[f]).trim(), 0, 100)) add('couleurs', `c-${i}-${f}`, `C${i+1} : ${f.toUpperCase()} de 0 à 100`);
    if (c.wheel.trim() && !/^\d+(\.\d+)?\s+\d+(\.\d+)?\s+\d+(\.\d+)?$/.test(c.wheel.trim())) add('couleurs', `c-${i}-wheel`, `C${i+1} : RGB roue, 3 nombres (ex. 80 90 100)`);
  });
  if (S.fx.length > 8) add('fx', '', '8 rangées FX au plus');
  S.fx.forEach((r, i) => {
    if (!r.name.trim()) add('fx', `f-${i}-name`, `F${i+1} : nom vide`);
    for (const f of ['c','d','sc','sd']) if (r[f].trim() && !/^\d+$/.test(r[f].trim())) add('fx', `f-${i}-${f}`, `F${i+1} : numéro ou vide`);
    if (r.opt.trim() && !/^\d(\/\d){0,3}$/.test(r.opt.trim())) add('fx', `f-${i}-opt`, `F${i+1} : blocks, ex. 0/2/4/8`);
  });
  [['dimmers', S.dims, 'D'], ['bumps', S.bumps, 'B']].forEach(([sec, list, L]) => list.forEach((x, i) => {
    if (!x.name.trim()) add(sec, `${L}-${i}-name`, `${L}${i+1} : nom vide`);
    if (!x.grp.trim()) add(sec, `${L}-${i}-grp`, `${L}${i+1} : groupe ou projecteurs (ex. 12, ou 211,216)`);
    if (!/^\d+([\s,]+\d+)*$/.test(x.seqs.trim())) add(sec, `${L}-${i}-seqs`, `${L}${i+1} : au moins une séquence (numéros)`);
    if (x.niveau.trim() && !isNum(x.niveau.trim(), 0, 100)) add(sec, `${L}-${i}-niveau`, `${L}${i+1} : niveau de 0 à 100`);
    if (L === 'B'){
      if (x.preset.trim() && !/^(\d+(\.\d+)?|non)$/i.test(x.preset.trim())) add(sec, `B-${i}-preset`, `B${i+1} : preset, ex. 4.130, ou non`);
      if (x.release.trim() && !(/^non$/i.test(x.release.trim()) || isNum(x.release.trim(), 0, 60))) add(sec, `B-${i}-release`, `B${i+1} : fondu en s, ou non`);
    }
  }));
  return e;
}

// ---- rendu ----
const rgb = c => `rgb(${[c.r,c.g,c.b].map(v => Math.round(Math.max(0, Math.min(100, +v || 0)) * 2.55)).join(',')})`;
const past = (c, w) => { const p = (+w || 50) / 100; return `rgb(${[c.r,c.g,c.b].map(v => Math.round(((+v || 0) * (1 - p) + 100 * p) * 2.55)).join(',')})`; };
const ink = c => { const [r, g, b] = [c.r, c.g, c.b].map(v => Math.max(0, Math.min(100, +v || 0)) / 100); return (0.2126 * r + 0.7152 * g + 0.0722 * b) > 0.45 ? '#111' : '#fff'; };
const toHex = c => '#' + [c.r,c.g,c.b].map(v => Math.round(Math.max(0, Math.min(100, +v || 0)) * 2.55).toString(16).padStart(2, '0')).join('');
let PV = { sel: { 2: true, 3: true }, col: 9, pastel: false };   // état de l'aperçu (comme sur la console)
function preview(){
  const pw = S.v['general.pastel_blanc'] ?? 50;
  const btn = (t, cls = '', st = '', act = '') => `<button class="b ${cls}" style="${st}" ${act}>${esc(t)}</button>`;
  const groups = S.groups.map((g, i) => btn(g.name, PV.sel[i] ? 'on' : '', '', `data-pg="${i}"`)).join('') + '<span class="gap"></span>' + btn('ALL', '', '', 'data-pg="all"') + btn('NONE', '', '', 'data-pg="none"');
  const mode = ['UNI','DÉGRADÉ','ODD EVEN'].map((t, k) => btn(t, k === 0 ? 'on' : '')).join('') + '<span class="gap"></span>' + ['A','B','SWAP A/B','WINGS'].map(t => btn(t)).join('')
    + '<span class="gap"></span>' + ['AUCUN','G→D','D→G','C→EXT','EXT→C'].map((t, k) => btn(t, k === 0 ? 'on' : '')).join('') + btn('CUT FADE');
  const cols = S.colors.map((c, n) => btn(c.name, 'c' + (PV.col === n + 1 ? ' on' : ''), `background:${PV.pastel ? past(c, pw) : rgb(c)};color:${PV.pastel ? '#111' : ink(c)}`, `data-pc="${n + 1}"`)).join('')
    + '<span class="gap"></span>' + btn('PASTEL', PV.pastel ? 'on' : '', '', 'data-pp="1"') + btn('LOAD') + btn('GO', '', 'background:#7a1d1d');
  $('#prev').innerHTML = `<div class="rows"><div class="row"><span class="lab">GROUPES</span><div class="cells">${groups}</div></div>`
    + `<div class="row"><span class="lab">MODE</span><div class="cells">${mode}</div></div>`
    + `<div class="row"><span class="lab">COULEUR</span><div class="cells">${cols}</div></div></div>`;
  const on = S.groups.filter((g, i) => PV.sel[i]).map(g => g.name), c = S.colors[PV.col - 1];
  $('#leg').textContent = `Aperçu du layout ${S.v['numeros.layout'] || 20} (une seule rangée de couleurs) : clique les groupes, une couleur, PASTEL pour essayer. `
    + (on.length && c ? `${on.join(', ')} → ${c.name}${PV.pastel ? ' pastel (blanc ' + pw + ' %)' : ''}.` : 'Aucun groupe sélectionné.');
}
$('#prev').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return;
  if (b.dataset.pg === 'all') S.groups.forEach((g, i) => PV.sel[i] = true);
  else if (b.dataset.pg === 'none') PV.sel = {};
  else if (b.dataset.pg) PV.sel[+b.dataset.pg] = !PV.sel[+b.dataset.pg];
  else if (b.dataset.pc) PV.col = +b.dataset.pc;
  else if (b.dataset.pp) PV.pastel = !PV.pastel;
  preview();
});
let tabsKey = '';
function tabs(err){
  const count = {groupes:S.groups.length, couleurs:S.colors.length, fx:S.fx.length, dimmers:S.dims.length, bumps:S.bumps.length};
  const html = SECS.map(s => {
    const n = (err[s.id] || []).length, bad = s.id === 'fichier' ? Object.values(err).flat().length : n;
    return `<button role="tab" aria-selected="${s.id === tab}" data-t="${s.id}">${s.t} ${bad ? `<span class="n bad">${bad}</span>` : (s.id in count ? `<span class="n">${count[s.id]}</span>` : '')}</button>`;
  }).join('');
  if (html !== tabsKey){ tabsKey = html; $('#tabs').innerHTML = html; }   // pas de reconstruction à chaque touche
}
const inp = (id, v, ph = '', ty = 'text') => `<input id="${id}" type="${ty}" value="${esc(v)}" placeholder="${esc(ph)}" ${ty === 'text' ? 'inputmode="text"' : ''}${SESSION && /-grp$/.test(id) ? ' list="ma-groups"' : ''}>`;
function keysHTML(sec){
  const ks = KEYS.filter(k => k.s === sec); if (!ks.length) return '';
  return '<div class="keys">' + ks.map(k => {
    const id = 'k-'+k.s+'-'+k.k, v = S.v[k.s+'.'+k.k] ?? '', dflt = S.v[k.s+'.'+k.k] === null;
    let f;
    if (k.t === 'bool') f = `<select id="${id}">${dflt ? '<option value="" selected>défaut</option>' : ''}<option ${/^oui$/i.test(v) ? 'selected' : ''}>oui</option><option ${/^non$/i.test(v) ? 'selected' : ''}>non</option></select>`;
    else if (k.t === 'enum') f = `<select id="${id}">${dflt ? '<option value="" selected>défaut</option>' : ''}${k.list.map(x => `<option ${x === String(v).toLowerCase() ? 'selected' : ''}>${x}</option>`).join('')}</select>`;
    else f = inp(id, v, dflt ? 'défaut du plugin' : (k.t === 'num' ? `${k.min} à ${k.max}` : ''));
    return `<div class="key"><label for="${id}">${esc(k.k.replace(/_/g, ' '))}</label>${f}<small>${esc(k.d)}</small></div>`;
  }).join('') + '</div>';
}
function grid(list, L, cols, newRow, max){
  let h = '<div class="scroll"><table class="ed"><thead><tr><th></th>' + cols.map(c => `<th>${c.h}</th>`).join('') + '<th></th><th></th></tr></thead><tbody>';
  list.forEach((r, i) => {
    h += `<tr><td class="idx">${L}${i+1}</td>` + cols.map(c => `<td class="${c.cls || ''}">${c.f ? c.f(r, i) : inp(`${L}-${i}-${c.k}`, r[c.k], c.ph || '')}</td>`).join('')
      + `<td class="mv"><button data-mv="${L}-${i}-up" aria-label="Monter ${L}${i+1}" ${i ? '' : 'disabled'}>↑</button><button data-mv="${L}-${i}-dn" aria-label="Descendre ${L}${i+1}" ${i < list.length - 1 ? '' : 'disabled'}>↓</button></td>`
      + `<td class="x"><button data-del="${L}-${i}" aria-label="Supprimer ${L}${i+1}">✕</button></td></tr>`;
  });
  h += '</tbody></table></div>';
  if (newRow && (!max || list.length < max)) h += `<button class="add" data-add="${L}">+ Ajouter une ligne</button>`;
  return h;
}
const LISTS = () => ({g:S.groups, c:S.colors, f:S.fx, D:S.dims, B:S.bumps});
const NEW = {g:() => ({name:'NOUVEAU',grp:'',sat:'20.1',past:'',opt:''}), f:() => ({name:'NOUVEAU',c:'',d:'',sc:'',sd:'',opt:''}),
  D:() => ({name:'NOUVEAU',grp:'',seqs:'',niveau:'',preset:'',release:'',trig:''})};
NEW.B = NEW.D;
function panel(err){
  let h = `<div class="sec"><h2>${SECS.find(s => s.id === tab).t}</h2><p class="hint">${esc(HINT[tab])}</p>`;
  const msgs = err[tab] || [];
  if (tab === 'general' || tab === 'numeros') h += keysHTML(tab);
  if (tab === 'groupes') h += grid(S.groups, 'g', [{k:'name',h:'Nom du bouton'},{k:'grp',h:'Groupe MA2',cls:'grp',ph:'12 ou nom'},{k:'sat',h:'Séquence',ph:'20.101'},{k:'past',h:'Pastel',ph:'vide = aucun'},{k:'opt',h:'Options',ph:'roue, rgb, blocks=2'}], NEW.g, 10);
  if (tab === 'couleurs') h += grid(S.colors, 'c', [{k:'name',h:'Nom'},{h:'Couleur',f:(c, i) => `<input type="color" id="c-${i}-pick" value="${toHex(c)}" aria-label="Couleur ${esc(c.name)}">`},
    {k:'r',h:'R',cls:'num'},{k:'g',h:'G',cls:'num'},{k:'b',h:'B',cls:'num'},{k:'w',h:'Blanc',cls:'num'},{k:'wheel',h:'RGB roue',ph:'ex. 80 90 100'}], null);
  if (tab === 'fx'){ h += keysHTML('fx') + grid(S.fx, 'f', [{k:'name',h:'Nom'},{k:'c',h:'Effet couleur',cls:'num'},{k:'d',h:'Effet dimmer',cls:'num'},{k:'sc',h:'Séq. couleur',cls:'num',ph:'auto'},{k:'sd',h:'Séq. dimmer',cls:'num',ph:'auto'},{k:'opt',h:'Blocks',ph:'0/2/3'}], NEW.f, 8); }
  if (tab === 'dimmers') h += keysHTML('dimmers') + grid(S.dims, 'D', [{k:'name',h:'Nom'},{k:'grp',h:'Groupe ou projecteurs',ph:'12 ou 211,216'},{k:'seqs',h:'Séquence(s)',ph:'10'},{k:'niveau',h:'Niveau %',cls:'num',ph:'défaut'}], NEW.D);
  if (tab === 'bumps') h += keysHTML('bumps') + grid(S.bumps, 'B', [{k:'name',h:'Nom'},{k:'grp',h:'Groupe ou projecteurs',ph:'28 ou 201,202'},{k:'seqs',h:'Séquence(s)',ph:'208'},
    {k:'niveau',h:'Niveau %',cls:'num',ph:'défaut'},{k:'preset',h:'Preset',cls:'num',ph:'défaut'},{k:'release',h:'Release s',cls:'num',ph:'défaut'},
    {k:'trig',h:'Départ',f:(x, i) => `<select id="B-${i}-trig"><option value="">défaut</option>${['follow','go'].map(t => `<option ${x.trig === t ? 'selected' : ''}>${t}</option>`).join('')}</select>`}], NEW.B);
  if (tab === 'fichier'){
    const all = Object.values(err).flat();
    h += `<div class="out">${all.length ? '<ul class="msgs">' + all.map(m => `<li>${esc(m.m)}</li>`).join('') + '</ul>' : '<p class="okmsg">Aucune erreur : le plugin pourra lire ce fichier.</p>'}<pre>${esc(text())}</pre></div>`;
  } else if (msgs.length) h += '<ul class="msgs" style="margin-top:14px">' + msgs.map(m => `<li>${esc(m.m)}</li>`).join('') + '</ul>';
  $('#panel').innerHTML = h + '</div>';
  for (const m of msgs) if (m.id){ const el = document.getElementById(m.id); if (el) el.classList.add('err'); }
}
let pvKey = '', saveT = 0;
function render(full){
  const err = check();
  tabs(err);
  // l'aperçu ne dépend que des groupes, des couleurs, du blanc pastel et du n° de layout
  const k = JSON.stringify([S.groups.map(g => g.name), S.colors, S.v['general.pastel_blanc'], S.v['numeros.layout']]);
  if (full || k !== pvKey){ pvKey = k; preview(); }
  if (full) panel(err); else {
    const bad = new Set((err[tab] || []).map(m => m.id));
    document.querySelectorAll('#panel input').forEach(el => el.classList.toggle('err', bad.has(el.id)));
  }
  // modifications par rapport au fichier ouvert (lignes réellement différentes)
  const a = text().split('\n'), b0 = origLines;
  const n = a.filter(l => l.trim() && !l.startsWith('#') && !b0.has(l)).length;
  $('#chg').textContent = n ? `${n} ligne${n > 1 ? 's' : ''} modifiée${n > 1 ? 's' : ''}` : 'aucune modification';
  clearTimeout(saveT);
  saveT = setTimeout(() => { try { localStorage.setItem(DRAFT, JSON.stringify({orig, text: text()})); } catch(e){} }, 300);
}
let origLines = new Set();
function load(t, o){ if (o !== undefined) orig = o; origLines = new Set(textOf(parse(orig || t)).split('\n')); S = parse(t); render(true); }
const toast = m => { const t = $('#toast'); t.textContent = m; t.hidden = false; clearTimeout(toast.h); toast.h = setTimeout(() => t.hidden = true, 2600); };

// ---- événements ----
$('#tabs').addEventListener('click', e => { const b = e.target.closest('button[data-t]'); if (b){ tab = b.dataset.t; render(true); } });
$('#panel').addEventListener('input', e => {
  const id = e.target.id; if (!id) return;
  let m;
  if ((m = id.match(/^k-(\w+)-(\w+)$/))) S.v[m[1]+'.'+m[2]] = (e.target.value === '' && e.target.tagName === 'SELECT') ? null : e.target.value;
  else if ((m = id.match(/^c-(\d+)-pick$/))){
    const c = S.colors[+m[1]], hx = e.target.value;
    [c.r, c.g, c.b] = [1, 3, 5].map(k => String(Math.round(parseInt(hx.substr(k, 2), 16) / 2.55)));
    ['r','g','b'].forEach(f => { const el = document.getElementById(`c-${m[1]}-${f}`); if (el) el.value = c[f]; });
  } else if ((m = id.match(/^(\w)-(\d+)-(\w+)$/))) LISTS()[m[1]][+m[2]][m[3]] = e.target.value;
  render(false);
  if ((m = id.match(/^c-(\d+)-[rgb]$/))){ const p = document.getElementById(`c-${m[1]}-pick`); if (p) p.value = toHex(S.colors[+m[1]]); }
});
$('#panel').addEventListener('click', e => {
  const d = e.target.closest('[data-del]'), a = e.target.closest('[data-add]'), mv = e.target.closest('[data-mv]');
  if (mv){ const [L, i, w] = mv.dataset.mv.split('-'), l = LISTS()[L], j = +i + (w === 'up' ? -1 : 1); if (j >= 0 && j < l.length){ [l[+i], l[j]] = [l[j], l[+i]]; render(true); const nb = document.querySelector(`[data-mv="${L}-${j}-${w}"]`) || document.querySelector(`[data-mv="${L}-${j}-${w === 'up' ? 'dn' : 'up'}"]`); if (nb) nb.focus(); } return; }
  if (d){ const [L, i] = d.dataset.del.split('-'); if (L === 'c' && S.colors.length <= 14 && !confirmDel(d)) return; LISTS()[L].splice(+i, 1); render(true); }
  if (a){ LISTS()[a.dataset.add].push(NEW[a.dataset.add]()); render(true); }
});
function confirmDel(btn){ if (btn.dataset.sure) return true; btn.dataset.sure = 1; btn.textContent = 'Sûr ?'; toast('Il faut 14 couleurs : clique encore pour supprimer quand même.'); return false; }
const openFile = f => { if (f) f.text().then(t => { load(t, t); toast(`${f.name} ouvert`); }); };
$('#open').addEventListener('change', e => { openFile(e.target.files[0]); e.target.value = ''; });
document.addEventListener('dragover', e => { e.preventDefault(); document.body.classList.add('drop'); });
document.addEventListener('dragleave', e => { if (!e.relatedTarget) document.body.classList.remove('drop'); });
document.addEventListener('drop', e => { e.preventDefault(); document.body.classList.remove('drop'); openFile(e.dataTransfer.files[0]); });
let DL = null;   // enregistrement par la plateforme (page publiée) ; sinon lien de téléchargement (fichier ouvert sur le PC)
try { if (window.claude && window.claude.use) window.claude.use('downloads').then(d => { DL = d; }, () => {}); } catch(e){}
$('#dl').addEventListener('click', () => {
  const n = Object.values(check()).flat().length, warn = n ? ` (attention : ${n} erreur(s), voir l'onglet Fichier)` : '';
  if (DL){
    DL.save({filename:FNAME, data:text()}).then(() => toast(FNAME + ' enregistré' + warn),
      e => toast(e && e.code === 'declined' ? 'Enregistrement annulé' : 'Enregistrement impossible ici : utilise « Copier le texte »'));
    return;
  }
  const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([text()], {type:'text/plain'})); a.download = FNAME;
  document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 1000);
  toast(SESSION ? 'Enregistré dans Téléchargements : appuie sur OK dans grandMA2' + warn : FNAME + ' téléchargé' + warn);
});
$('#cp').addEventListener('click', () => { navigator.clipboard.writeText(text()).then(() => toast('Texte copié : colle-le dans ColorPick_config.txt'), () => { tab = 'fichier'; render(true); toast('Copie impossible ici : sélectionne le texte de l\'onglet Fichier'); }); });
$('#reset').addEventListener('click', () => { load(orig); toast('Revenu au fichier ouvert'); });

let start = DEFAULT;
try { const d = JSON.parse(localStorage.getItem(DRAFT) || 'null'); if (d && d.text){ start = d.text; orig = d.orig || DEFAULT; } } catch(e){}
if (SESSION){
  $('.sub').textContent = `Réglages du show ${SESSION.show || ''} : modifie, appuie sur « Enregistrer pour la console », puis sur OK dans la fenêtre ColorPick de grandMA2.`;
  $('#dl').textContent = 'Enregistrer pour la console';
  $('#openL').style.display = 'none';
  const dlst = document.createElement('datalist'); dlst.id = 'ma-groups';
  for (const g of SESSION.groups || []){ const o = document.createElement('option'); o.value = String(g.id); o.label = g.name; dlst.appendChild(o); }
  document.body.appendChild(dlst);
}
load(start);
}
</script>

</html>]=====]

-- ---------- entrée ----------
local now = os.clock
-- clear : commande ajoutée à la fin (remise à zéro de $PK_ACT, sans appel séparé)
-- executors pastel retenus par SETUP ($PK_PAST = "20.113;20.121;...", un par groupe)
local pastApplied = false
local function applyPast()
  if pastApplied then return end
  pastApplied = true
  local s = getv("PK_PAST")
  if s == "" then return end
  local i = 0
  for e in (s .. ";"):gmatch("([^;]*);") do
    i = i + 1
    if GROUPS[i] and GROUPS[i].past and e ~= "" then GROUPS[i].past = e end
  end
end

local DIAGF = { noref = { POOL = true, TRIM = true, OLD = true, CLEANOLD = true } }   -- actions de diagnostic : ne redessinent pas les boutons
local function run(act, clear)
  QUEUE = nil; FIRE = {}; OUT, nOut = {}, 0; POST = {}     -- rien ne traîne d'une action interrompue
  driveDone = false
  local t0 = now()
  local timing = getv("PK_TIME") == "1"
  if timing then gma.feedback("ColorPick " .. act .. " : début") end   -- heure de la console
  applyPast()
  if CFG.err and not CFG.errShown then           -- fichier de réglages illisible
    CFG.errShown = true
    gma.gui.msgbox('ColorPick', CFG.err)
  end

  -- lancé directement depuis le pool Plugins : installation
  -- (déjà installé : rafraîchissement complet des boutons)
  -- premier clic après le chargement du plugin (ou du show) : tous les boutons sont
  -- redessinés, au cas où l'affichage fait au chargement n'aurait pas pris
  if act ~= "" and not DIAGF.first and not DIAGF.noref[act] then DIAGF.first = true; resetDisplayCache() end
  if act == "" then
    local l = labelOf('Macro 1.' .. (MBASE + 1))
    if l and (not SAFE or starts(l, "CP ") or starts(l, GROUPS[1].name)) then
      fxScanned = false
      resetDisplayCache()
      refresh()
      flushOut()
    else
      install()
    end
    return
  end

  local which
  -- "SETUP MAC", "PRECALC 1 2"... : seulement certains groupes
  local base, arg = act:match("^(%u+)%s+(.+)$")
  if (base == "SETUP" or base == "PRECALC" or base == "REFRESH") and not ACT[act] then
    CFG.only = CFG.parseOnly(arg)
    if not CFG.only then
      gma.gui.msgbox('ColorPick', 'Groupe inconnu : "' .. arg .. '"\nEx. : SETUP MAC, REFRESH 1 2, REFRESH LED SOL')
      return
    end
    local ok, e = pcall(ACT[base])
    CFG.only = nil
    if not ok then error(e, 0) end
    act = base
  end
  local f = (base == nil or act ~= base) and ACT[act] or nil
  if f then
    which = f()
  else
    local n = tonumber(act:sub(2))
    f = n and NUM[act:sub(1, 1)]
    if f then which = f(n) end
  end
  closeBlind()                  -- cues construites pendant l'action (un seul Blind)
  local t1 = now()
  flushFire()                   -- 1. la lumière
  local t2 = now()
  if timing then gma.feedback("ColorPick " .. act .. " : lumière envoyée") end
  if DIAGF.noref[act] then                -- diagnostic : rien à redessiner
    if clear then gma.cmd(clear) end
    return
  end
  refresh(which)                -- 2. les boutons + la sauvegarde de l'état
  local nImg = flushOut(clear)
  if getv("PK_TIME") == "1" then
    -- les heures de la console (début / lumière envoyée / fin) font foi ; les valeurs
    -- de l'horloge Lua sont données à titre indicatif
    gma.feedback(string.format("ColorPick %s : fin (%d commandes boutons) - horloge Lua : %.1f / %.1f / %.1f",
      act, nImg, (t1 - t0) * 1000, (t2 - t1) * 1000, (now() - t2) * 1000))
  end
end

-- Entrée rapide pour les macros : LUA "CP('C4')"
-- (pas de SetVar ni de relecture de variable)
-- une seule action à la fois : un bouton pressé pendant une action longue (RESETUP,
-- IMAGES...) est ignoré au lieu de casser l'action en cours. CP('UNLOCK') débloque.
local BUSY, BUSY_T = nil, 0
local function runOnce(act, clear)
  if act == "UNLOCK" then BUSY = nil; gma.feedback("ColorPick : débloqué"); return end
  if BUSY and os.time() - BUSY_T < 3600 then
    gma.feedback('ColorPick : "' .. BUSY .. '" en cours, "' .. act .. '" ignoré (LUA "CP(\'UNLOCK\')" si bloqué)')
    return
  end
  BUSY, BUSY_T = (act ~= "" and act or "installation"), os.time()
  local ok, e = pcall(run, act, clear)
  BUSY = nil
  if not ok then error(e, 0) end
end
CP = function(a) runOnce(a and tostring(a) or "") end

-- Entrée par  SetVar $PK_ACT = "..."  puis  Plugin "ColorPick"  (anciennes macros)
local function main()
  local act = gma.show.getvar("PK_ACT")
  act = act and tostring(act) or ""
  if act == "" then runOnce("") else runOnce(act, 'SetVar $PK_ACT=""') end
end

return main
