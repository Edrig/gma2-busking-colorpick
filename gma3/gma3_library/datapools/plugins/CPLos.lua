-- CP LOS pour grandMA3 (Lua 5.4) : 4 mémoires pour LOS 1 et 4 pour LOS 2 (layout LOS du StartShow).
--   Plugin "CP LOS" "STORE"   arme / désarme l'enregistrement
--   Plugin "CP LOS" "1 3"     LOS 1, mémoire 3 : rappelle ; enregistre si elle est vide ou si STORE est armé
--   Plugin "CP LOS" "PASTEL 1"      interrupteur pastel de LOS 1
--   Plugin "CP LOS" "COLOR 1 Red"   (dernière ligne des macros "LOS1 Color Red") passe en pastel si allumé
-- Une mémoire = les boutons allumés du LOS (groupes, dimmer, prisme, gobo, iris, shutter, zoom,
-- position, couleur, interrupteur pastel, fade, off time, xwing, xdelay). Le rappel rejoue les macros de ces
-- boutons : les recipes et les retours suivent comme si on avait cliqué.
local CPLOS_VERSION = "0.2.1"

local fmt = string.format
-- réglages d'un LOS : début du nom des macros ; un seul bouton allumé par famille
local FAMILLES = { "Dimmer", "Prism", "Gobo", "Iris", "Shutter", "Zoom", "Pos", "Color", "Fade", "Off Time", "XWing", "XDelay" }
local SAVES = { "CP LOS Save vide", "CP LOS Save", "CP LOS Save Active" }

local errors = 0
local function log(m) Printf("[CP LOS] " .. m) end
local function warn(m) ErrPrintf("[CP LOS] " .. m) end
local function cmd(c)
  local ok, r = pcall(Cmd, c)
  if not ok or (r ~= nil and r ~= true and not tostring(r):upper():find("^%s*OK")) then
    errors = errors + 1
    warn("refusé : " .. c:sub(1, 120) .. " -> " .. tostring(r))
    return false
  end
  return true
end
local function var(k, v)
  if v == nil then return GetVar(GlobalVars(), k) end
  SetVar(GlobalVars(), k, v)
end

