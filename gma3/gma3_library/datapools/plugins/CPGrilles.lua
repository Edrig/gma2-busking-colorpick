-- CP Grilles pour grandMA3 (Lua 5.4) : refait les grilles de sélection des groupes sol
-- et la place de ces projecteurs dans leurs layouts,
-- à partir des positions 3D du patch (par exemple après l'import d'un MVR).
--   Plugin "CP Grilles"                   aperçu avant / après, n'écrit rien
--   Plugin "CP Grilles" "PREVIEW"         le même aperçu, dans le System Monitor seulement
--   Plugin "CP Grilles" "APPLY"           écrit les groupes, après confirmation
--   Plugin "CP Grilles" "APPLY LB QUAD"   seulement ces familles
--   Plugin "CP Grilles" "RESTORE"         remet les grilles d'avant le dernier APPLY
local GRILLES_VERSION = "0.2.0"

-------------------------------------------------------------------------------
-- réglages
-------------------------------------------------------------------------------
local CONFIG = {
  pas = 0.5,          -- taille d'une case, en mètres
  colonne = 0.3,      -- écart en X (m) sous lequel deux projecteurs sont l'un derrière l'autre
  inverser_x = false, -- true si le plan a jardin du côté des X positifs
  -- Groupes : { numéro, nom attendu }. Un groupe dont le nom ne correspond pas n'est pas touché.
  -- plan : layout de la famille, cherché par son nom (le numéro peut changer). Seuls les éléments déjà présents bougent.
  --   projecteurs : par_m = unités par mètre, x = place du milieu de scène,
  --                 y = place du nez de scène du patch (Y = 0), ou fixe = une hauteur constante
  --   lampes      : une case = l par h, x = milieu du dessin, haut = première rangée
  -- Dérivés : linear, even, odd, tiers (1/3, 2/3, 3/3).
  familles = {
    { cle = "PAINTE", nom = "Painte Sol", groupes = { { 2, "Painte Sol" } }, plan = { "Painte", par_m = 290 / 3, x = -43, fixe = 200 },
      derives = { linear = { 20, "StartShow Group 2 Linear" }, even = { 38, "StartShow Group 2 Even" }, odd = { 56, "StartShow Group 2 Odd" },
        t1 = { 74, "StartShow Group 2 1/3" }, t2 = { 92, "StartShow Group 2 2/3" }, t3 = { 110, "StartShow Group 2 3/3" } } },
    { cle = "LB", nom = "LB Sol", groupes = { { 5, "LB Sol" } }, plan = { "LedBeam", par_m = 150, x = -635, y = 105 },
      derives = { linear = { 23, "StartShow Group 5 Linear" }, even = { 41, "StartShow Group 5 Even" }, odd = { 59, "StartShow Group 5 Odd" },
        t1 = { 77, "StartShow Group 5 1/3" }, t2 = { 95, "StartShow Group 5 2/3" }, t3 = { 113, "StartShow Group 5 3/3" } } },
    { cle = "QUAD", nom = "Quad Sol", groupes = { { 7, "Quad Sol" } },
      derives = { linear = { 25, "StartShow Group 7 Linear" }, even = { 43, "StartShow Group 7 Even" }, odd = { 61, "StartShow Group 7 Odd" },
        t1 = { 79, "StartShow Group 7 1/3" }, t2 = { 97, "StartShow Group 7 2/3" }, t3 = { 115, "StartShow Group 7 3/3" } } },
    -- Appareils à lampes ou leds : l'appareil est placé, puis ses lampes d'après sa rotation.
    --   pas_led  écart entre deux lampes en m (nil = calculé d'après le modèle)
    --   ecarts   true = trous réels entre les appareils ; false = appareils collés
    --   retournes = numéros des appareils posés à l'envers sans que le patch le dise
    { cle = "SVOBODA", nom = "Svoboda", leds = true, ecarts = true, retournes = {},
      plan = { "Svoboda", l = 50, h = 25, x = 30, haut = 465 },
      groupes = { { 11, "Svoboda" }, { 29, "Pxl WW" }, { 47, "Pxl CW" }, { 30, "Svoboda Glow" } },
      couches = { "WW", "CW" }, centre = "Glow",
      lineaires = { { 131, "StartShow Group 9 Linear", 29 }, { 132, "StartShow Group 10 Linear", 47 } } },
    { cle = "SUNSTRIP", nom = "Sunstrip", leds = true, ecarts = true, retournes = {}, groupes = { { 9, "Sunstrip" } },
      plan = { "Sunstrip", l = 50, h = 50, x = -322, haut = 39 } },
  },
}

local fmt = string.format
local EPS = 1e-6
local function round(v) return math.floor(v + 0.5 + EPS) end

local function log(m) Printf("[CP Grilles] " .. m) end
local function warn(m) ErrPrintf("[CP Grilles] " .. m) end

-------------------------------------------------------------------------------
-- calcul (sans accès à la console)
-------------------------------------------------------------------------------
-- rotation d'un vecteur : q = qZ.qY.qX, angles en degrés
local function rotate(v, r)
  local x, y, z = v.x, v.y, v.z
  local a, b, c = math.rad(r.x), math.rad(r.y), math.rad(r.z)
  y, z = y * math.cos(a) - z * math.sin(a), y * math.sin(a) + z * math.cos(a)
  x, z = x * math.cos(b) + z * math.sin(b), -x * math.sin(b) + z * math.cos(b)
  x, y = x * math.cos(c) - y * math.sin(c), x * math.sin(c) + y * math.cos(c)
  return { x = x, y = y, z = z }
end

-- projecteurs simples : it = { id, x, y } en mètres ; ajoute gx, gy et l'ordre
local function layoutFlat(items, pas)
  local x0, y0 = math.huge, -math.huge
  for _, it in ipairs(items) do x0, y0 = math.min(x0, it.x), math.max(y0, it.y) end
  for _, it in ipairs(items) do it.gx, it.gy = round((it.x - x0) / pas), round((y0 - it.y) / pas) end
  -- deux projecteurs dans la même case, l'un derrière l'autre : le plus en avant descend
  local list = {}
  for i, it in ipairs(items) do list[i] = it end
  table.sort(list, function(a, b)
    if a.gx ~= b.gx then return a.gx < b.gx end
    if math.abs(a.y - b.y) > EPS then return a.y > b.y end
    if math.abs(a.x - b.x) > EPS then return a.x < b.x end
    return a.rang < b.rang
  end)
  for i = 2, #list do
    local a, b = list[i - 1], list[i]
    if a.gx == b.gx and b.gy <= a.gy and math.abs(a.y - b.y) > math.abs(a.x - b.x) then b.gy = a.gy + 1 end
  end
  -- encore la même case : le plus à cour avance d'une colonne, l'ordre est gardé
  table.sort(list, function(a, b)
    if a.gy ~= b.gy then return a.gy < b.gy end
    if math.abs(a.x - b.x) > EPS then return a.x < b.x end
    return a.rang < b.rang
  end)
  for i = 2, #list do
    local a, b = list[i - 1], list[i]
    if a.gy == b.gy and b.gx <= a.gx then b.gx = a.gx + 1 end
  end
end

-- ordre jardin -> cour, puis du fond vers le public dans chaque colonne ; n = rang dans la colonne
local function orderFlat(items, colonne)
  local list = {}
  for i, it in ipairs(items) do list[i] = it end
  table.sort(list, function(a, b)
    if math.abs(a.x - b.x) > EPS then return a.x < b.x end
    return a.rang < b.rang
  end)
  local cols, stacked = {}, false
  for _, it in ipairs(list) do
    local c = cols[#cols]
    if c and it.x - c.x <= colonne then
      local behind = true
      for _, o in ipairs(c) do if math.abs(o.y - it.y) <= math.abs(o.x - it.x) + EPS then behind = false end end
      if behind then c[#c + 1] = it; stacked = true else cols[#cols + 1] = { it, x = it.x } end
    else
      cols[#cols + 1] = { it, x = it.x }
    end
  end
  local out = {}
  for _, c in ipairs(cols) do
    table.sort(c, function(a, b) return a.y > b.y end)
    for k, it in ipairs(c) do
      out[#out + 1] = it
      it.n = stacked and k - 1 or #out - 1
    end
  end
  return out
end

-- pas moyen entre deux lampes voisines, d'après leurs positions dans l'appareil
local function ledPitch(leds)
  local function pitch(k)
    local v = {}
    for i, l in ipairs(leds) do v[i] = l.loc[k] end
    table.sort(v)
    local n = 1
    for i = 2, #v do if v[i] - v[i - 1] > 0.005 then n = n + 1 end end
    if n > 1 then return (v[#v] - v[1]) / (n - 1), v[#v] - v[1] end
    return nil, 0
  end
  local px, lx = pitch("x")
  local py, ly = pitch("y")
  if px and lx >= ly then return px end
  return py or px
end

-- appareils à lampes : units = { { fid, x, y, rot, rang, leds = { { id, nom, loc } } } }
local function layoutLeds(units, F, pasM)
  local p = F.pas_led
  local flip = {}
  for _, f in ipairs(F.retournes or {}) do flip[f] = true end
  local couche, k = {}, math.max(1, #(F.couches or {}))
  for i, c in ipairs(F.couches or {}) do couche[c] = i - 1 end
  local function isCentre(l) return F.centre and l.nom:find(F.centre, 1, true) ~= nil end
  for _, u in ipairs(units) do
    local corps = {}
    for _, l in ipairs(u.leds) do if not isCentre(l) then corps[#corps + 1] = l end end
    if #corps == 0 then corps = u.leds end
    u.corps = corps
    p = p or ledPitch(corps)
  end
  p = p or 0.1
  local x0, y0 = math.huge, -math.huge
  for _, u in ipairs(units) do
    for _, l in ipairs(u.leds) do
      l.o = rotate(l.loc, u.rot)
      if CONFIG.inverser_x then l.o.x = -l.o.x end
      if flip[u.fid] then l.o = { x = -l.o.x, y = -l.o.y, z = -l.o.z } end
    end
    -- axe des rangées dans le plan profondeur / hauteur : fond ou haut d'abord
    local uy, uz, best = 1, 0, 0
    for i = 1, #u.corps do
      for j = i + 1, #u.corps do
        local a, b = u.corps[i].o, u.corps[j].o
        local dy, dz = a.y - b.y, a.z - b.z
        local d = math.sqrt(dy * dy + dz * dz)
        if d > best + EPS then best, uy, uz = d, dy / d, dz / d end
      end
    end
    if uy + uz < -EPS or (math.abs(uy + uz) <= EPS and uz < 0) then uy, uz = -uy, -uz end
    local xmin, xmax = math.huge, -math.huge
    for _, l in ipairs(u.corps) do
      l.s = -(l.o.y * uy + l.o.z * uz)
      xmin, xmax = math.min(xmin, l.o.x), math.max(xmax, l.o.x)
    end
    -- rangées : les positions distinctes, dans l'ordre
    table.sort(u.corps, function(a, b) return a.s < b.s end)
    local r, prev = 0, nil
    u.gw = round((xmax - xmin) / p) + 1
    for _, l in ipairs(u.corps) do
      if prev and l.s - prev > p / 3 then r = r + 1; prev = l.s end
      prev = prev or l.s
      l.r = r
      l.cx = round((l.o.x - xmin) / p)
      local c = 0
      for nm, i in pairs(couche) do if l.nom:sub(-#nm) == nm then c = i end end
      l.ry = r * k + c
    end
    u.gh = (r + 1) * k
    u.x1, u.xmin = u.x + xmin, xmin
    x0, y0 = math.min(x0, u.x1), math.max(y0, u.y)
  end
  -- l'appareil d'abord, ses lampes ensuite : deux appareils qui se chevauchent sur le plan ne se mélangent pas
  table.sort(units, function(a, b)
    if math.abs(a.x - b.x) > EPS then return a.x < b.x end
    if math.abs(a.y - b.y) > EPS then return a.y > b.y end
    return a.rang < b.rang
  end)
  for i, u in ipairs(units) do
    local depth = y0 - u.y
    u.gy0 = round(depth / pasM) == 0 and 0 or round(depth / p) * k
    u.gx0 = F.ecarts and round((u.x1 - x0) / p) or 0
    for j = 1, i - 1 do
      local o = units[j]
      if u.gy0 < o.gy0 + o.gh and o.gy0 < u.gy0 + u.gh then u.gx0 = math.max(u.gx0, o.gx0 + o.gw) end
    end
    local pris = {}
    table.sort(u.corps, function(a, b)
      if a.ry ~= b.ry then return a.ry < b.ry end
      if math.abs(a.o.x - b.o.x) > EPS then return a.o.x < b.o.x end
      return a.rang < b.rang
    end)
    for _, l in ipairs(u.corps) do
      while pris[l.ry .. "/" .. l.cx] do l.cx = l.cx + 1 end
      pris[l.ry .. "/" .. l.cx] = true
      l.gx, l.gy = u.gx0 + l.cx, u.gy0 + l.ry
      u.gw = math.max(u.gw, l.cx + 1)
    end
    for _, l in ipairs(u.leds) do
      if not l.gx then l.gx, l.gy = u.gx0 + round((l.o.x - u.xmin) / p), u.gy0 end
    end
  end
  return p
end

-------------------------------------------------------------------------------
-- lecture de la console
-------------------------------------------------------------------------------
local function obj(ref)
  local ok, l = pcall(ObjectList, ref)
  if ok and type(l) == "table" and l[1] then return l[1] end
end
local function prop(o, k)
  local ok, v = pcall(function() return o:Get(k) end)
  if ok then return v end
end
local function call(o, m)
  local ok, v = pcall(function() return o[m](o) end)
  if ok then return v end
end
local function direct(o, k)
  for _, f in ipairs({ function() return o[k .. "Direct"] end, function() return o:Get(k) end, function() return o[k] end }) do
    local ok, v = pcall(f)
    if ok and v ~= nil and type(v) ~= "string" and type(v) ~= "number" and type(v) ~= "boolean" then return v end
  end
end
-- valeur telle que la console l'affiche (« 1001.1 », alors que la valeur brute donne 1001)
local function shown(o, k)
  local ok, v = pcall(function() return o:Get(k, Enums.Roles.Display) end)
  return tostring(ok and v or "")
end
local function name(o)
  local ok, n = pcall(function() return o.name end)
  return tostring(ok and n or prop(o, "Name") or "")
end
local function num(o, k) return tonumber(prop(o, k)) end
local function yes(v) v = tostring(v or ""):lower(); return v == "yes" or v == "1" or v == "true" end
local function plain(n) return (n:gsub("^%[", ""):gsub("%]$", "")) end

-- identité d'un membre : numéro du projecteur, chemin complet, noms des sous-projecteurs
local function identity(sf)
  local parts, noms, h = {}, {}, sf
  for _ = 1, 8 do
    if not h then return nil end
    local class = call(h, "GetClass")
    if class ~= "Fixture" and class ~= "SubFixture" then return nil end
    local fid = tonumber(prop(h, "FID"))
    if class == "Fixture" and fid then
      fid = math.tointeger(fid) or fid
      table.insert(parts, 1, tostring(fid))
      return { fid = fid, fixture = h, id = table.concat(parts, "."), noms = noms }
    end
    local no = tonumber(prop(h, "No"))
    if not no then return nil end
    table.insert(parts, 1, tostring(math.tointeger(no) or no))
    table.insert(noms, 1, plain(name(h)))
    h = call(h, "Parent")
  end
end

-- groupe : { no, nom, members = { { id, fid, fixture, noms, x, y, z } }, preserve, lock }
local function readGroup(no, attendu)
  local g = obj("Group " .. no)
  if not g then return nil, fmt("groupe %d absent", no) end
  if name(g) ~= attendu then return nil, fmt("groupe %d : nom « %s » au lieu de « %s »", no, name(g), attendu) end
  local data = prop(g, "SelectionData")
  if type(data) ~= "table" then return nil, fmt("groupe %d : contenu illisible", no) end
  local R = { no = no, nom = attendu, members = {}, by = {}, preserve = yes(prop(g, "PreserveGridPositions")), lock = yes(prop(g, "Lock")) }
  for i, e in ipairs(data) do
    local ok, sf = pcall(GetSubfixture, e.sf_index)
    local m = ok and sf and identity(sf) or nil
    if not m or type(e.grid) ~= "table" then return nil, fmt("groupe %d : membre %d illisible", no, i) end
    m.x, m.y, m.z = e.grid.x or 0, e.grid.y or 0, e.grid.z or 0
    R.members[#R.members + 1] = m
    R.by[m.id] = m
  end
  return R
end

local function pose(f)
  local x, y, z = num(f, "PosX"), num(f, "PosY"), num(f, "PosZ")
  if not (x and y and z) then return nil end
  local r = { x = num(f, "RotX") or 0, y = num(f, "RotY") or 0, z = num(f, "RotZ") or 0 }
  return { x = CONFIG.inverser_x and -x or x, y = y, z = z, rot = r, pose = x ~= 0 or y ~= 0 or z ~= 0 }
end

-- position des lampes dans l'appareil : { ["Led 1"] = { x, y, z } } ; false = nom en double
local GEO = {}
local function geometry(f)
  local mode = direct(f, "Mode")
  local root = mode and direct(mode, "Geometry")
  if not root then return nil end
  if GEO[root] then return GEO[root] end
  local out = {}
  local function walk(o, toRoot, depth)
    if depth > 8 then return end
    for _, c in ipairs(call(o, "Children") or {}) do
      local pos = { x = num(c, "PosX") or 0, y = num(c, "PosY") or 0, z = num(c, "PosZ") or 0 }
      local rot = { x = num(c, "RotX") or 0, y = num(c, "RotY") or 0, z = num(c, "RotZ") or 0 }
      local function up(v)
        v = rotate(v, rot)
        return toRoot({ x = v.x + pos.x, y = v.y + pos.y, z = v.z + pos.z })
      end
      local n = plain(name(c))
      if out[n] == nil then out[n] = toRoot(pos) else out[n] = false end
      walk(c, up, depth + 1)
    end
  end
  walk(root, function(v) return v end, 1)
  GEO[root] = out
  return out
end

-------------------------------------------------------------------------------
-- plan : ce que chaque groupe deviendrait
-------------------------------------------------------------------------------
local function cellText(list)
  local t = {}
  for i, m in ipairs(list) do
    if i > 80 then t[#t + 1] = "..."; break end
    t[#t + 1] = fmt("%s=%d/%d", m.id, m.x, m.y)
  end
  return table.concat(t, " ")
end

-- layout : { no, nom, els = { { i, id, x, y } } }
local function readLayout(no, attendu)
  local L = obj("Layout " .. no)
  if not L then return nil, fmt("layout %d absent", no) end
  if name(L) ~= attendu then return nil, fmt("layout %d : nom « %s » au lieu de « %s »", no, name(L), attendu) end
  local R = { no = no, nom = attendu, els = {}, lock = yes(prop(L, "Lock")) }
  local function signed(v) v = round(v or 0); return v > 32767 and v - 65536 or v end
  for i, e in ipairs(call(L, "Children") or {}) do
    local o = direct(e, "Object")
    local m = o and identity(o)
    -- lien illisible (layout importé) : l'ID affiché suffit pour un projecteur ou une lampe directe
    local id = m and m.id or shown(e, "ID"):match("^%d+%.?%d*$")
    if id then R.els[#R.els + 1] = { i = i, id = id, x = signed(num(e, "PosX")), y = signed(num(e, "PosY")) } end
  end
  return R
end

local function layoutNo(nom)
  local pool = DataPool().Layouts
  for _, L in ipairs(call(pool, "Children") or {}) do
    -- « Sunstrip: » et « Sunstrip » sont le même layout
    if name(L):gsub("[%s:]+$", "") == nom then return math.tointeger(num(L, "No")), name(L) end
  end
end

-- place = { [id] = { x, y } } ; ne retient que les éléments à déplacer
local function planLayout(P, place)
  local L = P.F.plan
  if not L then return end
  local no, nom = layoutNo(L[1])
  if not no then P.notes[#P.notes + 1] = fmt("pas de layout « %s »", L[1]); return end
  local R, err = readLayout(no, nom)
  if not R then P.notes[#P.notes + 1] = err .. " : pas touché"; return end
  if R.lock then P.notes[#P.notes + 1] = fmt("layout %d %s verrouillé : pas touché", R.no, R.nom); return end
  local moves, vus, total, manque = {}, {}, 0, 0
  for _, e in ipairs(R.els) do
    local c = place[e.id]
    if c then
      total, vus[e.id] = total + 1, true
      if e.x ~= c.x or e.y ~= c.y then moves[#moves + 1] = { i = e.i, id = e.id, x = c.x, y = c.y, ox = e.x, oy = e.y } end
    end
  end
  for id in pairs(place) do if not vus[id] then manque = manque + 1 end end
  if manque > 0 then P.notes[#P.notes + 1] = fmt("layout %d %s : %d absent(s) du layout, à ajouter à la main", R.no, R.nom, manque) end
  P.layout = { no = R.no, nom = R.nom, moves = moves, total = total }
end

-- garde le groupe tel quel s'il est identique ; sinon ajoute l'écriture au plan
local function addWrite(P, g, list)
  local same = #list == #g.members
  local gap, xs = false, {}
  for _, m in ipairs(list) do
    local o = g.by[m.id]
    if not o or o.x ~= m.x or o.y ~= m.y or o.z ~= 0 then same = false end
    xs[m.x] = true
  end
  for _, m in ipairs(list) do if (m.x > 0 and not xs[m.x - 1]) or m.y ~= 0 then gap = true end end
  -- sans PreserveGridPositions, la console retire les trous au rappel
  if gap and not g.preserve then same = false end
  if same then P.same[#P.same + 1] = g.no; return end
  if g.lock then P.notes[#P.notes + 1] = fmt("groupe %d %s verrouillé : pas touché", g.no, g.nom); return end
  P.writes[#P.writes + 1] = { g = g, list = list, preserve = gap or g.preserve }
end

-- groupes even / odd / tiers / linear : seulement s'ils ne contiennent que des membres de la famille
local function derived(P, def, membres, list, sorted)
  if not def then return end
  local g, err = readGroup(def[1], def[2])
  if not g then P.notes[#P.notes + 1] = err .. " : pas touché"; return end
  for _, m in ipairs(g.members) do
    if not membres[m.id] then
      P.notes[#P.notes + 1] = fmt("groupe %d %s contient %s, hors de la famille : pas touché", g.no, g.nom, m.id)
      return
    end
  end
  if #list == 0 then
    if #g.members > 0 then P.notes[#P.notes + 1] = fmt("groupe %d %s devrait être vide, impossible à vider : pas touché", g.no, g.nom) end
    return
  end
  local out = {}
  for i, id in ipairs(list) do out[i] = { id = id, x = i - 1, y = 0 } end
  if sorted and #g.members == #out then
    -- Linear déjà dans le bon ordre : on garde ses cases
    local ok, prev = true, nil
    for _, m in ipairs(out) do
      local o = g.by[m.id]
      if not o or o.y ~= 0 or (prev and o.x <= prev) then ok = false; break end
      prev = o.x
    end
    if ok then P.same[#P.same + 1] = g.no; return end
  end
  addWrite(P, g, out)
end

local function planFamily(F)
  local P = { F = F, writes = {}, same = {}, notes = {} }
  local groups, all, order = {}, {}, {}
  for _, d in ipairs(F.groupes) do
    local g, err = readGroup(d[1], d[2])
    if not g then P.notes[#P.notes + 1] = err .. " : pas touché"
    elseif #g.members == 0 then P.notes[#P.notes + 1] = fmt("groupe %d %s vide : pas touché", d[1], d[2])
    else
      groups[#groups + 1] = g
      for _, m in ipairs(g.members) do
        if not all[m.id] then all[m.id] = m; m.rang = #order + 1; order[#order + 1] = m end
      end
    end
  end
  if #groups == 0 then P.skip = "famille absente"; return P end
  -- positions : tous les appareils doivent être placés
  local poses, manque = {}, {}
  for _, m in ipairs(order) do
    if not poses[m.fid] then
      local p = pose(m.fixture)
      poses[m.fid] = p or {}
      if not p or not p.pose then manque[#manque + 1] = tostring(m.fid) end
    end
  end
  if #manque > 0 then
    P.skip = "sans position 3D : " .. table.concat(manque, ", ")
    return P
  end
  local cell, place, L = {}, {}, F.plan
  if not F.leds then
    local items = {}
    for i, m in ipairs(order) do
      if #m.noms > 0 then P.skip = fmt("%s est une lampe, pas un projecteur entier", m.id); return P end
      items[i] = { id = m.id, x = poses[m.fid].x, y = poses[m.fid].y, rang = m.rang }
    end
    layoutFlat(items, CONFIG.pas)
    for _, it in ipairs(items) do cell[it.id] = it end
    P.ordre = orderFlat(items, CONFIG.colonne)
    if L then
      local x0, y0 = math.huge, -math.huge
      for _, it in ipairs(items) do x0, y0 = math.min(x0, it.x), math.max(y0, it.y) end
      for _, it in ipairs(items) do
        place[it.id] = { x = round(L.x + x0 * L.par_m) + round(it.gx * CONFIG.pas * L.par_m),
          y = L.fixe or round(L.y + y0 * L.par_m) - round(it.gy * CONFIG.pas * L.par_m) }
      end
    end
  else
    local units, byF = {}, {}
    for _, m in ipairs(order) do
      local u = byF[m.fid]
      if not u then
        local p = poses[m.fid]
        u = { fid = m.fid, x = p.x, y = p.y, rot = p.rot, rang = #units + 1, leds = {} }
        byF[m.fid] = u
        units[#units + 1] = u
      end
      local leaf = m.noms[#m.noms]
      local geo = leaf and geometry(m.fixture)
      if not geo or not geo[leaf] then P.skip = fmt("place de la lampe %s (%s) introuvable dans le modèle", m.id, leaf or "-"); return P end
      u.leds[#u.leds + 1] = { id = m.id, nom = leaf, loc = geo[leaf], rang = m.rang }
    end
    P.pas = layoutLeds(units, F, CONFIG.pas)
    P.ordre = {}
    for _, u in ipairs(units) do
      for _, l in ipairs(u.corps) do cell[l.id] = l; P.ordre[#P.ordre + 1] = l end
      for _, l in ipairs(u.leds) do cell[l.id] = l end
      if L then
        local corps = {}
        for _, l in ipairs(u.corps) do corps[l] = true end
        -- la lampe centrale (Glow) se met sous l'appareil
        for _, l in ipairs(u.leds) do place[l.id] = { x = l.gx, y = L.haut - (corps[l] and l.gy * L.h or (u.gy0 + u.gh) * L.h + 75) } end
      end
      P.appareils = (P.appareils and P.appareils .. " " or "") .. u.fid
    end
  end
  if L and F.leds then
    local gmax = 0
    for _, c in pairs(place) do gmax = math.max(gmax, c.x) end
    for _, c in pairs(place) do c.x = round(L.x + (c.x - gmax / 2) * L.l - L.l / 2) end
  end
  planLayout(P, place)
  for _, g in ipairs(groups) do
    local list = {}
    for i, m in ipairs(g.members) do list[i] = { id = m.id, x = cell[m.id].gx, y = cell[m.id].gy } end
    addWrite(P, g, list)
  end
  local D = F.derives
  if D and #groups == #F.groupes then
    local L = { linear = {}, even = {}, odd = {}, t1 = {}, t2 = {}, t3 = {} }
    for _, it in ipairs(P.ordre) do
      L.linear[#L.linear + 1] = it.id
      local a, b = it.n % 2 == 0 and L.even or L.odd, L["t" .. (it.n % 3 + 1)]
      a[#a + 1] = it.id; b[#b + 1] = it.id
    end
    for _, k in ipairs({ "linear", "even", "odd", "t1", "t2", "t3" }) do derived(P, D[k], all, L[k], k == "linear") end
  end
  for _, d in ipairs(F.lineaires or {}) do
    for _, g in ipairs(groups) do
      if g.no == d[3] then
        local list = {}
        for _, l in ipairs(P.ordre) do if g.by[l.id] then list[#list + 1] = l.id end end
        derived(P, d, g.by, list, true)
      end
    end
  end
  return P
end

local function plan(filtre)
  local plans = {}
  for _, F in ipairs(CONFIG.familles) do
    if not filtre or filtre[F.cle] then
      local ok, P = pcall(planFamily, F)
      if not ok then P = { F = F, writes = {}, same = {}, notes = {}, skip = "erreur : " .. tostring(P) } end
      if P.skip then P.writes, P.layout = {}, nil end
      plans[#plans + 1] = P
    end
  end
  return plans
end

local function report(plans)
  local lines = {}
  for _, P in ipairs(plans) do
    local F = P.F
    if P.skip then
      lines[#lines + 1] = fmt("%s : pas touché (%s)", F.nom, P.skip)
    else
      local t = {}
      for _, w in ipairs(P.writes) do t[#t + 1] = tostring(w.g.no) end
      lines[#lines + 1] = fmt("%s : %s, %d inchangé(s)", F.nom,
        #t > 0 and ("à refaire " .. table.concat(t, ", ")) or "rien à refaire", #P.same)
      log(fmt("%s%s%s", F.nom, P.appareils and " : appareils jardin -> cour " .. P.appareils or "",
        P.pas and fmt(", 1 case = %.1f cm", P.pas * 100) or fmt(" : 1 case = %.1f cm", CONFIG.pas * 100)))
      for _, w in ipairs(P.writes) do
        log(fmt("  groupe %d %s", w.g.no, w.g.nom))
        log("    avant : " .. cellText(w.g.members))
        log("    après : " .. cellText(w.list))
      end
    end
    if P.layout and not P.skip then
      local l = P.layout
      lines[#lines + 1] = fmt("   layout %d %s : %s", l.no, l.nom, #l.moves > 0 and fmt("%d sur %d à déplacer", #l.moves, l.total) or "rien à déplacer")
      for _, m in ipairs(l.moves) do log(fmt("    layout %d.%d %s : %d/%d -> %d/%d", l.no, m.i, m.id, m.ox, m.oy, m.x, m.y)) end
    end
    for _, n in ipairs(P.notes) do lines[#lines + 1] = "   " .. n end
  end
  for _, l in ipairs(lines) do log(l) end
  return lines
end

-------------------------------------------------------------------------------
-- écriture : sélection dans le programmer Preview, celle de l'opérateur n'est pas touchée
-------------------------------------------------------------------------------
local ERR = {}
local function cmd(c)
  local ok, r = pcall(Cmd, c)
  if not ok or (r ~= nil and r ~= true and not tostring(r):upper():find("^%s*OK")) then
    ERR[#ERR + 1] = c .. " -> " .. tostring(r)
    return false
  end
  return true
end
local function envName()
  local ok, e = pcall(CurrentEnvironment)
  return ok and e and name(e):lower() or ""
end
local function inPreview(f)
  if envName():find("preview") then
    warn("Preview est déjà ouvert : ferme-le d'abord, rien n'a été écrit")
    return false
  end
  cmd("Preview On")
  if not envName():find("preview") then
    warn("Preview indisponible : rien n'a été écrit")
    cmd("Preview Off")
    return false
  end
  local ok, e = pcall(f)
  cmd("ClearAll")
  cmd("Grid 0/0/0")
  cmd("Preview Off")
  if not ok then warn("arrêt : " .. tostring(e)) end
  return ok
end

-- écrit un groupe puis le relit ; n'enregistre rien si un projecteur n'a pas pu être sélectionné
local function writeGroup(no, nom, list, preserve)
  cmd("ClearAll")
  for _, m in ipairs(list) do
    if not (cmd(fmt("Grid %d/%d/%d", m.x, m.y, m.z or 0)) and cmd("Fixture " .. m.id)) then
      return false, fmt("groupe %d : %s impossible à sélectionner, groupe pas touché", no, m.id)
    end
  end
  local n = SelectionCount()
  if n ~= #list then return false, fmt("groupe %d : %s projecteurs sélectionnés au lieu de %d, groupe pas touché", no, tostring(n), #list) end
  if not cmd(fmt("Store Group %d /Overwrite /NoConfirmation", no)) then return false, fmt("groupe %d : enregistrement refusé", no) end
  local g = obj("Group " .. no)
  if g then pcall(function() g:Set("PreserveGridPositions", preserve and "Yes" or "No") end) end
  coroutine.yield(0.05)
  local r, err = readGroup(no, nom)
  if not r then return false, err end
  local bad = #r.members ~= #list
  for _, m in ipairs(list) do
    local o = r.by[m.id]
    if not o or o.x ~= m.x or o.y ~= m.y then bad = true end
  end
  if bad then return false, fmt("groupe %d : relecture différente, lance RESTORE", no) end
  return true
end

-- sauvegarde : une variable par groupe + la liste des groupes du dernier APPLY
local SAVE = "CPGrilles"
local function encode(g)
  local t = {}
  for i, m in ipairs(g.members) do t[i] = fmt("%s@%d,%d,%d", m.id, m.x, m.y, m.z) end
  return fmt("%s|%s|%s", g.nom, g.preserve and "Y" or "N", table.concat(t, " "))
end
local function decode(s)
  local nom, pre, body = tostring(s or ""):match("^(.-)|([YN])|(.*)$")
  if not nom then return nil end
  local list = {}
  for id, x, y, z in body:gmatch("([%d%.]+)@(%-?%d+),(%-?%d+),(%-?%d+)") do
    list[#list + 1] = { id = id, x = math.tointeger(tonumber(x)), y = math.tointeger(tonumber(y)), z = math.tointeger(tonumber(z)) }
  end
  return { nom = nom, preserve = pre == "Y", list = list }
end

-- déplace les éléments d'un layout puis relit ; un élément n'est touché que s'il montre toujours le bon projecteur
local function writeLayout(no, nom, moves)
  local R, err = readLayout(no, nom)
  if not R then return false, err .. " : pas touché" end
  if R.lock then return false, fmt("layout %d verrouillé : pas touché", no) end
  local by, bad = {}, 0
  for _, e in ipairs(R.els) do by[e.i] = e end
  for _, m in ipairs(moves) do
    if by[m.i] and by[m.i].id == m.id then
      cmd(fmt('Set Layout %d.%d Property "PosX" "%d"', no, m.i, m.x))
      cmd(fmt('Set Layout %d.%d Property "PosY" "%d"', no, m.i, m.y))
    else bad = bad + 1 end
  end
  coroutine.yield(0.05)
  R, err = readLayout(no, nom)
  if not R then return false, err end
  by = {}
  for _, e in ipairs(R.els) do by[e.i] = e end
  for _, m in ipairs(moves) do
    local e = by[m.i]
    if e and e.id == m.id and (e.x ~= m.x or e.y ~= m.y) then bad = bad + 1 end
  end
  if bad > 0 then return false, fmt("layout %d : %d élément(s) pas déplacé(s)", no, bad) end
  return true
end
local function encodeLayout(l)
  local t = {}
  for i, m in ipairs(l.moves) do t[i] = fmt("%d:%s@%d,%d", m.i, m.id, m.ox, m.oy) end
  return l.nom .. "|" .. table.concat(t, " ")
end
local function decodeLayout(s)
  local nom, body = tostring(s or ""):match("^(.-)|(.*)$")
  if not nom then return nil end
  local moves = {}
  for i, id, x, y in body:gmatch("(%d+):([%d%.]+)@(%-?%d+),(%-?%d+)") do
    moves[#moves + 1] = { i = math.tointeger(tonumber(i)), id = id, x = math.tointeger(tonumber(x)), y = math.tointeger(tonumber(y)) }
  end
  return { nom = nom, moves = moves }
end

local function box(title, message, yesText, timeout)
  local commands = { { value = 0, name = yesText and "ANNULER" or "OK" } }
  if yesText then commands[2] = { value = 1, name = yesText } end
  local r = MessageBox({ title = title, message = message, commands = commands, timeout = timeout })
  return type(r) == "table" and r.success and r.result == 1
end

local function finish(what, done, bad)
  for _, l in ipairs(bad) do warn(l) end
  for _, l in ipairs(ERR) do warn(l) end
  local m = fmt("%s : %d groupe(s) ou layout(s) écrit(s), %d problème(s)", what, done, #bad)
  log(m)
  box("CP Grilles", m .. (#bad > 0 and "\n\n" .. table.concat(bad, "\n") or ""))
end

local function apply(plans)
  local lines = report(plans)
  local W, old, LW, oldL = {}, {}, {}, {}
  for _, P in ipairs(plans) do for _, w in ipairs(P.writes) do W[#W + 1] = w end end
  for _, P in ipairs(plans) do if P.layout and #P.layout.moves > 0 then LW[#LW + 1] = P.layout end end
  if #W + #LW == 0 then box("CP Grilles", "Rien à écrire.\n\n" .. table.concat(lines, "\n")); return end
  local t = {}
  for _, w in ipairs(W) do t[#t + 1] = fmt("%d %s", w.g.no, w.g.nom) end
  for _, l in ipairs(LW) do t[#t + 1] = fmt("layout %d %s", l.no, l.nom) end
  if not box("CP Grilles : écrire ces groupes ?", table.concat(t, "\n") .. "\n\n" .. table.concat(lines, "\n")
      .. "\n\nLes recettes qui utilisent ces groupes seront recalculées : visible si une séquence joue."
      .. "\nLa sauvegarde du APPLY précédent sera remplacée.", "ÉCRIRE") then
    log("APPLY annulé, rien n'a été écrit")
    return
  end
  for no in tostring(GetVar(GlobalVars(), SAVE) or ""):gmatch("%d+") do DelVar(GlobalVars(), SAVE .. "_" .. no) end
  for no in tostring(GetVar(GlobalVars(), SAVE .. "_L") or ""):gmatch("%d+") do DelVar(GlobalVars(), SAVE .. "_L" .. no) end
  for i, w in ipairs(W) do
    local key, s = SAVE .. "_" .. w.g.no, encode(w.g)
    SetVar(GlobalVars(), key, s)
    if GetVar(GlobalVars(), key) ~= s then warn("sauvegarde impossible : rien n'a été écrit"); return end
    old[i] = w.g.no
  end
  for i, l in ipairs(LW) do
    local key, s = SAVE .. "_L" .. l.no, encodeLayout(l)
    SetVar(GlobalVars(), key, s)
    if GetVar(GlobalVars(), key) ~= s then warn("sauvegarde impossible : rien n'a été écrit"); return end
    oldL[i] = l.no
  end
  SetVar(GlobalVars(), SAVE, table.concat(old, ","))
  SetVar(GlobalVars(), SAVE .. "_L", table.concat(oldL, ","))
  local done, bad = 0, {}
  local ok = #W == 0 or inPreview(function()
    for _, w in ipairs(W) do
      local ok, err = writeGroup(w.g.no, w.g.nom, w.list, w.preserve)
      if ok then done = done + 1 else bad[#bad + 1] = err end
    end
  end)
  if ok then
    for _, l in ipairs(LW) do
      local fait, err = writeLayout(l.no, l.nom, l.moves)
      if fait then done = done + 1 else bad[#bad + 1] = err end
    end
  else bad[#bad + 1] = "layouts pas touchés" end
  finish("APPLY", done, bad)
end

local function restore()
  local R, t, RL = {}, {}, {}
  for no in tostring(GetVar(GlobalVars(), SAVE) or ""):gmatch("%d+") do
    local d = decode(GetVar(GlobalVars(), SAVE .. "_" .. no))
    if d then d.no = math.tointeger(tonumber(no)); R[#R + 1] = d; t[#t + 1] = fmt("%d %s", d.no, d.nom) end
  end
  for no in tostring(GetVar(GlobalVars(), SAVE .. "_L") or ""):gmatch("%d+") do
    local d = decodeLayout(GetVar(GlobalVars(), SAVE .. "_L" .. no))
    if d then d.no = math.tointeger(tonumber(no)); RL[#RL + 1] = d; t[#t + 1] = fmt("layout %d %s", d.no, d.nom) end
  end
  if #R + #RL == 0 then box("CP Grilles", "Aucune sauvegarde : rien à remettre."); return end
  if not box("CP Grilles : remettre ces objets ?", table.concat(t, "\n") .. "\n\nLeur contenu d'avant le dernier APPLY sera remis.", "REMETTRE") then
    log("RESTORE annulé, rien n'a été écrit")
    return
  end
  local done, bad = 0, {}
  local ok = #R == 0 or inPreview(function()
    for _, d in ipairs(R) do
      local g, err = readGroup(d.no, d.nom)
      local ok = false
      if not g then err = err .. " : pas touché"
      elseif g.lock then err = fmt("groupe %d verrouillé : pas touché", d.no)
      elseif #d.list == 0 then err = fmt("groupe %d était vide, un groupe ne peut pas être vidé", d.no)
      else ok, err = writeGroup(d.no, d.nom, d.list, d.preserve) end
      if ok then done = done + 1 else bad[#bad + 1] = err end
    end
  end)
  if ok then
    for _, d in ipairs(RL) do
      local fait, err = writeLayout(d.no, d.nom, d.moves)
      if fait then done = done + 1 else bad[#bad + 1] = err end
    end
  else bad[#bad + 1] = "layouts pas touchés" end
  finish("RESTORE", done, bad)
end

-------------------------------------------------------------------------------
-- point d'entrée
-------------------------------------------------------------------------------
local function Main(display, arg)
  ERR, GEO = {}, {}
  arg = tostring(arg or ""):upper():gsub("^%s+", ""):gsub("%s+$", "")
  local action, reste = arg:match("^(%S*)%s*(.*)$")
  if action == "VERSION" then log("version " .. GRILLES_VERSION); return end
  if action == "RESTORE" then restore(); return end
  if action ~= "" and action ~= "PREVIEW" and action ~= "APPLY" then warn("action inconnue : " .. arg); return end
  local filtre
  for k in reste:gmatch("%S+") do
    local ok = false
    for _, F in ipairs(CONFIG.familles) do ok = ok or F.cle == k end
    if not ok then warn("famille inconnue : " .. k .. " (PAINTE, LB, QUAD, SVOBODA, SUNSTRIP)"); return end
    filtre = filtre or {}
    filtre[k] = true
  end
  local plans = plan(filtre)
  if action == "APPLY" then apply(plans); return end
  local lines = report(plans)
  if action == "" then
    box("CP Grilles : aperçu, rien n'est écrit", table.concat(lines, "\n")
      .. "\n\nDétail avant / après dans le System Monitor. Pour écrire : Plugin \"CP Grilles\" \"APPLY\".", nil, 60000)
  end
end

return Main
