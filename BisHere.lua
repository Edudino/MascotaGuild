-- Guild Helper - "que me falta de aqui": al entrar en una mazmorra avisa de los objetos de tu BiS que caen en ella
-- (y de que jefe), y la pestana Guild > BiS muestra lo que te falta agrupado por mazmorra.
--
-- El origen de cada objeto sale de ns.BIS_SRC (BisAlt.lua: "D|mazmorra|jefe", nombres en ingles). Para saber en que
-- mazmorra estas se usa el numero de instancia del juego (GetInstanceInfo, 8o valor), que no depende del idioma.
-- Numeros de instancia: la tabla Map del cliente de Forever, tal como los recoge OneForAll - Forever 6.3.0.
-- No toca la simulacion: solo lee tu equipo y tu lista de BiS.
local ADDON, ns = ...
local L = function(...) return ns.L(...) end

ns.DUNGEON_INSTANCE = {
  ["Ragefire Chasm"] = 389, ["The Deadmines"] = 36, ["Wailing Caverns"] = 43, ["Shadowfang Keep"] = 33,
  ["Blackfathom Deeps"] = 48, ["The Stockade"] = 34, ["Gnomeregan"] = 90, ["Razorfen Kraul"] = 47,
  ["Scarlet Monastery: Library"] = 189, ["Scarlet Monastery: Graveyard"] = 189, ["Scarlet Monastery: Armory"] = 189,
  ["Scarlet Monastery: Cathedral"] = 189, ["Razorfen Downs"] = 129, ["Uldaman"] = 70, ["Zul'Farrak"] = 209,
  ["Maraudon"] = 349, ["The Temple of Atal'Hakkar"] = 109, ["Blackrock Depths"] = 230,
  ["Lower Blackrock Spire"] = 229, ["Upper Blackrock Spire"] = 229,
  ["Dire Maul"] = 429, ["Blackrock Spire"] = 229, ["Scarlet Monastery"] = 189,
  ["Dire Maul: East"] = 429, ["Dire Maul: West"] = 429, ["Dire Maul: North"] = 429,
  ["Scholomance"] = 289, ["Stratholme"] = 329,
  ["Hall of Thanes"] = 3065, ["Ruins of Lordaeron"] = 2999, ["Excavation Site: Wetlands"] = 2998, ["City of Dalaran"] = 2959,
  ["The Drowned City"] = 2970, ["Krol'dok Stronghold"] = 3039, ["Alcaz Prison"] = 2994, ["Blackmaw Hold"] = 2974,
  ["Shaper's Terrace"] = 3001, ["Onyxia's Lair"] = 249,
}
-- en ns.BIS_SRC algunas mazmorras van sin "The" o con otro nombre
local ALIAS = { ["Deadmines"] = "The Deadmines", ["Stockade"] = "The Stockade", ["Sunken Temple"] = "The Temple of Atal'Hakkar",
  ["Temple of Atal'Hakkar"] = "The Temple of Atal'Hakkar", ["Drowned City"] = "The Drowned City" }

local function dungeonOf(id)
  local v = ns.BIS_SRC and ns.BIS_SRC[id]
  if not v then
    -- objetos de banda (BotinData.lua)
    local si = ns.RAID_SEED_ITEM and ns.RAID_SEED_ITEM[id]
    if si then
      for _, r in ipairs(ns.RAID_SEED or {}) do if r.id == si[1] then return r.name, (si[2] ~= "Trash" and si[2] or nil) end end
    end
    return nil
  end
  local k, dn, boss = string.match(v, "^(%a)|([^|]*)|?(.*)$")
  if (k ~= "D" and k ~= "A") or not dn or dn == "" then return nil end
  dn = ALIAS[dn] or dn
  return dn, (boss ~= "" and boss or nil)
end

-- ya lo tengo: puesto o en las bolsas (o el banco, si el juego lo cuenta)
function ns.IOwnItem(id)
  for slot = 1, 19 do
    local ok, eq = pcall(GetInventoryItemID, "player", slot)
    if ok and eq == id then return true end
  end
  if GetItemCount then
    local ok, n = pcall(GetItemCount, id, true)
    if ok and (n or 0) > 0 then return true end
  end
  return false
end

