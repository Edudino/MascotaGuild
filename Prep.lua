-- Guild Helper - preparacion de raid: que consumibles, encantamientos y durabilidad hay que llevar segun el rol.
-- Todo es local a tu personaje (nada de esto se comparte ni entra en la simulacion de la mascota).
-- Origen de los datos (WoW Forever, contrastados entre fuentes): Method.gg (ids de objeto de Wowhead Forever y comida por rol)
-- y RankedBoost (que lleva cada rol en raid). Los ids no se han podido probar dentro del juego: si un objeto sale
-- como "#numero" tras cargar, el id puede ser erroneo (/mascota prepids los lista).
local ADDON, ns = ...
local L = ns.L

ns.PREP_ROLES = { "tank", "heal", "str", "agi", "hunter", "caster" }
ns.PREP_ROLE_NAMES = {
  tank = "Tanque", heal = "Sanador", str = "Cuerpo a cuerpo (fuerza)", agi = "Cuerpo a cuerpo (agilidad)",
  hunter = "Cazador", caster = "Lanzador de hechizos",
}

-- Cada fila: key, label, kind (flask|elixir|food|oil|potion), ids = cualquiera de estos vale, opt = opcional
local function R(key, label, kind, ids, opt) return { key = key, label = label, kind = kind, ids = ids, opt = opt and true or nil } end

local FOOD_STR = { 250071, 250070 }
local FOOD_AGI = { 250072, 250069 }
local FOOD_INT = { 13935, 13933, 250067, 250066 }
local FOOD_HEAL = { 249870, 249869, 250067, 250066 }
local FOOD_TANK = { 250068, 17222 }

ns.PREP = {
  str = {
    R("flask", "Frasco", "flask", { 13510 }),
    R("el1", "Elixir de fuerza o crítico", "elixir", { 250351, 13452 }),
    R("el2", "Elixir de poder de ataque", "elixir", { 246948 }),
    R("food", "Comida", "food", FOOD_STR),
    R("oil", "Piedra de afilar", "oil", { 18262 }),
    R("pot1", "Poción de poder de ataque", "potion", { 250943 }, true),
    R("pot2", "Poción de curación", "potion", { 13446 }, true),
  },
  agi = {
    R("flask", "Frasco", "flask", { 13510 }),
    R("el1", "Elixir de agilidad o crítico", "elixir", { 13452, 250350 }),
    R("el2", "Elixir de poder de ataque", "elixir", { 246948 }),
    R("food", "Comida", "food", FOOD_AGI),
    R("oil", "Piedra de afilar", "oil", { 18262 }),
    R("pot1", "Poción de poder de ataque", "potion", { 250943 }, true),
    R("pot2", "Poción de curación", "potion", { 13446 }, true),
  },
  hunter = {
    R("flask", "Frasco", "flask", { 13510 }),
    R("el1", "Elixir de agilidad", "elixir", { 13452, 250328 }),
    R("food", "Comida", "food", FOOD_AGI),
    R("pot1", "Poción de poder de ataque", "potion", { 250943 }, true),
    R("pot2", "Poción de curación", "potion", { 13446 }, true),
  },
  caster = {
    R("flask", "Frasco", "flask", { 13512 }),
    R("el1", "Elixir de daño de hechizos", "elixir", { 13454 }),
    R("el2", "Elixir de intelecto", "elixir", { 250337 }),
    R("food", "Comida", "food", FOOD_INT),
    R("oil", "Aceite de mago", "oil", { 20749 }),
    R("pot1", "Poción de maná", "potion", { 13444 }, true),
    R("pot2", "Poción de daño de hechizos", "potion", { 250937 }, true),
  },
  heal = {
    R("flask", "Frasco", "flask", { 13511 }),
    R("el1", "Elixir de sanación", "elixir", { 250333 }),
    R("el2", "Elixir de maná", "elixir", { 250341 }),
    R("el3", "Elixir de intelecto", "elixir", { 250337 }),
    R("food", "Comida", "food", FOOD_HEAL),
    R("oil", "Aceite de maná", "oil", { 20748 }),
    R("pot1", "Poción de maná", "potion", { 13444 }, true),
    R("pot2", "Poción de sanación (jefes duros)", "potion", { 250949 }, true),
  },
  tank = {
    R("flask", "Frasco", "flask", { 13510 }),
    R("el1", "Elixir de salud y armadura", "elixir", { 250329 }),
    R("el2", "Elixir de regeneración de salud", "elixir", { 20004 }),
    R("el3", "Elixir de fuerza", "elixir", { 13453 }),
    R("food", "Comida", "food", FOOD_TANK),
    R("pot1", "Poción de curación", "potion", { 13446 }, true),
    R("pot2", "Poción de armadura", "potion", { 13455 }, true),
  },
}

