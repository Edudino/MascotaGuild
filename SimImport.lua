-- Guild Helper - importar del simulador: BiS personalizado, consumibles y encantamientos (y editarlos a mano).
--
-- Un solo texto JSON (lo que da el simulador) puede traer cualquiera de estas partes; se importa lo que venga:
--   gear/equipment.items  17 huecos en el orden de WoWSims ({"id":..,"enchant":..} o {} si esta vacio) -> tu BiS y,
--                         si traen "enchant", tus encantamientos de Preparacion
--   bis                   {"head": 123 o [123, 456, ...]}: el primero es tu BiS; los demas, alternativas para elegir
--   consumables/consumes  lista [{"kind":"flask","ids":[13512],"label":"..","optional":true}] o el ConsumesSpec de
--                         WoWSims (flaskId, foodId, elixirIds, mhImbueId, potions...)
--   enchants              {"head": 2588 o {"enchant":2588,"item":18330,"spell":..,"name":".."}}
-- Ademas "class" (si no es la tuya no se importa) y "spec" (numero 1-4 como en el addon, o el nombre de WoWSims; si
-- falta, la que llevas). Formato completo en IMPORTAR.md.
-- El BiS va por registros BL como siempre (lo ve la guild); consumibles, encantamientos y las alternativas del
-- simulador se guardan solo en tu personaje (ns.cdb), como el resto de Preparacion.
local _, ns = ...
local L = function(...) return ns.L(...) end

