-- Guild Helper - ayudas de banda (solo interfaz, todo local: no se comparte ni entra en la simulacion)
--  * Zona: texto pequeno con la banda y la zona de dentro en la que estas (ns.db.ui.raidZone; de serie activado,
--    false lo apaga; se mueve arrastrando, posicion en ns.db.ui.raidZonePos).
--  * Trinkets por jefe: al poner de objetivo un jefe sale una ventanita con los trinkets recomendados para el y un
--    boton para ponerlos (en combate se dejan en la cola de Trinkets.lua). La recomendacion es, por orden:
--    1) la que has guardado tu para ese jefe con esta spec (boton "Guardar los que llevo"; ns.cdb.bossTr),
--    1b) los que mas se usan en ese jefe con tu spec en Warcraft Logs y tienes (ns.BOSS_TR_LOGS, BossTrinkets.lua),
--    2) si el jefe es no-muerto o demonio y tienes en la mochila un trinket contra ellos (ns.BOSS_TR_TYPE),
--    3) trinkets de la mochila que mejoran en el terreno donde estas (ns.BiomeTrinketsHere, leyendo su descripcion).
--    No hay datos publicos de trinkets por jefe de Forever: por eso lo demas lo decide cada uno.
--    Opcion ns.db.ui.bossTrinket (de serie activado; false lo apaga). Posicion en ns.db.ui.bossTrPos. Prueba 156.
local ADDON, ns = ...
local L = ns.L

local function safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g, h = pcall(fn, ...) -- todos: GetInstanceInfo da el id en el 8o
  if ok then return a, b, c, d, e, f, g, h end
end
local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end
local function clean(v) if v ~= nil and notSecret(v) then return v end end

-- trinkets que solo sirven (o sirven mas) contra un tipo de criatura. Tipos en ingles y en espanol (el juego da el
-- del idioma del cliente).
ns.BOSS_TR_TYPE = {
  undead = { 13209, 19812, 23206, 23207 }, -- Sello del Alba, Runa del Alba, Marca del Campeon (fisico y hechizos)
  demon = { 23206, 23207 },                 -- Marca del Campeon
}
local CTYPE = { Undead = "undead", ["No-muerto"] = "undead", ["No muerto"] = "undead", Demon = "demon", Demonio = "demon" }

---------------------------------------------------------------------------
-- Terrenos (biomas) de Forever: algunos objetos mejoran segun el terreno en el que estas (bosque y pradera,
-- pantano, paramo, encantado, montana, nevado, volcanico, desierto, fortalezas y ciudades, cavernas).
-- Blizzard no publica la lista: estos datos son de guias (wow.gg y ConquestCapped, 12/2026) y estan incompletos.
-- Hyjal Summit y Barrow Deeps aun no tienen terreno conocido. Por id de instancia (GetInstanceInfo, 8o valor)
-- y por nombre de zona en ingles y en espanol.
---------------------------------------------------------------------------
ns.BIOME_NAMES = { forest = "Bosque y pradera", marsh = "Pantano", waste = "Páramo", haunted = "Encantado",
  mountain = "Montaña", snow = "Nevado", volcanic = "Volcánico", desert = "Desierto", city = "Fortaleza y ciudad",
  cavern = "Caverna" }
