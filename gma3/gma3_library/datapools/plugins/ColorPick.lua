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
local CP_VERSION = "0.3.0"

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

  -- 14 couleurs : nom, R, G, B (0-100), blanc (0-100)
  couleurs = {
    { "Blanc",     100, 100, 100, 100 },
    { "CTB",        60,  75, 100, 100 },
    { "CTO",       100,  55,  10, 100 },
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
  },

  general = {
    fade         = 0.6,               -- fondu des cues couleur (s)
    delays       = { 0, 0.5, 1, 2 },  -- valeurs du bouton DELAY (s, vague sur le groupe)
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

  -- bumps : { nom, groupe OU liste de projecteurs ("201,202,205"), couleur (n° 1-14 ou nil) }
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
    presets_couleur = 301,   -- pool 4 : 301-314 saturés, 315-328 pastel
    presets_degrade = 401,   -- pool 4 : 401-792, un par paire (créés à la demande)
    presets_fx      = 801,   -- pool 4 : 801-1192, phasers couleur (créés à la demande)
    presets_dimmer  = 301,   -- pool 1 : 301 = niveau, 302+ = formes FX DIM
    seq_couleur     = 3001,  -- une séquence par groupe
    seq_dimmer      = 3101,  -- une séquence par groupe
    seq_bump        = 3201,  -- une séquence par bump
    groupes_bump    = 3001,  -- groupes créés pour les bumps en liste de projecteurs
    macros          = 3001,  -- boutons des layouts
    apparences      = 3001,
    layout_picker   = 31,
    layout_fx       = 32,
    seq_gobo        = 3301,  -- gobo 3301+, beam 3321+, focus 3341+ (une par groupe)
    macros_gobo     = 3101,  -- boutons du layout GOBO (3101-4240)
    layout_gobo     = 33,
  },
}

-------------------------------------------------------------------------------
-- outils
-------------------------------------------------------------------------------
local fmt = string.format
local NC = #CONFIG.couleurs
local N = CONFIG.numeros
local CUE_PASTEL, CUE_DYN, CUE_FX, CUE_DIM, CUE_FORM = 20, 50, 60, 1, 10

local LOG = { err = 0, n = 0, last = {} }
local function log(m) Printf("[ColorPick] " .. m) end
local function warn(m) ErrPrintf("[ColorPick] " .. m) end

local function cmd(c, ...)
  if select("#", ...) > 0 then c = fmt(c, ...) end
  local ok, r = pcall(Cmd, c)
  LOG.n = LOG.n + 1
  if not ok or (r ~= nil and r ~= true and tostring(r) ~= "Ok") then
    LOG.err = LOG.err + 1
    if #LOG.last < 8 then LOG.last[#LOG.last + 1] = c .. " -> " .. tostring(r) end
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
  ST = { sel = {}, fxd = {}, gb = {}, mode = "UNI", pastel = false, delay = 1, wings = 1, blocks = 1, last = {} }
  for k, v in tostring(s):gmatch("(%w+)=([^;]*)") do
    if k == "sel" or k == "fxd" then for g in v:gmatch("%d+") do ST[k][tonumber(g)] = true end
    elseif k == "last" then for g, c in v:gmatch("(%d+):(%d+)") do ST.last[tonumber(g)] = tonumber(c) end
    elseif k == "gb" then for f, r, c in v:gmatch("(%d+):(%d+):(%d+)") do ST.gb[f .. ":" .. r] = tonumber(c) end
    elseif k == "pastel" then ST.pastel = v == "1"
    elseif k == "mode" then ST.mode = v
    elseif k == "a" then ST.a = tonumber(v)
    else ST[k] = tonumber(v) or ST[k] end
  end