---------------------------------------------------------------------------
-- JSON (lo justo: objetos, listas, textos, numeros, true/false/null)
---------------------------------------------------------------------------
local function jsonDecode(s)
  local pos = 1
  local function ws() pos = string.find(s, "[^ \t\r\n]", pos) or (#s + 1) end
  local function err(m) error({ json = m .. " (posicion " .. pos .. ")" }) end
  local value
  local function str()
    pos = pos + 1
    local out = {}
    while true do
      local c = string.sub(s, pos, pos)
      if c == "" then err("texto sin cerrar") end
      if c == '"' then pos = pos + 1; break end
      if c == "\\" then
        local e = string.sub(s, pos + 1, pos + 1)
        local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
        if map[e] then out[#out + 1] = map[e]; pos = pos + 2
        elseif e == "u" then
          local n = tonumber(string.sub(s, pos + 2, pos + 5), 16) or 63
          out[#out + 1] = (n < 256) and string.char(n) or "?"
          pos = pos + 6
        else err("escape no valido") end
      else
        out[#out + 1] = c; pos = pos + 1
      end
    end
    return table.concat(out)
  end
  function value()
    ws()
    local c = string.sub(s, pos, pos)
    if c == "{" then
      pos = pos + 1
      local t = {}
      ws()
      if string.sub(s, pos, pos) == "}" then pos = pos + 1; return t end
      while true do
        ws()
        if string.sub(s, pos, pos) ~= '"' then err("se esperaba una clave") end
        local k = str()
        ws()
        if string.sub(s, pos, pos) ~= ":" then err("se esperaba ':'") end
        pos = pos + 1
        t[k] = value()
        ws()
        local d = string.sub(s, pos, pos)
        pos = pos + 1
        if d == "}" then return t end
        if d ~= "," then err("se esperaba ',' o '}'") end
      end
    elseif c == "[" then
      pos = pos + 1
      local t = {}
      ws()
      if string.sub(s, pos, pos) == "]" then pos = pos + 1; return t end
      while true do
        t[#t + 1] = value()
        ws()
        local d = string.sub(s, pos, pos)
        pos = pos + 1
        if d == "]" then return t end
        if d ~= "," then err("se esperaba ',' o ']'") end
      end
    elseif c == '"' then return str()
    elseif string.sub(s, pos, pos + 3) == "true" then pos = pos + 4; return true
    elseif string.sub(s, pos, pos + 4) == "false" then pos = pos + 5; return false
    elseif string.sub(s, pos, pos + 3) == "null" then pos = pos + 4; return nil
    else
      local num = string.match(s, "^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
      if not num or num == "" then err("valor no valido") end
      pos = pos + #num
      return tonumber(num)
    end
  end
  local ok, res = pcall(function()
    local v = value()
    ws()
    if pos <= #s then err("sobra texto al final") end
    return v
  end)
  if ok then return res end
  return nil, type(res) == "table" and res.json or tostring(res)
end
ns.JsonDecode = jsonDecode

---------------------------------------------------------------------------
-- Huecos y specs
---------------------------------------------------------------------------
-- orden de EquipmentSpec.items de WoWSims (el mismo que exporta /mascota sim)
local SIM_SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local SLOT_BY_NAME = {
  head = 1, neck = 2, shoulder = 3, shoulders = 3, back = 15, cloak = 15, chest = 5, wrist = 9, wrists = 9, hands = 10,
  waist = 6, legs = 7, feet = 8, finger1 = 11, finger2 = 12, ring1 = 11, ring2 = 12, trinket1 = 13, trinket2 = 14,
  mainhand = 16, main_hand = 16, weapon = 16, offhand = 17, off_hand = 17, ranged = 18,
}
-- encantamientos de Preparacion: clave -> hueco (ns.PREP_ENCH_SLOT)
local ENCH_KEY_BY_SLOT = {}
for k, sl in pairs(ns.PREP_ENCH_SLOT or {}) do ENCH_KEY_BY_SLOT[sl] = k end -- orden indiferente: uno por hueco

-- spec del texto: numero 1-4 del addon o el nombre de WoWSims
local SPEC_BY_NAME = {
  WARRIOR = { arms = 1, fury = 2, protection = 3, prot = 3 },
  PALADIN = { holy = 1, protection = 2, prot = 2, retribution = 3, ret = 3, shockadin = 4 },
  HUNTER = { beast_mastery = 1, beastmastery = 1, bm = 1, marksman = 2, marksmanship = 2, survival = 3, survival_melee = 4, melee = 4 },
  ROGUE = { assassination = 1, combat = 2, subtlety = 3 },
  PRIEST = { discipline = 1, holy = 2, holy_disc = 2, shadow = 3 },
  SHAMAN = { elemental = 1, enhancement = 2, restoration = 3, resto = 3 },
  MAGE = { arcane = 1, fire = 2, frost = 3 },
  WARLOCK = { affliction = 1, demonology = 2, destruction = 3 },
  DRUID = { balance = 1, feral = 2, feral_dps = 2, restoration = 3, resto = 3, feral_tank = 4, guardian = 4, bear = 4 },
}
local function resolveSpec(cls, v)
  local n = tonumber(v)
  if n and n >= 1 and n <= 4 then return math.floor(n) end
  if type(v) == "string" then
    local k = string.gsub(string.lower(v), "[%s%-]", "_")
    local t = SPEC_BY_NAME[cls or ""]
    if t and t[k] then return t[k] end
  end
  return nil
end

local function ids(v)
  local out = {}
  if type(v) == "number" then out[1] = math.floor(v)
  elseif type(v) == "table" then
    for _, x in ipairs(v) do
      local n = tonumber(type(x) == "table" and x.id or x)
      if n and n > 0 then out[#out + 1] = math.floor(n) end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Datos propios de tu personaje (Preparacion personalizada y alternativas del simulador)
---------------------------------------------------------------------------
local function store()
  if not ns.cdb then return nil end
  ns.cdb.prepCustom = ns.cdb.prepCustom or {}
  ns.cdb.simBis = ns.cdb.simBis or {}
  return ns.cdb
end

function ns.PrepCustom(spec)
  local db = store()
  return db and db.prepCustom[tostring(spec)] or nil
end

-- la lista personalizada de esa spec; si no hay, se crea copiando la recomendada (para poder editar una fila)
function ns.PrepCustomEnsure(cls, spec, role, part)
  local db = store()
  if not db then return nil end
  local key = tostring(spec)
  local cur = db.prepCustom[key] or {}
  if part~="ench" and not cur.cons then
    cur.cons = {}
    for _, r in ipairs(ns.PrepRows(cls, spec, role or ns.PrepRole(cls, spec))) do
      local cp = {}
      for i, id in ipairs(r.ids) do cp[i] = id end
      cur.cons[#cur.cons + 1] = { label = r.label, kind = r.kind, ids = cp, opt = r.opt }
    end
  end
  if part=="ench" and not cur.ench then
    cur.ench = {}
    local rec = ns.PrepEnchBase(cls, spec)
    for k, en in pairs(rec or {}) do -- orden indiferente: una clave por hueco
      local d = ns.PREP_ENCH_IDS[en] or {}
      cur.ench[k] = { name = en, item = d.i, spell = d.s, enchant=d.effect }
    end
  end
  db.prepCustom[key] = cur
  return cur
end

function ns.PrepCustomReset(spec, part)
  local db = store()
  if not db then return end
  local cur = db.prepCustom[tostring(spec)]
  if not cur then return end
  if part then cur[part] = nil else db.prepCustom[tostring(spec)] = nil end
  if cur.cons == nil and cur.ench == nil then db.prepCustom[tostring(spec)] = nil end
end

-- filas de consumibles: las personalizadas (si las hay) o las recomendadas del rol
function ns.PrepRowsFor(cls, spec, role, useCustom)
  local cur = useCustom and ns.PrepCustom(spec)
  if cur and cur.cons then
    local out = {}
    for i, r in ipairs(cur.cons) do -- (mismo orden que cur.cons: los botones de cada fila usan su posicion)
      out[i] = { key = "c" .. i, label = r.label or "Consumible", kind = r.kind or "other", ids = type(r.ids) == "table" and r.ids or {},
        opt = r.opt and true or nil, custom = true }
    end
    return out, true
  end
  return ns.PrepRows(cls, spec, role), false
end

-- encantamientos: clave de hueco -> nombre (recomendado) o tabla {enchant, item, spell, name} (personalizado)
function ns.PrepEnchFor(cls, spec)
  local cur = ns.PrepCustom(spec)
  if cur and cur.ench then return cur.ench, true end
  return ns.PrepEnchBase(cls, spec), false
end

-- id del encantamiento que lleva el objeto de ese hueco (0 = ninguno), o nil si no hay objeto
function ns.PrepSlotEnchantId(slot)
  if type(GetInventoryItemLink) ~= "function" then return nil end
  local ok, link = pcall(GetInventoryItemLink, "player", slot)
  if not ok or (issecretvalue and issecretvalue(link)) then return nil,"unknown" end
  if link==nil then return nil,"absent" end
  if type(link)~="string" then return nil,"unknown" end
  local field=string.match(link,"item:%d+:([^:|]*)")
  if field=="" then return 0 end
  if not field or not field:match("^%d+$") then return nil end
  return tonumber(field)
end

function ns.EnchantState(slot,en)
  local id,reason=ns.PrepSlotEnchantId(slot)
  if id==nil then
    if reason=="absent" and GetInventoryItemID then
      local ok,v=pcall(GetInventoryItemID,"player",slot)
      if ok and not (issecretvalue and issecretvalue(v)) and v==nil then return "empty" end
    end
    return "unknown"
  end
  if slot==17 or slot==18 then
    local info=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if info and GetInventoryItemID then
      local ok,item=pcall(GetInventoryItemID,"player",slot)
      if ok and not (issecretvalue and issecretvalue(item)) and item then
        local valid,_,_,_,loc=pcall(info,item)
        if valid and not (issecretvalue and issecretvalue(loc)) and
          (loc=="INVTYPE_HOLDABLE" or loc=="INVTYPE_RELIC") then return "empty" end
      end
    end
  end
  if id==0 then return "missing" end
  local want
  if type(en)=="table" then
    want=tonumber(en.enchant)
    if not want and en.spell then
      for _,d in pairs(ns.PREP_ENCH_IDS) do if d.s==en.spell then want=d.effect;break end end
    end
  elseif en then
    local d=ns.PREP_ENCH_IDS[en]
    want=d and d.effect
  end
  if not want or want<=0 then return "unknown" end
  return id==want and "ok" or "other"
end

-- nombre, icono y tooltip de un encantamiento personalizado
function ns.PrepEnchCustomInfo(t)
  if type(t) ~= "table" then return nil end
  local name, icon
  if t.spell then
    if C_Spell and C_Spell.GetSpellInfo then
      local ok, s = pcall(C_Spell.GetSpellInfo, t.spell)
      if ok and type(s) == "table" then name, icon = s.name, s.iconID end
    end
    if not name and type(GetSpellInfo) == "function" then
      local ok, nm, _, ic = pcall(GetSpellInfo, t.spell)
      if ok then name, icon = nm, ic end
    end
  end
  if not name and t.item then name = ns.ItemInfoName and ns.ItemInfoName(t.item); icon = ns.ItemIcon and ns.ItemIcon(t.item) end
  if type(name) ~= "string" or name == "" then name = nil end
  return {
    name = name or t.name or (t.enchant and (L("Encantamiento ") .. t.enchant)) or "?",
    loaded = name ~= nil or t.name ~= nil,
    icon = icon, item = t.item, ench = t.spell, quality = t.item and ns.ItemQuality and ns.ItemQuality(t.item) or nil,
  }
end

-- alternativas del simulador para ese hueco (las que vinieron despues del BiS)
function ns.SimBisAlts(spec, slot)
  local db = store()
  local t = db and (db.simBis[ns.BisPhase()..":"..spec] or db.simBis[tostring(spec)])
  return t and t["s" .. slot] or {}
end

---------------------------------------------------------------------------
-- Consumibles en formato WoWSims (ConsumesSpec) -> filas
---------------------------------------------------------------------------
local function g(t, ...)
  for _, k in ipairs({ ... }) do if t[k] ~= nil then return t[k] end end
end
local function consFromWowsims(c)
  local rows = {}
  local function row(kind, label, list, opt)
    if #list > 0 then rows[#rows + 1] = { kind = kind, label = label, ids = list, opt = opt or nil } end
  end
  row("flask", "Frasco", ids(g(c, "flaskId", "flask_id")))
  for _, id in ipairs(ids(g(c, "elixirIds", "elixir_ids"))) do row("elixir", "Elixir", { id }) end
  row("food", "Comida", ids(g(c, "foodId", "food_id")))
  row("oil", "Piedra o aceite (mano derecha)", ids(g(c, "mhImbueId", "mh_imbue_id", "mhImbue_id")))
  row("oil", "Piedra o aceite (mano izquierda)", ids(g(c, "ohImbueId", "oh_imbue_id", "ohImbue_id")), true)
  local pots, seen = {}, {}
  for _, id in ipairs(ids(g(c, "offensivePotId", "offensive_pot_id"))) do pots[#pots + 1] = id end
  for _, id in ipairs(ids(g(c, "resourcePotId", "resource_pot_id"))) do pots[#pots + 1] = id end
  for _, id in ipairs(ids(g(c, "defensivePotId", "defensive_pot_id"))) do pots[#pots + 1] = id end
  for _, id in ipairs(ids(g(c, "potions"))) do pots[#pots + 1] = id end
  for _, id in ipairs(pots) do if not seen[id] then seen[id] = true; row("potion", "Pocion", { id }, true) end end
  for _, id in ipairs(ids(g(c, "conjuredId", "conjured_id"))) do row("other", "Piedra de salud o similar", { id }, true) end
  for _, id in ipairs(ids(g(c, "extraIds", "extra_ids"))) do row("other", "Otro consumible", { id }, true) end
  return rows
end
local KINDS = { flask = true, elixir = true, food = true, oil = true, potion = true, other = true }
local function consFromList(list)
  local rows = {}
  for _, r in ipairs(list) do
    if type(r) == "table" then
      local l = ids(r.ids or r.id or r.items)
      if #l > 0 then
        local kind = KINDS[r.kind or ""] and r.kind or "other"
        rows[#rows + 1] = { kind = kind, label = type(r.label) == "string" and string.sub(r.label, 1, 60) or nil, ids = l,
          opt = (r.optional or r.opt) and true or nil }
      end
    elseif tonumber(r) then
      rows[#rows + 1] = { kind = "other", ids = { math.floor(tonumber(r)) } }
    end
  end
  return rows
end
local function enchEntry(v)
  if type(v) == "number" then return v > 0 and { enchant = math.floor(v) } or nil end
  if type(v) ~= "table" then return nil end
  local e = { enchant = tonumber(v.enchant or v.id or v.effect), item = tonumber(v.item), spell = tonumber(v.spell),
    name = type(v.name) == "string" and string.sub(v.name, 1, 60) or nil }
  if not (e.enchant or e.item or e.spell) then return nil end
  return e
end

---------------------------------------------------------------------------
-- Importar
---------------------------------------------------------------------------
-- devuelve ok, lineas del resumen (o el motivo si no se ha podido)
function ns.SimImport(text, defSpec)
  if not ns.ready or not ns.S then return false, { L("todavía no está listo") } end
  local data, jerr = jsonDecode(tostring(text or ""):gsub("^%s+", ""))
  if type(data) ~= "table" then return false, { L("El texto no es válido: ") .. tostring(jerr or "?") } end
  if type(data.player) == "table" then
    for k, v in pairs(data.player) do if data[k] == nil then data[k] = v end end -- orden indiferente
  end
  local cls = ns.MyClassLevel()
  if type(data.class) == "string" and cls and string.upper(data.class) ~= cls then
    return false, { L("Ese texto es de otra clase (") .. data.class .. L("): no se importa.") }
  end
  local spec = data.spec ~= nil and resolveSpec(cls, data.spec) or tonumber(defSpec) or ns.MySpec()
  if not spec then return false, { L("No entiendo la spec del texto: ") .. tostring(data.spec) } end
  local names = ns.SPEC_NAMES[cls or ""] or {}
  local report = { L("Spec: ") .. (names[spec] and L(names[spec]) or tostring(spec)) }
  local db = store()

  -- BiS: huecos en orden de WoWSims y/o el mapa "bis"
  local bis, alts, enchFromGear = {}, {}, {}
  local gear = type(data.gear) == "table" and data.gear or (type(data.equipment) == "table" and data.equipment) or nil
  local items = gear and (gear.items or gear)
  if type(items) == "table" then
    for i, it in ipairs(items) do
      local slot = SIM_SLOTS[i]
      if slot and type(it) == "table" then
        local id = tonumber(it.id)
        if id and id > 0 then bis[slot] = math.floor(id) end
        local en = tonumber(it.enchant)
        if en and en > 0 and ENCH_KEY_BY_SLOT[slot] then enchFromGear[ENCH_KEY_BY_SLOT[slot]] = { enchant = math.floor(en) } end
      end
    end
  end
  if type(data.bis) == "table" then
    for k, v in pairs(data.bis) do -- orden indiferente: cada clave es un hueco distinto
      local slot = SLOT_BY_NAME[string.lower(tostring(k))] or tonumber(k)
      local l = ids(v)
      if slot and #l > 0 then
        bis[slot] = l[1]
        local rest = {}
        for i = 2, #l do rest[#rest + 1] = l[i] end
        if #rest > 0 then alts["s" .. slot] = rest end
      end
    end
  end
  local nBis = 0
  for _, slot in ipairs(ns.GEAR_SLOTS) do
    if bis[slot] then
      local ok = ns.SetBis(spec, slot, bis[slot])
      if ok then nBis = nBis + 1 end
    end
  end
  if nBis > 0 then
    report[#report + 1] = L("BiS: ") .. nBis .. L(" huecos puestos (los ve la guild en Guild > BiS).")
    if db then db.simBis[ns.BisPhase()..":"..spec] = alts; ns.InvalidateBis() end
    local nAlt = 0
    for _ in pairs(alts) do nAlt = nAlt + 1 end -- orden indiferente: solo se cuentan
    if nAlt > 0 then report[#report + 1] = L("Alternativas del simulador en ") .. nAlt .. L(" huecos (al elegir el hueco en Guild > BiS).") end
  end

  -- consumibles
  local cons = data.consumables or data.consumes
  local rows
  if type(cons) == "table" then
    if cons[1] ~= nil then rows = consFromList(cons) else rows = consFromWowsims(cons) end
  end
  -- encantamientos: el mapa "enchants" manda sobre los que vengan en el equipo
  local ench = {}
  for k, v in pairs(enchFromGear) do ench[k] = v end -- orden indiferente
  if type(data.enchants) == "table" then
    for k, v in pairs(data.enchants) do -- orden indiferente
      local key = string.lower(tostring(k))
      if ns.PREP_ENCH_SLOT[key] == nil then
        local sl = SLOT_BY_NAME[key] or tonumber(k)
        key = sl and ENCH_KEY_BY_SLOT[sl]
      end
      local e = key and enchEntry(v)
      if e then ench[key] = e end
    end
  end
  local nEnch = 0
  for _ in pairs(ench) do nEnch = nEnch + 1 end -- orden indiferente: solo se cuentan
  if (rows and #rows > 0) or nEnch > 0 then
    local cur = db and (db.prepCustom[tostring(spec)] or {})
    if cur then
      if rows and #rows > 0 then
        for _, r in ipairs(rows) do r.label = r.label or (r.kind == "flask" and "Frasco") or (r.kind == "food" and "Comida") or "Consumible" end
        cur.cons = rows
        report[#report + 1] = L("Consumibles: ") .. #rows .. L(" (Guild > Preparación).")
      end
      if nEnch > 0 then
        cur.ench = ench
        report[#report + 1] = L("Encantamientos: ") .. nEnch .. L(" huecos (Guild > Preparación).")
      end
      db.prepCustom[tostring(spec)] = cur
    end
  end
  if #report == 1 then return false, { L("El texto no trae BiS, consumibles ni encantamientos.") } end
  return true, report
end

-- lo que tienes ahora en esa spec, en el mismo formato (para copiarlo, editarlo a mano o pasarlo al simulador)
function ns.SimExportPlan(spec)
  local cls = ns.MyClassLevel()
  spec = tonumber(spec) or ns.MySpec() or 1
  local me = ns.Me()
  local bis = {}
  for _, slot in ipairs(ns.GEAR_SLOTS) do
    local id = ns.BisItem(ns.S, me, cls, spec, slot)
    if id and id > 0 then
      local name
      for k, sl in pairs(SLOT_BY_NAME) do -- orden indiferente: se queda con el nombre corto canonico
        if sl == slot and (not name or #k < #name or (#k == #name and k < name)) then name = k end
      end
      if slot == 11 then name = "finger1" elseif slot == 12 then name = "finger2" elseif slot == 13 then name = "trinket1"
      elseif slot == 14 then name = "trinket2" elseif slot == 16 then name = "mainhand" elseif slot == 17 then name = "offhand" end
      local l = { id }
      for _, a in ipairs(ns.SimBisAlts(spec, slot)) do l[#l + 1] = a end
      bis[name] = (#l > 1) and l or id
    end
  end
  local role = ns.PrepRole(cls, spec)
  local rows = ns.PrepRowsFor(cls, spec, role, true)
  local cons = {}
  for _, r in ipairs(rows) do
    cons[#cons + 1] = { kind = r.kind, label = L(r.label), ids = r.ids, optional = r.opt and true or nil }
  end
  local ench = {}
  local map = ns.PrepEnchFor(cls, spec) or {}
  for k, en in pairs(map) do -- orden indiferente: el JSON ordena las claves
    if type(en) == "table" then ench[k] = { enchant = en.enchant, item = en.item, spell = en.spell, name = en.name }
    else
      local d = ns.PREP_ENCH_IDS[en] or {}
      ench[k] = { name = en, item = d.i, spell = d.s, enchant=d.effect }
    end
  end
  return ns.JsonEncode({ guildhelper = "plan", v = 1, class = string.lower(cls or ""), spec = spec, bis = bis,
    consumables = cons, enchants = ench })
end
