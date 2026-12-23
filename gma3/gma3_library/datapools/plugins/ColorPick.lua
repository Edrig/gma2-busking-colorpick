--[[
ColorPick pour grandMA3 (2.5) : color picker de busking construit sur les recipes.

  Une séquence par groupe ("CP <groupe>") : chaque cue = une recipe line
  (groupe + preset couleur 4.x). Changer une couleur (preset) ou un groupe :
  la console recuit (cook) les cues toute seule, rien à restocker.

  Plugin "ColorPick"           fenêtre RÉGLAGES (groupes, couleurs, numéros, bumps)
  Plugin "ColorPick" "SETUP"   crée / refait presets, séquences, macros, layouts
  Plugin "ColorPick" "COOK"    recuit toutes les séquences CP
  Plugin "ColorPick" "VERSION"
  Les boutons des layouts appellent le plugin avec leurs propres arguments.

  Le plugin ne remplace que ses propres objets (nom qui commence par "CP ").
  Un objet du show déjà à un des numéros réservés : rien n'est écrit sans
  confirmation.
]]

local pluginName = select(1, ...)
local signalTable = select(3, ...)
local myHandle = select(4, ...)
local CP_VERSION = "0.9.0"

-------------------------------------------------------------------------------
-- RÉGLAGES PAR DÉFAUT. Ils se changent dans la fenêtre RÉGLAGES (Plugin "ColorPick"),
-- qui les garde dans le show ; ces valeurs ne servent que pour un show neuf.
-------------------------------------------------------------------------------
local CONFIG = {
  -- groupes du show : { bouton, groupe (numéro ou nom), options }
  -- options : roue = pas de pastel (roue de couleur), rgb = pas de voie blanche
  -- liste vide = les 12 premiers groupes du pool
  groupes = {
    -- { "LED RUSH", 3 },
    -- { "MAC FACE", "MAC FACE", "roue" },
  },

  -- 15 couleurs, mêmes noms et même ordre que le layout LOS du StartShow : nom, R, G, B (0-100),
  -- blanc (0-100), teinte du bouton (R, G, B) si elle n'est pas celle de la lumière
  couleurs = {
    { "White",      100, 100, 100, 100 },
    { "CTO",        100,  55,  10, 100, { 100, 82, 62 } },
    { "CTB",         60,  75, 100, 100, { 68, 100, 96 } },
    { "Red",        100,   0,   0,   0 },
    { "Orange",     100,  45,   0,   0 },
    { "Yellow",     100, 100,   0,   0 },
    { "Fern Green",  28, 100,   0,   0, { 52, 100, 0 } },
    { "Full Green",   0, 100,   0,   0 },
    { "Sea Green",    0, 100,  50,   0 },
    { "Cyan",         0, 100, 100,   0 },
    { "Lavender",     0,  50, 100,   0 },
    { "Blue",         0,   0, 100,   0 },
    { "Violet",      25,   0, 100,   0, { 50, 0, 100 } },
    { "Magenta",    100,   0, 100,   0 },
    { "Pink",       100,   0,  50,   0 },
  },

  general = {
    fade         = 0.6,               -- fondu des cues couleur (s)
    delay        = 1,                 -- durée de la vague de delay (s)
    selfix       = 1,                 -- 1 : cliquer un groupe sélectionne aussi ses projecteurs (SelFix)
    pastel_blanc = 50,                -- % de blanc ajouté en pastel
    pastel_rgb   = 0.4,               -- pastel sans voie blanche : mélange vers le blanc (0 à 1)
    attributs    = { r = "ColorRGB_R", g = "ColorRGB_G", b = "ColorRGB_B", w = "ColorRGB_W" },
    -- attributs CMY (projecteurs à trichromie) ; {} pour ne pas les envoyer
    cmy          = { c = "ColorSub_C", m = "ColorSub_M", y = "ColorSub_Y" },
  },

  fx = {
    speed_master = 1,     -- les phasers suivent ce speed master (vitesse au fader)
    formes = {            -- FX DIM : nom, pas (niveaux), transition (%)
      { "SIN",    { 100, 0 },          100 },
      { "PULSE",  { 100, 0, 0, 0 },    100 },
      { "ON-OFF", { 100, 0 },          0 },
      { "RAMP",   { 100, 50, 0 },      100 },
    },
    wings  = { 0, 2, 4 },   -- valeurs du bouton WINGS
    blocks = { 0, 2, 4 },   -- valeurs du bouton BLOCKS
  },

  dimmers = { niveau = 100 },

  -- bumps : { nom, groupe OU liste de projecteurs ("201,202,205"), couleur (n° 1-15 ou nil) }
  bumps = {
    -- { "GRILL JARDIN", "201,202,205,206", 4 },
  },
  bump_niveau = 100,

  -- picker GOBO / BEAM / FOCUS (layout CP GOBO, comme le StartShow : une rangée par
  -- groupe, un bouton par preset du show, une rangée TOUS)
  gobo = {
    groupes = {},                                   -- { bouton, groupe }
    presets = { gobo = "", beam = "", focus = "" }, -- n° des presets des pools 3, 5 et 6 (ex. "1-10, 15")
  },

  -- numéros réservés (plages libres dans le show)
  numeros = {
    presets_couleur = 301,   -- pool 4 : 301-315 saturés, 316-330 pastel
    presets_live    = 331,   -- pool 4 : 331 "CP FX 1", 332 "CP FX 2", 333 "CP BUMP" (réécrits à chaque clic)
    presets_fx      = 401,   -- pool 4 : 401-1300, phasers couleur, un par paire (créés à la demande)
    presets_dimmer  = 301,   -- pool 1 : 301 = niveau, 302+ = formes FX DIM
    seq_couleur     = 3001,  -- une séquence par groupe
    seq_dimmer      = 3101,  -- une séquence par groupe
    seq_bump        = 3201,  -- une séquence par bump
    groupes_bump    = 3001,  -- groupes créés pour les bumps en liste de projecteurs
    macros          = 3001,  -- boutons des layouts
    apparences      = 3001,  -- 3001-3273
    images          = 301,   -- pool Images 3.301-3.566
    images_sup      = 581,   -- pool Images 3.581-3.592 : boutons de la 15e couleur
    layout_picker   = 33,
    layout_fx       = 0,     -- layout CP FX : 0 = pas créé (34 pour le remettre)
    seq_gobo        = 3301,  -- gobo 3301+, beam 3321+, focus 3341+ (une par groupe)
    macros_gobo     = 3101,  -- boutons du layout GOBO (3101-4240)
    layout_gobo     = 35,
    apparences_layout = 6023, -- couleur des tuiles : 6023 CP PICKER, 6024 CP FX (gardées si elles existent)
    macros_fxcol    = 4241,  -- rangées COULEUR 1 / COULEUR 2 / BUMP du layout FX, carrés de fond des groupes, timing, pastels (4241-4349)
  },
}

-------------------------------------------------------------------------------
-- outils
-------------------------------------------------------------------------------
local fmt = string.format
local NC = #CONFIG.couleurs
local NC0 = 14 -- les 14 premières gardent leurs numéros de macros, d'images et d'apparences
-- une couleur choisie va de 1 à 2 x NC : au-delà de NC, c'est la couleur n - NC en pastel
local function colBase(n) return (n - 1) % NC + 1 end
local function colName(n) return CONFIG.couleurs[colBase(n)][1] .. (n > NC and " pastel" or "") end
-- ancienne palette de 14 couleurs (avant 0.9.0) : numéro dans la nouvelle
local OLD14 = { 1, 3, 2, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15 }
local DEFCOL = {}
for n, c in ipairs(CONFIG.couleurs) do DEFCOL[n] = { c[1], c[2], c[3], c[4] } end
local DEFPASTEL = CONFIG.general.pastel_rgb
local N = CONFIG.numeros
local CUE_PASTEL, CUE_DYN, CUE_FX, CUE_DIM, CUE_FORM = 20, 50, 60, 1, 10

local LOG = { err = 0, n = 0, last = {} }
local function log(m) Printf("[ColorPick] " .. m) end
local function warn(m) ErrPrintf("[ColorPick] " .. m) end

local function cmd(c, ...)
  if select("#", ...) > 0 then c = fmt(c, ...) end
  local ok, r = pcall(Cmd, c)
  LOG.n = LOG.n + 1
  -- la console répond "OK" (ou "Ok") ; tout le reste est un refus
  if not ok or (r ~= nil and r ~= true and not tostring(r):upper():find("^%s*OK")) then
    LOG.err = LOG.err + 1
    if #LOG.last < 8 then LOG.last[#LOG.last + 1] = c .. " -> " .. tostring(r) end
    if not LOG.firstApp and (c:find("Appearance") or c:find("Image")) then LOG.firstApp = c .. " -> " .. tostring(r) end
    return false
  end
  if LOG.n % 25 == 0 then coroutine.yield(0.01) end
  return true
end

local function obj(ref)
  local ok, l = pcall(ObjectList, ref)
  if ok and type(l) == "table" and l[1] then return l[1] end
end

local function prop(o, k)
  local ok, v = pcall(function() return o:Get(k) end)
  if ok then return v end
end

local function setp(ref, k, v)
  local o = obj(ref)
  if not o then LOG.err = LOG.err + 1; return false end
  local ok = pcall(function() o:Set(k, tostring(v)) end)
  if not ok then LOG.err = LOG.err + 1 end
  return ok
end

local function name(o) return o and (o.name or prop(o, "Name")) or nil end
local function ours(o) local n = name(o); return n and n:sub(1, 3) == "CP " end
local function q(s) return '"' .. tostring(s):gsub('"', "'") .. '"' end

-- état gardé dans le show (GlobalVars)
local ST = {}
local function loadState()
  local s = GetVar(GlobalVars(), "ColorPick") or ""
  ST = { sel = {}, g = {}, fxd = {}, fxc = {}, gb = {}, pend = {}, dy = {}, ab = "A", mode = "U", w = 0, pastel = false, fade = true,
    load = false, store = false, delay = 1, wings = 1, blocks = 1, lx = { 1, 1, 1 } }
  for k, v in tostring(s):gmatch("(%w+)=([^;]*)") do
    if k == "sel" or k == "fxc" or k == "pend" or k == "dy" then for g in v:gmatch("%d+") do ST[k][tonumber(g)] = true end
    elseif k == "fxd" then for g, c in v:gmatch("(%d+):(%d+)") do ST.fxd[tonumber(g)] = tonumber(c) end
    elseif k == "g" then
      for gi, a, b, m, w in v:gmatch("(%d+):(%d+):(%d+):(%a):(%d+)") do
        ST.g[tonumber(gi)] = { a = tonumber(a), b = tonumber(b), m = m, w = tonumber(w) }
      end
    elseif k == "gb" then for f, r, c in v:gmatch("(%d+):(%d+):(%d+)") do ST.gb[f .. ":" .. r] = tonumber(c) end
    elseif k == "pastel" or k == "fade" or k == "load" or k == "store" then ST[k] = v == "1"
    elseif k == "dp" or k == "fp" then ST[k] = v ~= "" and v or nil
    elseif k == "ab" then ST.ab = v == "B" and "B" or "A"
    elseif k == "lx" then local i = 0; for c in v:gmatch("%d+") do i = i + 1; ST.lx[i] = tonumber(c) end
    elseif k == "mode" then ST.mode = (v == "D" or v == "O") and v or "U"
    else ST[k] = tonumber(v) or ST[k] end
  end