-- Nombres en español de cada objeto (se usan mientras el juego no ha cargado el suyo)
ns.PREP_NAMES = {
  [13510] = "Frasco de los Titanes", [13511] = "Frasco de sabiduría destilada", [13512] = "Frasco de poder supremo",
  [250351] = "Elixir de Grizzly", [13452] = "Elixir de la mangosta", [250350] = "Elixir de ferocidad", [250328] = "Elixir de astucia",
  [246948] = "Aguafuego destilada", [13454] = "Elixir arcano superior", [250337] = "Elixir del búho",
  [250333] = "Elixir de sanador superior", [250341] = "Elixir de sangre de mago superior", [250329] = "Elixir de la falange",
  [20004] = "Elixir de sangre de trol mayor", [13453] = "Elixir de fuerza bruta", [9264] = "Elixir de poder de las sombras",
  [17708] = "Elixir de poder de escarcha", [250343] = "Elixir de poder de la naturaleza", [13446] = "Poción de sanación mayor",
  [13444] = "Poción de maná mayor", [250937] = "Poción de espectáculo de hechizos mayor", [250943] = "Poción de frenesí mayor",
  [250949] = "Poción de sanador mayor", [13455] = "Poción de escudo de piedra superior", [18262] = "Piedra de afilar elemental",
  [20749] = "Aceite de mago brillante", [20748] = "Aceite de maná brillante",
  [250071] = "Filete de ciervo humeante", [250070] = "Bruscitti de oso", [250072] = "Filete de golpe veloz",
  [250069] = "Flanco al pimienta", [13935] = "Salmón asado", [13933] = "Estofado de langosta", [250067] = "Hachee de murciélago",
  [250066] = "Pamplona volador", [249870] = "Té de sabio", [249869] = "Té soleado", [250068] = "Estofado de tortuga sabroso",
  [17222] = "Salchicha de araña",
}

-- elixir de escuela del lanzador, segun clase y spec (opcional)
local SCHOOL = {
  WARLOCK = { [1] = 9264, [2] = 9264, [3] = 9264 }, PRIEST = { [3] = 9264 }, MAGE = { [3] = 17708 },
  DRUID = { [1] = 250343 }, SHAMAN = { [1] = 250343 },
}

-- rol de preparacion a partir de la clase, la spec (1..4 como en ns.SPEC_NAMES) y el rol del roster (tank/heal/dps)
function ns.PrepRole(cls, spec, rosterRole)
  if rosterRole == "tank" then return "tank" end
  if rosterRole == "heal" then return "heal" end
  spec = tonumber(spec) or 1
  if cls == "WARRIOR" then return (spec == 3) and "tank" or "str" end
  if cls == "PALADIN" then
    if spec == 1 then return "heal" elseif spec == 2 or spec == 4 then return "tank" else return "str" end
  end
  if cls == "HUNTER" then return "hunter" end
  if cls == "ROGUE" then return "agi" end
  if cls == "PRIEST" then return (spec == 3) and "caster" or "heal" end
  if cls == "SHAMAN" then
    if spec == 1 then return "caster" elseif spec == 2 then return "str" else return "heal" end
  end
  if cls == "DRUID" then
    if spec == 1 then return "caster" elseif spec == 2 then return "agi" elseif spec == 4 then return "tank" else return "heal" end
  end
  return "caster" -- mago, brujo y desconocidos
