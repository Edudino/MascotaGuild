-- Guild Helper - exportar el personaje para el simulador: equipo puesto + objetos de las bolsas en un solo texto.
--
-- Es el mismo JSON que genera WowSimsExporter (se puede pegar tal cual en wowsims.com/forever, Importar > Addon) con
-- un campo mas, "bagItems": los objetos equipables de las bolsas, para Top Gear y el Droptimizer del simulador de
-- la guild. Solo lee: no toca la mascota ni la sincronizacion.
local _, ns = ...
local L = function(...) return ns.L(...) end

local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end

-- huecos en el orden del simulador (EquipmentSpec.items)
local SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }

-- profesiones por su linea de habilidad (nombre en ingles, como las espera el simulador)
local PROF_BY_SKILL = {
  [171] = "Alchemy", [164] = "Blacksmithing", [333] = "Enchanting", [202] = "Engineering", [182] = "Herbalism",
  [773] = "Inscription", [755] = "Jewelcrafting", [165] = "Leatherworking", [186] = "Mining", [393] = "Skinning",
  [197] = "Tailoring",
}

-- especializacion por el arbol con mas puntos (como hace WowSimsExporter)
local SPEC_BY_TREE = {
  shaman = { "elemental", "enhancement", "restoration" }, hunter = { "beast_mastery", "marksman", "survival" },
  druid = { "balance", "feral", "restoration" }, warlock = { "affliction", "demonology", "destruction" },
  rogue = { "assassination", "combat", "subtlety" }, mage = { "arcane", "fire", "frost" },
  warrior = { "arms", "fury", "protection" }, paladin = { "holy", "protection", "retribution" },
  priest = { "holy_disc", "holy_disc", "shadow" },
}