ns.BIOME_INST = {
  [249] = "cavern", [409] = "cavern", [469] = "cavern city", [309] = "forest haunted city", [509] = "desert city",
  [531] = "desert city", [533] = "haunted city", [429] = "forest city", [33] = "forest city", [43] = "marsh cavern",
  [349] = "marsh", [109] = "marsh city", [329] = "waste haunted city", [47] = "waste", [129] = "waste",
  [209] = "waste desert city", [70] = "desert cavern city", [289] = "haunted city", [189] = "haunted", [36] = "cavern",
  [230] = "cavern city mountain", [229] = "cavern city", [90] = "cavern city", [34] = "city",
  [2998] = "marsh", [2970] = "marsh", [3001] = "marsh", [3039] = "mountain city", [2974] = "mountain", [2959] = "city",
}
ns.BIOME_ZONE = {
  ["Elwynn Forest"] = "forest", ["Bosque de Elwynn"] = "forest", ["Ashenvale"] = "forest", ["Vallefresno"] = "forest",
  ["Stranglethorn Vale"] = "forest", ["Vega de Tuercespina"] = "forest", ["Mulgore"] = "forest mountain",
  ["Westfall"] = "forest waste haunted", ["Páramos de Poniente"] = "forest waste haunted",
  ["Duskwood"] = "forest haunted", ["Bosque del Ocaso"] = "forest haunted",
  ["Wetlands"] = "marsh", ["Los Humedales"] = "marsh", ["Swamp of Sorrows"] = "marsh", ["Pantano de las Penas"] = "marsh",
  ["Dustwallow Marsh"] = "marsh", ["Marjal Revolcafango"] = "marsh", ["Feralas"] = "marsh", ["Darkshore"] = "marsh",
  ["Costa Oscura"] = "marsh", ["Un'Goro Crater"] = "marsh", ["Cráter de Un'Goro"] = "marsh",
  ["Blasted Lands"] = "waste", ["Las Tierras Devastadas"] = "waste", ["Badlands"] = "waste desert",
  ["Tierras Inhóspitas"] = "waste desert", ["Desolace"] = "waste",
  ["Eastern Plaguelands"] = "waste haunted", ["Tierras de la Peste del Este"] = "waste haunted",
  ["Western Plaguelands"] = "haunted", ["Tierras de la Peste del Oeste"] = "haunted",
  ["Tanaris"] = "desert", ["Silithus"] = "desert", ["Thousand Needles"] = "desert", ["Las Mil Agujas"] = "desert",
  ["Durotar"] = "desert", ["Dun Morogh"] = "snow", ["Alterac Mountains"] = "snow", ["Montañas de Alterac"] = "snow",
  ["Winterspring"] = "snow", ["Cuna del Invierno"] = "snow", ["Redridge Mountains"] = "mountain",
  ["Montañas Crestagrana"] = "mountain", ["Loch Modan"] = "mountain", ["Stonetalon Mountains"] = "mountain",
  ["Sierra Espolón"] = "mountain", ["Mount Hyjal"] = "mountain", ["Monte Hyjal"] = "mountain",
  ["Tirisfal Glades"] = "haunted", ["Claros de Tirisfal"] = "haunted", ["Silverpine Forest"] = "haunted",
  ["Bosque de Argénteos"] = "haunted", ["Undercity"] = "waste haunted cavern city", ["Entrañas"] = "waste haunted cavern city",
  ["Stormwind City"] = "city forest", ["Ventormenta"] = "city forest", ["Orgrimmar"] = "city desert waste",
  ["Darnassus"] = "city forest", ["Thunder Bluff"] = "city mountain", ["Cima del Trueno"] = "city mountain",
  ["Ironforge"] = "cavern city", ["Forjaz"] = "cavern city", ["Alterac Valley"] = "snow mountain forest city",
  ["Valle de Alterac"] = "snow mountain forest city", ["Arathi Basin"] = "forest mountain city",
  ["Cuenca de Arathi"] = "forest mountain city", ["Warsong Gulch"] = "forest city", ["Garganta Grito de Guerra"] = "forest city",
}

-- terreno dentro de las bandas nuevas, por ala (subzona) y por jefe. Guias de Warcraft Tavern y ConquestCapped
-- (12/2026): Bandalar = bosque y pradera; ala sur (Southern Peaks) = nevada; Chillhowl = nevado y caverna. El ala
-- de los no-muertos (Undergrove) seria la "encantada" que conto el disenador; no esta confirmado en los datos.
ns.BIOME_SUBZONE = { ["The Rootspire"] = "forest", ["Rootspire"] = "forest", ["Southern Peaks"] = "snow",
  ["The Southern Peaks"] = "snow", ["The Undergrove"] = "haunted", ["Undergrove"] = "haunted" }
ns.BIOME_BOSS = { ["Bandalar"] = "forest", ["Anara Chillwind"] = "snow", ["Elder Minderel"] = "snow",
  ["Tracker Stillwind"] = "snow", ["Old Gloomlurker"] = "haunted", ["Gharalis the Abyssal"] = "haunted",
  ["Kathris the Haunted"] = "haunted", ["Chillhowl"] = "snow cavern", ["Onyxia"] = "cavern" }

-- banda entera, por su id conocido (BotinData.lua; ns.LootCurrentRaid la reconoce aunque la instancia real tenga
-- otro id): Barrow Deeps es una red de prisiones subterraneas bajo el monte Hyjal (Wowhead) = caverna.
ns.BIOME_RAID = { [16871] = "cavern" }