end

-- filas de preparacion para esa clase, spec y rol: copia de la tabla del rol (mas el elixir de escuela si toca)
function ns.PrepRows(cls, spec, role)
  local base = ns.PREP[role] or ns.PREP.caster
  local out = {}
  for i, r in ipairs(base) do out[i] = r end
  if role == "caster" then
    local sid = SCHOOL[cls or ""] and SCHOOL[cls][tonumber(spec) or 1]
    if sid then
      -- va despues de los elixires, antes de la comida
      local pos = 1
      for i, r in ipairs(out) do if r.kind == "elixir" then pos = i + 1 end end
      table.insert(out, pos, R("school", "Elixir de tu escuela de magia", "elixir", { sid }, true))
    end
  end
  return out
end

-- nombre para mostrar de un objeto: el del juego si ya lo tiene; si no, el nuestro
function ns.PrepName(id)
  local n = ns.ItemInfoName and ns.ItemInfoName(id)
  if n then return n, true end
  return L(ns.PREP_NAMES[id] or ("#" .. id)), false
end

-- cuantos hay en las bolsas
local function bagCount(id)
  local n
  if C_Item and C_Item.GetItemCount then local ok, v = pcall(C_Item.GetItemCount, id); if ok then n = v end end
  if n == nil and type(GetItemCount) == "function" then local ok, v = pcall(GetItemCount, id); if ok then n = v end end
  return tonumber(n) or 0
end

local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end

-- nombres de los buffs que tienes puestos (y si alguno es de "bien alimentado")
local function playerAuras()
  local names = {}
  for i = 1, 40 do
    local nm
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
      local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
      if ok and d and notSecret(d.name) then nm = d.name end
      if ok and not d then break end
    elseif type(UnitBuff) == "function" then
      local ok, n = pcall(UnitBuff, "player", i)
      if ok and n and notSecret(n) then nm = n end
      if ok and not n then break end
    else
      break
    end
    if nm then names[nm] = true end
  end
  return names
end

local function useSpellName(id)
  local n
  if C_Item and C_Item.GetItemSpell then local ok, v = pcall(C_Item.GetItemSpell, id); if ok then n = v end end
  if not n and type(GetItemSpell) == "function" then local ok, v = pcall(GetItemSpell, id); if ok then n = v end end
  if type(n) == "string" and n ~= "" and notSecret(n) then return n end
  return ns.ItemInfoName and ns.ItemInfoName(id) or nil
end

local function wellFedNames()
  local set = { ["Well Fed"] = true, ["Bien alimentado"] = true, ["Bien alimentada"] = true }
  if C_Spell and C_Spell.GetSpellName then
    local ok, v = pcall(C_Spell.GetSpellName, 19705)
    if ok and type(v) == "string" and v ~= "" then set[v] = true end
  end
  return set
end

local function weaponOiled()
  if type(GetWeaponEnchantInfo) ~= "function" then return nil end
  local ok, has = pcall(GetWeaponEnchantInfo)
  if not ok then return nil end
  return has and has ~= 0 and has ~= false or false
end

-- estado de cada fila: "active" (puesto), "bag" (lo tienes en las bolsas), "missing". Devuelve lista paralela a rows con
-- { status, id, count } (id = el que tienes en bolsas o el primero de la lista para mostrarlo)
function ns.PrepScan(rows)
  local auras = playerAuras()
  local fed = wellFedNames()
  local oiled = weaponOiled()
  local res = {}
  for i, r in ipairs(rows) do
    local status, showId, count = "missing", r.ids[1] or 0, 0
    for _, id in ipairs(r.ids) do
      local c = bagCount(id)
      if c > 0 and count == 0 then showId, count = id, c end
    end
    if r.kind == "food" then
      for nmf in pairs(fed) do if auras[nmf] then status = "active"; break end end
    elseif r.kind == "oil" then
      if oiled then status = "active" end
    elseif r.kind == "flask" or r.kind == "elixir" or r.kind == "other" then
      for _, id in ipairs(r.ids) do
        local sn = useSpellName(id)
        if sn and auras[sn] then status = "active"; showId = id; break end
      end
    end
    if status ~= "active" and count > 0 then status = "bag" end
    res[i] = { status = status, id = showId, count = count }
  end
  return res