---------------------------------------------------------------------------
-- JSON minimo (tablas con claves 1..n = lista; el resto, objeto con las claves ordenadas)
---------------------------------------------------------------------------
local function encode(v, out)
  local t = type(v)
  if t == "nil" then out[#out + 1] = "null"
  elseif t == "boolean" then out[#out + 1] = v and "true" or "false"
  elseif t == "number" then
    out[#out + 1] = (v == math.floor(v)) and string.format("%d", v) or tostring(v)
  elseif t == "string" then
    out[#out + 1] = '"' .. string.gsub(v, '[%c"\\]', function(ch)
      if ch == '"' then return '\\"' elseif ch == "\\" then return "\\\\" end
      return string.format("\\u%04x", string.byte(ch))
    end) .. '"'
  elseif t == "table" then
    local n = #v
    if v.__obj then out[#out + 1] = "{}"; return end
    if n > 0 or v.__list or next(v) == nil then
      out[#out + 1] = "["
      for i = 1, n do
        if i > 1 then out[#out + 1] = "," end
        encode(v[i], out)
      end
      out[#out + 1] = "]"
    else
      local keys = {}
      for k in pairs(v) do if type(k) == "string" and k:sub(1, 2) ~= "__" then keys[#keys + 1] = k end end
      table.sort(keys)
      out[#out + 1] = "{"
      for i, k in ipairs(keys) do
        if i > 1 then out[#out + 1] = "," end
        encode(k, out); out[#out + 1] = ":"; encode(v[k], out)
      end
      out[#out + 1] = "}"
    end
  end
end
function ns.JsonEncode(v)
  local out = {}
  encode(v, out)
  return table.concat(out)
end

---------------------------------------------------------------------------
-- Datos del personaje
---------------------------------------------------------------------------
-- { id, enchant, random_suffix } de un enlace (sin el color: el cliente moderno pone "|cnIQ4:" delante)
function ns.SimItemSpec(link)
  if type(link) ~= "string" or not notSecret(link) then return nil end
  local s = string.match(link, "item:[%-%d:]*")
  if not s then return nil end
  local f = {}
  for x in string.gmatch(s .. ":", "([^:]*):") do f[#f + 1] = x end
  local id = tonumber(f[2])
  if not id or id <= 0 then return nil end
  local it = { id = id }
  local ench = tonumber(f[3])
  if ench and ench ~= 0 then it.enchant = ench end
  -- sufijo aleatorio ("de poder", "del mono"...): randomPropertiesID (campo 8 del enlace, puede venir en negativo) o,
  -- como en Forever, un bonus ID de la lista del final (item:id:ench:g1:g2:g3:g4:suf:uniq:nivel:spec:mods:ctx:nBonus:b1...).
  -- En Wowhead los bonus de sufijo de las Bufas poderosas (10153) son 12718-12760 ("de poder" = 12733)
  local suf = tonumber(f[8])
  if suf and suf ~= 0 then
    it.random_suffix = math.abs(suf)
  else
    local nb = tonumber(f[14])
    if nb and nb > 0 then
      local b = tonumber(f[15])
      if b and b ~= 0 then it.random_suffix = math.abs(b) end
    end
  end
  return it
end

local function safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(fn, ...)
  if ok then return a, b, c, d end
end

local function talentRanks()
  if not C_Traits then return nil end
  local configID = (C_ClassTalents and safe(C_ClassTalents.GetActiveConfigID))
  if not configID and C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup then
    local g = safe(C_SpecializationInfo.GetActiveSpecGroup) or 1
    configID = safe(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, g)
  end
  if not configID then return nil end
  local info = safe(C_Traits.GetConfigInfo, configID)
  if not info or not info.treeIDs then return nil end
  local ranks = {}
  for _, treeID in ipairs(info.treeIDs) do
    for _, nodeID in ipairs(safe(C_Traits.GetTreeNodes, treeID) or {}) do
      local node = safe(C_Traits.GetNodeInfo, configID, nodeID)
      local rank = node and (node.currentRank or node.ranksPurchased) or 0
      if rank > 0 and node.activeEntry then
        local e = safe(C_Traits.GetEntryInfo, configID, node.activeEntry.entryID)
        if e and e.definitionID then ranks[e.definitionID] = rank end
      end
    end
  end
  return ranks
end

-- "0500032-05-3" como lo lee el simulador, y los puntos de cada arbol
local function talents(classFile)
  local trees = ns.WOWSIMS_TALENT_IDS and ns.WOWSIMS_TALENT_IDS[classFile]
  local ranks = talentRanks()
  if not trees or not ranks then return "", { 0, 0, 0 } end
  local parts, counts = {}, { 0, 0, 0 }
  for ti, ids in ipairs(trees) do
    local digits = {}
    for i, def in ipairs(ids) do
      local r = ranks[def] or 0
      digits[i] = tostring(r)
      counts[ti] = counts[ti] + r
    end
    parts[ti] = (string.gsub(table.concat(digits), "0+$", ""))
  end
  return (string.gsub(table.concat(parts, "-"), "%-+$", "")), counts
end

function ns.ActiveTalentPoints(cls)
  local _,counts=talents(cls)
  return counts
end

local function race()
  local loc, eng = UnitRace("player")
  eng = eng or ""
  local all = string.lower(eng .. " " .. (loc or ""))
  if string.find(all, "skyborne", 1, true) then
    local compact = string.gsub(string.lower(eng), "[%s_%-]", "")
    if string.find(compact, "highorder", 1, true) then return "HighOrderSkyborne" end
    if string.find(compact, "windshaper", 1, true) then return "WindshaperSkyborne" end
    return (UnitFactionGroup("player") == "Horde") and "WindshaperSkyborne" or "HighOrderSkyborne"
  end
  return (string.gsub(eng, "Scourge", "Undead"))
end

local function professions()
  local out = {}
  if not GetProfessions then return out end
  local p1, p2 = GetProfessions()
  for _, idx in ipairs({ p1, p2 }) do
    if idx then
      local ok, _, _, lvl, _, _, _, line = pcall(GetProfessionInfo, idx)
      if not ok then lvl, line = nil, nil end
      if PROF_BY_SKILL[line] then out[#out + 1] = { name = PROF_BY_SKILL[line], level = lvl or 0 } end
    end
  end
  return out
end

local function isEquippable(link)
  local f = (C_Item and C_Item.IsEquippableItem) or IsEquippableItem
  return f and safe(f, link) and true or false
end

-- objetos de las bolsas que se pueden poner (verde o mejor, sin municion); los que el juego aun no tiene
-- cargados se cuentan aparte para avisar
function ns.SimBagItems()
  local items, pending = {}, 0
  local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  local getLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not (numSlots and getLink) then return items, pending end
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, safe(numSlots, bag) or 0 do
      local link = safe(getLink, bag, slot)
      if type(link) == "string" and notSecret(link) and isEquippable(link) then
        local ok, _, _, rarity, _, _, _, _, _, _, _, _, classID = pcall(getInfo, link)
        if not ok then rarity = nil end
        if not rarity then
          pending = pending + 1
        elseif rarity >= 2 and classID ~= 6 then
          local it = ns.SimItemSpec(link)
          if it then items[#items + 1] = it end
        end
      end
    end
  end
  return items, pending
end

-- Reino para el simulador. En Forever GetRealmName() puede venir vacio: se prueba el nombre normalizado y el que da
-- el GUID; si nada lo da, "<region>-Forever" (p. ej. "EU-Forever"). Nunca el apellido (que el juego pone como reino).
function ns.SimRealm()
  local _, surname = UnitName("player")
  local function ok(r) return type(r) == "string" and r ~= "" and r ~= surname and notSecret(r) end
  local r = safe(GetRealmName)
  if ok(r) then return r end
  r = safe(GetNormalizedRealmName)
  if ok(r) then return r end
  if GetPlayerInfoByGUID and UnitGUID then
    local okc, _, _, _, _, _, _, gr = pcall(GetPlayerInfoByGUID, UnitGUID("player"))
    if okc and ok(gr) then return gr end
  end
  local region = safe(GetCurrentRegionName)
  if type(region) == "string" and region ~= "" and notSecret(region) then return region .. "-Forever" end
  return "Forever"
end

-- el texto para el simulador (y cuantos objetos de las bolsas lleva / faltan por cargar)
function ns.SimExport()
  local classFile = select(2, UnitClass("player")) or ""
  local cls = string.lower(classFile)
  local tal, counts = talents(classFile)
  local best = 1
  for i = 2, 3 do if counts[i] > counts[best] then best = i end end
  local gear = {}
  for i, slotId in ipairs(SLOTS) do
    gear[i] = ns.SimItemSpec(safe(GetInventoryItemLink, "player", slotId)) or { __obj = true }
  end
  local bags, pending = ns.SimBagItems()
  -- En Forever UnitFullName("player") da el apellido como si fuera el reino ("Ministro", "Transporte"):
  -- el nombre va completo ("Nombre Apellido") y el reino se pide aparte
  local name = ns.MyName and ns.MyName()
  local realm = ns.SimRealm()
  local data = {
    version = "guildhelper-" .. tostring(ns.VERSION or "?"),
    flavor = "forever",
    unit = "player",
    id = UnitGUID("player"),
    name = name or UnitName("player"),
    realm = realm,
    race = race(),
    class = cls,
    level = UnitLevel("player"),
    talents = tal,
    professions = professions(),
    spec = (SPEC_BY_TREE[cls] or {})[best] or "",
    gear = { items = gear },
    bagItems = bags,
  }
  -- cazador: la familia de la mascota que lleva fuera, tal como la da el juego (el simulador acepta ingles o espanol);
  -- sin mascota fuera no se manda y el simulador usa la de su preset
  if cls == "hunter" and UnitExists and safe(UnitExists, "pet") then
    local fam = safe(UnitCreatureFamily, "pet")
    if type(fam) == "string" and fam ~= "" and not (issecretvalue and issecretvalue(fam)) then data.pet = fam end
  end
  if #data.professions == 0 then data.professions.__list = true end
  if #bags == 0 then bags.__list = true end
  return ns.JsonEncode(data), #bags, pending
end

-- abre la ventana con el texto ya seleccionado para copiar
function ns.SimExportShow()
  local txt, nBags, pending = ns.SimExport()
  if ns.UI and ns.UI.ShowCopy then
    ns.UI.ShowCopy(L("Guild Helper: equipo para el simulador (Ctrl+C)"), txt)
  end
  ns.Print(L("Equipo puesto y ") .. nBags .. L(" objetos de las bolsas listos para copiar (Ctrl+C).") ..
    (pending > 0 and (" " .. pending .. L(" objetos aún no estaban cargados: vuelve a darle en unos segundos.")) or ""))
end