end
local function stateStr()
  local function set(t) local o = {}; for g in pairs(t) do o[#o + 1] = g end; table.sort(o); return table.concat(o, ",") end
  local g, fxd, gb = {}, {}, {}
  for gi, s in pairs(ST.g) do g[#g + 1] = fmt("%d:%d:%d:%s:%d", gi, s.a, s.b or s.a, s.m or "U", s.w or 0) end
  for gi, c in pairs(ST.fxd) do fxd[#fxd + 1] = gi .. ":" .. c end
  for k, c in pairs(ST.gb) do gb[#gb + 1] = k .. ":" .. c end
  local b = function(x) return x and "1" or "0" end
  return fmt("mode=%s;w=%d;sel=%s;g=%s;fxc=%s;fxd=%s;gb=%s;pend=%s;ab=%s;pastel=%s;fade=%s;load=%s;store=%s;delay=%d;wings=%d;blocks=%d;focus=%s;look=%s;lx=%d:%d:%d;tf=%s;td=%s;tg=%d;tw=%d;tl=%s;fa=%s;fb=%s;dp=%s;fp=%s;rv=%d;dy=%s;nc=%d",
    ST.mode, ST.w or 0, set(ST.sel), table.concat(g, ","), set(ST.fxc), table.concat(fxd, ","), table.concat(gb, ","), set(ST.pend), ST.ab,
    b(ST.pastel), b(ST.fade), b(ST.load), b(ST.store), ST.delay, ST.wings, ST.blocks, tostring(ST.focus or ""), tostring(ST.look or ""),
    ST.lx[1] or 1, ST.lx[2] or 1, ST.lx[3] or 1, tostring(ST.tf or ""), tostring(ST.td or ""), ST.tg or 0, ST.tw or 0,
    tostring(ST.tl or ""), tostring(ST.fa or ""), tostring(ST.fb or ""), ST.dp or "", ST.fp or "", ST.rv or 0, set(ST.dy), NC)
end
-- deux clics rapprochés tournent en même temps : chacun n'écrit que ce qu'il a changé
local BASE = {}
local function splitState(s)
  local t, order = {}, {}
  for k, v in tostring(s or ""):gmatch("(%w+)=([^;]*)") do t[k] = v; order[#order + 1] = k end
  return t, order
end
local function markState()
  -- état écrit avec l'ancienne palette de 14 couleurs : numéros traduits une fois
  if (GetVar(GlobalVars(), "ColorPick") or "") ~= "" and ST.nc ~= NC then
    local function new(n) return n and (OLD14[n] or 1) + (ST.pastel and NC or 0) end
    for _, g in pairs(ST.g) do g.a, g.b = new(g.a), new(g.b) end
    for i = 1, 3 do ST.lx[i] = OLD14[ST.lx[i] or 1] or 1 end
    ST.nc = NC
    SetVar(GlobalVars(), "ColorPick", stateStr())
  end
  BASE = splitState(stateStr())
end
local function saveState()
  local mine, order = splitState(stateStr())
  local cur = splitState(GetVar(GlobalVars(), "ColorPick"))
  local o = {}
  for _, k in ipairs(order) do
    local v = mine[k]
    if v == BASE[k] and cur[k] ~= nil then v = cur[k] end
    o[#o + 1] = k .. "=" .. v
  end
  SetVar(GlobalVars(), "ColorPick", table.concat(o, ";"))
  BASE = mine
end

-------------------------------------------------------------------------------
-- groupes
-------------------------------------------------------------------------------
local GROUPS -- { {label, no, roue, rgb} }
local function resolveGroups()
  GROUPS = {}
  local list = CONFIG.groupes
  if #list == 0 then
    list = {}
    local pool = DataPool().Groups
    for _, g in ipairs(pool and pool:Children() or {}) do
      if #list < 12 and not ours(g) then list[#list + 1] = { name(g), g.no } end
    end
  end
  for i, e in ipairs(list) do
    local ref = type(e[2]) == "number" and ("Group " .. e[2]) or ("Group " .. q(e[2]))
    local g = obj(ref)
    if not g then
      warn("groupe introuvable : " .. tostring(e[2]) .. " (" .. tostring(e[1]) .. ")")
    else
      local o = tostring(e[3] or "")
      GROUPS[#GROUPS + 1] = { label = e[1] or name(g), no = g.no, roue = o:find("roue") ~= nil, rgb = o:find("rgb") ~= nil }
    end
  end
  return #GROUPS > 0
end

-------------------------------------------------------------------------------
-- numéros
-------------------------------------------------------------------------------
local function pColor(n, past) return N.presets_couleur + n - 1 + (past and NC or 0) end
local function pPair(a, b) return N.presets_fx + (a - 1) * 2 * NC + b - 1 end
local function sColor(g) return N.seq_couleur + g - 1 end
local function sDim(g) return N.seq_dimmer + g - 1 end
local function cueColor(n, past) return colBase(n) + ((past or n > NC) and CUE_PASTEL or 0) end

-- boutons : une clé par macro, numéro = macros + position dans KEYS (fixe)
local KEYS, KIDX = {}, {}
local function addKey(k) KEYS[#KEYS + 1] = k; KIDX[k] = #KEYS end
for i = 1, 16 do addKey("G" .. i) end
for _, k in ipairs({ "ALL", "NONE", "UNI", "DEG", "OE", "A", "B", "SWAP", "WINGS" }) do addKey(k) end
for i = 1, 5 do addKey("D" .. i) end
addKey("FADE")
for i = 1, NC0 do addKey("C" .. i) end
for _, k in ipairs({ "PASTEL", "DIRECT", "GO" }) do addKey(k) end
for i = 1, 8 do addKey("L" .. i) end
for _, k in ipairs({ "STORE", "HARMO", "OFF", "DIM", "DIMOFF", "REGLAGES", "FXC" }) do addKey(k) end
for i = 1, 6 do addKey("F" .. i) end
for _, k in ipairs({ "FXW", "FXB", "FXOFF" }) do addKey(k) end
for _, k in ipairs({ "T_GROUPES", "T_MODE", "T_DELAY", "T_COULEUR", "T_LOOKS", "T_OUTILS", "T_FX", "T_GOBO", "T_BEAM", "T_FOCUS" }) do addKey(k) end
-- rangées COULEUR 1 / COULEUR 2 / BUMP du layout FX : macros à part (macros_fxcol)
local XIDX, NX = {}, 0
local function addXKey(k) KEYS[#KEYS + 1] = k; NX = NX + 1; XIDX[k] = NX end
for _, p in ipairs({ "X", "Y", "Z" }) do for i = 1, NC0 do addXKey(p .. i) end end
for _, k in ipairs({ "XSWAP", "T_FX1", "T_FX2", "T_BUMP" }) do addXKey(k) end
-- H1 à H16 : carré de fond des groupes (couleur B), derrière le bouton G ; macro vide
for i = 1, 16 do addXKey("H" .. i) end
-- timing (comme les layouts du StartShow) : 4 valeurs fixes + INPUT
local TIMING = {
  TF = { title = "XFADE (s)",  vals = { 0, 1, 2, 3 }, max = 60 },
  TD = { title = "XDELAY (s)", vals = { 0, 1, 2, 3 }, max = 60 },
  TG = { title = "XGROUP",     vals = { 0, 2, 3, 4 }, max = 32, int = true },
  TW = { title = "XWING",      vals = { 0, 2, 4, 6 }, max = 32, int = true },
}
for _, p in ipairs({ "TF", "TD", "TG", "TW" }) do for i = 1, 5 do addXKey(p .. i) end end
for _, k in ipairs({ "T_XFADE", "T_XDELAY", "T_XGROUP", "T_XWING" }) do addXKey(k) end
-- sens de la vague : flèche gauche (D > G), flèche droite (G > D)
for _, k in ipairs({ "TS1", "TS2", "T_SENS" }) do addXKey(k) end
-- couleurs au-delà de 14, puis la rangée PASTEL (P1 à P15)
for n = NC0 + 1, NC do for _, p in ipairs({ "C", "X", "Y", "Z" }) do addXKey(p .. n) end end
for n = 1, NC do addXKey("P" .. n) end
addXKey("T_PASTEL")
local function sensInv()
  local d = ST.delay or 1
  if d == 1 then return (ST.rv or 0) == 1 end
  return d == 3 or d == 4
end
local function delaySec() return ST.td or CONFIG.general.delay or 1 end
-- valeur en cours d'un réglage de timing
local function timingNow(p)
  if p == "TF" then return ST.fade and (ST.tf or CONFIG.general.fade) or 0 end
  if p == "TD" then return (ST.delay or 1) == 1 and 0 or delaySec() end
  return (p == "TG" and ST.tg or p == "TW" and ST.tw) or 0
end
-- plage « x Thru y » en cours (saisie par INPUT) : delay tl > td, fondu fa > fb
local function timingRange(p)
  if p == "TF" and ST.fade and ST.fb then return ST.fa or 0, ST.fb end
  if p == "TD" and (ST.delay or 1) > 1 and ST.tl then return ST.tl, ST.td or 0 end
end
-- tous les points de la plage (« x Thru y Thru z » : dp / fp), nil sans plage
local function timingPts(p)
  local a, b = timingRange(p)
  if not a then return nil end
  local l = p == "TF" and ST.fp or p == "TD" and ST.dp
  if not l then return { a, b } end
  local t = {}
  for x in l:gmatch("[^:]+") do t[#t + 1] = tonumber(x) end
  return t
end
-- plus de deux points : impossible dans une recipe, la couleur passe par la cue calculée
local function timingMulti()
  return #(timingPts("TD") or {}) > 2 or #(timingPts("TF") or {}) > 2
end
local function timingText(p, sep)
  local t = timingPts(p)
  if t then
    for i, x in ipairs(t) do t[i] = fmt("%g", x) end
    return table.concat(t, sep)
  end
  return fmt("%g", timingNow(p))
end
-- « 1.5 », « 0 Thru 2 », « 0 t 2 », « 0 > 2 », « 0 Thru 2 Thru 0 » : liste de nombres, ou nil
local function parseTiming(t, max)
  t = tostring(t):lower():gsub(",", "."):gsub("thru", "|"):gsub("à", "|"):gsub("[t>/%-]", "|")
  local v = {}
  for x in (t .. "|"):gmatch("([^|]*)|") do
    local n = tonumber((x:gsub("%s+", "")))
    if not n or n < 0 or n > max then return nil end
    v[#v + 1] = n
  end
  if #v > 8 then return nil end
  return v
end
-- bouton allumé : 1 à 4 = valeur fixe, 5 = INPUT
local function timingOn(p)
  if timingRange(p) then return 5 end
  local v = timingNow(p)
  for i, x in ipairs(TIMING[p].vals) do if x == v then return i end end
  return 5
end
-- la touche existe-t-elle avec les réglages en cours (groupes, formes FX) ?
local function keyUsed(k)
  local gi, fi = tonumber(k:match("^[GH](%d+)$") or ""), tonumber(k:match("^F(%d+)$") or "")
  return (not gi or GROUPS[gi] ~= nil) and (not fi or CONFIG.fx.formes[fi] ~= nil)
end
local function mk(k)
  if XIDX[k] then return N.macros_fxcol + XIDX[k] - 1 end
  return N.macros + KIDX[k] - 1
end

-- apparences : une par (couleur, masque) ; couleurs = les 15 + couleurs des boutons
local UIC = {
  white = { 255, 255, 255 }, grey = { 150, 150, 150 }, cyan = { 80, 190, 255 }, orange = { 255, 140, 0 },
  green = { 40, 210, 80 }, purple = { 175, 95, 235 }, pink = { 255, 150, 205 }, red = { 225, 30, 30 },
}
local COLKEYS, CIDX = {}, {}
for n = 1, NC0 do COLKEYS[#COLKEYS + 1] = "c" .. n end
for _, k in ipairs({ "white", "grey", "cyan", "orange", "green", "purple", "pink", "red" }) do COLKEYS[#COLKEYS + 1] = k end
local NCOL = #COLKEYS
-- p1 à p14 : les mêmes couleurs en pastel, après les autres (numéros existants gardés)
for n = 1, NC0 do COLKEYS[#COLKEYS + 1] = "p" .. n end
local NCK = #COLKEYS -- les couleurs ajoutées ensuite sont numérotées après les boutons de timing
for n = NC0 + 1, NC do COLKEYS[#COLKEYS + 1] = "c" .. n; COLKEYS[#COLKEYS + 1] = "p" .. n end
for i, k in ipairs(COLKEYS) do CIDX[k] = i end
-- la couleur est-elle celle d'origine (bouton déjà dessiné) ?
local function defaultColor(k)
  local n = tonumber(k:match("^[cp](%d+)$") or "")
  if not n then return true end
  if k:sub(1, 1) == "p" and CONFIG.general.pastel_rgb ~= DEFPASTEL then return false end
  local c, d = CONFIG.couleurs[n], DEFCOL[n]
  return d and c[2] == d[2] and c[3] == d[3] and c[4] == d[4]
end
local function colRGB(k)
  local p, n = k:match("^([cp])(%d+)$")
  if not p then return table.unpack(UIC[k]) end
  local c = CONFIG.couleurs[tonumber(n)]
  local t = c[6] and defaultColor("c" .. n) and c[6] or { c[2], c[3], c[4] }
  local m = p == "p" and CONFIG.general.pastel_rgb or 0
  local function mix(v) return math.floor((v + (100 - v) * m) * 2.55 + 0.5) end
  return mix(t[1]), mix(t[2]), mix(t[3])
end
local NART = 44
-- l'apparence des titres est entre les couleurs et les pastels
local function appNo(k, m)
  local i = CIDX[k]
  return N.apparences + (i - 1) * 6 + m - 1 + (i > NCOL and 1 or 0) + (i > NCK and NART or 0)
end
local function appTitle() return N.apparences + NCOL * 6 end
-- boutons de timing : images et apparences à part, après celles des couleurs (10 par réglage, 4 pour le sens : éteint puis allumé pour chaque bouton)
local TART = { { "TF", 60, 220, 80 }, { "TD", 255, 140, 20 }, { "TG", 255, 75, 75 }, { "TW", 40, 205, 235 }, { "TS", 255, 140, 20, n = 4 } }
local function appTiming(tp, m)
  for i, t in ipairs(TART) do if t[1] == tp then return N.apparences + NCK * 6 + 1 + (i - 1) * 10 + m - 1 end end
end

-- looks (8 mémoires), gardés dans le show
local LOOKS = {}
local function loadLooks()
  LOOKS = {}
  for l, body in tostring(GetVar(GlobalVars(), "ColorPickLooks") or ""):gmatch("(%d+)%[([^%]]*)%]") do
    local L = { g = {}, pastel = false, delay = 1 }
    for k, v in body:gmatch("(%w+)=([^;]*)") do
      if k == "n" then L.nc = tonumber(v) elseif k == "p" then L.pastel = v == "1" elseif k == "d" then L.delay = tonumber(v) or 1 end
    end
    for gi, a, b, m, w in body:gmatch("(%d+):(%d+):(%d+):(%a):(%d+)") do
      L.g[tonumber(gi)] = { a = tonumber(a), b = tonumber(b), m = m, w = tonumber(w) }
    end
    if L.nc ~= NC then -- look enregistré avec l'ancienne palette de 14 couleurs
      for _, s in pairs(L.g) do
        s.a = (OLD14[s.a] or 1) + (L.pastel and NC or 0)
        s.b = (OLD14[s.b] or 1) + (L.pastel and NC or 0)
      end
    end
    LOOKS[tonumber(l)] = L
  end
end
local function saveLooks()
  local t = {}
  for l = 1, 8 do
    local L = LOOKS[l]
    if L then
      local g = {}
      for gi, s in pairs(L.g) do g[#g + 1] = fmt("%d:%d:%d:%s:%d", gi, s.a, s.b or s.a, s.m or "U", s.w or 0) end
      t[#t + 1] = fmt("%d[n=%d;p=%s;d=%d;g=%s]", l, NC, L.pastel and "1" or "0", L.delay or 1, table.concat(g, ","))
    end
  end
  SetVar(GlobalVars(), "ColorPickLooks", table.concat(t))
end

-------------------------------------------------------------------------------
-- programmer : tout se fait dans l'environnement Preview (rien en sortie,
-- le programmer de l'opérateur n'est pas touché)
-------------------------------------------------------------------------------
local function envName()
  local ok, e = pcall(CurrentEnvironment)
  return ok and e and (e.name or prop(e, "Name")) or ""
end
local function previewOn()
  cmd("Preview On")
  if not tostring(envName()):lower():find("preview") then
    warn("Preview indisponible : arrêt (le programmer n'a pas été touché)")
    return false
  end
  return true
end
local function previewOff() cmd("ClearAll"); cmd("Preview Off") end

local NOATTR = {}
-- R, G, B, blanc envoyés à un groupe pour la couleur c
local function rgbw(g, c, past)
  local r, gg, b, w = c[2], c[3], c[4], c[5] or 0
  if past and not g.roue then
    -- pastel : le RGB part vers le blanc (tous les projecteurs), plus la voie blanche
    local k = CONFIG.general.pastel_rgb
    r, gg, b = r + (100 - r) * k, gg + (100 - gg) * k, b + (100 - b) * k
    if not g.rgb then w = math.max(w, CONFIG.general.pastel_blanc) end
  end
  return r, gg, b, w
end
local function setColor(g, c, past)
  local A, C = CONFIG.general.attributs, CONFIG.general.cmy
  local r, gg, b, w = rgbw(g, c, past)
  -- un attribut absent des projecteurs du groupe (« Object not found ») n'est plus envoyé
  local function at(attr, v)
    local key = tostring(attr) .. "@" .. tostring(g.no)
    if not attr or NOATTR[key] then return end
    local before, nl = LOG.err, #LOG.last
    if not cmd('Attribute %s At %g', q(attr), v) then
      NOATTR[key] = true
      LOG.err = before
      for i = #LOG.last, nl + 1, -1 do LOG.last[i] = nil end
      log("attribut " .. attr .. " absent du groupe " .. tostring(g.label) .. " : ignoré")
    end
  end
  at(A.r, r); at(A.g, gg); at(A.b, b)
  if not g.rgb then at(A.w, w) end
  if C then at(C.c, 100 - r); at(C.m, 100 - gg); at(C.y, 100 - b) end
end

-------------------------------------------------------------------------------
-- vérification des numéros réservés
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- picker GOBO / BEAM / FOCUS : presets du show, une séquence par groupe et par fonction
-------------------------------------------------------------------------------
local FN = {
  { key = "gobo",  pool = 3, title = "GOBO",                 off = 0,  fade = 0 },
  { key = "beam",  pool = 5, title = "BEAM  (iris, prisme)", off = 20 },
  { key = "focus", pool = 6, title = "FOCUS / ZOOM",         off = 40 },
}
local MAXP = 18
local GB = { groups = {}, presets = {} }

local function parseList(txt)
  local out, seen = {}, {}
  for a, b in tostring(txt or ""):gmatch("(%d+)%s*%-?%s*(%d*)") do
    local lo, hi = tonumber(a), tonumber(b ~= "" and b or a)
    for n = lo, math.min(hi, lo + 200) do
      if not seen[n] and #out < MAXP then seen[n] = true; out[#out + 1] = n end
    end
  end
  return out
end

local function resolveGobo()
  GB = { groups = {}, presets = {} }
  for _, e in ipairs(CONFIG.gobo.groupes) do
    local g = obj(type(e[2]) == "number" and ("Group " .. e[2]) or ("Group " .. q(e[2])))
    if g and #GB.groups < 16 then GB.groups[#GB.groups + 1] = { label = e[1] or name(g), no = g.no } end
  end
  for f, fn in ipairs(FN) do
    GB.presets[f] = {}
    for _, n in ipairs(parseList(CONFIG.gobo.presets[fn.key])) do
      local o = obj(fmt("Preset %d.%d", fn.pool, n))
      if o then GB.presets[f][#GB.presets[f] + 1] = { no = n, name = name(o) or tostring(n) } end
    end
  end
end

local function sGobo(f, r) return N.seq_gobo + FN[f].off + r - 1 end
local function mGobo(f, r, c) return N.macros_gobo + (f - 1) * 400 + r * 20 + c end
local function goboOn(f) return #GB.groups > 0 and #(GB.presets[f] or {}) > 0 end

local function targets()
  local t = {}
  local function add(ref) t[#t + 1] = ref end
  for p = 0, 1 do for n = 1, NC do add("Preset 4." .. pColor(n, p == 1)) end end
  add("Preset 1." .. N.presets_dimmer)
  for i = 1, #CONFIG.fx.formes do add("Preset 1." .. (N.presets_dimmer + i)) end
  for g = 1, #GROUPS do add("Sequence " .. sColor(g)); add("Sequence " .. sDim(g)) end
  for i, b in ipairs(CONFIG.bumps) do
    add("Sequence " .. (N.seq_bump + i - 1))
    if tostring(b[2]):find(",") then add("Group " .. (N.groupes_bump + i - 1)) end
  end
  for _, k in ipairs(KEYS) do add("Macro " .. mk(k)) end
  for i = 0, 2 do add("Preset 4." .. (N.presets_live + i)) end
  for i = 0, #COLKEYS * 6 + NART do add("Appearance " .. (N.apparences + i)) end
  for i = 0, 6 * (NCK + 1) + NART - 1 do add("Image 3." .. (N.images + i)) end
  for i = 0, 6 * (#COLKEYS - NCK) - 1 do add("Image 3." .. (N.images_sup + i)) end
  add("Layout " .. N.layout_picker); if N.layout_fx > 0 then add("Layout " .. N.layout_fx) end
  add("Appearance " .. N.apparences_layout); add("Appearance " .. (N.apparences_layout + 1))
  for f in ipairs(FN) do
    if goboOn(f) then
      for r = 0, #GB.groups do
        if r > 0 then add("Sequence " .. sGobo(f, r)) end
        for c = 0, #GB.presets[f] do add("Macro " .. mGobo(f, r, c)) end
        add("Macro " .. mGobo(f, r, 19))
      end
    end
  end
  if goboOn(1) or goboOn(2) or goboOn(3) then add("Layout " .. N.layout_gobo) end
  return t
end

local function conflicts()
  local bad = {}
  for _, ref in ipairs(targets()) do
    local o = obj(ref)
    if o and not ours(o) then bad[#bad + 1] = ref .. " (" .. tostring(name(o)) .. ")" end
  end
  return bad
end

-- supprime un objet CP (jamais un objet du show)
local function wipe(ref)
  local o = obj(ref)
  if o and ours(o) then cmd("Delete %s /NoConfirmation", ref) end
end

-------------------------------------------------------------------------------
-- SETUP : presets
-------------------------------------------------------------------------------
local function buildColorPresets()
  for p = 0, 1 do
    local past = p == 1
    for n, c in ipairs(CONFIG.couleurs) do
      local id = pColor(n, past)
      cmd("ClearAll")
      for _, g in ipairs(GROUPS) do
        if not (past and g.roue) then cmd("Group %d", g.no); setColor(g, c, past) end
      end
      cmd("Store Preset 4.%d /Selective /Overwrite /NoConfirmation", id)
      cmd("Label Preset 4.%d %s", id, q("CP " .. c[1] .. (past and " pastel" or "")))
    end
  end
  -- ordre des couleurs changé : un nom encore pris par l'ancien preset donnait « #2 »
  for n = 1, 2 * NC do
    local o = obj("Preset 4." .. pColor(n))
    if o and name(o) ~= "CP " .. colName(n) then cmd("Label Preset 4.%d %s", pColor(n), q("CP " .. colName(n))) end
  end
  cmd("ClearAll")
end

local function allGroups() for _, g in ipairs(GROUPS) do cmd("Group %d", g.no) end end

local function buildDimmerPresets()
  local sm = CONFIG.fx.speed_master
  cmd("ClearAll"); allGroups()
  cmd('Attribute "Dimmer" At %g', CONFIG.dimmers.niveau)
  cmd("Store Preset 1.%d /Universal /Overwrite /NoConfirmation", N.presets_dimmer)
  cmd("Label Preset 1.%d %s", N.presets_dimmer, q("CP NIVEAU"))
  for i, f in ipairs(CONFIG.fx.formes) do
    local id = N.presets_dimmer + i
    cmd("ClearAll"); allGroups()
    for s, v in ipairs(f[2]) do
      if s > 1 then cmd("Step %d", s) end
      cmd('Attribute "Dimmer" At %g', v)
    end
    for s = 1, #f[2] do cmd("Step %d", s); cmd("At Transition %g", f[3]) end
    cmd('Attribute "Dimmer" At SpeedMaster %d', sm)
    cmd("Store Preset 1.%d /Universal /Overwrite /NoConfirmation", id)
    cmd("Label Preset 1.%d %s", id, q("CP " .. f[1]))
  end
  cmd("ClearAll")
end

-- presets "CP FX 1", "CP FX 2", "CP BUMP" en Universal (valables pour tout projecteur, même
-- hors des groupes) : la couleur choisie (saturée ou pastel) est posée en Preview sur les
-- groupes puis stockée par-dessus (/Overwrite garde l'objet : phasers / executors suivent)
local LIVE = { "CP FX 1", "CP FX 2", "CP BUMP" }
local function writeLive(list, inPreview)
  if not inPreview and not previewOn() then return end
  for _, i in ipairs(list) do
    local id = N.presets_live + i - 1
    local o = obj("Preset 4." .. id)
    if o and not ours(o) then warn("Preset 4." .. id .. " appartient au show : rien écrit")
    else
      local c = CONFIG.couleurs[ST.lx[i] or 1]
      cmd("ClearAll")
      for _, g in ipairs(GROUPS) do cmd("Group %d", g.no); setColor(g, c, ST.pastel) end
      cmd("Store Preset 4.%d /Universal /Overwrite /NoConfirmation", id)
      cmd("Set Preset 4.%d Property \"PresetMode\" \"Universal\"", id)
      cmd("Label Preset 4.%d %s", id, q(LIVE[i]))
    end
  end
  if inPreview then cmd("ClearAll") else previewOff() end
end

-- presets de paires créés à la demande : phaser 2 pas A / B sur le speed master
local function ensurePair(g, a, b)
  local id = pPair(a, b)
  local nm = fmt("CP FX %s>%s", colName(a), colName(b))
  local o = obj("Preset 4." .. id)
  if o and name(o) == nm then return id end
  if o and not ours(o) then warn("Preset 4." .. id .. " appartient au show : rien écrit"); return nil end
  if not previewOn() then return nil end
  cmd("ClearAll")
  cmd("Group %d", g.no)
  cmd("At Preset 4.%d", pColor(a))
  cmd("Step 2"); cmd("At Preset 4.%d", pColor(b))
  cmd("At SpeedMaster %d", CONFIG.fx.speed_master)
  cmd("Store Preset 4.%d /Universal /Overwrite /NoConfirmation", id)
  cmd("Label Preset 4.%d %s", id, q(nm))
  previewOff()
  return id
end

-------------------------------------------------------------------------------
-- SETUP : séquences (cues en recipes)
-------------------------------------------------------------------------------
local function lineRef(s, c, l) return fmt("Sequence %d Cue %s Part 0.%d", s, c, l or 1) end

local function recipeCue(s, c, label, lines, fade)
  cmd("Store Sequence %d Cue %s /NoConfirmation", s, c)
  for i, l in ipairs(lines) do
    cmd("Assign Group %d At %s", l.group, lineRef(s, c, i))
    if l.preset then cmd("Assign Preset %s At %s", l.preset, lineRef(s, c, i)) end
    for k, v in pairs(l.cols or {}) do setp(lineRef(s, c, i), k, v) end
  end
  cmd("Label Sequence %d Cue %s %s", s, c, q(label))
  if fade then setp(fmt("Sequence %d Cue %s Part 0", s, c), "CueInFade", fade) end
end

-- delay : AUCUN, G > D, D > G, C > EXT, EXT > C (ces deux-là en wings 2)
local function dirCols(dir)
  local d, lo = delaySec(), ST.tl or 0
  local t = ({ { 0, 0 }, { lo, d }, { d, lo }, { d, lo }, { lo, d } })[dir or 1] or { 0, 0 }
  local fa, fb = timingRange("TF")
  local w = ST.tw or 0
  if (dir or 1) >= 4 and w < 2 then w = 2 end
  return { DelayFromX = t[1], DelayToX = t[2], XWings = w, XGroup = ST.tg or 0,
    FadeFromX = fa or "None", FadeToX = fb or "None" }
end

-- la séquence est créée par le Store de sa première cue, puis nommée
local function newSequence(s) wipe("Sequence " .. s); cmd("ClearAll") end
local function nameSequence(s, label) cmd("Label Sequence %d %s", s, q(label)) end

local function buildSequences()
  local fade = CONFIG.general.fade
  for gi, g in ipairs(GROUPS) do
    local s = sColor(gi)
    newSequence(s)
    for p = 0, 1 do
      local past = p == 1
      if not (past and g.roue) then
        for n, c in ipairs(CONFIG.couleurs) do
          recipeCue(s, cueColor(n, past), c[1] .. (past and " pastel" or ""),
            { { group = g.no, preset = "4." .. pColor(n, past), cols = dirCols(ST.delay) } }, fade)
        end
      end
    end
    recipeCue(s, CUE_DYN, "DÉGRADÉ", { { group = g.no, cols = dirCols(ST.delay) } }, fade)
    recipeCue(s, CUE_FX, "FX", { { group = g.no, cols = { PhaseFromX = 0, PhaseToX = 360 } } }, fade)
    nameSequence(s, "CP " .. g.label)

    local d = sDim(gi)
    newSequence(d)
    recipeCue(d, CUE_DIM, "NIVEAU", { { group = g.no, preset = "1." .. N.presets_dimmer } }, fade)
    for i, f in ipairs(CONFIG.fx.formes) do
      recipeCue(d, CUE_FORM + i, "FX " .. f[1],
        { { group = g.no, preset = "1." .. (N.presets_dimmer + i), cols = { PhaseFromX = 0, PhaseToX = 360 } } }, fade)
    end
    nameSequence(d, "CP DIM " .. g.label)
  end
end

local function buildBumps()
  for i, b in ipairs(CONFIG.bumps) do
    local grp = b[2]
    if tostring(grp):find(",") then
      local no = N.groupes_bump + i - 1
      wipe("Group " .. no)
      cmd("ClearAll")
      local fx = {}
      for f in tostring(grp):gmatch("[%d%.]+") do fx[#fx + 1] = f end
      cmd("Fixture %s", table.concat(fx, " + "))
      cmd("Store Group %d /Overwrite /NoConfirmation", no)
      cmd("Label Group %d %s", no, q("CP BUMP " .. b[1]))
      cmd("ClearAll")
      grp = no
    else
      local o = obj(type(grp) == "number" and ("Group " .. grp) or ("Group " .. q(grp)))
      grp = o and o.no
    end
    if grp then
      local s = N.seq_bump + i - 1
      newSequence(s)
      local lines = { { group = grp, preset = "1." .. N.presets_dimmer } }
      if b[3] and CONFIG.couleurs[b[3]] then lines[2] = { group = grp, preset = "4." .. pColor(b[3], false) } end
      recipeCue(s, 1, b[1], lines, 0)
      nameSequence(s, "CP BUMP " .. b[1])
    else
      warn("bump " .. tostring(b[1]) .. " : groupe introuvable")
    end
  end
end

-------------------------------------------------------------------------------
-- SETUP : images, apparences, macros (boutons carrés)
-------------------------------------------------------------------------------
-- masques carrés (gma3_library/media/images) : la couleur de fond de l'apparence
-- se voit à travers ; 1 cadre, 2 plein, 3-4 dégradé
-- (coupé en diagonale : A, puis transparent), 5-6 odd-even (moitié gauche A, droite transparente)
local MASKS = { "cp_ring.png", "cp_disc.png", "cp_ring_deg.png", "cp_disc_deg.png", "cp_ring_oe.png", "cp_disc_oe.png" }
local function imgNo(m) return N.images + m - 1 end
-- boutons déjà en couleur (cp_<couleur>_<m>.png) : couleurs par défaut et couleurs des boutons
local function imgCol(k, m)
  local i = CIDX[k]
  if i > NCK then return N.images_sup + (i - NCK - 1) * #MASKS + m - 1 end
  return N.images + #MASKS + (i - 1) * #MASKS + m - 1
end
local DIAG = {}
local function importImage(no, f)
  wipe("Image 3." .. no)
  if not cmd('Import Image 3.%d /File %s /NoConfirmation', no, q(f)) then cmd('Import Image 3.%d /File %s', no, q(f)) end
  if not obj("Image 3." .. no) then return false end
  cmd("Label Image 3.%d %s", no, q("CP " .. f:gsub("%.png$", "")))
  return true
end

local function buildImages()
  DIAG.img, DIAG.imgn = 0, #MASKS
  for _, k in ipairs(COLKEYS) do
    if defaultColor(k) then
      for m = 1, #MASKS do
        DIAG.imgn = DIAG.imgn + 1
        if importImage(imgCol(k, m), fmt("cp_%s_%d.png", k, m)) then DIAG.img = DIAG.img + 1 end
      end
    end
  end
  for m, f in ipairs(MASKS) do
    local no = imgNo(m)
    wipe("Image 3." .. no)
    if not cmd('Import Image 3.%d /File %s /NoConfirmation', no, q(f)) then
      cmd('Import Image 3.%d /File %s', no, q(f))
    end
    if obj("Image 3." .. no) then
      DIAG.img = DIAG.img + 1
      cmd("Label Image 3.%d %s", no, q("CP " .. f:gsub("%.png$", "")))
    else
      warn("image non importée : " .. f .. " (absente de gma3_library/media/images ?)")
    end
  end
end

-- crée l'apparence a (deux syntaxes essayées), renvoie true si elle existe
local function newAppearance(a, nm)
  wipe("Appearance " .. a)
  if not cmd("Store Appearance %d %s /NoConfirmation", a, q(nm)) or not obj("Appearance " .. a) then
    cmd("Store Appearance %d /NoConfirmation", a)
  end
  if not obj("Appearance " .. a) then return false end
  cmd("Label Appearance %d %s", a, q(nm))
  return true
end

local function buildAppearances()
  DIAG.app = 0
  for ci, k in ipairs(COLKEYS) do
    local r, g, b = colRGB(k)
    for m = 1, #MASKS do
      local a = appNo(k, m)
      if newAppearance(a, fmt("CP %s %d", k, m)) then
        DIAG.app = DIAG.app + 1
        -- carré déjà en couleur sur fond transparent ; sinon masque + couleur de fond
        local img = defaultColor(k) and obj("Image 3." .. imgCol(k, m)) and imgCol(k, m) or imgNo(m)
        local alpha = img == imgNo(m) and 255 or 0
        -- couleur modifiée, dégradé / odd-even : carré blanc teinté, transparent côté B
        local tint = m >= 3 and alpha == 255 and obj("Image 3." .. imgCol("white", m)) ~= nil
        if tint then img, alpha = imgCol("white", m), 0 end
        for p, v in pairs({ BackR = r, BackG = g, BackB = b, BackAlpha = alpha }) do
          cmd('Set Appearance %d Property "%s" %d', a, p, v)
        end
        if obj("Image 3." .. img) then
          cmd("Assign Image 3.%d At Appearance %d", img, a)
          cmd('Set Appearance %d Property "ImageMode" "Stretch"', a)
          if tint then
            for p, v in pairs({ ImageR = r, ImageG = g, ImageB = b }) do cmd('Set Appearance %d Property "%s" %d', a, p, v) end
          end
        end
      end
    end
  end
  local t = appTitle()
  if newAppearance(t, "CP TITRE") then
    DIAG.app = DIAG.app + 1
    for p, v in pairs({ BackR = 0, BackG = 0, BackB = 0, BackAlpha = 0 }) do cmd('Set Appearance %d Property "%s" %d', t, p, v) end
  end
end

-- cache des apparences posées (évite de repeindre ce qui n'a pas changé)
local PAINT, APP = {}, {}
local function loadPaint()
  PAINT, APP = {}, {}
  for k, v in tostring(GetVar(GlobalVars(), "ColorPickPaint") or ""):gmatch("([^=,]+)=([^,]*)") do PAINT[k] = v end
end
local function savePaint()
  local t = {}
  for k, v in pairs(PAINT) do t[#t + 1] = k .. "=" .. v end
  SetVar(GlobalVars(), "ColorPickPaint", table.concat(t, ","))
end
local function paint(m, a)
  if PAINT["m" .. m] == tostring(a) then return end
  -- directement sur l'objet : bien plus rapide qu'une commande, et rien dans les Undos ;
  -- la commande ne sert que si la console n'a pas pris l'apparence
  local mo = obj("Macro " .. m)
  APP[a] = APP[a] or obj("Appearance " .. a)
  local ap = APP[a]
  local ok, now = pcall(function() mo.Appearance = ap; return mo.Appearance end)
  if not (ok and ap and now and (type(now) == "string" and now or name(now)) == name(ap)) then
    cmd("Assign Appearance %d At Macro %d", a, m)
  end
  PAINT["m" .. m] = tostring(a)
end

-- remet les images et les apparences sans toucher aux séquences ni aux layouts
local function rebuildImages()
  local bad = conflicts()
  if #bad > 0 then
    warn("IMAGES arrêté, objets du show aux numéros réservés : " .. table.concat(bad, ", ", 1, math.min(#bad, 8)))
    return false
  end
  buildImages()
  buildAppearances()
  local old = PAINT
  PAINT, APP = {}, {}
  for k, v in pairs(old) do
    local m = tonumber(k:match("^m(%d+)$") or "")
    if m then paint(m, tonumber(v)) else PAINT[k] = v end
  end
  return true
end

local function macro(no, label, arg, a)
  wipe("Macro " .. no)
  cmd("Store Macro %d /NoConfirmation", no)
  if arg then
    cmd("Store Macro %d.1 /NoConfirmation", no)
    setp(fmt("Macro %d.1", no), "Command", fmt('Plugin %s %s', q(pluginName), q(arg)))
  end
  cmd("Label Macro %d %s", no, q("CP " .. label))
  if a then cmd("Assign Appearance %d At Macro %d", a, no); PAINT["m" .. no] = tostring(a) end
end

-------------------------------------------------------------------------------
-- état des boutons (couleur + masque) et textes
-------------------------------------------------------------------------------
local DIRS = { "AUCUN", "G > D", "D > G", "C > EXT", "EXT > C" }

local function focus()
  if ST.focus and ST.sel[ST.focus] and GROUPS[ST.focus] then return ST.focus end
  for gi in ipairs(GROUPS) do if ST.sel[gi] then return gi end end
end
local function gstate(gi) return ST.g[gi] or {} end
local function maskOf(m, on)
  local base = m == "D" and 3 or m == "O" and 5 or 1
  return base + (on and 1 or 0)
end
local function ring(col, on) return appNo(col, on and 2 or 1) end
-- couleur n (pastel au-delà de NC, sauf un groupe à roue)
local function real(n, grp) return grp and grp.roue and colBase(n) or n end
local function colKey(n, grp) return (real(n, grp) > NC and "p" or "c") .. colBase(n) end

local function keyText(k)
  local f = focus()
  local g = f and gstate(f) or {}
  local tp, ti = k:match("^(T[FDGW])(%d)$")
  if tp then
    -- la valeur est dessinée dans l'icône ; seul INPUT actif écrit la sienne
    return ti == "5" and timingOn(tp) == 5 and timingText(tp, ">") or ""
  end
  if k == "A" then return "A" .. (g.a and ("\n" .. colName(g.a)) or "")
  elseif k == "B" then return "B" .. (g.b and ("\n" .. colName(g.b)) or "")
  elseif k == "WINGS" then return "WINGS " .. (ST.tw or 0)
  elseif k == "FADE" then return ST.fade and "FADE" or "CUT"
  elseif k == "DIRECT" then return ST.load and "LOAD" or "DIRECT"
  elseif k == "FXW" then return "WINGS " .. (CONFIG.fx.wings[ST.wings] or 0)
  elseif k == "FXB" then return "BLOCKS " .. (CONFIG.fx.blocks[ST.blocks] or 0)
  end
end

local function keyApp(k)
  local f = focus()
  local g = f and gstate(f) or {}
  local gi = tonumber(k:match("^G(%d+)$") or "")
  if gi then
    local s = gstate(gi)
    return appNo(s.a and colKey(s.a, GROUPS[gi]) or "white", maskOf(s.m, ST.sel[gi]))
  end
  local hi = tonumber(k:match("^H(%d+)$") or "")
  if hi then
    -- vu à travers le bouton du groupe, là où sa couleur A s'efface
    local s = gstate(hi)
    if s.b and (s.m == "D" or s.m == "O") then return ring(colKey(s.b, GROUPS[hi]), ST.sel[hi]) end
    return appTitle()
  end
  local cp, n = k:match("^([CP])(%d+)$")
  if cp then
    n = tonumber(n) + (cp == "P" and NC or 0)
    local cur = (ST.ab == "B" and ST.mode ~= "U") and g.b or g.a
    return ring(colKey(n), f ~= nil and cur == n)
  end
  local d = tonumber(k:match("^D(%d+)$") or "")
  if d then return ring("green", ST.delay == d) end
  local tp, ti = k:match("^(T[FDGW])(%d)$")
  if tp then return appTiming(tp, tonumber(ti) * 2 - (timingOn(tp) == tonumber(ti) and 0 or 1)) end
  if k == "TS1" then return appTiming("TS", sensInv() and 2 or 1) end
  if k == "TS2" then return appTiming("TS", sensInv() and 3 or 4) end
  local l = tonumber(k:match("^L(%d+)$") or "")
  if l then return appNo("purple", LOOKS[l] and (ST.look == l and 6 or 2) or 1) end
  local fi = tonumber(k:match("^F(%d+)$") or "")
  if fi then return ring("green", f ~= nil and ST.fxd[f] == fi) end
  local xp, xn = k:match("^([XYZ])(%d+)$")
  if xp then return ring((ST.pastel and "p" or "c") .. xn, ST.lx[({ X = 1, Y = 2, Z = 3 })[xp]] == tonumber(xn)) end
  if k:sub(1, 2) == "T_" then return appTitle() end
  if k == "ALL" or k == "NONE" or k == "SWAP" or k == "XSWAP" then return ring("grey", true) end
  if k == "UNI" or k == "DEG" or k == "OE" then
    local m = ({ UNI = "U", DEG = "D", OE = "O" })[k]
    return ring("cyan", ST.mode == m)
  end
  if k == "A" or k == "B" then
    local c = k == "A" and g.a or g.b
    return ring(c and colKey(c, GROUPS[f]) or "orange", ST.ab == k and (k == "A" or ST.mode ~= "U"))
  end
  if k == "WINGS" then return ring("cyan", (ST.tw or 0) >= 2) end
  if k == "FADE" then return ring("green", ST.fade) end
  if k == "PASTEL" then return ring("pink", ST.pastel) end
  if k == "DIRECT" then return ring("orange", ST.load) end
  if k == "GO" then return ring("red", next(ST.pend) ~= nil) end
  if k == "STORE" then return ring("red", ST.store) end
  if k == "HARMO" then return ring("pink", true) end
  if k == "FXC" then return ring("orange", f ~= nil and ST.fxc[f] ~= nil) end
  if k == "FXOFF" then return ring("red", false) end
  return ring("grey", false) -- OFF, DIM, DIMOFF, REGLAGES, FXW, FXB
end

local LABELS = {
  ALL = "ALL", NONE = "NONE", UNI = "UNI", DEG = "DÉGRADÉ", OE = "ODD\nEVEN", SWAP = "SWAP\nA/B",
  PASTEL = "PASTEL", GO = "GO", STORE = "STORE", HARMO = "HARMO", OFF = "OFF", DIM = "DIM",
  DIMOFF = "DIM\nOFF", REGLAGES = "RÉGLA-\nGES", FXC = "FX\nCOULEUR", FXOFF = "FX\nOFF",
  T_XFADE = "FADE", T_XDELAY = "DELAY", T_XGROUP = "XGROUP", T_XWING = "XWINGS", T_SENS = "SENS", TS1 = "SENS D > G", TS2 = "SENS G > D",
  T_GROUPES = "GROUPES", T_MODE = "MODE", T_DELAY = "DELAY", T_COULEUR = "COULEUR", T_PASTEL = "PASTEL", T_LOOKS = "LOOKS",
  T_OUTILS = "SCÈNE", T_FX = "FX", T_FX1 = "COULEUR 1", T_FX2 = "COULEUR 2", T_BUMP = "BUMP / STRB",
  XSWAP = "SWAP\n1/2", T_GOBO = "GOBO", T_BEAM = "BEAM", T_FOCUS = "FOCUS / ZOOM",
}
local function label(k)
  local t = keyText(k)
  if t then return t end
  if LABELS[k] then return LABELS[k] end
  local gi = tonumber(k:match("^G(%d+)$") or "")
  if gi then return GROUPS[gi] and GROUPS[gi].label or k end
  if k:match("^H%d+$") then return "fond " .. k:sub(2) end
  local n = tonumber(k:match("^C(%d+)$") or k:match("^[XYZ](%d+)$") or "")
  if n then return CONFIG.couleurs[n][1] end
  n = tonumber(k:match("^P(%d+)$") or "")
  if n then return colName(n + NC) end
  local d = tonumber(k:match("^D(%d+)$") or "")
  if d then return DIRS[d] end
  local l = tonumber(k:match("^L(%d+)$") or "")
  if l then return "L" .. l end
  local fi = tonumber(k:match("^F(%d+)$") or "")
  if fi then return CONFIG.fx.formes[fi][1] end
  return k
end

local function buildMacros(missing)
  for _, k in ipairs(KEYS) do
    -- timing : nom complet (« XDELAY 2 »), sinon les « 0 » en double sont renumérotés
    local tp, ti = k:match("^(T[FDGW])(%d)$")
    local nom = keyUsed(k) and (tp and TIMING[tp].title:match("^%u+") .. " " .. (ti == "5" and "INPUT" or TIMING[tp].vals[tonumber(ti)]) or label(k):gsub("\n", " "))
    local o = missing and obj("Macro " .. mk(k))
    if o and tp and ours(o) and name(o) ~= "CP " .. nom then cmd("Label Macro %d %s", mk(k), q("CP " .. nom)) end
    if keyUsed(k) and not o then
      local vide = k:sub(1, 2) == "T_" or k:match("^H%d+$")
      macro(mk(k), nom, not vide and k or nil, keyApp(k))
    end
  end
end

-------------------------------------------------------------------------------
-- layouts : implantation du layout 20 grandMA2 (étiquettes à gauche, rangées de
-- boutons carrés), même style pour FX et GOBO
-------------------------------------------------------------------------------
local S, GAP, LBLW, SEP = 64, 6, 130, 22  -- bouton, écart, colonne des étiquettes, séparation

-- rangée : liste de clés ; false = séparation ; { lbl = "T_x" } = étiquette dans la rangée
local function layoutRows(which)
  local groups = {}
  for gi in ipairs(GROUPS) do groups[#groups + 1] = "G" .. gi end
  groups[#groups + 1] = false; groups[#groups + 1] = "ALL"; groups[#groups + 1] = "NONE"
  local colors = {}
  for n = 1, NC do colors[n] = "C" .. n end
  if which == "picker" then
    local c = { table.unpack(colors) }
    for _, k in ipairs({ false, "DIRECT", "GO" }) do c[#c + 1] = k end
    local p = {}
    for n = 1, NC do p[n] = "P" .. n end
    local l = {}
    for i = 1, 8 do l[i] = "L" .. i end
    for _, k in ipairs({ false, "STORE", false, "HARMO" }) do l[#l + 1] = k end
    return {
      { "T_GROUPES", groups },
      { "T_MODE", { "UNI", "DEG", "OE", false, "A", "B", "SWAP" } },
      -- même place que sur le layout « Color » du StartShow
      { "T_XFADE", { "TF1", "TF2", "TF3", "TF4", "TF5", { lbl = "T_XDELAY" }, "TD1", "TD2", "TD3", "TD4", "TD5", { lbl = "T_SENS" }, "TS1", "TS2" } },
      { "T_XGROUP", { "TG1", "TG2", "TG3", "TG4", "TG5", { lbl = "T_XWING" }, "TW1", "TW2", "TW3", "TW4", "TW5" } },
      { "T_COULEUR", c },
      { "T_PASTEL", p },
      { "T_LOOKS", l },
      { "T_OUTILS", { "OFF", "DIM", "DIMOFF", false, "REGLAGES" } },
    }
  else
    local c = { "A", "B", false, table.unpack(colors) }
    local fx = { "FXC", false }
    for i = 1, #CONFIG.fx.formes do fx[#fx + 1] = "F" .. i end
    for _, k in ipairs({ false, "FXW", "FXB", false, "FXOFF" }) do fx[#fx + 1] = k end
    local x1, x2, x3 = {}, {}, {}
    for n = 1, NC do x1[n] = "X" .. n; x2[n] = "Y" .. n; x3[n] = "Z" .. n end
    x1[#x1 + 1] = false; x1[#x1 + 1] = "XSWAP"
    return {
      { "T_GROUPES", groups },
      { "T_COULEUR", c },
      { "T_FX", fx },
      { "T_FX1", x1 },
      { "T_FX2", x2 },
      { "T_BUMP", x3 },
      { "T_OUTILS", { "DIM", "DIMOFF", false, "PASTEL" } },
    }
  end
end

-- éléments : { key, x, y, w, h, lbl } en coordonnées « haut-gauche » ; e = n° d'élément
local function placeRows(rows)
  local items, y = {}, 0
  for _, r in ipairs(rows) do
    items[#items + 1] = { key = r[1], x = 0, y = y, w = LBLW, h = S, lbl = true }
    local x = LBLW + GAP
    for _, k in ipairs(r[2]) do
      if k == false then x = x + SEP
      elseif type(k) == "table" then
        items[#items + 1] = { key = k.lbl, x = x, y = y, w = 90, h = S, lbl = true }
        x = x + 90 + GAP
      else
        -- groupe : carré de fond (couleur B) posé avant, donc derrière le bouton
        local gi = k:match("^G(%d+)$")
        if gi then items[#items + 1] = { key = "H" .. gi, x = x, y = y, w = S, h = S, text = "" } end
        items[#items + 1] = { key = k, x = x, y = y, w = S, h = S, text = k:match("^TS%d$") and "" -- flèches : icône seule
          or k:match("^P%d+$") and CONFIG.couleurs[tonumber(k:sub(2))][1] or nil }
        x = x + S + GAP
      end
    end
    y = y + S + GAP * 3
  end
  for i, it in ipairs(items) do it.e = i; it.py = y - it.y - it.h end
  return items
end

local function setElem(no, it, text)
  local ref = fmt("Layout %d.%d", no, it.e)
  local P = { PosX = it.x, PosY = it.py, Width = it.w, Height = it.h, CustomTextText = text,
    VisibilityObjectName = "Hidden", VisibilityID = "Hidden", VisibilityBorder = "Hidden", VisibilityBar = "Hidden",
    VisibilityIcon = "Hidden" }
  if it.lbl then P.CustomTextAlignmentH = "Center"; P.CustomTextSize = "14" end
  -- timing : valeur de INPUT sous la calculatrice
  if it.key:match("^T[FDGW]%d$") then P.CustomTextAlignmentV = "Bottom" end
  for k, v in pairs(P) do setp(ref, k, v) end
  PAINT["t" .. no .. "." .. it.e] = text
end

local function layoutNo(which) return which == "picker" and N.layout_picker or N.layout_fx end

-- couleur du bouton dans le pool Layouts, sans colorer le fond du layout
local TILE = { picker = { 0, "CP Layout Picker", 214, 51, 138 }, fx = { 1, "CP Layout FX", 63, 165, 53 } }
local function tileColor(which)
  local t, no = TILE[which], layoutNo(which)
  local a = N.apparences_layout + t[1]
  local o = obj("Appearance " .. a)
  if o and not ours(o) then return end
  if not o then
    if not newAppearance(a, t[2]) then return end
    for p, v in pairs({ BackR = t[3], BackG = t[4], BackB = t[5], BackAlpha = 255 }) do
      cmd('Set Appearance %d Property "%s" %d', a, p, v)
    end
  end
  cmd("Assign Appearance %d At Layout %d", a, no)
  cmd('Set Layout %d Property "CanvasAppearance" ""', no) -- Assign colore aussi le fond
end

local function buildLayout(which, title)
  local no = layoutNo(which)
  wipe("Layout " .. no)
  cmd("Store Layout %d %s /NoConfirmation", no, q(title))
  for _, it in ipairs(placeRows(layoutRows(which))) do
    cmd("Assign Macro %d At Layout %d", mk(it.key), no)
    setElem(no, it, it.text or label(it.key))
  end
  tileColor(which)
end

local function buildLayouts()
  buildLayout("picker", "CP PICKER")
  if N.layout_fx > 0 then buildLayout("fx", "CP FX") end
end

local DYN = { A = true, B = true, WINGS = true, FADE = true, DIRECT = true, FXW = true, FXB = true,
  TF5 = true, TD5 = true, TG5 = true, TW5 = true }
local function refreshButtons()
  for _, k in ipairs(KEYS) do
    if keyUsed(k) and k:sub(1, 2) ~= "T_" then paint(mk(k), keyApp(k)) end
  end
  for _, which in ipairs(N.layout_fx > 0 and { "picker", "fx" } or { "picker" }) do
    local no = layoutNo(which)
    for _, it in ipairs(placeRows(layoutRows(which))) do
      if DYN[it.key] then
        local t = label(it.key)
        if PAINT["t" .. no .. "." .. it.e] ~= t then
          setp(fmt("Layout %d.%d", no, it.e), "CustomTextText", t)
          PAINT["t" .. no .. "." .. it.e] = t
        end
      end
    end
  end
end

-------------------------------------------------------------------------------
-- layout GOBO / BEAM / FOCUS (même style)
-------------------------------------------------------------------------------
local function buildGoboSequences()
  for f, fn in ipairs(FN) do
    if goboOn(f) then
      for r, g in ipairs(GB.groups) do
        local s = sGobo(f, r)
        newSequence(s)
        for c, p in ipairs(GB.presets[f]) do
          recipeCue(s, c, p.name, { { group = g.no, preset = fmt("%d.%d", fn.pool, p.no) } }, fn.fade or CONFIG.general.fade)
        end
        nameSequence(s, "CP " .. fn.key:upper() .. " " .. g.label)
      end
    end
  end
end

local function goboApp(f, r, c)
  if c == 0 then return ring("grey", false) end
  return ring("cyan", ST.gb[f .. ":" .. r] == c)
end

local function buildGobo()
  if not (goboOn(1) or goboOn(2) or goboOn(3)) then return end
  local items, y = {}, 0
  local TK = { "T_GOBO", "T_BEAM", "T_FOCUS" }
  for f, fn in ipairs(FN) do
    if goboOn(f) then
      items[#items + 1] = { no = mk(TK[f]), x = 0, y = y, w = LBLW, h = 34, lbl = true, text = label(TK[f]) }
      y = y + 34 + GAP
      local rows = {}
      for r = 1, #GB.groups do rows[#rows + 1] = r end
      rows[#rows + 1] = 0
      for _, r in ipairs(rows) do
        local lb = r == 0 and "TOUS" or GB.groups[r].label
        macro(mGobo(f, r, 19), lb, nil, appTitle())
        items[#items + 1] = { no = mGobo(f, r, 19), x = 0, y = y, w = LBLW, h = S, lbl = true, text = lb }
        for c = 0, #GB.presets[f] do
          local txt = c == 0 and "OFF" or GB.presets[f][c].name
          macro(mGobo(f, r, c), lb .. " " .. txt, fmt("GB %d %d %d", f, r, c), goboApp(f, r, c))
          items[#items + 1] = { no = mGobo(f, r, c), x = LBLW + GAP + c * (S + GAP) + (c > 0 and SEP or 0), y = y, w = S, h = S, text = txt }
        end
        y = y + S + GAP
      end
      y = y + GAP * 4
    end
  end
  local no = N.layout_gobo
  wipe("Layout " .. no)
  cmd("Store Layout %d %s /NoConfirmation", no, q("CP GOBO"))
  for e, it in ipairs(items) do
    it.e = e; it.py = y - it.y - it.h
    cmd("Assign Macro %d At Layout %d", it.no, no)
    setElem(no, it, it.text)
  end
end

-- clic dans la grille : rangée r (0 = TOUS), colonne c (0 = off)
local function goboPick(f, r, c)
  if not goboOn(f) or r > #GB.groups or c > #GB.presets[f] then return end
  local rows = {}
  if r == 0 then for i = 0, #GB.groups do rows[#rows + 1] = i end else rows = { r } end
  for _, i in ipairs(rows) do
    if i > 0 then
      if c == 0 then cmd("Off Sequence %d", sGobo(f, i)) else cmd("Goto Sequence %d Cue %d", sGobo(f, i), c) end
    end
    ST.gb[f .. ":" .. i] = c > 0 and c or nil
  end
  if r > 0 then ST.gb[f .. ":0"] = nil end
  for i = 0, #GB.groups do
    for k = 1, #GB.presets[f] do paint(mGobo(f, i, k), goboApp(f, i, k)) end
  end
end

-------------------------------------------------------------------------------
-- actions : couleurs A / B par groupe, modes, delay, CUT / FADE, LOAD / GO, looks
-------------------------------------------------------------------------------
local function selected()
  local t = {}
  for gi in ipairs(GROUPS) do if ST.sel[gi] then t[#t + 1] = gi end end
  return t
end

local function cookSeq(s) cmd("Cook Sequence %d /Merge", s) end
local function go(s, c)
  -- le fondu est écrit dans la cue : un « Fade » dans le Goto remplace tout le timing
  -- de la cue, delay compris. Fondu en plage : il est déjà dans les valeurs.
  if not (ST.fade and ST.fb) then
    setp(fmt("Sequence %d Cue %d Part 0", s, c), "CueInFade", ST.fade and (ST.tf or CONFIG.general.fade) or 0)
  end
  cmd("Goto Sequence %d Cue %d", s, c)
end

local function startFx(gi)
  local g, grp = gstate(gi), GROUPS[gi]
  if not g.a then return end
  local id = ensurePair(grp, real(g.a, grp), real(g.b or g.a, grp))
  if not id then return end
  local s = sColor(gi)
  cmd("Assign Preset 4.%d At %s", id, lineRef(s, CUE_FX))
  setp(lineRef(s, CUE_FX), "XWings", CONFIG.fx.wings[ST.wings] or 0)
  setp(lineRef(s, CUE_FX), "XBlock", CONFIG.fx.blocks[ST.blocks] or 0)
  cookSeq(s)
  go(s, CUE_FX)
  ST.fxc[gi] = true
end

-- DÉGRADÉ / ODD EVEN : valeurs calculées projecteur par projecteur dans le
-- programmer Preview, stockées dans la cue 50 de la séquence du groupe.
-- Pas de Next : après « Attribute ... At » le mot-clé par défaut n'est plus
-- Fixture et Next ne passe plus au projecteur suivant. Chaque projecteur du
-- groupe est sélectionné par son adresse, dans l'ordre de la sélection.
local function fixtureRef(idx)
  local ok, h = pcall(GetSubfixture, idx)
  if not ok or not h then return nil end
  local fid = tostring(prop(h, "FID") or "")
  if fid:match("^%d+$") then return "Fixture " .. fid end
  local okA, a = pcall(ToAddr, h, false, true)
  if okA and type(a) == "string" and a ~= "" then return a end
end

-- le projecteur (ou la cellule) a-t-il une couleur ? Les cellules sans couleur (ex. le Beam
-- d'un Strike M) ne comptent pas dans le dégradé ni dans l'alternance odd-even
local function hasColor(idx)
  local want = {}
  for _, t in ipairs({ CONFIG.general.attributs, CONFIG.general.cmy or {} }) do
    for _, a in pairs(t) do want[a] = true end
  end
  local ok, uis = pcall(GetUIChannels, idx, false)
  if not ok or type(uis) ~= "table" or #uis == 0 then return true end
  for _, ui in ipairs(uis) do
    if type(ui) ~= "number" then
      local n = tonumber(prop(ui, "INDEX"))
      ui = n and n - 1
    end
    local okA, a = pcall(GetAttributeByUIChannel, ui)
    if not okA then return true end
    if a and want[name(a)] then return true end
  end
  return false
end

-- projecteurs de la sélection : adresse et position dans la grille (x, y), les
-- trous de la grille comptent dans la position
local function selectionRefs()
  local t = {}
  local ok, idx, x, y = pcall(SelectionFirst)
  if not ok then idx = nil end
  while idx and #t < 1024 do
    local r = fixtureRef(idx)
    if r and hasColor(idx) then t[#t + 1] = { ref = r, x = tonumber(x) or #t, y = tonumber(y) or 0 } end
    local okN, nx, nxx, nxy = pcall(SelectionNext, idx)
    if okN then idx, x, y = nx, nxx, nxy else idx = nil end
  end
  return t
end

-- position de 0 à 1 de chaque projecteur sur l'axe de la grille (X, sinon Y, sinon
-- le rang) et rang de sa colonne parmi les colonnes occupées (pour ODD EVEN)
local function gridSpread(t)
  local function span(k)
    local lo, hi = math.huge, -math.huge
    for _, f in ipairs(t) do lo = math.min(lo, f[k]); hi = math.max(hi, f[k]) end
    return lo, hi
  end
  local k = "x"
  local lo, hi = span("x")
  if hi <= lo then k = "y"; lo, hi = span("y") end
  if hi <= lo then
    for i, f in ipairs(t) do f.p = (i - 1) / (#t - 1); f.rank = i end
    return
  end
  local cols, seen = {}, {}
  for _, f in ipairs(t) do
    f.p = (f[k] - lo) / (hi - lo)
    if not seen[f[k]] then seen[f[k]] = true; cols[#cols + 1] = f[k] end
  end
  table.sort(cols)
  local rank = {}
  for i, v in ipairs(cols) do rank[v] = i end
  for _, f in ipairs(t) do f.rank = rank[f[k]] end
end

local function buildDyn(gi, g, grp)
  if not previewOn() then return false end
  cmd("ClearAll")
  cmd("Group %d", grp.no)
  local fx = selectionRefs()
  local n = #fx
  if n < 2 then previewOff(); return false end
  gridSpread(fx)
  local A = { "", rgbw(grp, CONFIG.couleurs[colBase(g.a)], g.a > NC) }
  local B = { "", rgbw(grp, CONFIG.couleurs[colBase(g.b)], g.b > NC) }
  local d, dir = delaySec(), ST.delay or 1
  -- XWING : le dégradé repart en miroir à chaque wing, comme le delay
  local wings = math.max(ST.tw or 0, dir >= 4 and 2 or 1)
  for i = 1, n do
    cmd("ClearSelection")
    cmd(fx[i].ref)
    local p = fx[i].p
    local t
    if g.m == "O" then t = (fx[i].rank % 2 == 1) and 0 or 1
    else
      local k = math.min(math.floor(p * wings), wings - 1)
      t = p * wings - k
      if k % 2 == 1 then t = 1 - t end
    end
    local c = { "", A[2] + (B[2] - A[2]) * t, A[3] + (B[3] - A[3]) * t, A[4] + (B[4] - A[4]) * t,
      (A[5] or 0) + ((B[5] or 0) - (A[5] or 0)) * t }
    setColor(grp, c)
  end
  cmd("Group %d", grp.no)
  -- vague de delay : la console l'étale sur la grille du groupe (trous compris).
  -- Un « At Delay » nu ne vise que le dernier attribut nommé (W, absent de
  -- certains projecteurs) : le delay est donné attribut par attribut.
  local function spread(kind, P)
    -- comme les colonnes des recipes : d'un bout à l'autre des points, en miroir à chaque wing
    local w, xg = ST.tw or 0, ST.tg or 0
    if dir >= 4 and w < 2 then w = 2 end
    w = math.max(w, 1)
    local parts = {} -- { sélection (nil = tout le groupe), temps }
    if xg < 2 then
      local pts = {}
      for i = 1, w do
        for j = i == 1 and 1 or 2, #P do pts[#pts + 1] = fmt("%g", i % 2 == 1 and P[j] or P[#P + 1 - j]) end
      end
      parts[1] = { nil, table.concat(pts, " Thru ") }
    else
      -- XGROUP : un projecteur sur xg part ensemble
      local cols, sets = 0, {}
      for i = 1, n do cols = math.max(cols, fx[i].rank) end
      local seg = math.ceil(cols / w)
      for i = 1, n do
        local r = fx[i].rank - 1
        local pos = r % seg
        if math.floor(r / seg) % 2 == 1 then pos = seg - 1 - pos end
        local j = pos % xg
        sets[j] = sets[j] or {}
        table.insert(sets[j], fx[i].ref)
      end
      for j = 0, xg - 1 do
        if sets[j] then
          local x = (#P - 1) * j / (xg - 1)
          local k = math.min(math.floor(x) + 1, #P - 1)
          parts[#parts + 1] = { table.concat(sets[j], " + "), fmt("%g", P[k] + (P[k + 1] - P[k]) * (x - k + 1)) }
        end
      end
    end
    local AT, CM = CONFIG.general.attributs, CONFIG.general.cmy or {}
    local attrs = { AT.r, AT.g, AT.b, not grp.rgb and AT.w or nil, CM.c, CM.m, CM.y }
    for _, p in ipairs(parts) do
      if p[1] then cmd("ClearSelection"); cmd(p[1]) end
      for i = 1, 7 do
        local a = attrs[i]
        if a and not NOATTR[tostring(a) .. "@" .. tostring(grp.no)] then
          cmd("Attribute %s At %s %s", q(a), kind, p[2])
        end
      end
    end
    if parts[1][1] then cmd("ClearSelection"); cmd("Group %d", grp.no) end
  end
  local P = timingPts("TD") or { 0, d }
  if dir > 1 and math.max(table.unpack(P)) > 0 then
    if dir == 3 or dir == 4 then
      local R = {}
      for i = #P, 1, -1 do R[#R + 1] = P[i] end
      P = R
    end
    spread("Delay", P)
  end
  local F = timingPts("TF")
  if F then spread("Fade", F) end
  local s = sColor(gi)
  -- réécrire la cue en cours changerait la sortie d'un coup, sans fade ni delay :
  -- les cues 50 et 51 servent à tour de rôle
  ST.dy[gi] = not ST.dy[gi] or nil
  local cue = CUE_DYN + (ST.dy[gi] and 1 or 0)
  local okS = cmd("Store Sequence %d Cue %d /Overwrite /NoConfirmation", s, cue)
  cmd("Label Sequence %d Cue %d %s", s, cue, q(g.m == "U" and "UNI " .. colName(g.a) or (g.m == "O" and "ODD EVEN " or "DÉGRADÉ ") .. colName(g.a) .. " > " .. colName(g.b)))
  previewOff()
  return okS
end

local function applyGroup(gi)
  local g, grp = gstate(gi), GROUPS[gi]
  if not g.a then return end
  if ST.fxc[gi] then return startFx(gi) end
  local s = sColor(gi)
  local a = real(g.a, grp)
  if (g.m or "U") == "U" or grp.roue or not g.b or g.b == g.a then
    if timingMulti() and not grp.roue and buildDyn(gi, { a = a, b = a, m = "U", w = 0 }, grp) then
      go(s, CUE_DYN + (ST.dy[gi] and 1 or 0))
      return
    end
    go(s, cueColor(a))
    return
  end
  if buildDyn(gi, g, grp) then
    go(s, CUE_DYN + (ST.dy[gi] and 1 or 0))
  else
    log("dégradé impossible sur " .. grp.label .. " (moins de 2 projecteurs ?) : couleur A")
    go(s, cueColor(a))
  end
end

local function commit(list)
  if #list == 0 then return end
  if ST.load then
    for _, gi in ipairs(list) do ST.pend[gi] = true end
    return
  end
  saveState()
  -- les boutons d'abord : ils répondent au clic sans attendre le calcul des couleurs
  refreshButtons()
  coroutine.yield(0.01)
  for _, gi in ipairs(list) do applyGroup(gi) end
end

local function lit()
  local t = {}
  for gi in ipairs(GROUPS) do if gstate(gi).a then t[#t + 1] = gi end end
  return t
end

-- colonnes delay de toutes les cues couleur (vague sur le groupe)
local function applyDelay()
  local cols = dirCols(ST.delay)
  for gi, grp in ipairs(GROUPS) do
    local s = sColor(gi)
    for p = 0, 1 do
      if not (p == 1 and grp.roue) then
        for n = 1, NC do
          local o = obj(lineRef(s, cueColor(n, p == 1)))
          if o then for k, v in pairs(cols) do o:Set(k, tostring(v)) end else LOG.err = LOG.err + 1 end
        end
      end
    end
  end
end

local function applyFxCols()
  local w, b = CONFIG.fx.wings[ST.wings] or 0, CONFIG.fx.blocks[ST.blocks] or 0
  for _, gi in ipairs(selected()) do
    setp(lineRef(sColor(gi), CUE_FX), "XWings", w); setp(lineRef(sColor(gi), CUE_FX), "XBlock", b)
    for i = 1, #CONFIG.fx.formes do
      setp(lineRef(sDim(gi), CUE_FORM + i), "XWings", w); setp(lineRef(sDim(gi), CUE_FORM + i), "XBlock", b)
    end
  end
end

local function pickColor(n)
  local sel = selected()
  if #sel == 0 then log("aucun groupe sélectionné"); return end
  -- comme sur grandMA2 : le mode et les wings en cours vont aux groupes ; en UNI la
  -- couleur va en A et B ; sinon dans la cible A ou B, puis la cible passe à l'autre
  local uni = ST.mode == "U"
  for _, gi in ipairs(sel) do
    local g = gstate(gi)
    g.m, g.w = ST.mode, ST.tw or 0
    if uni or ST.ab == "A" then g.a = n end
    if uni or ST.ab == "B" then g.b = n end
    if not g.a then g.a = n end
    if not g.b then g.b = n end
    ST.g[gi] = g
  end
  if not uni then ST.ab = ST.ab == "A" and "B" or "A" end
  commit(sel)
end

-- mode : devient le mode en cours, appliqué au prochain clic couleur (cible A)
local function setMode(m) ST.mode = m; ST.ab = "A" end

-- SelFix : la sélection du programmer = les projecteurs des groupes sélectionnés
-- (ClearSelection d'abord : deux SelectFixtures identiques de suite activeraient les attributs)
local function selfix()
  if (tonumber(CONFIG.general.selfix) or 0) == 0 then return end
  local t = {}
  for _, gi in ipairs(selected()) do t[#t + 1] = tostring(GROUPS[gi].no) end
  cmd("ClearSelection")
  if #t > 0 then cmd("SelectFixtures Group " .. table.concat(t, " + ")) end
end

-- paires harmonieuses (couleurs saturées 4 à 15)
local function harmo()
  local sel = selected()
  if #sel == 0 then return end
  local m = ST.mode
  local lo, hi = 4, NC
  local span = hi - lo + 1
  local a = math.random(lo, hi)
  local b
  if m == "O" then b = lo + ((a - lo) + math.floor(span / 2)) % span
  else b = lo + ((a - lo) + (math.random(0, 1) == 0 and 1 or span - 1)) % span end
  for i, gi in ipairs(sel) do
    local g = gstate(gi)
    g.m, g.w = m, ST.tw or 0
    if m == "U" then g.a = (i % 2 == 1) and a or b; g.b = g.a
    else g.a, g.b = a, b end
    ST.g[gi] = g
  end
  commit(sel)
end

local ACT = {}
ACT.ALL = function() for gi in ipairs(GROUPS) do ST.sel[gi] = true end end
ACT.NONE = function() ST.sel = {} end
ACT.UNI = function() setMode("U") end
ACT.DEG = function() setMode("D") end
ACT.OE = function() setMode("O") end
ACT.A = function() ST.ab = "A" end
ACT.B = function() ST.ab = "B" end
ACT.SWAP = function()
  local list = selected()
  if #list == 0 then for gi in ipairs(GROUPS) do local g = gstate(gi); if g.a and g.b and g.a ~= g.b then list[#list + 1] = gi end end end
  for _, gi in ipairs(list) do local g = gstate(gi); g.a, g.b = g.b, g.a end
  commit(list)
end
-- delay : colonnes des cues couleur ; les cues 50 (DÉGRADÉ / ODD EVEN, valeurs par
-- projecteur) sont recalculées avec le nouveau delay
local function dynGroups()
  local t = {}
  for _, gi in ipairs(lit()) do
    local g = gstate(gi)
    if (g.m or "U") ~= "U" and g.b and g.b ~= g.a and not GROUPS[gi].roue and not ST.fxc[gi] then t[#t + 1] = gi end
  end
  return t
end
for d = 1, 5 do ACT["D" .. d] = function() ST.rv = sensInv() and 1 or 0; ST.delay = d; if d > 1 and ST.td == 0 and not ST.tl then ST.td = nil end; applyDelay(); commit(dynGroups()) end end
ACT.FADE = function()
  ST.fade = not ST.fade
  if ST.fb then saveState(); applyDelay(); commit(dynGroups()) end -- la plage est dans les cues
end
-- XFADE / XDELAY / XGROUP / XWING : valeur fixe, ou INPUT (fenêtre de saisie)
-- v : valeur ; to : fin de la plage « v Thru to » (XFADE, XDELAY) ; pts : tous les points s'il y en a plus de deux
local function setTiming(p, v, to, pts)
  if p == "TF" then
    local had = ST.fb ~= nil
    ST.fa, ST.fb, ST.fp = to and v or nil, to, pts
    ST.fade = to ~= nil or v > 0
    if not to and v > 0 then ST.tf = v end
    if not (to or had) then return end
  elseif p == "TD" and to then
    ST.tl, ST.td, ST.dp, ST.delay = v, to, pts, 2
  elseif p == "TD" then
    ST.tl, ST.dp = nil, nil
    -- 0 = pas de vague, le sens est gardé pour la suivante
    if v == 0 then ST.rv = sensInv() and 1 or 0; ST.delay = 1
    else ST.td = v; if (ST.delay or 1) == 1 then ST.delay = (ST.rv or 0) == 1 and 3 or 2 end end
  elseif p == "TG" then ST.tg = v
  else ST.tw = v end
  saveState()
  applyDelay()
  commit(dynGroups())
end
-- ancien bouton WINGS (macro gardée) : XWING 0 / 2
ACT.WINGS = function() setTiming("TW", (ST.tw or 0) == 2 and 0 or 2) end
-- sens : inverse la vague ; sans vague, sert à la prochaine
for i = 1, 2 do
  ACT["TS" .. i] = function()
    local d = ST.delay or 1
    ST.rv = i == 1 and 1 or 0
    if d == 1 then return end
    if d >= 4 then ST.delay = i == 1 and 4 or 5 else ST.delay = i == 1 and 3 or 2 end
    saveState()
    applyDelay()
    commit(dynGroups())
  end
end
for p, T in pairs(TIMING) do
  for i, v in ipairs(T.vals) do ACT[p .. i] = function() setTiming(p, v) end end
  ACT[p .. 5] = function()
    local t = TextInput("ColorPick : " .. T.title .. " (0 à " .. T.max .. (T.int and ")" or ", ou x Thru y)"), timingText(p, " Thru "))
    if not t then return end
    local v = parseTiming(t, T.max)
    if not v or (T.int and #v > 1) then
      MessageBox({ title = "ColorPick : " .. T.title, message = "Valeur refusée : " .. tostring(t) ..
        (T.int and "\n\nUn nombre de 0 à " .. T.max .. "." or "\n\nExemples : 1.5    0 Thru 2    0 Thru 1 Thru 3"),
        commands = { { value = 1, name = "OK" } } })
      return
    end
    if T.int then setTiming(p, math.floor(v[1])); return end
    local flat = true
    for i = 2, #v do if v[i] ~= v[1] then flat = false end end
    if flat then setTiming(p, v[1]); return end
    local back = #v > 2 -- aller-retour (0 Thru 2 Thru 0) : une wing par trajet, reste dans les recipes
    for i = 3, #v do if v[i] ~= v[i - 2] then back = false end end
    if back then ST.tw = #v - 1; setTiming(p, v[1], v[2]); return end
    setTiming(p, v[1], v[#v], #v > 2 and table.concat(v, ":") or nil)
  end
end
-- PASTEL (layout FX) : passe les couleurs en cours en pastel, ou les remet saturées
ACT.PASTEL = function()
  ST.pastel = not ST.pastel
  for _, gi in ipairs(lit()) do
    local g = gstate(gi)
    g.a = colBase(g.a) + (ST.pastel and NC or 0)
    g.b = g.b and colBase(g.b) + (ST.pastel and NC or 0)
  end
  commit(lit()); writeLive({ 1, 2, 3 })
end
for i, p in ipairs({ "X", "Y", "Z" }) do
  for n = 1, NC do ACT[p .. n] = function() ST.lx[i] = n; writeLive({ i }) end end
end
ACT.XSWAP = function() ST.lx[1], ST.lx[2] = ST.lx[2], ST.lx[1]; writeLive({ 1, 2 }) end
ACT.DIRECT = function()
  ST.load = not ST.load
  if not ST.load then local t = {}; for gi in pairs(ST.pend) do t[#t + 1] = gi end; ST.pend = {}; commit(t) end
end
ACT.GO = function()
  local t = {}
  for gi in pairs(ST.pend) do t[#t + 1] = gi end
  table.sort(t)
  ST.pend = {}
  for _, gi in ipairs(t) do applyGroup(gi) end
end
ACT.STORE = function() ST.store = not ST.store end
for l = 1, 8 do
  ACT["L" .. l] = function()
    if ST.store then
      local snap = {}
      for gi in ipairs(GROUPS) do local g = gstate(gi); if g.a then snap[gi] = { a = g.a, b = g.b, m = g.m, w = ST.tw or 0 } end end
      LOOKS[l] = { g = snap, pastel = ST.pastel, delay = ST.delay }
      ST.store = false
      saveLooks()
      ST.look = l
      return
    end
    local L = LOOKS[l]
    if not L then return end
    local t = {}
    for gi, s in pairs(L.g) do
      if GROUPS[gi] then ST.g[gi] = { a = s.a, b = s.b, m = s.m, w = s.w }; t[#t + 1] = gi end
    end
    ST.pastel = L.pastel
    local tw = ST.tw or 0
    for _, s in pairs(L.g) do tw = s.w or tw; break end
    if (L.delay and L.delay ~= ST.delay) or tw ~= (ST.tw or 0) then
      ST.delay, ST.tw = L.delay or ST.delay, tw
      applyDelay()
    end
    ST.look = l
    table.sort(t)
    commit(t)
  end
end
ACT.HARMO = harmo
ACT.OFF = function() for _, gi in ipairs(selected()) do cmd("Off Sequence %d", sColor(gi)); ST.g[gi] = nil; ST.fxc[gi] = nil end end
ACT.DIM = function() for _, gi in ipairs(selected()) do cmd("Goto Sequence %d Cue %d", sDim(gi), CUE_DIM); ST.fxd[gi] = nil end end
ACT.DIMOFF = function() for _, gi in ipairs(selected()) do cmd("Off Sequence %d", sDim(gi)); ST.fxd[gi] = nil end end
ACT.FXC = function()
  local sel = selected()
  local f = focus()
  local on = not (f and ST.fxc[f])
  for _, gi in ipairs(sel) do
    if on then startFx(gi) else ST.fxc[gi] = nil; applyGroup(gi) end
  end
end
ACT.FXW = function() ST.wings = ST.wings % #CONFIG.fx.wings + 1; applyFxCols() end
ACT.FXB = function() ST.blocks = ST.blocks % #CONFIG.fx.blocks + 1; applyFxCols() end
ACT.FXOFF = function()
  for _, gi in ipairs(selected()) do
    if ST.fxc[gi] then ST.fxc[gi] = nil; applyGroup(gi) end
    if ST.fxd[gi] then cmd("Goto Sequence %d Cue %d", sDim(gi), CUE_DIM); ST.fxd[gi] = nil end
  end
end
for i = 1, 6 do
  ACT["F" .. i] = function()
    if not CONFIG.fx.formes[i] then return end
    applyFxCols()
    for _, gi in ipairs(selected()) do
      cmd("Goto Sequence %d Cue %d", sDim(gi), CUE_FORM + i)
      ST.fxd[gi] = i
    end
  end
end

-- images et apparences des boutons de timing
local function buildTimingArt()
  for i, t in ipairs(TART) do
    for m = 1, t.n or 10 do
      local img = N.images + 6 * (NCK + 1) + (i - 1) * 10 + m - 1
      local a = appTiming(t[1], m)
      DIAG.imgn = (DIAG.imgn or 0) + 1
      local ok = importImage(img, fmt("cp_%s_%d.png", t[1]:lower(), m))
      if ok then DIAG.img = (DIAG.img or 0) + 1 end
      if newAppearance(a, fmt("CP %s %d", t[1], m)) then
        DIAG.app = (DIAG.app or 0) + 1
        -- sans image : carré de la même couleur
        local f = m % 2 == 0 and 0.6 or 0.2
        for p, v in pairs({ BackR = t[2] * f, BackG = t[3] * f, BackB = t[4] * f, BackAlpha = ok and 0 or 255 }) do
          cmd('Set Appearance %d Property "%s" %d', a, p, math.floor(v))
        end
        if ok then
          cmd("Assign Image 3.%d At Appearance %d", img, a)
          cmd('Set Appearance %d Property "ImageMode" "Stretch"', a)
        end
      end
      APP[a] = nil
    end
    for b = 1, (t.n or 10) / 2 do PAINT["m" .. mk(t[1] .. math.floor(b))] = nil end
  end
end

-- nouvelles touches : crée les macros manquantes et refait les layouts, sans toucher aux séquences
local function rebuildLayouts()
  local bad = conflicts()
  if #bad > 0 then warn("LAYOUTS arrêté, objets du show aux numéros réservés : " .. table.concat(bad, ", ", 1, math.min(#bad, 8))); return end
  buildTimingArt()
  buildMacros(true)
  buildLayouts()
  refreshButtons()
  log(fmt("LAYOUTS : %d commandes, %d refusées", LOG.n, LOG.err))
end

local function cookAll()
  for gi = 1, #GROUPS do cookSeq(sColor(gi)); cookSeq(sDim(gi)) end
  for i = 1, #CONFIG.bumps do cookSeq(N.seq_bump + i - 1) end
  for f in ipairs(FN) do if goboOn(f) then for r = 1, #GB.groups do cookSeq(sGobo(f, r)) end end end
end

local function setup()
  local bad = conflicts()
  if #bad > 0 then
    local more = #bad > 12 and fmt("\n… et %d autres", #bad - 12) or ""
    MessageBox({ title = "ColorPick : numéros déjà utilisés",
      message = "Ces objets du show sont aux numéros réservés :\n" .. table.concat(bad, "\n", 1, math.min(#bad, 12)) .. more ..
        "\n\nIls ne seront PAS remplacés : SETUP s'arrête.\nChange CONFIG.numeros dans le plugin.",
      commands = { { value = 1, name = "OK" } } })
    warn(#bad .. " objet(s) du show aux numéros réservés : SETUP arrêté")
    return false
  end
  if not Confirm("ColorPick " .. CP_VERSION,
    fmt("Créer / refaire les objets ColorPick pour %d groupe(s) ?\n\nPresets 4.%d-%d et 1.%d-%d, séquences %d+, %d+, macros %d+ et %d+, images 3.%d-%d, layout %d%s.\nSeuls les objets \"CP ...\" sont remplacés (ceux des groupes retirés sont supprimés).",
      #GROUPS, pColor(1, false), N.presets_live + 2, N.presets_dimmer, N.presets_dimmer + #CONFIG.fx.formes,
      N.seq_couleur, N.seq_dimmer, N.macros, N.macros_fxcol, N.images, N.images + 5, N.layout_picker, N.layout_fx > 0 and " et " .. N.layout_fx or "")) then return false end
  if not previewOn() then return false end
  -- groupes retirés depuis le dernier SETUP : leurs séquences et leurs boutons "CP " partent
  for gi = #GROUPS + 1, 16 do
    wipe("Sequence " .. sColor(gi)); wipe("Sequence " .. sDim(gi))
    wipe("Macro " .. mk("G" .. gi)); wipe("Macro " .. mk("H" .. gi))
  end
  local steps = {
    { "presets couleur", buildColorPresets }, { "presets FX 1 / FX 2 / BUMP", function() writeLive({ 1, 2, 3 }, true) end },
    { "presets dimmer", buildDimmerPresets },
    { "séquences", buildSequences }, { "bumps", buildBumps }, { "séquences gobo / beam / focus", buildGoboSequences },
  }
  for _, s in ipairs(steps) do log(s[1] .. "…"); s[2]() end
  previewOff()
  -- les paires (FX) sont refaites à la demande avec les nouvelles couleurs
  for id = pPair(1, 1), pPair(2 * NC, 2 * NC) do
    local o = obj("Preset 4." .. id)
    if o and ours(o) then cmd("Delete Preset 4.%d /NoConfirmation", id) end
  end
  log("images, apparences, macros, layouts…")
  PAINT = {}
  buildImages(); buildAppearances(); buildTimingArt(); buildMacros(); buildLayouts(); buildGobo()
  cookAll()
  refreshButtons()
  local msg = fmt("ColorPick %s - SETUP terminé : %d groupe(s), %d commandes.\nImages 3.%d+ : %d / %d importées.  Apparences %d+ : %d / %d créées.",
    CP_VERSION, #GROUPS, LOG.n, N.images, DIAG.img or 0, DIAG.imgn or 0, N.apparences, DIAG.app or 0, #COLKEYS * #MASKS + 1 + NART)
  if LOG.err > 0 then
    msg = msg .. fmt("\n\n%d commande(s) refusée(s), par exemple :\n%s\n\n(attributs absents de certains projecteurs : sans conséquence)",
      LOG.err, table.concat(LOG.last, "\n"))
    if LOG.firstApp then msg = msg .. "\n\nPremière commande refusée sur les apparences :\n" .. LOG.firstApp end
  end
  msg = msg .. fmt("\n\nLayout %d \"CP PICKER\".", N.layout_picker) .. (N.layout_fx > 0 and fmt("\nLayout %d \"CP FX\".", N.layout_fx) or "")
  if goboOn(1) or goboOn(2) or goboOn(3) then msg = msg .. fmt("\nLayout %d \"CP GOBO\".", N.layout_gobo) end
  MessageBox({ title = "ColorPick", message = msg, commands = { { value = 1, name = "OK" } } })
  return true
end

-------------------------------------------------------------------------------
-- réglages gardés dans le show (GlobalVars "ColorPickCfg")
-------------------------------------------------------------------------------
local function ser(v)
  if type(v) == "table" then
    local t = {}
    for k, x in pairs(v) do
      local key = type(k) == "number" and ("[" .. k .. "]") or ("[" .. fmt("%q", k) .. "]")
      t[#t + 1] = key .. "=" .. ser(x)
    end
    return "{" .. table.concat(t, ",") .. "}"
  elseif type(v) == "string" then return fmt("%q", v)
  else return tostring(v) end
end

local SAVED = { "groupes", "couleurs", "bumps", "bump_niveau", "gobo" }
local function replace(dst, src) for k in pairs(dst) do dst[k] = nil end; for k, v in pairs(src) do dst[k] = v end end

local function loadCfg()
  local s = GetVar(GlobalVars(), "ColorPickCfg")
  if not s or s == "" then return end
  local f = load("return " .. s, "cfg", "t", {})
  local ok, t = pcall(f or function() end)
  if not ok or type(t) ~= "table" then warn("réglages du show illisibles : valeurs par défaut"); return end
  -- réglages d'avant la palette de 15 couleurs : nouvelle palette, numéros décalés
  if type(t.couleurs) == "table" and #t.couleurs ~= NC then
    t.couleurs = nil
    for _, b in pairs(t.bumps or {}) do b[3] = OLD14[b[3] or 0] end
    local n = t.numeros or {}
    if n.presets_live == 329 then n.presets_live = nil end
    if n.presets_fx == 801 then n.presets_fx = nil end
  end
  for _, k in ipairs(SAVED) do
    if type(t[k]) == "table" then replace(CONFIG[k], t[k]) elseif t[k] ~= nil then CONFIG[k] = t[k] end
  end
  for _, sec in ipairs({ "general", "numeros", "dimmers", "fx" }) do
    for k, v in pairs(t[sec] or {}) do if type(v) ~= "table" then CONFIG[sec][k] = v end end
  end
end

local function saveCfg()
  local t = { general = {}, numeros = CONFIG.numeros, dimmers = CONFIG.dimmers, fx = { speed_master = CONFIG.fx.speed_master } }
  for _, k in ipairs(SAVED) do t[k] = CONFIG[k] end
  for _, k in ipairs({ "fade", "delay", "pastel_blanc", "pastel_rgb", "selfix" }) do t.general[k] = CONFIG.general[k] end
  SetVar(GlobalVars(), "ColorPickCfg", ser(t))
end

-------------------------------------------------------------------------------
-- fenêtre RÉGLAGES
-------------------------------------------------------------------------------
local NUMKEYS = {
  { "presets_couleur", "presets couleur (pool 4, 30)" },
  { "presets_fx", "presets FX couleur (pool 4, 900)" }, { "presets_dimmer", "presets dimmer (pool 1)" },
  { "seq_couleur", "séquences couleur" }, { "seq_dimmer", "séquences dimmer" }, { "seq_bump", "séquences bump" },
  { "groupes_bump", "groupes des bumps" }, { "macros", "macros (83)" }, { "apparences", "apparences (273)" }, { "images", "images (pool 3, 266)" }, { "images_sup", "images de la 15e couleur (pool 3, 12)" },
  { "layout_picker", "layout PICKER" }, { "layout_fx", "layout FX (0 = pas créé)" },
  { "seq_gobo", "séquences gobo / beam / focus (60)" }, { "macros_gobo", "macros du layout GOBO (1140)" },
  { "layout_gobo", "layout GOBO" },
  { "presets_live", "presets FX 1 / FX 2 / BUMP (pool 4, 3)" }, { "macros_fxcol", "macros COULEUR 1 / 2 / BUMP, fonds, timing, pastels (109)" },
}
local GENKEYS = {
  { "general", "fade", "fondu des couleurs (s)" }, { "general", "delay", "vague de delay (s)" }, { "general", "pastel_blanc", "pastel : % de blanc" },
  { "general", "pastel_rgb", "pastel sans blanc : mélange (0-1)" }, { "dimmers", "niveau", "niveau DIM (%)" },
  { "general", "selfix", "clic groupe = SelFix (1 oui, 0 non)" },
  { "", "bump_niveau", "niveau des bumps (%)" }, { "fx", "speed_master", "speed master des FX" },
}
local OPTS = { "", "roue", "rgb" }
local OPTNAME = { [""] = "normal", roue = "roue (pas de pastel)", rgb = "RGB (sans blanc)" }
local MAXBUMPS = 8

local function reglages()
  local disp = GetFocusDisplay and GetFocusDisplay()
  if not disp then warn("pas d'écran pour la fenêtre RÉGLAGES"); return nil end
  local overlay = disp.ScreenOverlay
  local signals = signalTable or {}

  -- état de la fenêtre : groupes du pool, valeurs des champs
  local pool = {}
  local inc, ginc = {}, {}
  for _, e in ipairs(CONFIG.groupes) do inc[tostring(e[2])] = { label = e[1], opt = e[3] or "" } end
  for _, e in ipairs(CONFIG.gobo.groupes) do ginc[tostring(e[2])] = e[1] end
  for _, g in ipairs(DataPool().Groups:Children()) do
    if not ours(g) then
      local i = inc[tostring(g.no)] or inc[tostring(name(g))]
      local gl = ginc[tostring(g.no)] or ginc[tostring(name(g))]
      pool[#pool + 1] = { no = g.no, name = name(g), on = i ~= nil, opt = i and i.opt or "", label = i and i.label or gl or name(g), gobo = gl ~= nil }
    end
  end
  local val = {}
  local done, result = false, nil

  local W, H, ROW, LBL = 1150, 860, 46, 430
  local base = overlay:Append("BaseInput")
  base.W, base.H = W, H
  base.Columns, base.Rows = 1, 3
  base[1][1].SizePolicy = "Fixed"; base[1][1].Size = 55
  base[1][2].SizePolicy = "Stretch"
  base[1][3].SizePolicy = "Fixed"; base[1][3].Size = 72
  base.AutoClose = "No"; base.CloseOnEscape = "Yes"

  local tb = base:Append("TitleBar")
  tb.Columns, tb.Rows, tb.Anchors = 2, 1, "0,0"
  local tt = tb:Append("TitleButton")
  tt.Text = "ColorPick " .. CP_VERSION .. " : RÉGLAGES"; tt.Anchors = "0,0"
  local cl = tb:Append("CloseButton")
  cl.Anchors = "1,0"; cl.plugincomponent = myHandle; cl.clicked = "cpCancel"

  local sc = base:Append("ScrollBox")
  sc.Anchors = "0,1"
  local sb = base:Append("ScrollBarV")
  sb.ScrollTarget = sc; sb.Anchors = "0,1"

  local y = 10
  local function label(txt, x, w, align, font)
    local l = sc:Append("UIObject")
    l.Text = txt; l.Font = font or "Regular24"; l.TextalignmentH = align or "Left"
    l.X, l.Y, l.W, l.H = x, y, w, ROW
    return l
  end
  local function title(txt) y = y + 14; label(txt, 20, W - 80, "Left", "Medium28"); y = y + ROW end
  local function edit(key, v, x, w)
    val[key] = tostring(v == nil and "" or v)
    local e = sc:Append("LineEdit")
    e.Name = key; e.Text = val[key]; e.Font = "Regular24"; e.TextalignmentH = "Centre"
    pcall(function() e.Content = val[key] end)
    e.X, e.Y, e.W, e.H = x, y, w, ROW - 6
    e.plugincomponent = myHandle; e.textchanged = "cpEdit"
    return e
  end
  local function button(key, txt, x, w, sig)
    local b = sc:Append("Button")
    b.Name = key; b.Text = txt; b.TextalignmentH = "Centre"; b.HasHover = "Yes"
    b.X, b.Y, b.W, b.H = x, y, w, ROW - 6
    b.plugincomponent = myHandle; b.clicked = sig
    return b
  end

  -- groupes
  title("GROUPES  (couleur : inclus + type ; nom du bouton ; gobo / beam / focus)")
  local function gText(g) return (g.on and "[X] " or "[  ] ") .. g.no .. "  " .. tostring(g.name) end
  local function bText(g) return (g.gobo and "[X]" or "[  ]") .. " gobo" end
  for i, g in ipairs(pool) do
    button("g_" .. i, gText(g), 20, 420, "cpGroup")
    button("o_" .. i, OPTNAME[g.opt] or g.opt, 450, 250, "cpOpt")
    edit("gl_" .. i, g.label, 710, 200)
    button("b_" .. i, bText(g), 920, 180, "cpGobo")
    y = y + ROW
  end
  if #pool == 0 then label("Aucun groupe dans le pool : crée tes groupes, puis rouvre RÉGLAGES.", 20, W - 80); y = y + ROW end

  title("RÉGLAGES")
  for _, k in ipairs(GENKEYS) do
    label(k[3], 20, LBL, "Right")
    local cur = k[1] == "" and CONFIG[k[2]] or CONFIG[k[1]][k[2]]
    edit("v_" .. k[1] .. "." .. k[2], cur, LBL + 40, 160)
    y = y + ROW
  end

  title("COULEURS  (nom, R, V, B, blanc : 0 à 100)")
  for n, c in ipairs(CONFIG.couleurs) do
    label(tostring(n), 20, 40, "Right")
    edit("cn_" .. n, c[1], 80, 300)
    for j = 2, 5 do edit("c" .. j .. "_" .. n, c[j] or 0, 400 + (j - 2) * 130, 110) end
    y = y + ROW
  end

  title("BUMPS  (nom, groupe ou projecteurs \"201,202\", couleur 1-15)")
  for i = 1, MAXBUMPS do
    local b = CONFIG.bumps[i] or {}
    edit("bn_" .. i, b[1] or "", 20, 300)
    edit("bg_" .. i, b[2] or "", 340, 420)
    edit("bc_" .. i, b[3] or "", 780, 110)
    y = y + ROW
  end

  title("GOBO / BEAM / FOCUS  (presets du show, ex. \"1-10, 15\" ; 19 au plus)")
  for _, fn in ipairs(FN) do
    label(fmt("%s : pool %d", fn.title, fn.pool), 20, LBL, "Right")
    edit("gp_" .. fn.key, CONFIG.gobo.presets[fn.key] or "", LBL + 40, 420)
    y = y + ROW
  end

  title("NUMÉROS  (plages réservées à ColorPick)")
  for _, k in ipairs(NUMKEYS) do
    label(k[2], 20, LBL, "Right")
    edit("n_" .. k[1], CONFIG.numeros[k[1]], LBL + 40, 160)
    y = y + ROW
  end
  y = y + 20

  local ft = base:Append("UILayoutGrid")
  ft.Columns, ft.Rows, ft.Anchors = 3, 1, "0,2"
  local function foot(i, txt, sig)
    local b = ft:Append("Button")
    b.Anchors = (i - 1) .. ",0"; b.Text = txt; b.TextalignmentH = "Centre"; b.HasHover = "Yes"
    b.plugincomponent = myHandle; b.clicked = sig
  end
  foot(1, "ENREGISTRER + SETUP", "cpSaveSetup")
  foot(2, "ENREGISTRER", "cpSave")
  foot(3, "ANNULER", "cpCancel")

  local function idx(c) return tonumber(tostring(c.Name):match("_(%d+)$")) end
  signals.cpEdit = function(c) val[tostring(c.Name)] = c.Content or c.Text or "" end
  signals.cpGroup = function(c)
    local g = pool[idx(c)]; if not g then return end
    g.on = not g.on; c.Text = gText(g)
  end
  signals.cpGobo = function(c)
    local g = pool[idx(c)]; if not g then return end
    g.gobo = not g.gobo; c.Text = bText(g)
  end
  signals.cpOpt = function(c)
    local g = pool[idx(c)]; if not g then return end
    local k = 1
    for i, o in ipairs(OPTS) do if o == g.opt then k = i end end
    g.opt = OPTS[k % #OPTS + 1]; c.Text = OPTNAME[g.opt]
  end
  local function close(r) result = r; done = true; overlay:ClearUIChildren() end
  signals.cpCancel = function() close(nil) end
  signals.cpSave = function() close("save") end
  signals.cpSaveSetup = function() close("setup") end

  repeat coroutine.yield(0.05) until done
  if not result then return nil end

  -- relecture et vérification
  local bad = {}
  local function num(key, lo, hi, old)
    local v = tonumber((tostring(val[key] or ""):gsub(",", ".")))
    if v == nil or v < lo or v > hi then bad[#bad + 1] = key .. " = " .. tostring(val[key]); return old end
    return v
  end
  local groups, ggroups = {}, {}
  for i, g in ipairs(pool) do
    local lb = (val["gl_" .. i] or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if lb == "" then lb = g.name end
    if g.on then groups[#groups + 1] = { lb, g.no, g.opt ~= "" and g.opt or nil } end
    if g.gobo then ggroups[#ggroups + 1] = { lb, g.no } end
  end
  if #ggroups > 16 then bad[#bad + 1] = "gobo : 16 groupes au plus" else replace(CONFIG.gobo.groupes, ggroups) end
  for _, fn in ipairs(FN) do CONFIG.gobo.presets[fn.key] = (tostring(val["gp_" .. fn.key] or ""):gsub("[^%d,%- ]", "")) end
  if #groups > 16 then bad[#bad + 1] = "16 groupes au plus" end
  for _, k in ipairs(GENKEYS) do
    local key = "v_" .. k[1] .. "." .. k[2]
    if k[1] == "" then CONFIG[k[2]] = num(key, 0, 100, CONFIG[k[2]])
    else CONFIG[k[1]][k[2]] = num(key, 0, k[2] == "pastel_rgb" and 1 or 100, CONFIG[k[1]][k[2]]) end
  end
  for n, c in ipairs(CONFIG.couleurs) do
    local nm = (val["cn_" .. n] or ""):gsub('"', "'")
    if nm ~= "" then c[1] = nm end
    for j = 2, 5 do c[j] = num("c" .. j .. "_" .. n, 0, 100, c[j] or 0) end
  end
  local bumps = {}
  for i = 1, MAXBUMPS do
    local nm, gr = val["bn_" .. i] or "", val["bg_" .. i] or ""
    if nm ~= "" and gr ~= "" then
      bumps[#bumps + 1] = { nm, tonumber(gr) or gr, tonumber(val["bc_" .. i] or "") }
    end
  end
  for _, k in ipairs(NUMKEYS) do CONFIG.numeros[k[1]] = math.floor(num("n_" .. k[1], k[1] == "layout_fx" and 0 or 1, 9999, CONFIG.numeros[k[1]])) end
  if #groups > 0 and #groups <= 16 then replace(CONFIG.groupes, groups) end
  replace(CONFIG.bumps, bumps)
  saveCfg()
  if #bad > 0 then
    MessageBox({ title = "ColorPick", message = "Valeurs refusées (anciennes gardées) :\n" .. table.concat(bad, "\n"),
      commands = { { value = 1, name = "OK" } } })
  end
  return result
end

-------------------------------------------------------------------------------
-- point d'entrée
-------------------------------------------------------------------------------
local function Main(display, arg)
  arg = tostring(arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  LOG = { err = 0, n = 0, last = {} }
  loadCfg()
  loadState()
  markState()
  loadLooks()
  loadPaint()
  local up = arg:upper()
  if up == "" or up == "REGLAGES" then
    local r = reglages()
    if r ~= "setup" then return end
    up = "SETUP"
  end
  local okG = resolveGroups()
  resolveGobo()
  local gf, gr, gc = up:match("^GB%s+(%d+)%s+(%d+)%s+(%d+)$")
  if gf then
    goboPick(tonumber(gf), tonumber(gr), tonumber(gc))
    saveState(); savePaint()
    return
  end
  if not okG then
    MessageBox({ title = "ColorPick", message = "Aucun groupe trouvé : choisis les groupes dans RÉGLAGES (Plugin \"ColorPick\").",
      commands = { { value = 1, name = "OK" } } })
    return
  end
  if up == "SETUP" then
    if setup() then log(fmt("SETUP terminé : %d commandes, %d refusées", LOG.n, LOG.err)) end
  elseif up == "VERSION" then
    log("version " .. CP_VERSION)
  elseif up == "COOK" then
    cookAll()
  elseif up == "LAYOUTS" then
    rebuildLayouts()
  elseif up == "IMAGES" then
    if rebuildImages() then
      buildTimingArt()
      refreshButtons()
      log(fmt("IMAGES : %d images, %d apparences, %d commandes refusées", DIAG.img, DIAG.app, LOG.err))
    end
  else
    local gi = tonumber(up:match("^G(%d+)$") or "")
    local n = tonumber(up:match("^C(%d+)$") or "")
    local np = tonumber(up:match("^P(%d+)$") or "")
    if gi and GROUPS[gi] then
      ST.sel[gi] = not ST.sel[gi] or nil
      if ST.sel[gi] then
        ST.focus = gi
        local g = gstate(gi)
        if g.a then ST.mode, ST.w = g.m or "U", g.w or 0 end
        ST.ab = "A"
      end
    elseif n and CONFIG.couleurs[n] then
      pickColor(n)
      ST.look = nil
    elseif np and CONFIG.couleurs[np] then
      pickColor(np + NC)
      ST.look = nil
    elseif ACT[up] then
      ACT[up]()
    else
      warn("action inconnue : " .. arg)
      return
    end
    refreshButtons()
    if gi or up == "ALL" or up == "NONE" then selfix() end
  end
  saveState()
  savePaint()
  if LOG.err > 0 then
    warn(fmt("%d commande(s) refusée(s) :", LOG.err))
    for _, l in ipairs(LOG.last) do warn("  " .. l) end
  end
end

return Main