end

-- Encantamientos recomendados por clase y spec (wowtbc.gg, pagina de BiS de cada spec en Forever). Los nombres van en
-- ingles como los da la fuente. Huecos: head, neck, back, chest, wrist, hands, legs, feet, weapon, offhand.
ns.PREP_ENCH_SLOT = { head = 1, neck = 2, back = 15, chest = 5, wrist = 9, hands = 10, legs = 7, feet = 8, weapon = 16, offhand = 17 }
ns.PREP_ENCH_ORDER = { "head", "neck", "back", "chest", "wrist", "hands", "legs", "feet", "weapon", "offhand" }
do
  local function P(t) return t end
  local ARC, VOR = "Arcanum of Focus", "Lesser Arcanum of Voracity"
  local KIT_M, KIT_W = "Mystic Rugged Armor Kit", "Wild Leather Armor Kit"
  local CASTER = P{ head = ARC, neck = "Enchant Necklace - Spell Power", chest = KIT_M, wrist = "Enchant Bracer - Greater Spellpower", hands = KIT_M,
    legs = ARC, feet = KIT_M, weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }
  local HEAL_PRIEST = P{ head = VOR, neck = "Enchant Necklace - Healing Power", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Healing Power",
    hands = KIT_M, legs = VOR, feet = "Enchant Boots - Spirit", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Wisdom" }
  local HEAL_INT = P{ head = VOR, neck = "Enchant Necklace - Healing Power", chest = "Enchant Chest - Major Intellect", wrist = "Enchant Bracer - Healing Power",
    hands = KIT_M, legs = VOR, feet = KIT_M, weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Wisdom" }
  local HEAL_DRUID = P{ head = VOR, neck = "Enchant Necklace - Healing Power", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Spirit",
    hands = KIT_M, legs = VOR, feet = "Enchant Boots - Spirit", weapon = "Enchant Weapon - Mighty Spirit", offhand = "Enchant Off-Hand - Wisdom" }
  local STR = P{ head = VOR, neck = "Enchant Necklace - Strength", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats",
    wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Greater Strength", legs = VOR, feet = "Enchant Boots - Greater Agility",
    weapon = "Enchant Weapon - Crusader" }
  local STR_FURY = P{ head = VOR, neck = "Enchant Necklace - Strength", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats",
    wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Greater Strength", legs = VOR, feet = "Enchant Boots - Greater Agility",
    weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }
  local RET = P{ head = VOR, neck = "Enchant Necklace - Spell Power", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats",
    wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Greater Strength", legs = VOR, feet = "Enchant Boots - Greater Agility",
    weapon = "Enchant Weapon - Crusader" }
  local AGI_2H = P{ head = VOR, neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats",
    wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = VOR, feet = "Enchant Boots - Greater Agility",
    weapon = "Enchant 2H Weapon - Agility" }
  local AGI_MM = P{ head = VOR, neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats",
    wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = VOR, feet = "Enchant Boots - Greater Agility",
    weapon = "Enchant Weapon - Agility", offhand = "Enchant Weapon - Agility" }
  local ROGUE = P{ head = VOR, neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats",
    wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = VOR, feet = "Enchant Boots - Greater Agility",
    weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }
  local TANK_WAR = P{ head = VOR, neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Superior Defense", chest = KIT_W,
    wrist = "Enchant Bracer - Superior Stamina", hands = KIT_W, legs = KIT_W, feet = KIT_W, weapon = "Enchant Weapon - Crusader",
    offhand = "Enchant Shield - Excellent Stamina" }
  local TANK_DRUID = P{ head = VOR, neck = "Enchant Necklace - Strength", back = "Enchant Cloak - Superior Defense", chest = KIT_W,
    wrist = "Enchant Bracer - Superior Stamina", hands = KIT_W, legs = KIT_W, feet = KIT_W, weapon = "Enchant 2H Weapon - Agility" }
  local TANK_PAL = P{ head = ARC, neck = "Enchant Necklace - Spell Power", back = "Enchant Cloak - Agility", chest = KIT_W,
    wrist = "Enchant Bracer - Greater Spellpower", hands = KIT_W, legs = KIT_W, feet = KIT_W, weapon = "Enchant Weapon - Crusader",
    offhand = "Enchant Shield - Excellent Stamina" }
  ns.PREP_ENCH = {
    WARRIOR = { STR, STR_FURY, TANK_WAR },
    PALADIN = { HEAL_INT, TANK_PAL, RET, TANK_PAL },
    HUNTER = { AGI_2H, AGI_MM, AGI_2H, AGI_2H },
    ROGUE = { ROGUE, ROGUE, ROGUE },
    PRIEST = { HEAL_PRIEST, HEAL_PRIEST, CASTER },
    SHAMAN = { CASTER, STR, HEAL_INT },
    MAGE = { CASTER, CASTER, CASTER },
    WARLOCK = { CASTER, CASTER, CASTER },
    DRUID = { CASTER, AGI_2H, HEAL_DRUID, TANK_DRUID },
  }
end

-- Ids de Forever de lo anterior, para ensenar el tooltip al pasar el raton. Salen de los datos de OneForAll - Forever
-- (smoergi, GPL-3.0; Data/Enchants.lua): s = hechizo del encantamiento, i = objeto (kits de armadura y arcanos). No se
-- buscan por nombre porque los nombres de arriba van en ingles y el cliente puede estar en otro idioma.
-- "Lesser Arcanum of Voracity" son 5 objetos con el mismo nombre (uno por estadistica): se ensena el primero con un aviso.
ns.PREP_ENCH_IDS = {
  ["Arcanum of Focus"] = { i = 18330 },
  ["Enchant 2H Weapon - Agility"] = { s = 27837 },
  ["Enchant Boots - Greater Agility"] = { s = 20023 },
  ["Enchant Boots - Spirit"] = { s = 20024 },
  ["Enchant Bracer - Greater Spellpower"] = { s = 1220624 },
  ["Enchant Bracer - Healing Power"] = { s = 23802 },
  ["Enchant Bracer - Superior Agility"] = { s = 1248599 },
  ["Enchant Bracer - Superior Spirit"] = { s = 20009 },
  ["Enchant Bracer - Superior Stamina"] = { s = 20011 },
  ["Enchant Bracer - Superior Strength"] = { s = 20010 },
  ["Enchant Chest - Greater Stats"] = { s = 20025 },
  ["Enchant Chest - Major Intellect"] = { s = 20028 },
  ["Enchant Cloak - Agility"] = { s = 1219587 },
  ["Enchant Cloak - Superior Defense"] = { s = 20015 },
  ["Enchant Gloves - Greater Agility"] = { s = 20012 },
  ["Enchant Gloves - Greater Strength"] = { s = 20013 },
  ["Enchant Necklace - Agility"] = { s = 1249059 },
  ["Enchant Necklace - Healing Power"] = { s = 1249058 },
  ["Enchant Necklace - Spell Power"] = { s = 1249057 },
  ["Enchant Necklace - Strength"] = { s = 1249019 },
  ["Enchant Off-Hand - Wisdom"] = { s = 1219579 },
  ["Enchant Shield - Excellent Stamina"] = { s = 1219581 },
  ["Enchant Weapon - Agility"] = { s = 23800 },
  ["Enchant Weapon - Crusader"] = { s = 20034 },
  ["Enchant Weapon - Insight"] = { s = 1248757 },
  ["Enchant Weapon - Mighty Spirit"] = { s = 23803 },
  ["Enchant Weapon - Revelation"] = { s = 1248805 },
  ["Lesser Arcanum of Voracity"] = { i = 11645, variants = true },
  ["Mystic Rugged Armor Kit"] = { i = 252487 },
  ["Wild Leather Armor Kit"] = { i = 279258 },
}

-- nombre, icono y como ensenar el tooltip de una entrada de ns.PREP_ENCH. nil si no se conoce el id.
function ns.PrepEnchInfo(en)
  local d = ns.PREP_ENCH_IDS[en]
  if not d then return nil end
  if d.i then
    local nm = ns.ItemInfoName and ns.ItemInfoName(d.i)
    return { name = nm or en, loaded = nm ~= nil, icon = ns.ItemIcon and ns.ItemIcon(d.i), item = d.i, quality = ns.ItemQuality and ns.ItemQuality(d.i),
      note = d.variants and true or nil }
  end
  local name, icon
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, inf = pcall(C_Spell.GetSpellInfo, d.s)
    if ok and type(inf) == "table" then name, icon = inf.name, inf.iconID end
  end
  if not name and type(GetSpellInfo) == "function" then
    local ok, nm, _, ic = pcall(GetSpellInfo, d.s)
    if ok then name, icon = nm, ic end
  end
  if name ~= nil and (type(name) ~= "string" or name == "" or not notSecret(name)) then name = nil end
  if icon ~= nil and (not notSecret(icon) or icon == 134400 or icon == 136235) then icon = nil end
  return { name = name or en, loaded = name ~= nil, icon = icon, ench = d.s }
end

-- el hueco lleva encantamiento? true / false, o nil si no hay objeto o no se puede leer
function ns.PrepSlotEnchanted(slot)
  if type(GetInventoryItemLink) ~= "function" then return nil end
  local ok, link = pcall(GetInventoryItemLink, "player", slot)
  if not (ok and type(link) == "string" and notSecret(link)) then return nil end
  local ench = string.match(link, "item:%d+:(%d*)")
  return not (ench == nil or ench == "" or ench == "0")
end

-- huecos que se suelen encantar (id de hueco de inventario)
ns.PREP_ENCHANT_SLOTS = { 1, 2, 5, 7, 8, 9, 10, 15, 16 }

-- equipo: lista de huecos sin encantar, y la durabilidad mas baja (en %) con su hueco. Devuelve nil si no hay API.
function ns.PrepGear()
  if type(GetInventoryItemLink) ~= "function" then return nil end
  local noEnchant = {}
  for _, slot in ipairs(ns.PREP_ENCHANT_SLOTS) do
    local ok, link = pcall(GetInventoryItemLink, "player", slot)
    if ok and type(link) == "string" and notSecret(link) then
      local ench = string.match(link, "item:%d+:(%d*)")
      if ench == nil or ench == "" or ench == "0" then noEnchant[#noEnchant + 1] = slot end
    end
  end
  local lowest, lowSlot
  if type(GetInventoryItemDurability) == "function" then
    for slot = 1, 18 do
      local ok, cur, max = pcall(GetInventoryItemDurability, slot)
      if ok and tonumber(cur) and tonumber(max) and max > 0 then
        local pct = math.floor(cur * 100 / max + 0.5)
        if not lowest or pct < lowest then lowest, lowSlot = pct, slot end
      end
    end
  end
  return noEnchant, lowest, lowSlot
end

-- ids de la tabla que el juego no reconoce (para detectar ids erroneos)
function ns.PrepUnknown()
  local seen, out = {}, {}
  for _, role in ipairs(ns.PREP_ROLES) do
    for _, r in ipairs(ns.PREP[role]) do
      for _, id in ipairs(r.ids) do
        if not seen[id] then
          seen[id] = true
          if not (ns.ItemInfoName and ns.ItemInfoName(id)) then out[#out + 1] = id end
        end
      end
    end
  end
  table.sort(out)
  return out
end
