-- Guild Helper - botin de banda con reservas (SR) y +1
--
-- Reglas de la guild (Sons of Odyn):
--   * 2 reservas por banda y semana; se puede reservar el mismo objeto dos veces (reserva doble, cuenta el mejor de dos dados).
--   * Las reservas se borran solas con el reinicio de bandas de Europa (miercoles 04:00 UTC: Sim.LootWeek).
--   * Un oficial bloquea las reservas al empezar la banda: las que lleguen despues no cuentan.
--   * Orden en cada tirada: reserva > principal (/roll) > secundaria (/roll 99); dentro de cada grupo,
--     menos +1 primero y luego el dado.
--   * +1: solo los objetos ganados en principal sin reserva. Se ponen a cero cuando lo decide un oficial.
--
-- Todo lo compartido va en registros (Sim.lua): LS botin visto en una banda, SR reservas, SK bloqueo, LA adjudicar,
-- LX deshacer, PZ +1 a cero. Lo de este fichero es de cada cliente: leer el botin, recoger las tiradas del chat y
-- darle el objeto al ganador con el maestro despojador.
local ADDON, ns = ...
local L = ns.L

-- devuelve TODO lo que da la funcion: GetInstanceInfo da el id de la instancia en el 8o valor (con solo 6 se perdia y
-- el addon creia que nunca estabas en una banda: no salia la ventanita de reparto)
local function packOk(ok, ...) if ok then return ... end end
local function safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  return packOk(pcall(fn, ...))
end
local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end

local MIN_QUALITY = 3 -- desde azul (raro) se apunta el botin de la banda y se puede repartir

---------------------------------------------------------------------------
-- Semana, banda actual y lectura del estado
---------------------------------------------------------------------------
function ns.LootWeek(t) return ns.Sim.LootWeek(t or GetServerTime()) end

-- Bandas conocidas de antemano (BotinData.lua): cada una tiene un id propio y fijo. La instancia real del juego se
-- asocia a ese id por el nombre (en ingles) o en cuanto se ve un objeto de su lista; la asociacion se guarda en
-- ns.db.raidAlias. Asi todos (en cualquier idioma) apuntan las reservas y el botin con el mismo numero.
local SEED_BY_ID = {}
for _, r in ipairs(ns.RAID_SEED or {}) do SEED_BY_ID[r.id] = r end
local function aliasDB()
  if not ns.db then return {} end
  ns.db.raidAlias = ns.db.raidAlias or {}
  return ns.db.raidAlias
end
local function lowerName(n) return string.lower(tostring(n or "")) end