-- macros "LOS1 ..." : nom -> objet, dans l'ordre du pool
local function macros(los)
  local t = {}
  for _, m in ipairs(DataPool().Macros:Children()) do
    local n = m.name or ""
    if n:find("^LOS" .. los .. " ") then t[#t + 1] = { name = n, obj = m } end
  end
  return t
end
local function active(m)
  local ok, a = pcall(function() return m.Appearance end)
  if not ok or a == nil then return false end
  local n = type(a) == "string" and a or a.name
  return tostring(n):find(" Active$") ~= nil
end
local function family(los, n)
  for _, f in ipairs(FAMILLES) do if n:find("^LOS" .. los .. " " .. f .. " ") then return f end end
end
-- valeur affichée sous un bouton INPUT du layout LOS : « (0.6) »
local function inputValue(n)
  local ok, l = pcall(ObjectList, fmt('Layout "LOS"."%s"', n))
  local e = ok and type(l) == "table" and l[1]
  return e and tostring(e.CustomTextText or ""):match("%(([%d%.]+)%)")
end

-- pastel : même recipe couleur du LOS, preset "CP <couleur> pastel" au lieu de "<couleur>"
local function pastel(los) return var("CPLosPastel" .. los) == "1" end
local function putColor(los, c, on)
  if c == "Off" then return end
  cmd(fmt('Assign Preset 4."%s" At Preset 21."LOS%d"."Color"*', on and "CP " .. c .. " pastel" or c, los))
end
local function setPastel(los, on)
  var("CPLosPastel" .. los, on and "1" or "0")
  cmd(fmt('Assign Appearance "%s" At Macro "CP LOS%d Pastel"', on and "CP LOS Pastel Active" or "CP LOS Pastel", los))
  for _, m in ipairs(macros(los)) do
    local c = m.name:match("^LOS%d Color (.+)$")
    if c and active(m.obj) then putColor(los, c, on) end
  end
end

local function paint(los, slot)
  local on = tonumber(var("CPLosOn" .. los) or 0) or 0
  for i = 1, 4 do
    local s = var(fmt("CPLos%d_%d", los, i))
    local a = (not s or s == "") and SAVES[1] or (i == (slot or on)) and SAVES[3] or SAVES[2]
    cmd(fmt('Assign Appearance "%s" At Macro "CP LOS%d Save %d"', a, los, i))
  end
end
local function paintStore(on)
  cmd(fmt('Assign Appearance "%s" At Macro "CP LOS Store"', on and "CP LOS Store Active" or "CP LOS Store"))
end

local function store(los, slot)
  local t, seen = {}, {}
  for _, m in ipairs(macros(los)) do
    if active(m.obj) then
      local n = m.name
      if n:find("^LOS%d Group %d+$") then t[#t + 1] = n
      else
        local f = family(los, n)
        if f and not seen[f] then
          seen[f] = true
          local v = n:find("INPUT$") and inputValue(n)
          t[#t + 1] = n .. (v and "@" .. v or "")
        end
      end
    end
  end
  if #t > 0 and pastel(los) then t[#t + 1] = "PASTEL" end
  if #t == 0 then warn("aucun bouton allumé : rien enregistré"); return end
  var(fmt("CPLos%d_%d", los, slot), table.concat(t, "|"))
  var("CPLosOn" .. los, tostring(slot))
  log(fmt("LOS %d enregistré en %d : %d boutons", los, slot, #t))
end

-- rejoue une macro ligne par ligne ; INPUT : la valeur gardée remplace la question
local function replay(m, value)
  for _, l in ipairs(m:Children()) do
    local c = tostring(l.Command or "")
    if value then
      if c:find("^%s*SetGlobalVariable") or c:find("^%s*DeleteGlobalVariable") then c = ""
      elseif c:find('"CustomTextText"', 1, true) then c = c:match('^(.-"CustomTextText")') .. fmt(' "(%s)"', value)
      else c = c:gsub("%$MAstart_[%w_]+", value) end
    end
    if c ~= "" and not c:find('^%s*Plugin "CP LOS"') then cmd(c) end
  end
end
-- groupe : sa macro attend un 2e Go+ pour s'éteindre (sauf après un chargement du show)
local function toggle(m, want)
  for _ = 1, 2 do
    cmd("Go+ Macro " .. m.no)
    for _ = 1, 10 do
      coroutine.yield(0.05)
      if active(m) == want then return true end
    end
  end
  return false
end

local function recall(los, slot)
  local s = var(fmt("CPLos%d_%d", los, slot))
  if not s or s == "" then log(fmt("LOS %d : mémoire %d vide (STORE puis %d pour enregistrer)", los, slot, slot)); return end
  local want = {}
  for e in s:gmatch("[^|]+") do
    local n, v = e:match("^(.-)@(.+)$")
    want[n or e] = v or true
  end
  local list = macros(los)
  -- réglages d'abord, groupes ensuite
  for _, m in ipairs(list) do
    local w = want[m.name]
    if w and not m.name:find("^LOS%d Group ") then
      local input = m.name:find("INPUT$") ~= nil
      if input and w == true then warn(m.name .. " : valeur inconnue, laissée telle quelle")
      elseif input then if not active(m.obj) or inputValue(m.name) ~= w then replay(m.obj, w) end
      elseif not active(m.obj) then replay(m.obj) end
    end
  end
  setPastel(los, want.PASTEL ~= nil)
  for _, m in ipairs(list) do
    if m.name:find("^LOS%d Group %d+$") then
      local w = want[m.name] ~= nil
      if active(m.obj) ~= w and not toggle(m.obj, w) then errors = errors + 1; warn(m.name .. " ne répond pas") end
    end
  end
  var("CPLosOn" .. los, tostring(slot))
  log(fmt("LOS %d : mémoire %d rappelée%s", los, slot, errors > 0 and fmt(", %d erreur(s)", errors) or ""))
end

return function(_, arg)
  errors = 0
  arg = tostring(arg or "")
  local cl, cn = arg:match("^COLOR ([12]) (.+)$")
  if cl then
    if pastel(cl) then putColor(tonumber(cl), cn, true) end
    return
  end
  arg = arg:upper()
  local armed = var("CPLosStore") == "1"
  local los, slot = arg:match("^%s*([12])%s+([1-4])%s*$")
  if arg == "STORE" then
    var("CPLosStore", armed and "0" or "1")
    paintStore(not armed)
  elseif arg:find("^PASTEL [12]$") then
    local l = tonumber(arg:sub(-1))
    setPastel(l, not pastel(l))
  elseif los then
    los, slot = tonumber(los), tonumber(slot)
    -- mémoire vide : un simple clic enregistre (avant, il ne faisait rien)
    if armed or (var(fmt("CPLos%d_%d", los, slot)) or "") == "" then
      store(los, slot)
      var("CPLosStore", "0")
      paintStore(false)
    else recall(los, slot) end
    paint(los)
  else
    log("version " .. CPLOS_VERSION .. ' : "STORE", "PASTEL 1", ou "<LOS> <mémoire>" (ex. "1 3")')
  end
end