local function biomeSet(str)
  local out = {}
  for w in string.gmatch(str or "", "%a+") do out[w] = true end
  return out
end

-- terrenos donde estas: tabla { forest = true, ... } o nil si no se sabe
function ns.CurrentBiomes()
  local inInst = safe(IsInInstance)
  if inInst then
    local sub = clean(safe(GetSubZoneText))
    if type(sub) == "string" and ns.BIOME_SUBZONE[sub] then return biomeSet(ns.BIOME_SUBZONE[sub]) end
    local rid = ns.LootCurrentRaid and safe(ns.LootCurrentRaid)
    if rid and ns.BIOME_RAID[rid] then return biomeSet(ns.BIOME_RAID[rid]) end
    local id = select(8, safe(GetInstanceInfo))
    id = tonumber(clean(id))
    if id and ns.BIOME_INST[id] then return biomeSet(ns.BIOME_INST[id]) end
  end
  for _, z in ipairs({ clean(safe(GetRealZoneText)), clean(safe(GetZoneText)) }) do
    if type(z) == "string" and ns.BIOME_ZONE[z] then return biomeSet(ns.BIOME_ZONE[z]) end
  end
  return nil
end

function ns.BiomeText(set)
  if not set then return L("terreno desconocido") end
  local out = {}
  for _, k in ipairs({ "forest", "marsh", "waste", "haunted", "mountain", "snow", "volcanic", "desert", "city", "cavern" }) do
    if set[k] then out[#out + 1] = L(ns.BIOME_NAMES[k]) end
  end
  return table.concat(out, ", ")
end

-- que terrenos mejoran un trinket, leyendo su descripcion (ingles o espanol). Solo cuentan las lineas que hablan
-- de zonas o terreno, para no confundir "Heart of the Mountain" (nombre) con el terreno de montana.
local BIOME_WORDS = {
  forest = { "forest", "grassland", "bosque", "pradera" }, marsh = { "swamp", "marsh", "pantano", "ciénaga", "cienaga" },
  waste = { "wasteland", "páramo", "paramo", "yermo" }, haunted = { "haunted", "encantad", "embrujad" },
  mountain = { "mountainous", "montañoso", "montañosa", "montañas", "montaña" }, snow = { "snowy", "nevad", "nieve" },
  volcanic = { "volcanic", "volcánic", "volcanic" }, desert = { "desert", "desiert" },
  city = { "stronghold", "cities", "fortaleza", "ciudades" }, cavern = { "cavern", "underground", "caverna", "subterr" },
}
local AREA_WORDS = { "area", "terrain", "zona", "terreno", "región", "region", "biome", "bioma" }
local tipCache = {}
local scan
local function tipLines(e)
  if C_TooltipInfo and C_TooltipInfo.GetBagItem then
    local d = safe(C_TooltipInfo.GetBagItem, e.bag, e.slot)
    if type(d) == "table" and type(d.lines) == "table" then
      local out = {}
      for i, l in ipairs(d.lines) do if i > 1 and type(l.leftText) == "string" then out[#out + 1] = l.leftText end end
      return out
    end
  end
  if not (CreateFrame and UIParent) then return {} end
  if not scan then
    scan = CreateFrame("GameTooltip", "MascotaGuildBiomeScan", UIParent, "GameTooltipTemplate")
    if scan.SetOwner then scan:SetOwner(UIParent, "ANCHOR_NONE") end
  end
  if not (scan.ClearLines and scan.SetBagItem and scan.NumLines) then return {} end
  scan:ClearLines()
  safe(scan.SetBagItem, scan, e.bag, e.slot)
  local out = {}
  for i = 2, tonumber(safe(scan.NumLines, scan)) or 0 do
    local fs = _G["MascotaGuildBiomeScanTextLeft" .. i]
    local t = fs and safe(fs.GetText, fs)
    if type(t) == "string" then out[#out + 1] = t end
  end
  return out
end

-- terreno de un jefe (si se sabe)
function ns.BossBiomes(name)
  if type(name) ~= "string" then return nil end
  local b = ns.BIOME_BOSS[name] or ns.BIOME_BOSS[string.match(name, "^([^,]+),") or ""]
  return b and biomeSet(b) or nil
end

-- terrenos de un texto de descripcion (se usa tambien en las pruebas)
function ns.BiomesInText(lines)
  local out
  for _, line in ipairs(lines or {}) do
    local low = string.lower(line)
    local area = false
    for _, w in ipairs(AREA_WORDS) do if string.find(low, w, 1, true) then area = true end end
    if area then
      for k, words in pairs(BIOME_WORDS) do -- orden indiferente: solo marca
        for _, w in ipairs(words) do
          if string.find(low, w, 1, true) then out = out or {}; out[k] = true end
        end
      end
    end
  end
  return out
end

function ns.TrinketBiomes(e)
  if not e or not e.id then return nil end
  if tipCache[e.id] == nil then tipCache[e.id] = ns.BiomesInText(tipLines(e)) or false end
  return tipCache[e.id] or nil
end

-- trinkets de la mochila que mejoran donde estas
function ns.BiomeTrinketsHere(here)
  here = here or ns.CurrentBiomes()
  local out = {}
  if not here or not ns.TrinketBagList then return out, here end
  for _, e in ipairs(ns.TrinketBagList()) do
    local b = ns.TrinketBiomes(e)
    if b then
      for k in pairs(b) do if here[k] then out[#out + 1] = e; break end end -- orden indiferente
    end
  end
  return out, here
end

-- de serie apagado (1.85.1): se enciende en Tu > Funcionalidades (raidZone = true); tambien manda el aviso de
-- trinkets por terreno al cambiar de zona
function ns.RaidZoneOn() return ns.db and ns.db.ui and ns.db.ui.raidZone == true or false end
function ns.BossTrinketOn() return not (ns.db and ns.db.ui and ns.db.ui.bossTrinket == false) end

local function instType()
  local inInst, t = safe(IsInInstance)
  if not inInst then return nil end
  return t or "party"
end

---------------------------------------------------------------------------
-- Zona dentro de la banda
---------------------------------------------------------------------------
local Z
-- texto que se ensena, o nil fuera de banda
function ns.RaidZoneText()
  if not instType() then return nil end
  local zone = clean(safe(GetRealZoneText)) or clean(safe(GetZoneText)) or ""
  local sub = clean(safe(GetSubZoneText)) or ""
  if sub == "" then sub = clean(safe(GetMinimapZoneText)) or "" end
  if zone == "" and sub == "" then return nil end
  local txt
  if sub == "" or sub == zone then txt = zone
  elseif zone == "" then txt = sub
  else txt = zone .. "  |cffaaaaaa·|r  |cffffd100" .. sub .. "|r" end
  return txt .. "  |cffaaaaaa·  " .. L("Terreno: ") .. ns.BiomeText(ns.CurrentBiomes()) .. "|r"
end

local function zoneSavePos()
  local p, _, rp, x, y = Z:GetPoint()
  ns.db.ui.raidZonePos = { p, rp, x, y }
end

local function zoneBuild()
  if Z or not CreateFrame or not UIParent then return end
  Z = CreateFrame("Frame", "MascotaGuildRaidZone", UIParent)
  Z:SetSize(320, 22)
  Z:SetMovable(true); Z:EnableMouse(true); Z:SetClampedToScreen(true)
  Z:RegisterForDrag("LeftButton")
  Z:SetScript("OnDragStart", function(self) self:StartMoving() end)
  Z:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); zoneSavePos() end)
  Z.bg = Z:CreateTexture(nil, "BACKGROUND")
  Z.bg:SetAllPoints(); Z.bg:SetColorTexture(0, 0, 0, 0.45)
  Z.txt = Z:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  Z.txt:SetPoint("CENTER", Z, "CENTER", 0, 0)
  Z.txt:SetTextColor(1, 1, 1)
  local p = ns.db and ns.db.ui and ns.db.ui.raidZonePos
  local ok = type(p) == "table" and p[1] and pcall(Z.SetPoint, Z, p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
  if not ok then Z:ClearAllPoints(); Z:SetPoint("TOP", UIParent, "TOP", 0, -28) end
  Z:Hide()
end

function ns.RaidZoneUpdate()
  local txt = ns.RaidZoneOn() and ns.RaidZoneText() or nil
  if not txt then if Z then Z:Hide() end return end
  zoneBuild()
  if not Z then return end
  Z.txt:SetText(txt)
  local w = tonumber(safe(Z.txt.GetStringWidth, Z.txt)) or 0
  Z:SetWidth(math.max(120, w + 24))
  Z:Show()
end
function ns.RaidZoneFrame() return Z end

---------------------------------------------------------------------------
-- Trinkets por jefe
---------------------------------------------------------------------------
-- el objetivo es un jefe? Devuelve clave (id de criatura o nombre), nombre y tipo de criatura
function ns.BossOf(unit)
  unit = unit or "target"
  if not safe(UnitExists, unit) or safe(UnitIsPlayer, unit) then return nil end
  if safe(UnitIsDead, unit) then return nil end
  local name = clean(safe(UnitName, unit))
  if type(name) ~= "string" or name == "" then return nil end
  local cls = clean(safe(UnitClassification, unit))
  local lvl = clean(safe(UnitLevel, unit))
  local boss = (cls == "worldboss") or (lvl == -1)
  if not boss then
    for _, r in ipairs(ns.RAID_SEED or {}) do
      for _, b in ipairs(r.bosses) do if b[1] == name then boss = true end end
    end
  end
  if not boss then return nil end
  local guid = clean(safe(UnitGUID, unit))
  local npc = type(guid) == "string" and string.match(guid, "^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-") or nil
  local ctype = clean(safe(UnitCreatureType, unit))
  return npc and ("n" .. npc) or ("t" .. name), name, ctype
end

local function store()
  if not ns.cdb then return {} end
  ns.cdb.bossTr = ns.cdb.bossTr or {}
  return ns.cdb.bossTr
end
local function specKey(key) return key .. ":" .. tostring(ns.MySpec and ns.MySpec() or 1) end

local function equippedIds()
  local a, b = ns.TrinketEquipped(13), ns.TrinketEquipped(14)
  return a and a.id or nil, b and b.id or nil
end
local function inBags(id)
  for _, e in ipairs(ns.TrinketBagList()) do if e.id == id then return e end end
end

-- guarda los trinkets que llevas como los de este jefe (con la spec actual)
function ns.BossTrinketSave(key, name)
  local a, b = equippedIds()
  if not key or not (a or b) then return false end
  store()[specKey(key)] = { name = name, a = a, b = b }
  return true
end
function ns.BossTrinketForget(key) if key then store()[specKey(key)] = nil end end
function ns.BossTrinketSaved(key) return key and store()[specKey(key)] or nil end

-- trinkets que mas se usan en este jefe con tu clase y spec (BossTrinkets.lua, de Warcraft Logs). El nombre
-- de Warcraft Logs puede llevar titulo ("Bandalar, Summit Guardian"): vale tambien lo de antes de la coma.
function ns.BossLogsList(name, cls, spec)
  local t = ns.BOSS_TR_LOGS
  if not t or type(name) ~= "string" then return nil end
  local e = t[name]
  if not e then
    for k, v in pairs(t) do -- orden indiferente: un solo nombre encaja
      if string.match(k, "^([^,]+),") == name then e = v end
    end
  end
  return e and e[(cls or "?") .. tostring(spec or 1)] or nil
end

-- recomendacion para un jefe: { ids = {..}, why = "guardado"|"logs"|"tipo"|"terreno" } o nil
function ns.BossTrinketRec(key, ctype, name)
  local s = ns.BossTrinketSaved(key)
  if s and (s.a or s.b) then return { ids = { s.a, s.b }, why = "guardado" } end
  local cls = ns.MyClassLevel and ns.MyClassLevel() or "?"
  local logs = ns.BossLogsList(name, cls, ns.MySpec and ns.MySpec() or 1)
  if logs then
    local a, b = equippedIds()
    local ids, info = {}, {}
    for _, e in ipairs(logs) do
      if #ids < 2 and (e[1] == a or e[1] == b or inBags(e[1])) then ids[#ids + 1] = e[1]; info[#info + 1] = e end
    end
    if #ids > 0 then return { ids = ids, why = "logs", info = info } end
  end
  local t = ctype and CTYPE[ctype]
  local list = t and ns.BOSS_TR_TYPE[t]
  if list then
    local a, b = equippedIds()
    local ids = {}
    for _, id in ipairs(list) do
      if (id == a or id == b or inBags(id)) and #ids < 2 then ids[#ids + 1] = id end
    end
    if #ids > 0 then return { ids = ids, why = "tipo", ctype = t } end
  end
  local here, set = ns.BiomeTrinketsHere(ns.BossBiomes(name))
  if #here > 0 then
    local ids = {}
    for i = 1, math.min(2, #here) do ids[i] = here[i].id end
    return { ids = ids, why = "terreno", biomes = set }
  end
  return nil
end

-- falta algo de la recomendacion por poner?
function ns.BossTrinketMissing(rec)
  if not rec then return false end
  local a, b = equippedIds()
  for _, id in ipairs(rec.ids) do
    if id and id ~= a and id ~= b then return true end
  end
  return false
end

-- pone los de la recomendacion: lo que no se pida se cambia primero. En combate se apunta en la cola.
function ns.BossTrinketApply(rec)
  if not rec then return false end
  local want = {}
  for _, id in ipairs(rec.ids) do if id then want[id] = true end end
  local cur = { [13] = select(1, equippedIds()), [14] = select(2, equippedIds()) }
  local fight = InCombatLockdown and InCombatLockdown()
  local changed = false
  for _, id in ipairs(rec.ids) do
    if id and cur[13] ~= id and cur[14] ~= id then
      local slot = (not (cur[13] and want[cur[13]])) and 13 or ((not (cur[14] and want[cur[14]])) and 14 or nil)
      local e = inBags(id)
      if slot and e then
        if fight then
          ns.TrinketQueue(slot, e)
        else
          local ok, why = ns.TrinketEquip(e, slot)
          if not ok and why then ns.Print(why) end
        end
        cur[slot] = id
        changed = true
      elseif not e then
        ns.Print(L("No tienes en la mochila: ") .. (ns.ItemName and ns.ItemName(id) or ("#" .. id)))
      end
    end
  end
  if fight and changed then ns.Print(L("Trinkets del jefe apuntados: se ponen al salir de combate.")) end
  if ns.UI and ns.UI.TrinketRefresh then pcall(ns.UI.TrinketRefresh) end
  return changed
end

-- ventanita
local P
local WHITE = "Interface\\Buttons\\WHITE8X8"
local function iconOf(id)
  return safe(C_Item and C_Item.GetItemIconByID, id) or safe(GetItemIcon, id) or 134400
end
local function nameList(ids)
  local out = {}
  for _, id in ipairs(ids) do
    if id then out[#out + 1] = "|T" .. iconOf(id) .. ":16|t " .. (ns.ItemName and ns.ItemName(id) or ("#" .. id)) end
  end
  return table.concat(out, "\n")
end

local function button(parent, text, fn)
  local bt = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  bt:SetSize(150, 22)
  bt:SetText(text)
  bt:SetScript("OnClick", fn)
  bt.fn = fn
  return bt
end

local function build()
  if P or not CreateFrame or not UIParent then return end
  P = CreateFrame("Frame", "MascotaGuildBossTrinket", UIParent, "BackdropTemplate")
  P:SetSize(360, 124)
  if P.SetFrameStrata then P:SetFrameStrata("DIALOG") end
  if P.SetBackdrop then
    P:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    P:SetBackdropColor(0.04, 0.04, 0.06, 0.95)
    P:SetBackdropBorderColor(0.85, 0.65, 0.2, 1)
  end
  P:SetMovable(true); P:EnableMouse(true); P:SetClampedToScreen(true)
  P:RegisterForDrag("LeftButton")
  P:SetScript("OnDragStart", function(self) self:StartMoving() end)
  P:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.ui.bossTrPos = { p, rp, x, y }
  end)
  P.head = P:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  P.head:SetPoint("TOPLEFT", P, "TOPLEFT", 10, -8)
  P.body = P:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  P.body:SetPoint("TOPLEFT", P.head, "BOTTOMLEFT", 0, -6)
  P.body:SetWidth(340); P.body:SetJustifyH("LEFT")
  P.close = CreateFrame("Button", nil, P, "UIPanelCloseButton")
  P.close:SetSize(20, 20); P.close:SetPoint("TOPRIGHT", P, "TOPRIGHT", 1, 1)
  P.close:SetScript("OnClick", function() P:Hide() end)
  P.put = button(P, L("Ponerlos"), function()
    ns.BossTrinketApply(P.rec)
    P:Hide()
  end)
  P.put:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 10, 8)
  P.save = button(P, L("Guardar los que llevo"), function()
    if ns.BossTrinketSave(P.key, P.name) then ns.Print(L("Trinkets guardados para ") .. P.name .. ".") end
    P:Hide()
  end)
  P.save:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", -10, 8)
  P:SetScript("OnUpdate", function(self)
    if self.until_ and GetTime() > self.until_ then self:Hide() end
  end)
  local p = ns.db and ns.db.ui and ns.db.ui.bossTrPos
  local ok = type(p) == "table" and p[1] and pcall(P.SetPoint, P, p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
  if not ok then P:ClearAllPoints(); P:SetPoint("CENTER", UIParent, "CENTER", 0, 230) end
  P:Hide()
end
function ns.BossTrinketPopup() return P end

local seen = {} -- [clave] = GetTime() del ultimo aviso
-- al cambiar de objetivo
function ns.BossTrinketCheck()
  if not ns.BossTrinketOn() or not ns.TrinketEquipped then return end
  if not instType() then return end
  local key, name, ctype = ns.BossOf("target")
  if not key then return end
  local now = GetTime()
  if seen[key] and now - seen[key] < 300 then return end
  local rec = ns.BossTrinketRec(key, ctype, name)
  local missing = ns.BossTrinketMissing(rec)
  -- ya llevas lo recomendado: no molesta
  if rec and not missing then seen[key] = now; return end
  seen[key] = now
  build()
  if not P then return end
  P.key, P.name, P.rec = key, name, rec
  P.head:SetText(L("Jefe: ") .. name)
  if rec then
    local why = (rec.why == "guardado") and L("Los que guardaste para este jefe:")
      or (rec.why == "logs" and L("En los registros, los mejores de tu spec llevan aquí (Warcraft Logs):"))
      or (rec.why == "terreno" and (L("Mejoran en este terreno (") .. ns.BiomeText(rec.biomes or ns.CurrentBiomes()) .. "):"))
      or (rec.ctype == "undead" and L("Es no-muerto y tienes un trinket contra ellos:") or L("Es un demonio y tienes un trinket contra ellos:"))
    local list = nameList(rec.ids)
    if rec.why == "logs" then
      local lines = {}
      for _, e in ipairs(rec.info) do
        lines[#lines + 1] = "|T" .. iconOf(e[1]) .. ":16|t " .. (ns.ItemName and ns.ItemName(e[1]) or ("#" .. e[1])) ..
          "  |cffaaaaaa" .. e[2] .. "% " .. L("aquí") .. ", " .. e[3] .. "% " .. L("en otros jefes") .. "|r"
      end
      list = table.concat(lines, "\n")
    end
    P.body:SetText(why .. "\n" .. list)
    P.put:Show()
  else
    P.body:SetText(L("No tienes trinkets guardados para este jefe. Ponte los que quieras usar aquí y pulsa «Guardar los que llevo»: la próxima vez te los recomendará."))
    P.put:Hide()
  end
  P.until_ = now + 30
  P:Show()
end

---------------------------------------------------------------------------
local ev = CreateFrame and CreateFrame("Frame")
if ev then
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_TARGET_CHANGED" }) do
    ev:RegisterEvent(e)
  end
  ev:SetScript("OnEvent", function(_, e)
    if not ns.db then return end
    if e == "PLAYER_TARGET_CHANGED" then pcall(ns.BossTrinketCheck)
    else pcall(ns.RaidZoneUpdate); pcall(ns.BiomeNotice) end
  end)
end

-- al cambiar de zona: si llevas en la mochila un trinket que mejora en este terreno, un aviso en el chat (una vez
-- por zona y sesion). Va con la misma opcion que los trinkets por jefe.
local noticed = {}
function ns.BiomeNotice()
  if not ns.BossTrinketOn() or not ns.RaidZoneOn() then return end
  local zone = clean(safe(GetRealZoneText)) or clean(safe(GetZoneText))
  if type(zone) ~= "string" or zone == "" or noticed[zone] then return end
  local list, here = ns.BiomeTrinketsHere()
  if #list == 0 then return end
  noticed[zone] = true
  local names = {}
  for _, e in ipairs(list) do names[#names + 1] = e.link or e.name end
  ns.Print(L("Terreno: ") .. ns.BiomeText(here) .. ". " .. L("Aquí mejoran trinkets que llevas en la mochila: ") .. table.concat(names, ", "))
end