-- lo que falta del BiS, con su mazmorra y jefe. Cada objeto una vez (anillos y abalorios repetidos).
-- Sin argumentos: tu personaje y tu spec actual. Con (spec, ch, cls): esa spec, o el BiS de otro personaje (para otro
-- se mira su equipo compartido; para ti, tambien las bolsas).
function ns.BisMissingByDungeon(spec, ch, cls)
  local S, me = ns.S, ns.Me()
  if not S or not me then return {} end
  ch = ch or me
  if ch == me then cls = cls or (ns.MyClassLevel and ns.MyClassLevel() or select(2, UnitClass("player"))) end
  if not cls then return {} end
  spec = spec or (ch == me and ns.MySpec and ns.MySpec()) or 1
  local by, seen = {}, {}
  for _, slot in ipairs(ns.GEAR_SLOTS) do
    local id = ns.BisItem(S, ch, cls, spec, slot)
    if id and not seen[id] then
      seen[id] = true
      local dn, boss = dungeonOf(id)
      local have
      if ch == me then have = ns.IOwnItem(id) else have = ns.EquippedHas(S, ch, slot, id) end
      if dn and not have then
        by[dn] = by[dn] or {}
        table.insert(by[dn], { id = id, slot = slot, boss = boss })
      end
    end
  end
  return by
end

-- lo que me falta que cae en la instancia en la que estoy (todas sus alas: Dire Maul, Cumbre de Roca Negra, Monasterio)
function ns.BisMissingHere(instID)
  local out = {}
  if not instID then return out end
  local by = ns.BisMissingByDungeon()
  local names = {}
  for dn in pairs(by) do if ns.DUNGEON_INSTANCE[dn] == instID then names[#names + 1] = dn end end
  table.sort(names)
  for _, dn in ipairs(names) do
    for _, e in ipairs(by[dn]) do e.dungeon = dn; out[#out + 1] = e end
  end
  return out
end

function ns.BisHereOn() return not (ns.db and ns.db.bisHereOff) end

local function itemLink(id)
  local ok, _, link = pcall(GetItemInfo, id)
  if ok and link then return link end
  return ns.ItemName and ns.ItemName(id) or ("#" .. id)
end

local lastInst, lastT = nil, -10000
-- force: aunque este apagado o ya se haya avisado (/mascota bis aqui)
function ns.BisHereCheck(force)
  -- (sin forzar, respeta tambien el chat de "Objetos BiS" en Tu > Avisos)
  if not force and (not ns.BisHereOn() or not ns.NotifOn("bis", "chat")) then return end
  if not ns.ready or not ns.S then return end
  local inInst, itype = false, nil
  if IsInInstance then inInst, itype = IsInInstance() end
  if not inInst or (itype ~= "party" and itype ~= "raid") then
    if force then ns.Print(L("No estás dentro de una mazmorra.")) end
    return
  end
  local iname, _, _, _, _, _, _, instID = GetInstanceInfo()
  if not force and lastInst == instID and GetTime() - lastT < 1800 then return end
  lastInst, lastT = instID, GetTime()
  local list = ns.BisMissingHere(instID)
  if #list == 0 then
    if force then ns.Print(L("En ") .. tostring(iname) .. L(" no cae nada de tu BiS que te falte.")) end
    return
  end
  -- pide los datos de los objetos y avisa un poco despues, cuando el juego ya tiene los nombres
  for _, e in ipairs(list) do
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, e.id) end
  end
  C_Timer.After(force and 0.5 or 4, function()
    ns.Print(L("En ") .. tostring(iname) .. L(" te ") .. (#list == 1 and L("falta 1 objeto") or (L("faltan ") .. #list .. L(" objetos"))) .. L(" de tu BiS:"))
    for _, e in ipairs(list) do
      ns.Print("   " .. itemLink(e.id) .. "  |cffaaaaaa" .. L(ns.SLOT_NAMES[e.slot] or "?") ..
        (e.boss and (" · " .. e.boss) or "") .. ((e.dungeon and string.find(e.dungeon, ":", 1, true)) and (" · " .. e.dungeon) or "") .. "|r")
    end
  end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:SetScript("OnEvent", function()
  C_Timer.After(3, function() pcall(ns.BisHereCheck) end)
end)