-- id con el que se apunta una instancia real (o la misma si no es una banda conocida)
function ns.LootCanon(inst, name, ids)
  inst = tonumber(inst)
  if not inst then return nil end
  if SEED_BY_ID[inst] then return inst end
  local al = aliasDB()
  if al[inst] then return al[inst] end
  local found
  if name and notSecret(name) then
    for _, r in ipairs(ns.RAID_SEED or {}) do if lowerName(r.name) == lowerName(name) then found = r.id end end
  end
  for _, id in ipairs(ids or {}) do
    local si = ns.RAID_SEED_ITEM and ns.RAID_SEED_ITEM[tonumber(id)]
    if si then found = si[1] break end
  end
  if not found then
    local rl = ns.S and ns.S.raidLoot and ns.S.raidLoot[tostring(inst)]
    if rl then
      local keys = {}
      for k in pairs(rl.items) do keys[#keys + 1] = tonumber(k) end -- orden indiferente: se ordena
      table.sort(keys)
      for _, id in ipairs(keys) do
        local si = ns.RAID_SEED_ITEM and ns.RAID_SEED_ITEM[id]
        if si then found = si[1] break end
      end
    end
  end
  if found then al[inst] = found; return found end
  return inst
end

-- banda en la que estas (instancia de banda): id con el que se apunta y nombre
local function realRaid()
  local inInst, itype = safe(IsInInstance)
  if not inInst or itype ~= "raid" then return nil end
  local name, _, _, _, _, _, _, instID = safe(GetInstanceInfo)
  if not instID or not notSecret(instID) then return nil end
  return tonumber(instID), (notSecret(name) and name) or ("#" .. tostring(instID))
end
function ns.LootCurrentRaid(ids)
  local inst, name = realRaid()
  if not inst then return nil end
  return ns.LootCanon(inst, name, ids), name
end

-- instancias aprendidas (S.raidLoot) que son en realidad una banda conocida
local function canonOfLearned(k)
  local inst = tonumber(k)
  if not inst then return nil end
  if SEED_BY_ID[inst] then return inst end
  local c = ns.LootCanon(inst)
  return c
end

-- bandas conocidas: las de antemano y las que alguien de la guild ya ha visto, ordenadas por nombre
function ns.LootRaids()
  local S = ns.S
  local list, seen = {}, {}
  for _, r in ipairs(ns.RAID_SEED or {}) do
    list[#list + 1] = { inst = r.id, name = ns.LootRaidName(r.id) }; seen[r.id] = true
  end
  for k, rl in pairs(S and S.raidLoot or {}) do -- orden indiferente: se ordena
    local c = canonOfLearned(k)
    if c and not seen[c] then seen[c] = true; list[#list + 1] = { inst = c, name = rl.name or tostring(k) } end
  end
  local cur, cname = ns.LootCurrentRaid()
  if cur and not seen[cur] then list[#list + 1] = { inst = cur, name = cname } end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

function ns.LootRaidName(inst)
  local seed = SEED_BY_ID[inst]
  local cur, cname = ns.LootCurrentRaid()
  if cur == inst and cname and not string.find(cname, "^#") then return cname end -- en el idioma del juego
  if seed then return L(seed.name) end
  local S = ns.S
  local rl = S and S.raidLoot[tostring(inst)]
  if rl and rl.name and rl.name ~= "" then return rl.name end
  if cur == inst then return cname end
  return "#" .. tostring(inst)
end

-- jefe que suelta un objeto (solo los de las bandas conocidas de antemano)
function ns.LootBossOf(id)
  local si = ns.RAID_SEED_ITEM and ns.RAID_SEED_ITEM[tonumber(id)]
  return si and si[2] or nil
end

-- objetos conocidos de una banda: los de antemano en el orden de los jefes, luego los aprendidos por nombre
function ns.LootItems(inst)
  local S = ns.S
  local list, have = {}, {}
  local seed = SEED_BY_ID[inst]
  if seed then
    for _, b in ipairs(seed.bosses) do
      for _, id in ipairs(b[2]) do if not have[id] then have[id] = true; list[#list + 1] = id end end
    end
  end
  local extra = {}
  local keys = {}
  for k in pairs(S and S.raidLoot or {}) do keys[#keys + 1] = k end -- orden indiferente: se ordena
  table.sort(keys)
  for _, k in ipairs(keys) do
    if canonOfLearned(k) == inst then
      for id in pairs(S.raidLoot[k].items) do -- orden indiferente: se ordena
        id = tonumber(id)
        if id and not have[id] then have[id] = true; extra[#extra + 1] = id end
      end
    end
  end
  table.sort(extra, function(a, b)
    local na, nb = ns.ItemName(a) or "", ns.ItemName(b) or ""
    if na ~= nb then return na < nb end
    return a < b
  end)
  for _, id in ipairs(extra) do list[#list + 1] = id end
  return list
end

-- reservas de la semana de una banda: { [personaje] = { id, id } }
-- una banda puede estar apuntada con dos numeros: el de la lista conocida (BotinData.lua) y el de la instancia real,
-- si alguien reservo o bloqueo antes de que se asociaran (dentro de la banda, sin haber visto botin). Se juntan.
local function canon(inst) return ns.LootCanon(inst) or tonumber(inst) end
local function sameRaidKeys(tbl, inst, week)
  local out = {}
  if not tbl then return out end
  local c = canon(inst)
  local keys = {}
  for key in pairs(tbl) do keys[#keys + 1] = key end -- orden indiferente: se ordena
  table.sort(keys)
  for _, key in ipairs(keys) do
    local ki, kw = string.match(key, "^(%d+):(%d+)$")
    if tonumber(kw) == week and (tonumber(ki) == tonumber(inst) or canon(ki) == c) then out[#out + 1] = key end
  end
  return out
end
ns.LootSameRaidKeys = sameRaidKeys

function ns.ReservesFor(inst, week)
  local S = ns.S
  if not S or not inst then return {} end
  week = week or ns.LootWeek()
  local keys = sameRaidKeys(S.sr, inst, week)
  if #keys <= 1 then return (keys[1] and S.sr[keys[1]]) or {} end
  -- en dos sitios: vale la del numero conocido (canonico) y, si no, la otra
  local out = {}
  local c = canon(inst)
  for _, key in ipairs(keys) do
    for ch, list in pairs(S.sr[key]) do -- orden indiferente: se rellena por personaje
      if not out[ch] or tonumber(string.match(key, "^(%d+):")) == c then out[ch] = list end
    end
  end
  return out
end
-- (lo que acabas de reservar tarda un momento en aplicarse: mientras, vale lo que mandaste, para que dos clics
-- seguidos no se pisen)
local pendingSR = {}
function ns.MyReserves(inst)
  local p = pendingSR[canon(inst)]
  if p and p.week == ns.LootWeek() and GetTime() - p.t < 15 then return p.list end
  return ns.ReservesFor(inst)[ns.Me()] or {}
end
function ns.ReservesLocked(inst, week)
  local S = ns.S
  if not S or not inst then return false end
  return #sameRaidKeys(S.srLock, inst, week or ns.LootWeek()) > 0
end

-- quien ha reservado un objeto esta semana: { { ch, n } } (n = 2 si es reserva doble). inst nil = en cualquier banda
function ns.ReservedBy(id, inst)
  local S = ns.S
  local out = {}
  if not S or not id then return out end
  local week = ns.LootWeek()
  -- Una lista efectiva por personaje y banda, igual que en la vista de guild.
  local raids, seen = {}, {}
  if inst then
    raids[canon(inst)] = true
  else
    for key in pairs(S.sr) do
      local ki, kw = string.match(key, "^(%d+):(%d+)$")
      if tonumber(kw) == week then raids[canon(ki)] = true end
    end
  end
  for raid in pairs(raids) do
    for ch, list in pairs(ns.ReservesFor(raid, week)) do
      local n = 0
      for _, x in ipairs(list) do if x == id then n = n + 1 end end
      if n > 0 and ns.CharInGuild(ch) then
        if seen[ch] then seen[ch].n = math.max(seen[ch].n, n)
        else seen[ch] = { ch = ch, n = n, inst=raid }; out[#out + 1] = seen[ch] end
      end
    end
  end
  table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return (ns.Short(a.ch) or "") < (ns.Short(b.ch) or "") end)
  return out
end

function ns.PlusCounts(inst)
  local S=ns.S
  if not S then return {} end
  if inst==nil then return S.plus or {} end
  local id=canon(inst) or 0
  local bucket=S.raidPlus and S.raidPlus[tostring(id)]
  return bucket and bucket.counts or {}
end
function ns.PlusOf(ch,inst)
  return ns.PlusCounts(inst)[ch] or 0
end

---------------------------------------------------------------------------
-- Acciones (registros)
---------------------------------------------------------------------------
function ns.SetReserves(inst, i1, i2)
  if not inst then return false, L("elige una banda") end
  inst = canon(inst)
  if ns.ReservesLocked(inst) then return false, L("las reservas de esta banda ya están bloqueadas esta semana") end
  -- Limpiar también el identificador real al reconocer una banda. El registro
  -- vacío usa el protocolo existente y solo borra las reservas de este jugador.
  local week, now, me = ns.LootWeek(), ns.Num(GetServerTime()), ns.Me()
  local function write(key, a, b)
    return ns.AddOwn("SR;" .. now .. ";" .. key .. ";" .. week .. ";" .. (a or 0) .. ";" .. (b or 0))
  end
  local stale = {}
  for _, key in ipairs(sameRaidKeys(ns.S and ns.S.sr, inst, week)) do
    local old = tonumber(string.match(key, "^(%d+):"))
    if old ~= inst and ns.S.sr[key][me] then stale[old] = true end
  end
  for old, p in pairs(pendingSR) do
    if old ~= inst and p.week == week and canon(old) == inst and #p.list > 0 then stale[old] = true end
  end
  for old in pairs(stale) do
    if not write(old, 0, 0) then return false, L("No se pudo guardar la reserva.") end
    pendingSR[old] = nil
  end
  if not write(inst, i1, i2) then return false, L("No se pudo guardar la reserva.") end
  local list = {}
  if (i1 or 0) > 0 then list[#list + 1] = i1 end
  if (i2 or 0) > 0 then list[#list + 1] = i2 end
  pendingSR[inst] = { list = list, t = GetTime(), week = ns.LootWeek() }
  return true
end

-- anade una reserva en el primer hueco libre (o reemplaza la segunda si ya hay dos)
function ns.AddReserve(inst, id)
  id = tonumber(id)
  if not id or id <= 0 then return false, L("objeto no válido") end
  local cur = ns.MyReserves(inst)
  local a, b = cur[1] or 0, cur[2] or 0
  if a == 0 then a = id elseif b == 0 then b = id else return false, L("ya tienes 2 reservas: quita una primero") end
  return ns.SetReserves(inst, a, b)
end

function ns.RemoveReserve(inst, idx)
  local cur = ns.MyReserves(inst)
  local list = { cur[1] or 0, cur[2] or 0 }
  list[idx] = 0
  if list[1] == 0 then list[1], list[2] = list[2], 0 end
  return ns.SetReserves(inst, list[1], list[2])
end

local function officerOnly()
  if not ns.ready or ns.ReadOnly() then return false, L("Espera a sincronizar o actualiza el addon.") end
  if not ns.AmOfficer() then return false, L("solo los oficiales") end
  return true
end

function ns.LockReserves(inst, on)
  local ok, e = officerOnly()
  if not ok then return ok, e end
  if not inst then return false, L("elige una banda") end
  local week = ns.LootWeek()
  local targets = {}
  if on then
    -- con el numero conocido (y, si alguien reservo con el de la instancia real, tambien ese)
    local c = canon(inst)
    targets[1] = c
    for _, key in ipairs(sameRaidKeys(ns.S and ns.S.sr, inst, week)) do
      local ki = tonumber(string.match(key, "^(%d+):"))
      if ki ~= c then targets[#targets + 1] = ki end
    end
  else
    -- desbloquear todos los bloqueos de esta banda (con cualquiera de sus numeros)
    for _, key in ipairs(sameRaidKeys(ns.S and ns.S.srLock, inst, week)) do targets[#targets + 1] = tonumber(string.match(key, "^(%d+):")) end
    if #targets == 0 then targets[1] = canon(inst) end
  end
  for _, t in ipairs(targets) do
    if not ns.AddOwn("SK;" .. ns.Num(GetServerTime()) .. ";" .. t .. ";" .. week .. ";" .. (on and "1" or "0") .. ns.RankTag()) then return false, L("No se pudo guardar el reparto.") end
  end
  return true
end

-- kind: "sr" (con su reserva), "ms" (principal, suma +1), "os" (secundaria), "de" (desencantar / banco)
function ns.AwardLoot(inst, id, guid, kind, delivery)
  local ok, e = officerOnly()
  if not ok then return ok, e end
  if not guid then return false, L("no se sabe quién es el ganador") end
  inst=canon(inst) or (ns.RAID_SEED_ITEM[id] or {})[1] or 0
  local stored,ref=ns.AddOwn("LA;" .. ns.Num(GetServerTime()) .. ";" .. (inst or 0) .. ";" .. id .. ";" .. guid .. ";" .. kind .. (delivery and ";" .. delivery or "") .. ns.RankTag())
  if not stored then return false,L("No se pudo guardar el reparto.") end
  return true,nil,ref
end

function ns.PriorityReason(a,b)
  local en=ns.lang=="en"
  if not a then return en and "Manual" or "Manual" end
  if not b then return en and "Only roll" or "Única tirada" end
  if a.rank~=b.rank then return en and "Priority" or "Prioridad" end
  if a.plus~=b.plus then return en and "Fewer +1" or "Menos +1" end
  if a.roll~=b.roll then return en and "Higher roll" or "Mayor tirada" end
  for i=1,math.max(#(a.scores or {}),#(b.scores or {})) do
    if (a.scores or {})[i]~=(b.scores or {})[i] then return en and "Tie-break" or "Desempate" end
  end
  return en and "Tie" or "Empate"
end
local function remember(ref,r,guid)
  if not ref or not ns.db or ns.LootRoll~=r then return end
  local rows=ns.LootSortedRolls()
  local data={ref=ref,item=r.id,who=guid,rolls={}}
  for i,e in ipairs(rows) do
    local copy={name=e.name,class=e.class,roll=e.roll,first=e.first,second=e.second,kind=e.kind,plus=e.plus,rank=e.rank,guid=e.guid,scores={}}
    for j,v in pairs(e.scores or {}) do copy.scores[j]=v end
    data.rolls[i]=copy
  end
  ns.db.lootArchive=ns.db.lootArchive or {}
  local log=ns.db.lootArchive
  log[#log+1]=data
  if #log>100 then table.remove(log,1) end
end
function ns.AwardDetails(a)
  local log=ns.db and ns.db.lootArchive or {}
  for i=#log,1,-1 do
    local e=log[i]
    if e.ref==a.id and e.who==a.who and e.item==a.item then return e.rolls end
  end
end

function ns.UndoAward(ref)
  local ok, e = officerOnly()
  if not ok then return ok, e end
  if not ns.AddOwn("LX;" .. ns.Num(GetServerTime()) .. ";" .. ref .. ns.RankTag()) then return false, L("No se pudo guardar el reparto.") end
  return true
end

-- un oficial suma (+1) o quita (-1) un +1 a un personaje
function ns.AdjustPlusOne(guid, delta, inst)
  local ok, e = officerOnly()
  if not ok then return ok, e end
  delta = math.floor(tonumber(delta) or 0)
  if type(guid) ~= "string" or not string.find(guid, "^Player%-[%w%-]+$") or delta == 0 then return false, L("Elige a alguien.") end
  if delta < 0 and ns.PlusOf(guid,inst or 0) <= 0 then return false, L("No tiene +1.") end
  if not ns.AddOwn("PA;" .. ns.Num(GetServerTime()) .. ";" .. guid .. ";" .. delta .. ";" .. (canon(inst) or 0) .. ns.RankTag()) then return false, L("No se pudo guardar el reparto.") end
  return true
end

function ns.ResetPlusOnes(inst)
  local ok, e = officerOnly()
  if not ok then return ok, e end
  if not ns.AddOwn("PZ;" .. ns.Num(GetServerTime()) .. ";" .. (canon(inst) or 0) .. ns.RankTag()) then return false, L("No se pudo guardar el reparto.") end
  return true
end

---------------------------------------------------------------------------
-- Botin visto en la banda: se comparte para que la lista de reservas se vaya llenando sola
---------------------------------------------------------------------------
local published = {}
local function learn(ids)
  local inst, name = ns.LootCurrentRaid(ids)
  if not inst or not ns.ready or not ns.S then return end
  -- banda conocida de antemano: se apunta una vez la instancia real con uno de sus objetos, para que los demas
  -- (en cualquier idioma) la asocien al entrar sin esperar a ver botin
  local real = realRaid()
  if real and real ~= inst and not ns.S.raidLoot[tostring(real)] and not published["alias:" .. real] then
    for _, id in ipairs(ids) do
      local si = ns.RAID_SEED_ITEM and ns.RAID_SEED_ITEM[id]
      if si and si[1] == inst then
        published["alias:" .. real] = true
        ns.AddOwn("LS;" .. ns.Num(GetServerTime()) .. ";" .. real .. ";" .. ns.Esc(name or "") .. ";" .. id)
        break
      end
    end
  end
  local rl = ns.S.raidLoot[tostring(inst)]
  local new = {}
  for _, id in ipairs(ids) do
    local k = inst .. ":" .. id
    local si = ns.RAID_SEED_ITEM and ns.RAID_SEED_ITEM[id]
    local known = si and si[1] == inst -- ya esta en la lista de antemano: no hace falta mandarlo
    if not known and not published[k] and not (rl and rl.items[tostring(id)]) then published[k] = true; new[#new + 1] = id end
  end
  if #new == 0 then return end
  ns.AddOwn("LS;" .. ns.Num(GetServerTime()) .. ";" .. inst .. ";" .. ns.Esc(name or "") .. ";" .. table.concat(new, ","))
end

local function itemIdOf(link) return type(link) == "string" and notSecret(link) and tonumber(string.match(link, "item:(%d+)")) end

-- Identidad propia por apertura, incluso con dos copias del mismo objeto.
local window
-- Un número de hueco y un objeto pueden repetirse en otro cadáver.
-- Sólo volver a asociarlos cuando WoW identifica un único origen.
local function slotSource(slot)
  local guid, _, extra = safe(GetLootSourceInfo, slot)
  if notSecret(guid) and type(guid) == "string" and guid ~= "" and notSecret(extra) and not extra then
    return guid
  end
end

local function matchesSlot(r)
  if r.invalidSlot or (r.window and r.window ~= window) then return false end
  local link = safe(GetLootSlotLink, r.slot)
  if itemIdOf(link) ~= r.id then return false end
  return not r.source or (slotSource(r.slot) == r.source and link == r.link and r.inst == ns.LootCurrentRaid())
end

function ns.LootDetachedHint(r)
  if not r or not r.detached or r.delivery then return end
  if not r.source then
    return ns.lang=="en" and "Unknown source. Cancel before redistributing." or "Origen sin verificar. Cancela antes de volver a repartir."
  end
  return ns.lang=="en" and "Reopen the original corpse to award loot." or "Reabre el cadáver original para entregar."
end
local function trace(reason, ids)
  local d = ns.RaidPerf
  if not d then return end
  local log = d.loot
  if #log >= 10 then table.remove(log, 1) end
  log[#log + 1] = string.format("+%ds %s %s", math.floor(GetTime() - d.start), reason, ids or "")
end
local function slotQuality(slot, link)
  local _, _, _, fourth, q = safe(GetLootSlotInfo, slot)
  if not notSecret(q) then return nil end
  if type(q) == "boolean" then q = fourth end -- API sin currencyID
  if not notSecret(q) then return nil end
  if not tonumber(q) then
    local _, _, cached = safe((C_Item and C_Item.GetItemInfo) or GetItemInfo, link)
    if notSecret(cached) then q = cached end
  end
  return tonumber(q)
end

function ns.LootWindowItems()
  local out = {}
  local n = safe(GetNumLootItems) or 0
  local incomplete = n == 0
  for slot = 1, n do
    local link = safe(GetLootSlotLink, slot)
    local id = itemIdOf(link)
    if id then
      local q = slotQuality(slot, link)
      if not q then incomplete = true
      elseif q >= MIN_QUALITY then
        out[#out + 1] = { slot = slot, id = id, link = link, q = q, window = window }
      end
    elseif safe(LootSlotHasItem, slot) ~= false then incomplete = true end
  end
  if window and window.first then
    for i, it in ipairs(out) do
      if it.slot == window.first.slot and it.id == window.first.id then
        table.insert(out, 1, table.remove(out, i))
        break
      end
    end
  end
  return out, incomplete
end

function ns.LootQueue()
  local pending, r = {}, ns.LootRoll
  if not window or window ~= ns.lootWindowOpen or not r or r.watch or r.window ~= window then return pending end
  for _, it in ipairs(window.items or {}) do
    if it.slot ~= r.slot or it.id ~= r.id then pending[#pending + 1] = it end
  end
  if window.first then
    for i, it in ipairs(pending) do
      if it.slot == window.first.slot and it.id == window.first.id then
        table.insert(pending, 1, table.remove(pending, i)); break
      end
    end
  end
  return pending
end

function ns.LootPrioritize(r, it)
  if not r or r ~= ns.LootRoll or not window or not it or it.window ~= window or
      not ns.AmOfficer() or not ns.AmMasterLooter() or not ns.IsGuildGroup() then return false end
  for _, candidate in ipairs(ns.LootQueue()) do
    if candidate == it and itemIdOf(safe(GetLootSlotLink, it.slot)) == it.id then
      window.first = it
      ns.LootRefresh()
      return true
    end
  end
  return false
end

---------------------------------------------------------------------------
-- Maestro despojador y tiradas
---------------------------------------------------------------------------
-- /mascota botin: lo que mira el addon para sacar la ventanita de reparto (texto tecnico, sin traducir)
function ns.LootDiag()
  local out = {}
  local getm = (C_PartyInfo and C_PartyInfo.GetLootMethod) or GetLootMethod
  local m, p, r = safe(getm)
  local inInst, itype = safe(IsInInstance)
  local name, _, _, _, _, _, _, instID = safe(GetInstanceInfo)
  local function s(v) if v == nil then return "nil" end if not notSecret(v) then return "(secreto)" end return tostring(v) end
  out[#out + 1] = "metodo=" .. s(m) .. " partyML=" .. s(p) .. " raidML=" .. s(r) .. " umbral=" .. s(safe(GetLootThreshold))
  out[#out + 1] = "maestro despojador=" .. s(ns.AmMasterLooter()) .. " oficial=" .. s(ns.AmOfficer()) .. " rango=" .. s(ns.MyRank()) ..
    " grupo de la guild=" .. s(ns.IsGuildGroup())
  out[#out + 1] = "instancia=" .. s(inInst) .. " tipo=" .. s(itype) .. " id=" .. s(instID) .. " nombre=" .. s(name) ..
    " banda=" .. s((ns.LootCurrentRaid()))
  local items = ns.LootWindowItems()
  out[#out + 1] = "botin abierto=" .. s(ns.lootWindowOpen ~= nil) .. " objetos en el cuerpo (azul o mejor)=" .. #items ..
    " en el cuerpo (todos)=" .. s(safe(GetNumLootItems))
  local u = ns.Comm and ns.Comm.lastUrgent
  out[#out + 1] = "ultima tirada mandada: " .. (u and (u.blocked and "bloqueada (combate o bloqueo del juego)" or
    ("canal=" .. s(u.channel) .. " resultado=" .. s(u.res) .. " ok=" .. s(u.ok))) or "ninguna")
  local m = ns.lastLootMsg
  out[#out + 1] = "ultima tirada recibida: " .. (m and (s(m.sender) .. " tipo=" .. s(m.kind) .. " hace " ..
    math.floor(GetTime() - m.t) .. " s, grupo de la guild=" .. s(m.guild)) or "ninguna") ..
    " · ventanita para tirar activada=" .. s(ns.RollPopupOn and ns.RollPopupOn())
  return out
end

function ns.AmMasterLooter()
  local getm = (C_PartyInfo and C_PartyInfo.GetLootMethod) or GetLootMethod
  local method, pIdx, rIdx = safe(getm)
  if not (method == "master" or method == 2) then return false end
  if rIdx and rIdx ~= 0 then return not not safe(UnitIsUnit, "raid" .. rIdx, "player") end
  return pIdx == 0
end

local function normName(n)
  -- "Nombre Apellido", "Nombre-Apellido" o con "-Reino" al final: se comparan sin espacios ni guiones
  if type(n) ~= "string" or not notSecret(n) then return "" end
  return string.lower((string.gsub(n, "[%s%-']", "")))
end

-- miembros de la banda: { name, guid, unit, key }
local function groupMembers()
  local out = {}
  local raid = safe(IsInRaid)
  local n = raid and (safe(GetNumGroupMembers) or 0) or 0
  local units = {}
  if raid then for i = 1, n do units[#units + 1] = "raid" .. i end
  else units = { "player", "party1", "party2", "party3", "party4" } end
  for _, u in ipairs(units) do
    if safe(UnitExists, u) then
      local name = ns.UnitFullName(u) -- (nombre completo: dos "Juan" no se confunden)
      local guid = safe(UnitGUID, u)
      if type(name) == "string" and notSecret(name) and type(guid) == "string" and notSecret(guid) then
        out[#out + 1] = { name = name, guid = guid, unit = u, key = normName(name) }
      end
    end
  end
  return out
end
ns.LootGroupMembers = groupMembers

-- ¿Grupo de hermandad? Como en el juego (el bonus de guild): al menos la mitad del grupo, sin contarte a ti, es de tu
-- guild. El reparto, la ventanita de tirar y los verdes automaticos solo funcionan asi (en grupos de fuera, no).
function ns.IsGuildGroup()
  if not safe(IsInGroup) then return false end
  local mine = safe(GetGuildInfo, "player")
  if not mine then return false end
  local total, same = 0, 0
  for _, m in ipairs(groupMembers()) do
    if not safe(UnitIsUnit, m.unit, "player") then
      total = total + 1
      local inG = safe(UnitIsInMyGuild, m.unit)
      if inG == nil then inG = (safe(GetGuildInfo, m.unit) == mine) end
      if inG then same = same + 1 end
    end
  end
  return total > 0 and same * 2 >= total
end

-- Quien del grupo es un nombre que da el juego (tirada del chat, candidato del maestro despojador). Puede venir
-- completo ("Juan Lopez", "Juan-Lopez", con o sin reino) o solo con el nombre de pila ("Juan"): en ese caso solo
-- vale si en el grupo hay un unico Juan (si hay dos, no se sabe cual es y no se adivina).
local function firstKey(full) return normName((string.match(full or "", "^([^%s%-]+)")) or "") end
local function matchMember(name, members)
  local k = normName(name)
  if k == "" then return nil end
  for _, m in ipairs(members) do if m.key == k then return m end end
  for _, m in ipairs(members) do
    if m.key ~= "" and string.sub(k, 1, #m.key) == m.key then return m end -- (con el reino detras)
  end
  local found
  for _, m in ipairs(members) do
    if firstKey(m.name) == k then
      if found then return nil, true end -- dos con el mismo nombre de pila: no se adivina
      found = m
    end
  end
  return found
end
ns.LootMatchMember = matchMember

local function memberByName(name) return matchMember(name, groupMembers()) end

-- "Fulano saca 57 (1-100)": patron sacado de la plantilla del juego (RANDOM_ROLL_RESULT)
local rollPat
local function rollPattern()
  if rollPat then return rollPat end
  local tpl = RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
  local p = string.gsub(tpl, "([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
  p = string.gsub(p, "%%s", "(.+)")
  p = string.gsub(p, "%%d", "(%%d+)")
  rollPat = "^" .. p .. "$"
  return rollPat
end

-- tirada en curso (la lleva quien reparte): { inst, id, link, slot, rolls = { [guid] = {...} }, order = {} }
ns.LootRoll = nil

-- repinta la ventanita de reparto (UI_LootPanel.lua) y la pestana si esta abierta
function ns.LootRefresh()
  if ns.LootPanelPaint then pcall(ns.LootPanelPaint) end
  if ns.UI and ns.UI.RefreshWindow and (not ns.UIK or ns.UIK.state.currentTab=="botin") then
    if ns.LightRaid() and ns.UI.QueueWindow then ns.UI.QueueWindow() else pcall(ns.UI.RefreshWindow) end
  end
end

-- canal de la banda para los mensajes de addon de las tiradas
local function groupChan()
  if safe(IsInRaid) then return "RAID" end
  if safe(IsInGroup) then return "PARTY" end
end
ns.LOOT_ROLL_SECS = 60

-- El reintento conserva fecha y token. Nunca se encola para otra banda.
local function repeatLoot(msg, chan, roll, closing)
  local epoch = ns.guildEpoch
  local function retry()
    if epoch ~= ns.guildEpoch or groupChan() ~= chan or not ns.IsGuildGroup() then return end
    if not closing and (ns.LootRoll ~= roll or roll.ended or not ns.AmOfficer()) then return end
    if not closing and string.sub(msg, 1, 4) == "L;t;" and
        (roll.delivery or not ns.AmMasterLooter() or not roll.tie or roll.tie.hi ~= tonumber(string.match(msg, "^L;t;%d+;(%d+)"))) then return end
    ns.Comm.SendNow(msg, chan, nil, ns.PREFIX_LOOT)
  end
  C_Timer.After(1, retry)
  C_Timer.After(2.5, retry)
end

-- Congelar las reservas al abrir. El maestro adjunta un dígito por GUID
-- ordenado, solo interpretable si la lista de jugadores sigue coincidiendo.
local function rosterKey()
  local ids = {}
  for _, member in ipairs(groupMembers()) do ids[#ids+1] = member.guid end
  table.sort(ids)
  return ids, tostring(ns.Hash(table.concat(ids, ",")))
end

local function reserveMap(list)
  local counts = {}
  for _, e in ipairs(list) do counts[e.ch] = e.n end
  return counts
end

local function reservePacket(list)
  local ids, key = rosterKey()
  local counts, digits = reserveMap(list), {}
  for i, guid in ipairs(ids) do digits[i] = tostring(counts[guid] or 0) end
  return ";2;" .. key .. ";" .. table.concat(digits)
end

local function receivedReserves(f, id, inst)
  if f[8] == "2" and f[10] and f[10]:match("^[012]+$") then
    local ids, key = rosterKey()
    if key == f[9] and #ids == #f[10] then
      local list = {}
      for i, guid in ipairs(ids) do
        local n = tonumber(f[10]:sub(i,i))
        if n > 0 then list[#list+1] = { ch=guid, n=n } end
      end
      return list
    end
  end
  return ns.ReservedBy(id, inst)
end

local rollSeen
local function seenKey(sender, token)
  return ns.NameKey(sender) .. ":" .. tostring(token)
end

-- Una excepción al dibujar no debe impedir el anuncio de chat ni perder los dados.
local function showCard(r, info)
  if not ns.RollPopupShow then return end
  if pcall(ns.RollPopupShow, info) then return end
  trace("RollPopup", info.id)
  C_Timer.After(0.15, function()
    if ns.LootRoll ~= r or r.tie or r.ended or r.pending or r.delivery or r.rolls[ns.Me()] then return end
    info.secs = r.deadline - GetTime()
    if info.secs > 0 and not pcall(ns.RollPopupShow, info) then
      ns.Print(ns.lang=="en" and "Roll window unavailable. Use /roll or /roll 99." or
        "No se pudo abrir la tirada. Usa /roll o /roll 99.")
    end
  end)
end

-- El paquete es inmutable: misma hora, mismo token y mismas SR incluso al reanunciar.
-- Los temporizadores de un anuncio anterior quedan invalidados al pulsar Anunciar.
local function sendStart(r)
  local msg, chan = r.startMsg, r.startChan
  if not msg or not ns.Comm or chan ~= groupChan() or r.epoch ~= ns.guildEpoch then return end
  r.attempt = (r.attempt or 0) + 1
  local attempt = r.attempt
  local function send(both)
    local ok = ns.Comm.SendNow(msg, chan, nil, ns.PREFIX_LOOT)
    if both or not ok then
      local compat = ns.Comm.SendNow(msg, chan)
      ok = ok or compat
    end
    return ok
  end
  local sent = send(true)
  local function retry(first)
    if ns.LootRoll ~= r or r.attempt ~= attempt or r.epoch ~= ns.guildEpoch or r.ended or r.tie
        or r.pending or r.delivery or r.invalidSlot or r.deadline - GetTime() < 5
        or groupChan() ~= chan or not ns.AmOfficer() or (r.slot and not ns.AmMasterLooter())
        or not ns.IsGuildGroup() then return end
    local ok = send(false)
    if first or not sent then
      C_Timer.After(first and sent and 2.3 or 1, function() retry(false) end)
    end
    sent = sent or ok
    if not sent and not r.warned then
      r.warned = true
      ns.Print(ns.lang=="en" and "Roll notification blocked. Retrying. Players can use /roll." or
        "Aviso de tirada bloqueado. Reintentando. Se puede tirar con /roll.")
    end
  end
  C_Timer.After(0.2,function() retry(true) end)
end

function ns.LootStartRoll(inst, id, link, slot)
  if ns.LootRoll and ns.LootRoll.delivery then return false end
  local token = math.random(100000, 999999)
  ns.LootRoll = { inst = inst, id = id, link = link or ns.ItemText(id), slot = slot, rolls = {}, order = {}, t = GetTime(), token = token }
  ns.LootRoll.reserves = ns.ReservedBy(id, inst)
  ns.LootRoll.deadline = GetTime() + ns.LOOT_ROLL_SECS
  if slot and window then
    ns.LootRoll.window = window
    ns.LootRoll.source = slotSource(slot)
    if window.first and window.first.slot == slot then window.first = nil end
  end
  trace(L("Tirada"), id)
  -- a toda la banda con el addon le sale la ventanita con botones para tirar (UI_RollPopup.lua)
  local chan = ns.IsGuildGroup() and groupChan()
  if chan and ns.Comm then
    local started = GetServerTime()
    local r, me = ns.LootRoll, ns.MyName()
    r.transferKey = ns.Me() .. ":" .. started .. ":" .. token
    r.startChan, r.epoch = chan, ns.guildEpoch
    r.startMsg = "L;r;" .. id .. ";" .. ns.LOOT_ROLL_SECS .. ";" .. token .. ";" .. (inst or 0) .. ";" .. started .. reservePacket(r.reserves)
    -- Algunos clientes no reciben sus propios mensajes de banda.
    rollSeen = rollSeen or {}
    rollSeen[seenKey(me,token)] = GetTime()
    sendStart(r)
    showCard(r,{id=id,secs=ns.LOOT_ROLL_SECS,token=token,inst=inst,from=me,reserves=r.reserves})
  end
  ns.LootRefresh()
  return ns.LootRoll
end

local function endRollMsg(r)
  if r and ns.RollPopupEnd then ns.RollPopupEnd(r.token) end
  local chan = groupChan()
  if r and r.token and chan and ns.Comm then
    ns.Comm.SendNow("L;e;" .. r.token, chan, nil, ns.PREFIX_LOOT)
    ns.Comm.SendNow("L;e;" .. r.token, chan)
    repeatLoot("L;e;" .. r.token, chan, r, true)
  end
end

-- mensaje de tirada de quien reparte: L;r;objeto;segundos;token;banda;hora[;2;grupo;reservas]  /  L;e;token (se acabo)
function ns.ResetLootGuild()
  window = nil
  pendingSR, rollSeen = {}, nil
  if ns.RollPopupEnd then ns.RollPopupEnd(nil) end
  ns.LootRoll, ns.lootWindowOpen = nil, nil
  ns.LootRefresh()
end
function ns.OnLootMsg(sender, f)
  local function record()
    local guild = ns.IsGuildGroup()
    ns.lastLootMsg = { t = GetTime(), sender = sender, kind = f[2], guild = guild }
    return guild
  end
  rollSeen = rollSeen or {}
  local now = GetTime()
  for k, at in pairs(rollSeen) do if now - at > 300 then rollSeen[k] = nil end end
  local function key(token) return seenKey(sender, token) end
  if f[2] == "r" then
    local id, secs, token, inst, t0 = tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), tonumber(f[6]), tonumber(f[7])
    if not (id and id > 0 and token) or rollSeen[key(token)] then return end -- llega por los dos prefijos: una vez
    if t0 then t0 = math.min(t0, GetServerTime()) end
    local active = ns.LootRoll
    if active and active.watch and active.from == sender and t0 and active.started and t0 < active.started then return end
    if not record() then trace(L("Fuera de grupo de guild")); return end
    rollSeen[key(token)] = now
    secs = math.max(5, math.min(120, secs or 60))
    if t0 then secs = secs - math.max(0, GetServerTime() - t0) end -- si llega tarde, con el tiempo que le queda
    if secs < 5 then trace(L("Tirada caducada"), id); return end
    do
      if ns.RollPopupOn and not ns.RollPopupOn() then trace(L("Aviso desactivado"), id) end
      if inst == 0 then inst = nil end
      local reserves = receivedReserves(f, id, inst)
      local legacy = f[8] ~= "2"
      local card = { id=id, secs=secs, token=token, inst=inst,
        from=sender, reserves=reserves, legacy=legacy }
      -- la ventana de tiradas es publica: cada uno apunta las /roll de la banda (salen en el chat de todos) y la ve
      -- ordenada con reservas y +1 (que estan en el estado compartido), sin los botones de quien reparte
      if not (ns.LootRoll and not ns.LootRoll.watch) then
        ns.LootRoll = { watch = true, inst = inst, id = id, link = ns.ItemText and ns.ItemText(id), rolls = {}, order = {},
          t = GetTime(), deadline = GetTime() + secs, token = token, from = sender, started = t0, reserves=reserves, legacy=legacy }
        local watched = ns.LootRoll
        if C_Timer and C_Timer.After then
          local function expire()
            if ns.LootRoll ~= watched then return end
            local wait = watched.deadline + 30 - GetTime()
            if wait > 0 then C_Timer.After(wait, expire); return end
            ns.LootRoll = nil; ns.LootRefresh()
          end
          C_Timer.After(secs + 30, expire)
        end
        showCard(watched, card)
        ns.LootRefresh()
      end
    end
  elseif f[2] == "t" then
    local r, hi, start = ns.LootRoll, tonumber(f[4]), tonumber(f[5])
    if not r or not r.watch or r.from ~= sender or r.token ~= tonumber(f[3]) or r.ended or r.pending
        or not start or start > GetServerTime() + 2 or GetServerTime() - start >= 30
        or hi ~= (r.tie and r.tie.hi - 1 or 98) or not record() then return end
    ns.LootTieRound(r, hi, math.min(30, 30 - (GetServerTime() - start)))
  elseif f[2] == "p" then
    -- Aviso de entrega pendiente. Solo da contexto al relevo, no anota nada.
    local r = ns.LootRoll
    if not r or not r.watch or r.ended or r.from ~= sender or r.token ~= tonumber(f[3])
        or not r.started or r.pending or not ns.IsGuildGroup() then return end
    local src = memberByName(ns.StripRealm(sender))
    if not src or ns.NameKey(src.name) ~= ns.NameKey(sender) or not ns.IsOfficer(src.guid) or not ({ ms=true, os=true, sr=true, de=true })[f[5]] then return end
    local key = src.guid .. ":" .. r.started .. ":" .. r.token
    if f[6] ~= key then return end
    for _, m in ipairs(groupMembers()) do
      if m.guid == f[4] then
        r.pending = { guid=m.guid, name=m.name, kind=f[5], key=key }
        r.final = ns.LootSortedRolls()
        if ns.RollPopupEnd then ns.RollPopupEnd(r.token, sender) end
        ns.LootRefresh()
        break
      end
    end
  elseif f[2] == "e" then
    local token = tonumber(f[3])
    if not token then return end
    rollSeen[key(token)] = now
    if ns.LootRoll and ns.LootRoll.watch and ns.LootRoll.from ~= sender then return end -- si la de empezar llega despues (por el prefijo de siempre), ya no se abre
    if ns.RollPopupEnd then ns.RollPopupEnd(token, sender) end
    -- la ventana publica se queda unos segundos con el resultado y se cierra
    local r = ns.LootRoll
    if r and r.watch and r.token == token and not r.ended then
      r.final = ns.LootSortedRolls()
      r.ended = true
      ns.LootRefresh()
      if C_Timer and C_Timer.After then
        C_Timer.After(15, function() if ns.LootRoll == r then ns.LootRoll = nil; ns.LootRefresh() end end)
      else ns.LootRoll = nil; ns.LootRefresh() end
    end
  end
end

-- tirar desde la ventanita: principal 1-100, secundaria 1-99
function ns.DoRoll(hi)
  local rr = (C_RandomRoll and C_RandomRoll.RandomRoll) or RandomRoll
  if type(rr) == "function" then local ok, result = pcall(rr, 1, hi); return ok and result ~= false end
  return false
end

local function announce(resend)
  local r = ns.LootRoll
  if not r or r.watch or r.delivery or r.detached or not ns.AmOfficer() then return false end
  if r.tie or r.ended or r.pending or (r.deadline and GetTime() >= r.deadline) then return false end
  if resend and r.startMsg and ns.IsGuildGroup() and (not r.slot or ns.AmMasterLooter()) then sendStart(r) end
  local res = r.reserves or ns.ReservedBy(r.id, r.inst)
  local suffix = " - /roll"
  for _, e in ipairs(res) do
    if e.n > 1 then
      suffix = ns.lang=="en" and " - /roll (x2 = best of two)" or " - /roll (x2 = mejor de dos)"
      break
    end
  end
  local txt
  if #res > 0 then
    local names = {}
    for _, e in ipairs(res) do names[#names + 1] = ns.Short(e.ch) .. (e.n > 1 and " (x2)" or "") end
    txt = r.link .. " SR: " .. table.concat(names, ", ") .. suffix
  else
    txt = r.link .. " - " .. L("Principal /roll, secundaria /roll 99")
  end
  local chan = (safe(IsInRaid) and ((safe(UnitIsGroupLeader, "player") or safe(UnitIsGroupAssistant, "player")) and "RAID_WARNING" or "RAID")) or
    (safe(IsInGroup) and "PARTY") or nil
  if not chan then ns.Print(txt); return true end
  if #txt > 255 then
    local prefix = r.link .. " SR: "
    if #prefix + #suffix > 180 then prefix = "#" .. r.id .. " SR: " end
    local line = prefix
    for _, entry in ipairs(res) do
      local name = ns.Short(entry.ch) .. (entry.n > 1 and " (x2)" or "")
      if #line + #name + 2 + #suffix > 255 then
        if not pcall(SendChatMessage, line .. suffix, chan) then return false end
        line = prefix
      end
      line = line .. (line == prefix and "" or ", ") .. name
    end
    txt = line .. suffix
  end
  return pcall(SendChatMessage, txt, chan) and true or false
end

function ns.LootAnnounce()
  return announce(true)
end

-- tirada del chat del sistema
-- Una instantanea solo para identificar las tiradas del chat. Para dar el
-- objeto o comprobar permisos siempre se consulta la banda en vivo.
local burst
local function rollBurst(r)
  if burst and burst.roll == r then return burst end
  local b = { roll = r, members = groupMembers() }
  if C_Timer and C_Timer.After then
    burst = b
    C_Timer.After(0.1, function()
      if burst ~= b then return end
      burst = nil
      if ns.LootRoll == r and not r.ended and not r.delivery then ns.LootRefresh() end
    end)
  end
  return b
end

-- Una sola alarma por objeto, incluso si toda la banda tira a la vez.
local function checkSeconds(r)
  if ns.LootRoll ~= r or r.ended or r.delivery or r.pending or r.tie then return end
  local t, nextAt, refresh = GetTime()
  for _, guid in ipairs(r.order) do
    local e = r.rolls[guid]
    if e.untilAt and not e.second then
      if t < e.untilAt then
        nextAt = math.min(nextAt or e.untilAt, e.untilAt)
      else
        e.untilAt, refresh = nil, true
        if guid == ns.Me() and (not r.deadline or t < r.deadline) then
          ns.Print(ns.lang=="en" and "Double SR · Only one roll received. Use /roll once more." or "Doble SR · Solo ha llegado un dado. Usa /roll una vez más.")
        end
      end
    end
  end
  if nextAt then C_Timer.After(nextAt-t+0.05, function() checkSeconds(r) end)
  else r.checkingSeconds = nil end
  if refresh and not nextAt then ns.LootRefresh() end
end

function ns.LootOnSystem(msg)
  local r = ns.LootRoll
  if not r or r.ended or r.delivery or r.pending or type(msg) ~= "string" or not notSecret(msg) then return false end
  local who, roll, lo, hi = string.match(msg, rollPattern())
  roll, lo, hi = tonumber(roll), tonumber(lo), tonumber(hi)
  if not who or not roll or lo ~= 1 or not hi or roll < 1 or roll > hi then return false end
  if r.deadline and GetTime() >= r.deadline then return false end
  if r.tie then
    if hi ~= r.tie.hi then return false end
  elseif hi ~= 100 and hi ~= 99 then return false end
  local b = rollBurst(r)
  local m, ambiguous = matchMember(who, b.members)
  local guid = m and m.guid or ("?" .. who)
  if r.tie then
    if not r.tie.waiting[guid] then return false end
    r.tie.waiting[guid] = nil
    r.rolls[guid].scores[r.tie.round] = roll
    if not burst then ns.LootRefresh() end
    return true
  end
  if ambiguous then who = who .. " (?)" end
  local e = r.rolls[guid]
  if e then
    -- Solo los dos primeros /roll 1-100 válidos. Un /roll 99 nunca cambia la elección.
    if e.first and not e.second and hi == 100 then
      e.second, e.roll = roll, math.max(e.first, roll)
    else
      e.again = true
    end
    if not burst then ns.LootRefresh() end
    return true
  end
  e = { guid = guid, name = m and m.name or who, roll = roll, hi = hi }
  -- Una lectura al registrar al participante, nunca por repintado ni por dado.
  if m then
    local _, cls = safe(UnitClass, m.unit)
    if type(cls) == "string" and notSecret(cls) and ns.CLASSES[cls] then e.class = cls end
  end
  r.rolls[guid] = e
  if hi == 100 and not r.legacy then
    r.counts = r.counts or reserveMap(r.reserves or ns.ReservedBy(r.id, r.inst))
    if r.counts[guid] == 2 then
      e.first = roll
      -- Evita entregar o iniciar un desempate entre los dos mensajes del juego.
      e.untilAt = math.min(GetTime()+2, r.deadline or math.huge)
      if not r.checkingSeconds then
        r.checkingSeconds = true
        C_Timer.After(e.untilAt-GetTime()+0.05, function() checkSeconds(r) end)
      end
    end
  end
  r.order[#r.order + 1] = guid
  if not burst then ns.LootRefresh() end
  return true
end

-- tiradas ordenadas: { guid, name, roll, kind ("sr2","sr","ms","os"), plus, again }
function ns.LootSortedRolls()
  local r = ns.LootRoll
  if not r then return {} end
  if r.final then return r.final end
  local res = r.counts or reserveMap(r.reserves or ns.ReservedBy(r.id, r.inst))
  local rank = { sr2 = r.legacy and 1 or 2, sr = 2, ms = 3, os = 4 }
  local out = {}
  for _, g in ipairs(r.order) do
    local e = r.rolls[g]
    local kind = (e.hi == 99) and "os" or "ms"
    if e.hi == 100 and res[g] then kind = (res[g] > 1) and "sr2" or "sr" end
    out[#out + 1] = { guid = g, name = e.name, class = e.class, roll = e.roll, kind = kind, plus = ns.PlusOf(g,r.inst or (ns.RAID_SEED_ITEM[r.id] or {})[1] or 0),
      first = e.first, second = e.second, scores = e.scores, again = e.again, rank = rank[kind] }
  end
  table.sort(out, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.plus ~= b.plus then return a.plus < b.plus end
    if a.roll ~= b.roll then return a.roll > b.roll end
    for i = 1, r.tie and r.tie.round or 0 do
      local x, y = a.scores and a.scores[i] or 0, b.scores and b.scores[i] or 0
      if x ~= y then return x > y end
    end
    return a.name < b.name
  end)
  return out
end

function ns.LootDice(e)
  if e.second then
    return e.first .. "/" .. e.second .. " = " .. e.roll
  end
  if e.first then return e.first .. "/–" end
  return tostring(e.roll)
end

function ns.LootAwaitingSecond(r)
  if not r or not r.checkingSeconds or r.tie or r.ended or r.delivery or r.pending then return false end
  local t = GetTime()
  for _, guid in ipairs(r.order) do
    local e = r.rolls[guid]
    if e.untilAt and not e.second and t < e.untilAt then return true end
  end
  return false
end

-- Los desempates conservan prioridad, +1 y todas las rondas anteriores.
function ns.LootTied(list)
  local first, tied = list[1], {}
  if not first then return tied end
  local r = ns.LootRoll
  for _, e in ipairs(list) do
    if e.rank ~= first.rank or e.plus ~= first.plus or e.roll ~= first.roll then break end
    for i = 1, r.tie and r.tie.round or 0 do
      if (first.scores and first.scores[i]) ~= (e.scores and e.scores[i]) then return tied end
    end
    tied[#tied + 1] = e
  end
  return tied
end

function ns.LootTieWaiting(r)
  return r.tie and next(r.tie.waiting) and GetTime() < r.deadline
end

function ns.LootTieRound(r, hi, seconds)
  if not r or ns.LootRoll ~= r or r.delivery or r.pending or r.ended or ns.LootTieWaiting(r) or ns.LootAwaitingSecond(r) then return false end
  if not r.watch and (not ns.AmOfficer() or not ns.IsGuildGroup() or (r.slot and
      (not ns.AmMasterLooter() or not matchesSlot(r)))) then return false end
  local tied = ns.LootTied(ns.LootSortedRolls())
  if #tied < 2 then return false end
  local limit = r.tie and r.tie.hi - 1 or 98
  if limit < 2 or (hi and hi ~= limit) then return false end
  local t = { hi = limit, round = 99 - limit, waiting = {} }
  local names = {}
  for _, e in ipairs(tied) do
    t.waiting[e.guid] = true
    local entry = r.rolls[e.guid]
    entry.scores = entry.scores or {}
    names[#names + 1] = e.name
  end
  r.tie, r.deadline = t, GetTime() + (seconds or 30)
  if ns.RollPopupEnd then ns.RollPopupEnd(r.token, r.from) end
  if not r.watch then
    local chan = groupChan()
    local msg = "L;t;" .. r.token .. ";" .. limit .. ";" .. GetServerTime()
    ns.Comm.SendNow(msg, chan, nil, ns.PREFIX_LOOT)
    repeatLoot(msg, chan, r)
    local prefix = L("Desempate") .. " /roll " .. limit .. " (30s) "
    local line = prefix
    for _, name in ipairs(names) do
      if #line + #name + 2 > 255 then pcall(SendChatMessage, line, chan); line = prefix end
      line = line .. (line == prefix and "" or ", ") .. name
    end
    if not pcall(SendChatMessage, line, chan) then ns.Print(line) end
  end
  C_Timer.After((seconds or 30) + 0.1, function()
    if ns.LootRoll == r and r.tie == t and not r.delivery then ns.LootRefresh() end
  end)
  ns.LootRefresh()
  return true
end

-- El juego puede aceptar la llamada sin entregar el objeto. Confirmar por separado.
function ns.CanRecoverLoot(r)
  if not r or r ~= ns.LootRoll or not r.watch or r.ended or not r.pending
      or not ns.AmOfficer() or not ns.AmMasterLooter() or not ns.IsGuildGroup() then return false end
  for _, key in ipairs(ns.S and ns.S.deliveryKeys or {}) do
    if key == r.pending.key then return false end
  end
  return true
end

-- El relevo solo registra una entrega verificada manualmente. Nunca usa GiveMasterLoot.
function ns.RecoverLoot(r)
  if not ns.CanRecoverLoot(r) then return false end
  local p = r.pending
  local ok, err, ref = ns.AwardLoot(r.inst, r.id, p.guid, p.kind, p.key)
  if ok then pcall(remember,ref,r,p.guid) end
  if not ok then ns.Print(err); return false end
  r.ended = true
  ns.LootRefresh()
  return true
end

function ns.LootConfirm(roll)
  if not roll or roll ~= ns.LootRoll or not roll.delivery or roll.delivery.busy then return false, L("no hay ninguna tirada") end
  return ns.LootGive(roll.delivery.guid, roll.delivery.kind, roll.delivery)
end
function ns.LootGive(guid, kind, confirmation)
  ns.Comm.LootPriority()
  local r = ns.LootRoll
  if not r or r.watch then return false, L("no hay ninguna tirada") end
  if string.sub(guid, 1, 1) == "?" then return false, L("ese jugador no está en tu banda") end
  if not r.delivery then
    if ns.LootAwaitingSecond(r) then
      return false, ns.lang=="en" and "Waiting for the second roll." or "Esperando el segundo dado."
    end
    local list = ns.LootSortedRolls()
    if ns.LootTieWaiting(r) or #ns.LootTied(list) > 1 then
      return false, L("Resuelve el empate antes de entregar.")
    end
    if r.tie and (not list[1] or list[1].guid ~= guid or list[1].kind ~= kind) then
      return false, L("Solo pueden ganar quienes desempataron.")
    end
  end
  local award = (kind == "sr2") and "sr" or kind
  local ok, e = officerOnly()
  if not ok then return false, e end
  if r.delivery then
    if r.delivery ~= confirmation or r.delivery.guid ~= guid or r.delivery.kind ~= kind or r.delivery.busy then
      return false, L("Confirma la entrega antes de apuntarla.")
    end
  elseif r.slot or r.invalidSlot then
    if r.detached then return false, ns.LootDetachedHint(r) end
    if not ns.lootWindowOpen or not ns.AmMasterLooter() or not ns.IsGuildGroup() or not matchesSlot(r) then
      return false, L("Ha cambiado el botín. Cancela y abre otra tirada.")
    end
    local members = groupMembers()
    for i = 1, 40 do
      local cand = safe(GetMasterLootCandidate, r.slot, i)
      local member = cand and matchMember(cand, members)
      if member and member.guid == guid then
        r.delivery = { guid = guid, kind = kind, busy = true }
        r.final = ns.LootSortedRolls()
        local called, result = pcall(GiveMasterLoot, r.slot, i)
        if not called or result == false then
          r.delivery, r.final = nil, nil
          return false, L("Entrega fallida. No se ha apuntado.")
        end
        r.delivery.busy = nil
        if ns.RollPopupEnd then ns.RollPopupEnd(r.token) end
        trace(L("Pendiente de confirmar"), r.id)
        local chan = groupChan()
        if chan and r.transferKey then
          local msg = "L;p;" .. r.token .. ";" .. guid .. ";" .. award .. ";" .. r.transferKey
          ns.Comm.SendNow(msg, chan, nil, ns.PREFIX_LOOT)
          repeatLoot(msg, chan, r)
        end
        ns.Print(L("Confirma la entrega antes de apuntarla."))
        ns.LootRefresh()
        return true, "pending"
      end
    end
    return false, L("No se encontró al candidato.")
  end
  local ref
  ok, e, ref = ns.AwardLoot(r.inst, r.id, guid, award, r.delivery and r.transferKey)
  if ok then pcall(remember,ref,r,guid) end
  if not ok then return false, e end
  local m
  for _, x in ipairs(groupMembers()) do if x.guid == guid then m = x end end
  local name = (m and m.name) or ns.Short(guid)
  local note = (award == "ms") and L(" (+1)") or ""
  pcall(SendChatMessage, r.link .. " -> " .. name .. note, safe(IsInRaid) and "RAID" or (safe(IsInGroup) and "PARTY") or "SAY")
  trace(L("Confirmado"), r.id)
  endRollMsg(r)
  ns.LootRoll = nil
  ns.LootRefresh()
  return true, r.delivery ~= nil
end

function ns.LootCancelRoll()
  if not ns.LootRoll or ns.LootRoll.watch then return end
  local r = ns.LootRoll
  if r.delivery then
    if r.delivery.busy then return end
    if not r.cancelUntil or GetTime() > r.cancelUntil then
      r.cancelUntil = GetTime() + 8
      ns.Print(L("Entrega pendiente. Pulsa Cancelar otra vez en 8 s para descartarla sin anotarla."))
      return
    end
    trace(L("Entrega descartada"), r.id)
  end
  endRollMsg(r); ns.LootRoll = nil; ns.LootRefresh()
end

---------------------------------------------------------------------------
-- Reparto automatico de los verdes (oficial y maestro despojador): se dan solos a quien se elija
-- (ns.db.ui.lootGreens = true; ns.db.ui.lootGreensTo = nombre, vacio = a ti)
---------------------------------------------------------------------------
function ns.LootGreensOn() return ns.db and ns.db.ui and ns.db.ui.lootGreens == true end
function ns.LootGreensTo() return (ns.db and ns.db.ui and ns.db.ui.lootGreensTo) or ns.MyName() or "" end

function ns.LootGiveGreens()
  if not ns.LootGreensOn() or not ns.AmOfficer() or not ns.AmMasterLooter() or not ns.IsGuildGroup() then return 0 end
  local members = groupMembers()
  local target = matchMember(ns.LootGreensTo(), members)
  if not target then return 0 end
  local given = 0
  local n = safe(GetNumLootItems) or 0
  for slot = n, 1, -1 do
    local link = safe(GetLootSlotLink, slot)
    local _, _, _, _, q = safe(GetLootSlotInfo, slot)
    if itemIdOf(link) and tonumber(q) == 2 then
      for i = 1, 40 do
        local cand = safe(GetMasterLootCandidate, slot, i)
        if not cand then break end
        local m = matchMember(cand, members)
        if m and m.guid == target.guid then
          if pcall(GiveMasterLoot, slot, i) then given = given + 1 end
          break
        end
      end
    end
  end
  return given
end

---------------------------------------------------------------------------
-- Tooltip: quien ha reservado este objeto esta semana
---------------------------------------------------------------------------
function ns.ReserveTooltipLines(id)
  local res = ns.ReservedBy(id)
  if #res == 0 then return nil end
  local names = {}
  for _, e in ipairs(res) do
    names[#names + 1] = ns.Short(e.ch) .. (e.n > 1 and " x2" or "") .. ((ns.PlusOf(e.ch,e.inst) > 0) and (" +" .. ns.PlusOf(e.ch,e.inst)) or "")
  end
  return { ns.TipList("|cfff48cba" .. L("Reservado por:") .. "|r", names) }
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------
function ns.LootStartItem(inst, it)
  if not window or window ~= it.window or not ns.lootWindowOpen or ns.LootRoll or
      not ns.AmMasterLooter() or not ns.AmOfficer() or not ns.IsGuildGroup() or
      inst ~= ns.LootCurrentRaid() or itemIdOf(safe(GetLootSlotLink, it.slot)) ~= it.id or
      (slotQuality(it.slot, it.link) or 0) < MIN_QUALITY then
    ns.LootRefresh()
    return false
  end
  ns.LootStartRoll(inst, it.id, it.link, it.slot)
  announce(false)
  return true
end

local function retireSlot(closing)
  local r = ns.LootRoll
  if not r or not r.slot or r.detached then return end
  r.invalidSlot = true
  -- Cerrar el cuerpo no elimina los dados ni cambia la fecha límite.
  -- Un hueco saqueado de verdad sí termina el reparto.
  if closing and not r.delivery and r.deadline and GetTime() < r.deadline + 30 then
    r.window, r.detached = nil, {}
    local ticket = r.detached
    C_Timer.After(r.deadline + 30 - GetTime(), function()
      if ns.LootRoll == r and r.detached == ticket and not r.delivery then
        endRollMsg(r); ns.LootRoll = nil; ns.LootRefresh()
      end
    end)
    return
  end
  -- Una entrega ya enviada sigue esperando la confirmacion del oficial.
  if not r.delivery then endRollMsg(r); ns.LootRoll = nil end
end

local function scan(w, force)
  if w ~= window then return end
  local items, incomplete = ns.LootWindowItems()
  local ids, keys = {}, {}
  for _, it in ipairs(items) do
    ids[#ids + 1] = it.id
    keys[#keys + 1] = it.slot .. ":" .. it.id
  end
  w.items = items
  local signature = table.concat(keys, ",")
  local changed = signature ~= w.signature
  w.signature = signature
  if changed and #ids > 0 then pcall(learn, ids) end
  local was = ns.lootWindowOpen
  local reason
  if #ids == 0 then reason = incomplete and L("Cargando") or L("Sin objetos válidos")
  elseif not ns.AmMasterLooter() then reason = L("Sin maestro local")
  elseif not ns.AmOfficer() then reason = L("Sin rango de oficial")
  elseif not ns.IsGuildGroup() then reason = L("Fuera de grupo de guild") end
  ns.lootWindowOpen = not reason and w or nil
  local r = ns.LootRoll
  if ns.lootWindowOpen and r and r.detached and r.source and not r.delivery
      and r.inst == ns.LootCurrentRaid() and GetTime() < r.deadline + 30 then
    for _, it in ipairs(items) do
      if it.slot == r.slot and it.id == r.id and it.link == r.link and slotSource(it.slot) == r.source then
        r.window, r.invalidSlot, r.detached = w, nil, nil
        force = true
        break
      end
    end
    if r.detached then incomplete = true end
  end
  if changed or w.reason ~= reason then trace(reason or L("Botín del cuerpo"), signature) end
  w.reason = reason
  if force or was ~= ns.lootWindowOpen or (changed and ns.lootWindowOpen) then ns.LootRefresh() end
  w.incomplete = incomplete
end

local function rescan(w)
  if w.queued or not C_Timer or not C_Timer.After then return end
  w.queued = true
  C_Timer.After(0.08, function()
    w.queued = nil
    if w == window then scan(w, ns.LootRoll ~= nil) end
  end)
end

local rosterDue
local ev = CreateFrame("Frame")
ev:RegisterEvent("LOOT_OPENED")
ev:RegisterEvent("LOOT_CLOSED")
for _, event in ipairs({ "PARTY_LOOT_METHOD_CHANGED", "LOOT_SLOT_CLEARED", "LOOT_SLOT_CHANGED", "LOOT_READY" }) do
  pcall(ev.RegisterEvent, ev, event)
end
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
pcall(ev.RegisterEvent, ev, "START_LOOT_ROLL")
ev:RegisterEvent("CHAT_MSG_SYSTEM")
ev:SetScript("OnEvent", function(_, event, a1)
  if event == "PARTY_LOOT_METHOD_CHANGED" or event == "GROUP_ROSTER_UPDATE" then
    burst = nil
    if window then rescan(window)
    elseif ns.LootRoll then
      if event=="PARTY_LOOT_METHOD_CHANGED" then ns.LootRefresh()
      elseif not rosterDue then
        rosterDue=true
        C_Timer.After(0.1,function()
          rosterDue=nil
          if ns.LootRoll and not window then ns.LootRefresh() end
        end)
      end
    end
  elseif event == "CHAT_MSG_SYSTEM" then
    pcall(ns.LootOnSystem, a1)
  elseif event == "LOOT_OPENED" then
    local previous = ns.lootWindowOpen or ns.LootRoll
    retireSlot(true)
    window, ns.lootWindowOpen = nil, nil
    if not ns.LootCurrentRaid() then
      trace(L("Fuera de banda"))
      if previous then ns.LootRefresh() end
      return
    end
    local w = {}
    window = w
    pcall(ns.LootGiveGreens)
    scan(w, previous ~= nil)
    -- El numero de huecos tambien puede llegar tarde. Nunca repetir entregas.
    if C_Timer and C_Timer.After then
      for _, delay in ipairs({ 0.15, 0.6, 1.5, 3, 5 }) do
        C_Timer.After(delay, function()
          if window == w and (delay <= 0.6 or w.incomplete or (not ns.lootWindowOpen and ns.AmMasterLooter())) then scan(w) end
        end)
      end
    end
  elseif event == "LOOT_SLOT_CLEARED" or event == "LOOT_SLOT_CHANGED" or event == "LOOT_READY" then
    if window then
      ns.Comm.LootPriority()
      local r = ns.LootRoll
      if event == "LOOT_SLOT_CLEARED" and window.first and notSecret(a1) and window.first.slot == a1 then window.first = nil end
      if event == "LOOT_SLOT_CLEARED" and r and r.slot and notSecret(a1) and r.slot == a1 then
        retireSlot()
        ns.LootRefresh()
      end
      rescan(window)
    end
  elseif event == "LOOT_CLOSED" then
    local previous = ns.lootWindowOpen or ns.LootRoll
    window, ns.lootWindowOpen = nil, nil
    retireSlot(true)
    if previous then ns.LootRefresh() end
  elseif event == "START_LOOT_ROLL" then
    if not notSecret(a1) then return end
    local link = safe(GetLootRollItemLink, a1)
    local id = itemIdOf(link)
    if id then pcall(learn, { id }) end
  end
end)