end
local function saveState()
  local sel, last, fxd = {}, {}, {}
  for g in pairs(ST.sel) do sel[#sel + 1] = g end
  for g in pairs(ST.fxd) do fxd[#fxd + 1] = g end
  table.sort(sel); table.sort(fxd)
  for g, c in pairs(ST.last) do last[#last + 1] = g .. ":" .. c end
  local gb = {}
  for k, c in pairs(ST.gb) do gb[#gb + 1] = k .. ":" .. c end
  SetVar(GlobalVars(), "ColorPick", fmt("gb=%s;sel=%s;fxd=%s;mode=%s;pastel=%s;delay=%d;wings=%d;blocks=%d;a=%s;last=%s",
    table.concat(gb, ","), table.concat(sel, ","), table.concat(fxd, ","), ST.mode, ST.pastel and "1" or "0", ST.delay, ST.wings, ST.blocks,
    ST.a and tostring(ST.a) or "", table.concat(last, ",")))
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
local function pPair(base, a, b, past) return base + (a - 1) * NC + (b - 1) + (past and NC * NC or 0) end
local function sColor(g) return N.seq_couleur + g - 1 end
local function sDim(g) return N.seq_dimmer + g - 1 end
local function cueColor(n, past) return n + (past and CUE_PASTEL or 0) end

-- macros : groupes 1-16, couleurs 21-34, commandes 41+
local M_GROUP, M_COLOR, M_CMD = 0, 20, 40
local CMDS = {
  { "ALL", "TOUS" }, { "NONE", "AUCUN" },
  { "MODE UNI", "UNI" }, { "MODE DEG", "DÉGRADÉ" }, { "MODE OE", "ODD-EVEN" },
  { "PASTEL", "PASTEL" }, { "DELAY", "DELAY" }, { "OFF", "OFF COULEUR" },
  { "DIM", "DIM" }, { "DIMOFF", "DIM OFF" }, { "REGLAGES", "RÉGLAGES" },
  { "MODE FX", "FX COULEUR" }, { "FXOFF", "FX OFF" }, { "WINGS", "WINGS" }, { "BLOCKS", "BLOCKS" },
}
for i, f in ipairs(CONFIG.fx.formes) do CMDS[#CMDS + 1] = { "FORM " .. i, "FX " .. f[1] } end
local CMDIDX = {}
for i, c in ipairs(CMDS) do CMDIDX[c[1]] = i end
local function mCmd(key) return N.macros + M_CMD + CMDIDX[key] - 1 end
-- apparences : 1-14 couleurs, 15 off, 16 on, 17 actif
local A_OFF, A_ON, A_ACT, A_TITLE = NC + 1, NC + 2, NC + 3, NC + 4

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

local function setColor(g, c, past)
  local A, C = CONFIG.general.attributs, CONFIG.general.cmy
  local r, gg, b, w = c[2], c[3], c[4], c[5] or 0
  if past and not g.roue then
    if g.rgb then
      local k = CONFIG.general.pastel_rgb
      r, gg, b = r + (100 - r) * k, gg + (100 - gg) * k, b + (100 - b) * k
    else
      w = math.max(w, CONFIG.general.pastel_blanc)
    end
  end
  cmd('Attribute %s At %g', q(A.r), r)
  cmd('Attribute %s At %g', q(A.g), gg)
  cmd('Attribute %s At %g', q(A.b), b)
  if A.w and not g.rgb then cmd('Attribute %s At %g', q(A.w), w) end
  if C and C.c then
    cmd('Attribute %s At %g', q(C.c), 100 - r)
    cmd('Attribute %s At %g', q(C.m), 100 - gg)
    cmd('Attribute %s At %g', q(C.y), 100 - b)
  end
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
local MAXP = 19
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
  for i = 1, M_CMD + #CMDS do add("Macro " .. (N.macros + i - 1)) end
  for i = 1, 13 do add("Macro " .. (N.macros + 70 + i - 1)) end
  for i = 1, A_TITLE do add("Appearance " .. (N.apparences + i - 1)) end
  add("Layout " .. N.layout_picker); add("Layout " .. N.layout_fx)
  for f in ipairs(FN) do
    if goboOn(f) then
      for r = 0, #GB.groups do
        if r > 0 then add("Sequence " .. sGobo(f, r)) end
        for c = 0, #GB.presets[f] do add("Macro " .. mGobo(f, r, c)) end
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

-- presets de paires créés à la demande (dégradé = MAgic A>B, FX = phaser A/B)
local function pairName(kind, a, b, past)
  local C = CONFIG.couleurs
  return fmt("CP %s %s>%s%s", kind, C[a][1], C[b][1], past and " pastel" or "")
end

local function ensurePair(kind, g, a, b, past)
  local base = kind == "DEG" and N.presets_degrade or N.presets_fx
  local id = pPair(base, a, b, past)
  local o = obj("Preset 4." .. id)
  if o and name(o) == pairName(kind, a, b, past) then return id end
  if o and not ours(o) then warn("Preset 4." .. id .. " appartient au show : rien écrit"); return nil end
  if not previewOn() then return nil end
  cmd("ClearAll")
  if kind == "DEG" then
    -- MAgic : 1er projecteur = A, 2e = B, puis étalé sur toute sélection
    cmd("Group %d", g.no)
    cmd("Next"); cmd("At Preset 4.%d", pColor(a, past))
    cmd("Next"); cmd("At Preset 4.%d", pColor(b, past))
    cmd("Set")
    cmd("Store Preset 4.%d /Selective /Overwrite /NoConfirmation", id)
    cmd("Set Preset 4.%d Property \"MAgic\" \"Yes\"", id)
    cmd("Set Preset 4.%d Property \"PresetMode\" \"Universal\"", id)
  else
    -- phaser 2 pas A / B sur le speed master
    cmd("Group %d", g.no)
    cmd("At Preset 4.%d", pColor(a, past))
    cmd("Step 2"); cmd("At Preset 4.%d", pColor(b, past))
    cmd("At SpeedMaster %d", CONFIG.fx.speed_master)
    cmd("Store Preset 4.%d /Universal /Overwrite /NoConfirmation", id)
  end
  cmd("Label Preset 4.%d %s", id, q(pairName(kind, a, b, past)))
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

local function delayCols()
  local d = CONFIG.general.delays[ST.delay] or 0
  return { DelayFromX = 0, DelayToX = d }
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
            { { group = g.no, preset = "4." .. pColor(n, past), cols = delayCols() } }, fade)
        end
      end
    end
    recipeCue(s, CUE_DYN, "DÉGRADÉ", { { group = g.no, cols = delayCols() } }, fade)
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
-- SETUP : apparences, macros, layouts
-------------------------------------------------------------------------------
local function appearance(i, label, r, g, b)
  local a = N.apparences + i - 1
  wipe("Appearance " .. a)
  cmd("Store Appearance %d %s /NoConfirmation", a, q("CP " .. label))
  for k, v in pairs({ BackR = r, BackG = g, BackB = b, BackAlpha = 255 }) do
    cmd('Set Appearance %d Property "%s" %d', a, k, math.floor(v + 0.5))
  end
end

local function buildAppearances()
  for n, c in ipairs(CONFIG.couleurs) do appearance(n, c[1], c[2] * 2.55, c[3] * 2.55, c[4] * 2.55) end
  appearance(A_OFF, "OFF", 40, 40, 40)
  appearance(A_ON, "ON", 0, 140, 255)
  appearance(A_ACT, "ACTIF", 255, 170, 0)
  appearance(A_TITLE, "TITRE", 15, 15, 22)
end

local function paint(m, app) cmd("Assign Appearance %d At Macro %d", N.apparences + app - 1, m) end

local function macro(no, label, arg, app)
  wipe("Macro " .. no)
  cmd("Store Macro %d /NoConfirmation", no)
  cmd("Store Macro %d.1 /NoConfirmation", no)
  setp(fmt("Macro %d.1", no), "Command", fmt('Plugin %s %s', q(pluginName), q(arg)))
  cmd("Label Macro %d %s", no, q("CP " .. label))
  if app then cmd("Assign Appearance %d At Macro %d", N.apparences + app - 1, no) end
end

-- titres des layouts : macros vides, sans commande
local M_TITLE = 70
local function mTitle(i) return N.macros + M_TITLE + i - 1 end
local TITLES = { "GROUPES", "COULEUR EN COURS  (clic = on / off)", "DIMMERS  (clic = on / off)", "COULEURS", "MODE",
  "BUMPS  (flash)", "GROUPES", "COULEURS", "FX", "DIMMERS ET FX DIM  (clic = on / off)",
  "GOBO  (1er bouton = off)", "BEAM : IRIS, PRISME  (1er bouton = off)", "FOCUS / ZOOM  (1er bouton = off)" }

local function buildMacros()
  for gi, g in ipairs(GROUPS) do macro(N.macros + M_GROUP + gi - 1, g.label, "G " .. gi, ST.sel[gi] and A_ON or A_OFF) end
  for n, c in ipairs(CONFIG.couleurs) do macro(N.macros + M_COLOR + n - 1, c[1], "C " .. n, n) end
  for i, c in ipairs(CMDS) do macro(N.macros + M_CMD + i - 1, c[2], c[1], A_OFF) end
  for i, t in ipairs(TITLES) do
    local no = mTitle(i)
    wipe("Macro " .. no)
    cmd("Store Macro %d /NoConfirmation", no)
    cmd("Label Macro %d %s", no, q("CP " .. t))
    cmd("Assign Appearance %d At Macro %d", N.apparences + A_TITLE - 1, no)
  end
end

-------------------------------------------------------------------------------
-- layouts : vrais objets (séquences des groupes, bumps) + boutons du plugin,
-- en sections titrées. Le plan sert aussi au retour visuel (n° des éléments).
-------------------------------------------------------------------------------
local CELL, ROWH, TITLEH, GAP = 120, 80, 40, 8

-- textes qui changent (DELAY 1s, DÉGRADÉ : Rouge > ?...)
local function dynText(key)
  local C = CONFIG.couleurs
  local pend = ST.a and C[ST.a] and (" : " .. C[ST.a][1] .. " > ?") or ""
  if key == "DELAY" then return "DELAY " .. (CONFIG.general.delays[ST.delay] or 0) .. " s"
  elseif key == "WINGS" then return "WINGS " .. (CONFIG.fx.wings[ST.wings] or 0)
  elseif key == "BLOCKS" then return "BLOCKS " .. (CONFIG.fx.blocks[ST.blocks] or 0)
  elseif key == "MODE DEG" then return "DÉGRADÉ" .. (ST.mode == "DEG" and pend or "")
  elseif key == "MODE OE" then return "ODD-EVEN" .. (ST.mode == "OE" and pend or "")
  elseif key == "MODE FX" then return "FX COULEUR" .. (ST.mode == "FX" and pend or "")
  end
end

local function plan(which)
  local items, y = {}, 0
  local cols = math.max(NC, #GROUPS + 2, #CMDS)
  local width = cols * (CELL + GAP) - GAP
  local function title(i)
    items[#items + 1] = { kind = "Macro", no = mTitle(i), x = 0, y = y, w = math.min(width, 6 * (CELL + GAP) - GAP), h = TITLEH, text = TITLES[i], title = true }
    y = y + TITLEH + GAP
  end
  local function row(list)
    for c, it in ipairs(list) do it.x, it.y, it.w, it.h = (c - 1) * (CELL + GAP), y, CELL, ROWH; items[#items + 1] = it end
    y = y + ROWH + GAP * 3
  end
  local function cmdItem(k) local i = CMDIDX[k]; return { kind = "Macro", no = mCmd(k), text = dynText(k) or CMDS[i][2], key = k } end
  local toggles, seqs, dims, colors = {}, {}, {}, {}
  for gi, g in ipairs(GROUPS) do
    toggles[gi] = { kind = "Macro", no = N.macros + M_GROUP + gi - 1, text = g.label }
    seqs[gi] = { kind = "Sequence", no = sColor(gi), text = g.label, action = "Toggle" }
    dims[gi] = { kind = "Sequence", no = sDim(gi), text = g.label, action = "Toggle" }
  end
  toggles[#toggles + 1] = cmdItem("ALL"); toggles[#toggles + 1] = cmdItem("NONE")
  for n, c in ipairs(CONFIG.couleurs) do colors[n] = { kind = "Macro", no = N.macros + M_COLOR + n - 1, text = c[1] } end
  if which == "picker" then
    title(1); row(toggles)
    title(2); row(seqs)
    title(3); row(dims)
    title(4); row(colors)
    local modes = {}
    for _, k in ipairs({ "MODE UNI", "MODE DEG", "MODE OE", "PASTEL", "DELAY", "OFF", "DIM", "DIMOFF", "REGLAGES" }) do modes[#modes + 1] = cmdItem(k) end
    title(5); row(modes)
    if #CONFIG.bumps > 0 then
      local b = {}
      for i, e in ipairs(CONFIG.bumps) do b[i] = { kind = "Sequence", no = N.seq_bump + i - 1, text = e[1], action = "Flash" } end
      title(6); row(b)
    end
  else
    title(7); row(toggles)
    title(8); row(colors)
    local fx = { cmdItem("MODE FX") }
    for i = 1, #CONFIG.fx.formes do fx[#fx + 1] = cmdItem("FORM " .. i) end
    for _, k in ipairs({ "WINGS", "BLOCKS", "FXOFF" }) do fx[#fx + 1] = cmdItem(k) end
    title(9); row(fx)
    title(10); row(dims)
  end
  for i, it in ipairs(items) do it.e = i; it.py = y - it.y - it.h end -- Y du layout vers le haut
  return items
end

local function layoutNo(which) return which == "picker" and N.layout_picker or N.layout_fx end

local function buildLayout(which, label)
  local no = layoutNo(which)
  wipe("Layout " .. no)
  cmd("Store Layout %d %s /NoConfirmation", no, q(label))
  for _, it in ipairs(plan(which)) do
    cmd("Assign %s %d At Layout %d", it.kind, it.no, no)
    local ref = fmt("Layout %d.%d", no, it.e)
    local P = { PosX = it.x, PosY = it.py, Width = it.w, Height = it.h, CustomTextText = it.text,
      VisibilityObjectName = "Hidden", VisibilityID = "Hidden" }
    if it.title then
      P.CustomTextAlignmentH = "Left"; P.CustomTextSize = "20"; P.VisibilityBorder = "Hidden"; P.VisibilityBar = "Hidden"
    end
    if it.action then P.Action = it.action end
    for k, v in pairs(P) do setp(ref, k, v) end
  end
end

local function buildLayouts()
  buildLayout("picker", "CP PICKER")
  buildLayout("fx", "CP FX")
end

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

local function buildGobo()
  if not (goboOn(1) or goboOn(2) or goboOn(3)) then return end
  for f, fn in ipairs(FN) do
    if goboOn(f) then
      for r = 0, #GB.groups do
        local lb = r == 0 and "TOUS" or GB.groups[r].label
        local cur = ST.gb[f .. ":" .. r]
        for c = 0, #GB.presets[f] do
          local txt = c == 0 and (lb .. " OFF") or (lb .. " " .. GB.presets[f][c].name)
          macro(mGobo(f, r, c), txt, fmt("GB %d %d %d", f, r, c), cur == c and c > 0 and A_ON or A_OFF)
        end
      end
    end
  end
  -- layout : une section par fonction, une rangée par groupe, la rangée TOUS en bas
  local no = N.layout_gobo
  wipe("Layout " .. no)
  cmd("Store Layout %d %s /NoConfirmation", no, q("CP GOBO"))
  local items, y = {}, 0
  local cols = 1
  for f in ipairs(FN) do if goboOn(f) then cols = math.max(cols, #GB.presets[f] + 1) end end
  for f, fn in ipairs(FN) do
    if goboOn(f) then
      items[#items + 1] = { no = mTitle(10 + f), x = 0, y = y, w = math.min(cols, 6) * (CELL + GAP) - GAP, h = TITLEH, text = TITLES[10 + f], title = true }
      y = y + TITLEH + GAP
      local rows = {}
      for r = 1, #GB.groups do rows[#rows + 1] = r end
      rows[#rows + 1] = 0
      for _, r in ipairs(rows) do
        for c = 0, #GB.presets[f] do
          local lb = r == 0 and "TOUS" or GB.groups[r].label
          items[#items + 1] = { no = mGobo(f, r, c), x = c * (CELL + GAP), y = y, w = CELL, h = ROWH,
            text = c == 0 and (lb .. "  OFF") or GB.presets[f][c].name }
        end
        y = y + ROWH + GAP
      end
      y = y + GAP * 3
    end
  end
  for e, it in ipairs(items) do
    cmd("Assign Macro %d At Layout %d", it.no, no)
    local ref = fmt("Layout %d.%d", no, e)
    local P = { PosX = it.x, PosY = y - it.y - it.h, Width = it.w, Height = it.h, CustomTextText = it.text,
      VisibilityObjectName = "Hidden", VisibilityID = "Hidden" }
    if it.title then
      P.CustomTextAlignmentH = "Left"; P.CustomTextSize = "20"; P.VisibilityBorder = "Hidden"; P.VisibilityBar = "Hidden"
    end
    for k, v in pairs(P) do setp(ref, k, v) end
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
    local key = f .. ":" .. i
    local old = ST.gb[key]
    if old and old > 0 and old ~= c then paint(mGobo(f, i, old), A_OFF) end
    if c > 0 and old ~= c then paint(mGobo(f, i, c), A_ON) end
    ST.gb[key] = c > 0 and c or nil
  end
  if r > 0 and ST.gb[f .. ":0"] then paint(mGobo(f, 0, ST.gb[f .. ":0"]), A_OFF); ST.gb[f .. ":0"] = nil end
end

-------------------------------------------------------------------------------
-- retour visuel (apparences, textes des éléments)
-------------------------------------------------------------------------------
local function refreshButtons()
  for gi = 1, #GROUPS do paint(N.macros + M_GROUP + gi - 1, ST.sel[gi] and A_ON or A_OFF) end
  for _, k in ipairs({ "MODE UNI", "MODE DEG", "MODE OE", "MODE FX" }) do
    paint(mCmd(k), ST.mode == k:sub(6) and (ST.a and A_ACT or A_ON) or A_OFF)
  end
  paint(mCmd("PASTEL"), ST.pastel and A_ON or A_OFF)
  for _, which in ipairs({ "picker", "fx" }) do
    for _, it in ipairs(plan(which)) do
      if it.key and dynText(it.key) then setp(fmt("Layout %d.%d", layoutNo(which), it.e), "CustomTextText", it.text) end
    end
  end
end

-------------------------------------------------------------------------------
-- actions
-------------------------------------------------------------------------------
local function selected()
  local t = {}
  for gi in ipairs(GROUPS) do if ST.sel[gi] then t[#t + 1] = gi end end
  return t
end

local function cookSeq(s) cmd("Cook Sequence %d /Merge", s) end

local function pick(n)
  local sel = selected()
  if #sel == 0 then log("aucun groupe sélectionné"); return end
  if ST.mode == "UNI" then
    for _, gi in ipairs(sel) do
      local past = ST.pastel and not GROUPS[gi].roue
      cmd("Goto Sequence %d Cue %d", sColor(gi), cueColor(n, past))
      ST.last[gi] = cueColor(n, past)
    end
    return
  end
  if not ST.a then ST.a = n; return end
  local a, b = ST.a, n
  ST.a = nil
  for _, gi in ipairs(sel) do
    local g = GROUPS[gi]
    local past = ST.pastel and not g.roue
    local s = sColor(gi)
    if ST.mode == "FX" then
      local id = ensurePair("FX", g, a, b, past)
      if id then
        cmd("Assign Preset 4.%d At %s", id, lineRef(s, CUE_FX))
        setp(lineRef(s, CUE_FX), "XWings", CONFIG.fx.wings[ST.wings] or 0)
        setp(lineRef(s, CUE_FX), "XBlock", CONFIG.fx.blocks[ST.blocks] or 0)
        cookSeq(s)
        cmd("Goto Sequence %d Cue %d", s, CUE_FX)
      end
    elseif g.roue then
      cmd("Goto Sequence %d Cue %d", s, cueColor(a, false)) -- roue : pas de dégradé
      ST.last[gi] = cueColor(a, false)
    else
      local id = ensurePair("DEG", g, a, b, past)
      if id then
        cmd("Assign Preset 4.%d At %s", id, lineRef(s, CUE_DYN))
        setp(lineRef(s, CUE_DYN), "XGroup", ST.mode == "OE" and 2 or 0)
        cookSeq(s)
        cmd("Goto Sequence %d Cue %d", s, CUE_DYN)
        ST.last[gi] = CUE_DYN
      end
    end
  end
end

-- réécrit les colonnes delay de toutes les cues couleur
local function applyDelay()
  local cols = delayCols()
  for gi, g in ipairs(GROUPS) do
    local s = sColor(gi)
    for p = 0, 1 do
      if not (p == 1 and g.roue) then
        for n = 1, NC do for k, v in pairs(cols) do setp(lineRef(s, cueColor(n, p == 1)), k, v) end end
      end
    end
    for k, v in pairs(cols) do setp(lineRef(s, CUE_DYN), k, v) end
  end
end

local function applyFxCols()
  for _, gi in ipairs(selected()) do
    local w, b = CONFIG.fx.wings[ST.wings] or 0, CONFIG.fx.blocks[ST.blocks] or 0
    setp(lineRef(sColor(gi), CUE_FX), "XWings", w); setp(lineRef(sColor(gi), CUE_FX), "XBlock", b)
    for i = 1, #CONFIG.fx.formes do
      setp(lineRef(sDim(gi), CUE_FORM + i), "XWings", w); setp(lineRef(sDim(gi), CUE_FORM + i), "XBlock", b)
    end
  end
end

local ACT = {}
ACT["ALL"] = function() for gi in ipairs(GROUPS) do ST.sel[gi] = true end end
ACT["NONE"] = function() ST.sel = {} end
ACT["PASTEL"] = function() ST.pastel = not ST.pastel end
ACT["DELAY"] = function()
  ST.delay = ST.delay % #CONFIG.general.delays + 1
  applyDelay()
end
ACT["WINGS"] = function() ST.wings = ST.wings % #CONFIG.fx.wings + 1; applyFxCols() end
ACT["BLOCKS"] = function() ST.blocks = ST.blocks % #CONFIG.fx.blocks + 1; applyFxCols() end
ACT["OFF"] = function() for _, gi in ipairs(selected()) do cmd("Off Sequence %d", sColor(gi)) end end
ACT["DIM"] = function() for _, gi in ipairs(selected()) do cmd("Goto Sequence %d Cue %d", sDim(gi), CUE_DIM); ST.fxd[gi] = nil end end
ACT["DIMOFF"] = function() for _, gi in ipairs(selected()) do cmd("Off Sequence %d", sDim(gi)); ST.fxd[gi] = nil end end
-- FX OFF : la couleur revient à la dernière cue fixe, le dimmer au niveau (si un FX DIM tournait)
ACT["FXOFF"] = function()
  for _, gi in ipairs(selected()) do
    if ST.last[gi] then cmd("Goto Sequence %d Cue %d", sColor(gi), ST.last[gi]) end
    if ST.fxd[gi] then cmd("Goto Sequence %d Cue %d", sDim(gi), CUE_DIM); ST.fxd[gi] = nil end
  end
end
for i = 1, #CONFIG.fx.formes do
  ACT["FORM " .. i] = function()
    applyFxCols()
    for _, gi in ipairs(selected()) do
      cmd("Goto Sequence %d Cue %d", sDim(gi), CUE_FORM + i)
      ST.fxd[gi] = true
    end
  end
end
for _, m in ipairs({ "UNI", "DEG", "OE", "FX" }) do
  ACT["MODE " .. m] = function() ST.mode = m; ST.a = nil end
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
    fmt("Créer / refaire les objets ColorPick pour %d groupe(s) ?\n\nPresets 4.%d-%d et 1.%d-%d, séquences %d+, %d+, macros %d+, layouts %d et %d.\nSeuls les objets \"CP ...\" sont remplacés.",
      #GROUPS, pColor(1, false), pColor(NC, true), N.presets_dimmer, N.presets_dimmer + #CONFIG.fx.formes,
      N.seq_couleur, N.seq_dimmer, N.macros, N.layout_picker, N.layout_fx)) then return false end
  if not previewOn() then return false end
  local steps = {
    { "presets couleur", buildColorPresets }, { "presets dimmer", buildDimmerPresets },
    { "séquences", buildSequences }, { "bumps", buildBumps }, { "séquences gobo / beam / focus", buildGoboSequences },
  }
  for _, s in ipairs(steps) do log(s[1] .. "…"); s[2]() end
  previewOff()
  -- les paires (dégradé, FX) sont refaites à la demande avec les nouvelles couleurs
  for base = 0, 1 do
    for i = 0, 2 * NC * NC - 1 do
      local id = (base == 0 and N.presets_degrade or N.presets_fx) + i
      local o = obj("Preset 4." .. id)
      if o and ours(o) then cmd("Delete Preset 4.%d /NoConfirmation", id) end
    end
  end
  log("apparences, macros, layouts…")
  buildAppearances(); buildMacros(); buildLayouts(); buildGobo()
  cookAll()
  refreshButtons()
  local msg = fmt("SETUP terminé : %d groupe(s), %d commandes.", #GROUPS, LOG.n)
  if LOG.err > 0 then
    msg = msg .. fmt("\n\n%d commande(s) refusée(s), par exemple :\n%s\n\n(attributs absents de certains projecteurs : sans conséquence)",
      LOG.err, table.concat(LOG.last, "\n"))
  end
  msg = msg .. fmt("\n\nLayouts %d \"CP PICKER\" et %d \"CP FX\".", N.layout_picker, N.layout_fx)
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
  for _, k in ipairs({ "fade", "pastel_blanc", "pastel_rgb" }) do t.general[k] = CONFIG.general[k] end
  SetVar(GlobalVars(), "ColorPickCfg", ser(t))
end

-------------------------------------------------------------------------------
-- fenêtre RÉGLAGES
-------------------------------------------------------------------------------
local NUMKEYS = {
  { "presets_couleur", "presets couleur (pool 4, 28)" }, { "presets_degrade", "presets dégradé (pool 4, 392)" },
  { "presets_fx", "presets FX couleur (pool 4, 392)" }, { "presets_dimmer", "presets dimmer (pool 1)" },
  { "seq_couleur", "séquences couleur" }, { "seq_dimmer", "séquences dimmer" }, { "seq_bump", "séquences bump" },
  { "groupes_bump", "groupes des bumps" }, { "macros", "macros (80)" }, { "apparences", "apparences (18)" },
  { "layout_picker", "layout PICKER" }, { "layout_fx", "layout FX" },
  { "seq_gobo", "séquences gobo / beam / focus (60)" }, { "macros_gobo", "macros du layout GOBO (1140)" },
  { "layout_gobo", "layout GOBO" },
}
local GENKEYS = {
  { "general", "fade", "fondu des couleurs (s)" }, { "general", "pastel_blanc", "pastel : % de blanc" },
  { "general", "pastel_rgb", "pastel sans blanc : mélange (0-1)" }, { "dimmers", "niveau", "niveau DIM (%)" },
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

  title("BUMPS  (nom, groupe ou projecteurs \"201,202\", couleur 1-14)")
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
  for _, k in ipairs(NUMKEYS) do CONFIG.numeros[k[1]] = math.floor(num("n_" .. k[1], 1, 99999, CONFIG.numeros[k[1]])) end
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
    saveState()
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
  else
    local k, v = up:match("^(%a+)%s+(%d+)$")
    if k == "G" and GROUPS[tonumber(v)] then
      local gi = tonumber(v)
      ST.sel[gi] = not ST.sel[gi] or nil
    elseif k == "C" and CONFIG.couleurs[tonumber(v)] then
      pick(tonumber(v))
    elseif ACT[up] then
      ACT[up]()
    else
      warn("action inconnue : " .. arg)
      return
    end
    refreshButtons()
  end
  saveState()
  if LOG.err > 0 then
    warn(fmt("%d commande(s) refusée(s) :", LOG.err))
    for _, l in ipairs(LOG.last) do warn("  " .. l) end
  end
end

return Main
