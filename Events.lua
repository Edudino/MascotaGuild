-- Guild Helper - eventos del juego, registros y recalculo del estado
local ADDON, ns = ...
local L = ns.L
local C = ns.C
local floor, max = math.floor, math.max

ns.parseCache = {}
ns.debug = false

function ns.Debug(msg)
  if ns.debug then ns.Print("|cff888888" .. tostring(msg) .. "|r") end
end

---------------------------------------------------------------------------
-- Almacen de registros
---------------------------------------------------------------------------
local dirty = true
local inc -- ultimo calculo, para el Recompute incremental: { g, snap, n, list, base }
-- puntos de control: copias del estado cada CP_EVERY registros del ultimo calculo. Si llega un registro antiguo (un
-- hueco que se rellena), se sigue desde la copia anterior a el en vez de repasar todo desde la copia compactada.
-- { g, snap, list, pts = { { n, state }, ... } } (pts ordenados por n)
local cps
local CP_EVERY, CP_MAX = 400, 4
local recJob, pendingDeal
local function cancelRecompute()
  if recJob and recJob.h then recJob.h.cancelled = true end
  recJob = nil
  ns.ResetIncremental()
end
-- La primera notificación y las altas/bajas se aplican de inmediato.
-- Una ráfaga del mismo tamaño tiene una lectura final del estado real.
do
  local last,count,epoch,pending
  local function rebuild()
    last,count,epoch=GetTime(),GetNumGuildMembers(),ns.guildEpoch
    ns.UpdateRoster()
    if ns.QueueLootHints then ns.QueueLootHints() end
    ns.ReviewMinVer()
  end
  function ns.RosterEvent()
    if not last or epoch~=ns.guildEpoch or count~=GetNumGuildMembers() or
       GetTime()-last>=0.25 or not ns.LightRaid() then
      pending=nil
      rebuild()
    elseif not pending then
      local token={}
      pending=token
      C_Timer.After(0.25,function()
        if pending~=token then return end
        pending=nil
        if epoch~=ns.guildEpoch then return end
        rebuild()
        if ns.UI and ns.UI.QueueWindow then ns.UI.QueueWindow() end
      end)
    end
  end
end
local rosterPaint -- ultima vez que un cambio de roster repinto la interfaz
local lastRecv = 0 -- ultima vez (GetTime) que llego un registro de otro: para no rehacer todo en plena rafaga
function ns.MarkDirty() dirty = true end

local function parsed(id, payload)
  if ns.GuildOnly() and not ns.GuildSync.Allowed(payload) then return end
  local r = ns.parseCache[id]
  if r == nil then
    r = ns.Sim.Parse(id, payload) or false
    ns.parseCache[id] = r
  end
  return r
end

function ns.ParsedRecord(id, payload) return parsed(id, payload) end

-- Lista ordenada de registros, en cache: solo se rehace del todo si se borran o cambian registros; si solo llegan
-- nuevos se insertan en su sitio (la lista devuelta no se debe modificar).
local sortCache, sortAdded, recVer = nil, {}, 0
function ns.RecordsVersion() return recVer end
local function noteAdded(id)
  recVer = recVer + 1
  if sortCache then sortAdded[#sortAdded + 1] = id end
end
local function dropSortCache()
  recVer = recVer + 1
  sortCache, sortAdded = nil, {}
  ns.GuildSync.Changed()
  if ns.Comm and ns.Comm.InvalidatePrint then ns.Comm.InvalidatePrint() end
end

function ns.SortedRecords(g, minT)
  local cc = sortCache
  if cc and cc.g == g and cc.minT == minT and #sortAdded<128 then
    if #sortAdded == 0 then return cc.list end
    -- Copia estable. Si llega otro registro durante una pausa no perderlo.
    local tk,version,added=ns.activeTick,recVer,sortAdded
    local count=#added
    local src, list = cc.list, {}
    for i = 1, #src do list[i] = src[i]; if tk then tk() end end
    for i=1,count do
      local id=added[i]
      local payload = g.recs[id]
      local r = payload and parsed(id, payload)
      if r and r.t >= minT then
        local lo, hi = 1, #list + 1
        while lo < hi do
          local mid = floor((lo + hi) / 2)
          if ns.Sim.Less(list[mid], r) then lo = mid + 1 else hi = mid end
        end
        table.insert(list, lo, r)
      end
      if tk then tk(true) end
    end
    if version==recVer then
      sortAdded = {}
      sortCache = { g = g, minT = minT, list = list }
    end
    return list
  end
  local v0 = recVer
  local list = {}
  local tk = ns.activeTick
  if tk then
    -- dentro de un trabajo repartido: primero las claves (otros registros pueden llegar mientras se cede el turno)
    local ids, n = {}, 0
    for id in pairs(g.recs) do n = n + 1; ids[n] = id end
    for i = 1, n do
      local payload = g.recs[ids[i]]
      if payload then
        local r = parsed(ids[i], payload)
        if r and r.t >= minT then list[#list + 1] = r end
      end
      tk()
    end
  else
    for id, payload in pairs(g.recs) do
      local r = parsed(id, payload)
      if r and r.t >= minT then list[#list + 1] = r end
    end
  end
  ns.SortList(list, ns.Sim.Less)
  if recVer == v0 then sortCache = { g = g, minT = minT, list = list }; sortAdded = {} end
  return list
end

-- borra los registros anteriores al dia (repartido en fotogramas); after() se llama al acabar
function ns.PruneBefore(g, day, after)
  dropSortCache()
  ns.RunSliced(function(tick)
    local ids, n = {}, 0
    for id in pairs(g.recs) do n = n + 1; ids[n] = id end
    for i = 1, n do
      local id = ids[i]
      local payload = g.recs[id]
      if payload then
        local t = ns.RecTime(payload)
        if not t or t < day then
          g.recs[id] = nil
          ns.parseCache[id] = nil
          -- si la copia compactada no lo incluye (llego despues de hacerla), no se usa pero se guarda para reenviarlo:
          -- si se borraba, quien no lo tuviera se quedaba sin el para siempre (y el autor seguia diciendo que existe)
          local a, sq = string.match(id, "^(.+)#(%d+)$")
          if t and a and tonumber(sq) > ((g.snap and g.snap.seqAt and g.snap.seqAt[a]) or 0) then
            g.skip = g.skip or {}
            g.skip[id] = true
            g.old = g.old or {}
            if not g.old[id] and (g.oldN or 0) < 3000 then
              g.old[id] = { p = payload, t = GetServerTime() }
              g.oldN = (g.oldN or 0) + 1
            end
          end
        end
      end
      tick()
    end
    if g.unk then
      for id, u in pairs(g.unk) do if (u.t or 0) < day then g.unk[id] = nil; g.unkN = (g.unkN or 1) - 1 end end
    end
  end, function() dropSortCache(); if after then after() end end, nil, nil, true, "Sync.Prune")
end

-- el texto de un registro, tanto si se usa como si se guardo sin entenderlo (para reenviarlo)
function ns.RawPayload(g, id)
  local p = g.recs[id]
  if p then return p end
  local u = (g.unk and g.unk[id]) or (g.old and g.old[id])
  return u and u.p or nil
end

-- registros anteriores a la copia compactada que se guardan solo para reenviarlos: a los 4 dias se olvidan
function ns.PruneOld()
  local g = ns.G()
  if not g or not g.old then return end
  local now_ = GetServerTime()
  for id, u in pairs(g.old) do -- orden indiferente
    if now_ - (u.t or 0) > 4 * 86400 then g.old[id] = nil; g.oldN = (g.oldN or 1) - 1 end
  end
  if not next(g.old) then g.old, g.oldN = nil, nil end
end

-- registros guardados sin entender: con una version nueva puede que ya se entiendan; los de hace mas de 4 dias se
-- olvidan
function ns.RetryUnknown()
  local g = ns.G()
  if not g or not g.unk then return 0 end
  local ids = {}
  for id in pairs(g.unk) do ids[#ids + 1] = id end
  table.sort(ids)
  local now_, n = GetServerTime(), 0
  for _, id in ipairs(ids) do
    local u = g.unk[id]
    if ns.Sim.Parse(id, u.p) then
      g.unk[id] = nil; g.unkN = (g.unkN or 1) - 1
      if g.skip then g.skip[id] = nil end
      if ns.StoreRecord(id, u.p, true) then n = n + 1 end
    elseif now_ - (u.t or 0) > 4 * 86400 then
      g.unk[id] = nil; g.unkN = (g.unkN or 1) - 1
    end
  end
  if not next(g.unk) then g.unk, g.unkN = nil, nil end
  ns.PruneOld()
  return n
end

-- guarda un registro (propio o recibido). Devuelve true si es nuevo.
-- registros de otros que no se han guardado y por que (para /mascota debug)
ns.rejects = { parse = 0, futuro = 0, last = {} }
local function noteReject(why, id, payload)
  local rj = ns.rejects
  rj[why] = (rj[why] or 0) + 1
  local lst = rj.last
  lst[#lst + 1] = why .. " " .. id .. " " .. string.sub(payload or "", 1, 40)
  if #lst > 4 then table.remove(lst, 1) end
end

function ns.StoreRecord(id, payload, remote)
  if (ns.GuildOnly() or (remote and ns.ToolsSync())) and not ns.GuildSync.Allowed(payload) then return false end
  local g = ns.G()
  if not g then return false end
  local old = g.recs[id]
  if old then
    -- arreglo: antes las listas con comas (profesiones, equipo) llegaban cortadas en los paquetes.
    -- Si llega la version completa de un registro que tenemos cortado, se cambia por la buena.
    local kind = string.match(old, "^(%a+);")
    local function extends(a, b)
      return (kind == "PF" or kind == "EQ") and string.sub(a, 1, #b + 1) == b .. ","
    end
    if remote and extends(old, payload) then
      if ns.Comm.RepairSend then ns.Comm.RepairSend(id, old) end
      return false
    end
    if remote and extends(payload, old) then
      local r2 = ns.Sim.Parse(id, payload)
      if r2 then g.recs[id] = payload; ns.parseCache[id] = r2; dropSortCache(); dirty = true; return true end
    end
    -- mismo numero de registro con otro contenido (dos copias distintas de la misma jugada, p. ej. tras
    -- un cierre del juego que no guardo los datos): gana siempre la misma en todos los PCs (la de hora
    -- mas antigua; si empatan, la de menor texto), asi todos terminan igual cuando se cruzan
    if remote and payload ~= old then
      ns.idConflicts = (ns.idConflicts or 0) + 1
      ns.idConflictLast = ns.idConflictLast or {}
      local lst = ns.idConflictLast
      lst[#lst + 1] = id .. " tenia " .. string.sub(old, 1, 40) .. " / llega " .. string.sub(payload, 1, 40)
      if #lst > 3 then table.remove(lst, 1) end
      local to, tn = ns.RecTime(old), ns.RecTime(payload)
      if to and tn and (tn < to or (tn == to and payload < old)) then
        local r3 = ns.Sim.Parse(id, payload)
        if r3 then g.recs[id] = payload; ns.parseCache[id] = r3; dropSortCache(); dirty = true; return true end
      elseif ns.Comm.RepairSend then
        ns.Comm.RepairSend(id, old) -- la mia gana: se la mando a quien tenga la otra
      end
    end
    return false
  end
  local r = ns.Sim.Parse(id, payload)
  if not r then
    -- un registro de otro que esta version no acepta no se guarda, pero tampoco puede dejar un hueco para siempre
    -- ("Sincronizando" eterno): se anota como saltado (todas las copias con el mismo codigo hacen lo mismo)
    if remote then
      noteReject("parse", id, payload)
      local ra, rs = string.match(id, "^(.+)#(%d+)$")
      rs = tonumber(rs)
      if ra and rs then
        g.skip = g.skip or {}
        g.skip[id] = true
        -- se guarda tal cual (sin usarlo): asi se puede reenviar a quien lo pida (si no, a los demas les faltaria
        -- para siempre y nunca coincidiriamos) y, al actualizar el addon, se vuelve a probar (ns.RetryUnknown)
        g.unk = g.unk or {}
        if not g.unk[id] and (g.unkN or 0) < 3000 then
          g.unk[id] = { p = payload, t = GetServerTime() }
          g.unkN = (g.unkN or 0) + 1
        end
        if rs > (g.maxSeq[ra] or 0) then g.maxSeq[ra] = rs end
        ns.UpdateContig(g, ra)
      end
    end
    return false
  end
  if r.t > GetServerTime() + 900 then
    if remote then noteReject("futuro", id, payload) end
    return false
  end
  local snapDay = g.snap and g.snap.day or 0
  if r.s > (g.maxSeq[r.a] or 0) then g.maxSeq[r.a] = r.s end
  if r.t < snapDay then
    g.skip = g.skip or {}
    g.skip[id] = true
    -- se guarda tal cual (sin usarlo): quien no lo tenga lo necesita para cerrar el hueco. Si no se pudiera
    -- reenviar, a quien le faltara se quedaria en "Sincronizando" para siempre (nadie mas que el lo tendria)
    g.old = g.old or {}
    if not g.old[id] and (g.oldN or 0) < 3000 then
      g.old[id] = { p = payload, t = GetServerTime() }
      g.oldN = (g.oldN or 0) + 1
    end
    ns.UpdateContig(g, r.a)
    return false
  end
  local base = g.snap and g.snap.seqAt and g.snap.seqAt[r.a] or 0
  if r.s <= base then return false end
  g.recs[id] = payload
  if ns.GuildSync.Allowed(payload) then ns.GuildSync.Changed() end
  noteAdded(id)
  ns.parseCache[id] = r
  ns.UpdateContig(g, r.a)
  dirty = true
  if remote then lastRecv = GetTime() end
  if remote and ns.OnRemoteRecord then ns.OnRemoteRecord(r) end
  return true
end

local function addRaw(g, me, payload)
  local s = (g.maxSeq[me] or 0) + 1
  local id = me .. "#" .. s
  if ns.StoreRecord(id, payload, false) then
    ns.Comm.BroadcastRecord(id, payload)
    return true
  end
  return false
end

-- antes que nada, cada personaje publica su nombre (registro I) para que los
-- demas puedan mostrarlo: la identidad interna es el GUID
-- cada cuenta tiene un identificador propio (lo comparten todos sus personajes,
-- porque los datos del addon son por cuenta)
-- La cuenta sale del BattleTag (igual en cualquier PC y no se cambia editando archivos).
-- Si Battle.net no responde, se usa la guardada (o una al azar la primera vez).
local bnetAcct
local function bnetAccount()
  if bnetAcct then return bnetAcct end
  if not BNGetInfo then return nil end
  local ok, _, tag = pcall(BNGetInfo)
  if not ok or type(tag) ~= "string" or tag == "" or (issecretvalue and issecretvalue(tag)) then return nil end
  bnetAcct = string.format("A-%08x", ns.Hash("MascotaGuild:bnet:" .. tag))
  return bnetAcct
end

function ns.AccountId()
  if not ns.db then return nil end
  local bn = bnetAccount()
  if bn then
    if ns.db.account ~= bn then
      ns.db.oldAccount = ns.db.account
      ns.db.account = bn
    end
    return bn
  end
  if not ns.db.account then
    local seed = tostring(ns.Me()) .. ":" .. tostring(GetTime()) .. ":" .. tostring(GetServerTime()) .. ":" .. tostring(math.random(1, 1000000))
    ns.db.account = string.format("A-%08x", ns.Hash(seed))
  end
  return ns.db.account
end

-- before: hora del primer registro que va detras. El nombre tiene que ir ANTES que todo lo demas de ese personaje: si
-- no, lo que se calcula con sus registros (logros, album, avisos) sale como "Alguien" (pasaba con quien instalaba el
-- addon por primera vez: lo que hacia antes de terminar de cargar se guardaba con su hora y el nombre salia despues).
function ns.EnsureIdentity(before)
  if not ns.ready then return end
  local g, me, name, acct = ns.G(), ns.Me(), ns.MyName(), ns.AccountId()
  if not g or not me or not name or not acct then return end
  g.idSent = g.idSent or {}
  local sig = name .. "|" .. acct
  if g.idSent[me] == sig then return end
  local t = GetServerTime()
  if before and before <= t then t = before - 1 end
  if addRaw(g, me, "I;" .. ns.Num(t) .. ";" .. ns.Esc(name) .. ";" .. acct) then g.idSent[me] = sig
  elseif t < GetServerTime() and addRaw(g, me, "I;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(name) .. ";" .. acct) then
    g.idSent[me] = sig -- (si la hora de antes no se acepta, p. ej. es anterior a la copia compactada, con la de ahora)
  end
end

-- Arreglo para quien ya tiene el nombre detras de sus primeros registros (versiones anteriores a la 1.60.2): manda
-- otra vez su nombre con la hora de antes del primero. Al recalcular, lo de entonces (logros, album) sale con su nombre.
function ns.FixLateIdentity()
  local g, me, name, acct = ns.G(), ns.Me(), ns.MyName(), ns.AccountId()
  if not g or not me or not name or not acct then return false end
  g.idFix = g.idFix or {}
  if g.idFix[me] then return false end
  local pre = me .. "#"
  local firstI, firstOther
  for id, p in pairs(g.recs) do
    if string.sub(id, 1, #pre) == pre then
      local t = ns.RecTime(p)
      if t then
        if string.sub(p, 1, 2) == "I;" then
          if not firstI or t < firstI then firstI = t end
        elseif not firstOther or t < firstOther then firstOther = t end
      end
    end
  end
  g.idFix[me] = true
  if firstI and firstOther and firstI > firstOther then
    return addRaw(g, me, "I;" .. ns.Num(firstOther - 1) .. ";" .. ns.Esc(name) .. ";" .. acct)
  end
  return false
end

-- clave de jugador (cuenta) de un personaje; sin argumento, la tuya
function ns.MyKey()
  local S = ns.S
  local me = ns.Me()
  return (S and S.acct and me and S.acct[me]) or ns.AccountId() or me
end
function ns.PlayerOf(g)
  local S = ns.S
  return (S and S.acct and S.acct[g]) or g
end

-- ¿Sigue en la guild? Solo para mostrar (rankings, roster, selectores, tooltip): la simulacion no lo usa porque la
-- lista de la guild es de cada uno. Si la lista no esta cargada, todos cuentan (mejor de mas que quitar a alguien).
local inSet, inSetFor, inSetS
local function guildKnown() return IsInGuild and IsInGuild() and ns.rosterInfo and next(ns.rosterInfo) ~= nil end
function ns.CharInGuild(g)
  if not g or not guildKnown() or g == ns.Me() then return true end
  return ns.rosterInfo[g] ~= nil
end
-- un jugador (cuenta) sigue si alguno de sus personajes sigue
function ns.PlayerInGuild(a)
  if not a or not guildKnown() then return true end
  if ns.SamePlayer(a, ns.MyKey and ns.MyKey()) or a == ns.Me() then return true end
  local t = GetTime and GetTime() or 0
  if inSetFor ~= ns.rosterInfo or inSetS ~= ns.S or t - (ns._inSetT or 0) > 10 then
    inSet, inSetFor, inSetS, ns._inSetT = {}, ns.rosterInfo, ns.S, t
    for g in pairs(ns.rosterInfo) do inSet[g] = true; inSet[ns.PlayerOf(g)] = true end -- orden indiferente
  end
  return inSet[a] == true
end

-- tus personajes conocidos (de esta cuenta)
function ns.MyChars()
  local S, key = ns.S, ns.MyKey()
  local list = {}
  if not S then return list end
  for g, a in pairs(S.acct) do
    if a == key then list[#list + 1] = { g = g, name = S.names[g] or "?", isMe = (g == ns.Me()) } end
  end
  table.sort(list, function(x, y) if x.name ~= y.name then return x.name < y.name end return x.g < y.g end)
  return list
end

function ns.SetNick(raw)
  local txt = ns.SanitizeText(raw, 32)
  local n = ns.Utf8Len(txt)
  if n < 2 or n > 16 then return false, L("el apodo debe tener entre 2 y 16 caracteres") end
  local S, key = ns.S, ns.MyKey()
  if S and S.nickT[key] and GetServerTime() < S.nickT[key] + ns.C.DAY then
    return false, L("solo puedes cambiar el apodo una vez al día (podrás en ") .. ns.FmtTime(S.nickT[key] + ns.C.DAY - GetServerTime()) .. ")"
  end
  if S then
    for other, nick in pairs(S.nick) do
      if other ~= key and string.lower(nick) == string.lower(txt) then return false, L("ese apodo ya lo usa otra persona") end
    end
  end
  ns.AddOwn("M;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(txt))
  return true, txt
end

-- apostar a como vuelve la mascota de la aventura
function ns.BetAdventure(outcome, amount)
  local S = ns.S
  local x = S and S.exp
  if not x then return false, L("no hay ninguna aventura en marcha") end
  local key = ns.MyKey()
  if x.bets and x.bets[key] then return false, L("ya has apostado en esta aventura") end
  local closeT = (x.state == "away") and (x.back - ns.C.BET_CLOSE) or (x.t + ns.C.EXP_VOTE_WINDOW + ns.ADVENTURES[x.tier].dur - ns.C.BET_CLOSE)
  if GetServerTime() >= closeT then return false, L("las apuestas ya están cerradas") end
  local odds = ns.Sim.BetOdds(S, x)
  if not odds[outcome] then return false, L("ese resultado no puede pasar") end
  local b = math.floor(tonumber(amount) or 0)
  if b < 1 or b > ns.C.MAX_BET then return false, L("apuesta entre 1 y ") .. ns.C.MAX_BET end
  if b > ns.Chips() then return false, L("no tienes tantas fichas") end
  ns.AddOwn("O;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(x.id) .. ";" .. outcome .. ";" .. b)
  return true
end

-- Al entrar, los registros propios esperan unos segundos a que lleguen los
-- resumenes de los demas: asi, si se perdieron los datos (reinstalar, otro PC),
-- no se reutilizan numeros de registro que la guild ya tiene.
local ownQueue = {}
local function defer(g, me, payload)
  g.pendOwn = g.pendOwn or {}
  if #g.pendOwn >= 1000 then ns.Print(L("Cola llena. No se ha guardado la acción.")); return false end
  g.pendOwn[#g.pendOwn + 1] = { owner = me, payload = payload }
  return true
end
-- Borra los datos de la guild guardados en este PC (menos mis propios registros) y los vuelve a pedir
-- a los demas. Para quien arrastra datos de una version antigua y no termina de cuadrar.
function ns.Resync()
  if ns.GuildOnly() then ns.GuildSync.Hello(); return true end
  local g = ns.G()
  if not g then return false, L("no estás en una guild") end
  local me = ns.Me()
  local keep = {}
  for id, payload in pairs(g.recs) do
    if string.sub(id, 1, #me + 1) == me .. "#" then keep[id] = payload end
  end
  cancelRecompute()
  dropSortCache()
  g.recs, g.snap, g.contig, g.skip, g.lastSeen = keep, nil, {}, nil, 0
  ns.parseCache = {}
  for a in pairs(g.maxSeq) do ns.UpdateContig(g, a) end
  ns.Comm.ResetSync()
  ns.Recompute()
  ns.Comm.SendSummary()
  return true
end

function ns.SetReady()
  if ns.ready then return end
  ns.ready = true
  -- el nombre con la hora del primero de lo que estaba esperando
  local first
  for _, payload in ipairs(ownQueue) do
    local t = ns.RecTime(payload)
    if t and (not first or t < first) then first = t end
  end
  ns.EnsureIdentity(first)
  pcall(ns.FixLateIdentity)
  local q = ownQueue
  ownQueue = {}
  for _, payload in ipairs(q) do
    if not ns.AddOwn(payload) and ns.G() and not ns.ReadOnly() then defer(ns.G(), ns.Me(), payload) end
  end
  ns.MarkDirty()
  C_Timer.After(15, function() pcall(ns.ReadOnlyWarn, true); pcall(ns.FlushPendingOwn) end)
end

local PUMP_KINDS = { EV = true, GB = true, G = true, CR = true, CO = true, GM = true, BJ = true, BK = true, RN = true, L = true, H = true, J = true, O = true, WG = true, WD = true, GD = true, CL = true, CA = true, TE = true, TJ = true }
local NONCE_KINDS = { EV = true, G = true, CR = true, GM = true, BJ = true, L = true, H = true, J = true, A = true, D = true, BS = true, TE = true }
function ns.AddOwn(payload)
  if ns.GuildOnly() and not ns.GuildSync.Allowed(payload) then return false end
  local kind = string.match(payload, "^(%a+);")
  -- Una acción irreversible nunca debe quedar pendiente para otra sesión.
  if kind == "SC" and (not ns.AmOfficer() or not ns.ready or ns.ToolsSync() or ns.ReadOnly() or ns.Comm.Syncing(true)) then return false end
  if kind and NONCE_KINDS[kind] and not string.find(payload, ";~%d+$") then
    payload = payload .. ";~" .. math.random(1, 2147483646)
  end
  local g, me = ns.G(), ns.Me()
  if not g or not me then return false end
  if not ns.ready then
    if #ownQueue >= 200 then ns.Print(L("Cola llena. No se ha guardado la acción.")); return false end
    ownQueue[#ownQueue + 1] = payload
    return true
  end
  if ns.ReadOnly and ns.ReadOnly() then return defer(g, me, payload) end
  ns.EnsureIdentity(ns.RecTime(payload))
  local s = (g.maxSeq[me] or 0) + 1
  local id = me .. "#" .. s
  if ns.StoreRecord(id, payload, false) then
    if kind == "LA" then
      ns.Comm.SendAward(id, payload)
    else
      ns.Comm.BroadcastRecord(id, payload)
    end
    -- las jugadas salen en el acto: el resultado no se ve antes de que el mensaje haya salido
    if kind and PUMP_KINDS[kind] then ns.Comm.Pump() end
    if kind=="LA" then return true,id end
    return true
  end
  return false
end

---------------------------------------------------------------------------
-- Recalculo del estado
---------------------------------------------------------------------------
function ns.ResetIncremental() inc = nil; cps = nil end -- (para las pruebas) obliga al siguiente Recompute a repasar todo
function ns.DropSortCache() dropSortCache() end -- (para las pruebas)
function ns.IncBaseHash() return inc and inc.base and ns.Hash(ns.Serialize(inc.base)) or nil end -- (para las pruebas)
function ns.CheckpointInfo() return cps and #cps.pts or 0, ns.lastRecompute end
-- Un punto guarda el estado ANTES de Finish. La huella puede continuar desde
-- su propia copia si el prefijo ordenado es idéntico, incluso tras añadir filas.
function ns.CopyCheckpoint(g, snap, list, limit, tick)
  local cache = cps
  if not cache or cache.g ~= g or cache.snap ~= snap then return nil, 0 end
  if cache.list ~= list then
    limit = math.min(limit, #cache.list)
    for i = 1, limit do
      if cache.list[i] ~= list[i] then limit = i - 1; break end
      if i % 256 == 0 then tick(true) end
    end
  end
  for i = #cache.pts, 1, -1 do
    local p = cache.pts[i]
    if p.n <= limit then return ns.DeepCopy(p.state), p.n end
  end
  return nil, 0
end
-- El calculo completo (al entrar al juego, con mucho historial) se reparte en trozos de unos 25 ms en
-- varios fotogramas: si no, WoW lo corta con "script ran too long". RunPart en varios trozos da lo mismo.
-- avance (0-99) del calculo en curso, o nil
function ns.RecomputePct()
  local j = recJob
  if not j then return nil end
  local total = j.fresh and #j.fresh or 0
  return math.min(99, math.floor(((j.i or 1) - 1) * 100 / math.max(1, total)))
end
local function recDone(j, ok, base, S)
  if recJob ~= j then return end
  recJob = nil
  if not ok or ns.G() ~= j.g or j.g.snap ~= j.snap or j.toolsSnap ~= j.g.toolsSnap then
    inc = nil -- el estado guardado pudo quedar a medias
    cps = nil
    dirty = true
    return
  end
  if j.deal == pendingDeal then pendingDeal = nil end
  if not base then -- nada que calcular
    inc = nil
    ns.S = nil
    if ns.UI then ns.UI.Refresh() end
    return
  end
  -- cuanto ha tardado (de principio a fin, aunque se reparta en varios fotogramas) y cuantos registros
  ns.lastRecomputeMs = floor(((debugprofilestop and debugprofilestop()) or (GetTime() * 1000)) - (j.t0 or 0))
  ns.lastRecomputeN = j.fresh and (#j.fresh - (ns.GuildOnly() and j.i-1 or 0)) or 0
  inc = { g = j.g, snap = j.snap, n = #j.list, list = j.list, base = base }
  cps = j.cps
  ns.S = S
  if ns.QueueLootHints then ns.QueueLootHints() end
  if not ns.GuildOnly() then
    ns.CheckAlerts()
    ns.CheckCasino()
    ns.CheckBossTour()
  end
  if ns.UI then ns.UI.Refresh() end
end

-- Todo el calculo (ordenar los registros, copiar el estado, aplicarlos, avanzar hasta ahora) es un trabajo repartido
-- en trozos de unos 25 ms en varios fotogramas: si no, WoW lo corta con "script ran too long". Si cabe en un
-- solo trozo termina antes de volver. RunPart en varios trozos da lo mismo que de golpe.
function ns.Recompute()
  if recJob then dirty = true; return end -- terminando un calculo repartido en fotogramas
  dirty = false
  local g = ns.G()
  if not g then ns.S = nil; if ns.UI then ns.UI.Refresh() end; return end
  local j = { g = g, snap = g.snap, toolsSnap = g.toolsSnap, i = 1, t0 = (debugprofilestop and debugprofilestop()) or (GetTime() * 1000) }
  j.deal = pendingDeal
  recJob = j
  j.h = ns.RunSliced(function(tick)
    local list = ns.SortedRecords(g, g.snap and g.snap.day or 0)
    j.list = list
    -- Recompute incremental: si los registros anteriores son exactamente los mismos (mismas tablas, mismo
    -- orden) y solo se han anadido otros al final, se sigue desde el estado guardado tras el ultimo
    -- registro en vez de repasar todo el historial. El resultado es identico al calculo completo.
    local n, base = #list, nil
    if inc and inc.g == g and inc.snap == g.snap and inc.n <= n then
      local same, old = true, inc.list
      -- SortedRecords publica una lista nueva al añadir o sustituir registros.
      for i = 1, (old == list and 0 or inc.n) do
        if list[i] ~= old[i] then same = false; break end
        if i % 512 == 0 then tick(true) end
      end
      if same then base = inc.base end
    end
    local from = 0
    ns.lastRecompute = base and "incremental" or "completo"
    if ns.GuildOnly() then
      local first=base and inc.n+1 or 1
      j.i=first
      j.fresh=list
      local view=ns.GuildSync.Replay(g,list,GetServerTime(),tick,nil,base,first)
      return view,view
    end
    -- puntos de control validos: los de antes del primer registro que ha cambiado
    local keep = {}
    if cps and cps.g == g and cps.snap == g.snap then
      local old, k, lim = cps.list, 1, math.min(#cps.list, n)
      if old == list or (base and inc.list == old) then k = lim + 1 end
      while k <= lim and list[k] == old[k] do
        k = k + 1
        if k % 512 == 0 then tick(true) end
      end
      for _, p in ipairs(cps.pts) do if p.n < k then keep[#keep + 1] = p end end
    end
    if base then
      from = inc.n
    elseif #keep > 0 then
      local p = keep[#keep]
      base = ns.DeepCopy(p.state)
      from = p.n
      ns.lastRecompute = "desde punto de control (" .. p.n .. " de " .. n .. ")"
    elseif g.snap then
      base = ns.DeepCopy(g.snap.state)
    elseif n > 0 then
      base = ns.Sim.NewState(list[1].t)
    else
      return nil
    end
    local fresh = list
    if from > 0 then fresh = {}; for i = from + 1, n do fresh[#fresh + 1] = list[i]; tick() end end
    j.fresh = fresh
    local k = #fresh
    local pts = keep
    local lastCp = (#pts > 0) and pts[#pts].n or 0
    -- Espaciar las copias al crecer el historial. No borrar registros.
    local stride = math.max(ns.CpEvery or CP_EVERY, 25 * math.ceil(n / (25 * (CP_MAX + 1))))
    while j.i <= k do
      local batch, m = {}, 0
      while j.i <= k and m < 25 do m = m + 1; batch[m] = fresh[j.i]; j.i = j.i + 1 end
      ns.Sim.RunPart(base, batch)
      tick(true)
      local done = from + j.i - 1
      if done - lastCp >= stride and done < n then
        if #pts == CP_MAX then table.remove(pts, 1) end
        pts[#pts + 1] = { n = done, state = ns.DeepCopy(base) }
        lastCp = done
      end
    end
    j.cps = { g = g, snap = g.snap, list = list, pts = pts }
    local S = ns.DeepCopy(base)
    ns.Sim.Finish(S, max(GetServerTime(), S.t))
    ns.GuildSync.Replay(g,list,GetServerTime(),tick,S)
    return base, S
  end, function(ok, base, S) recDone(j, ok, base, S) end, ns.RecomputeBudget,
  function() if ns.UI and ns.UI.RefreshPet then ns.UI.RefreshPet() end end, false, "History.Recompute")
end

local LOW_ALERT = { ach = true, cosmetic = true, diary = true, event = true }
function ns.CheckAlerts()
  local S, g = ns.S, ns.G()
  if not S or not g then return end
  -- a medio sincronizar no se avisa de nada: serian cosas viejas o a medias
  if ns.Comm.Syncing() then return end
  local latest = g.lastSeen or 0
  local first = (latest == 0)
  -- si llegan muchos avisos a la vez, los importantes salen en grande y el resto solo en el chat
  local list = {}
  for i, e in ipairs(S.album) do
    if e.t > (g.lastSeen or 0) then
      if not first and ns.ALERT_TYPES[e.k] then list[#list + 1] = { e = e, i = i, low = LOW_ALERT[e.k] and 1 or 0 } end
      if e.t > latest then latest = e.t end
    end
  end
  table.sort(list, function(a, b) if a.low ~= b.low then return a.low < b.low end return a.i < b.i end)
  for n, it in ipairs(list) do
    if ns.UI then
      ns.UI.Alert(it.e, n > 4)
    end
  end
  if first then latest = max(latest, S.t) end
  g.lastSeen = latest
end

---------------------------------------------------------------------------
-- Aportaciones del jugador (se agrupan y se envian cada 5 min)
---------------------------------------------------------------------------
local pending = { q = 0, l = 0, fi = 0, z = 0, b = 0, g = 0, p = 0 }
local petTimer

local function hasPending()
  for _, k in ipairs(ns.KEYS) do if pending[k] > 0 then return true end end
  return false
end

function ns.Flush()
  if not hasPending() then return end
  if not ns.G() or not ns.Me() then return end
  local t = GetServerTime()
  local mx = UnitLevel("player") or 0
  local payload = "C;" .. ns.Num(t) .. ";" .. pending.q .. ";" .. pending.l .. ";" .. mx .. ";" ..
    pending.fi .. ";" .. pending.z .. ";" .. pending.b .. ";" .. pending.g .. ";" .. pending.p
  if ns.AddOwn(payload) then for _, k in ipairs(ns.KEYS) do pending[k] = 0 end end
end

function ns.AddPending(key, n)
  if ns.GuildOnly() then return end
  if not ns.GuildKey() then return end
  pending[key] = (pending[key] or 0) + (n or 1)
end

function ns.Pet()
  ns.AddPending("p", 1)
  if ns.UI then ns.UI.Bounce() end
  if not petTimer then
    petTimer = true
    C_Timer.After(15, function() petTimer = nil; ns.Flush() end)
  end
end

function ns.PendingCount(key) return pending[key] or 0 end

-- registros especiales
function ns.ProposeName(raw)
  local disp, key = ns.NormalizeName(raw)
  if not disp then return false, key end
  ns.AddOwn("N;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(disp))
  return true, disp
end

function ns.VoteName(raw)
  local disp = ns.NormalizeName(raw)
  if not disp then return false end
  ns.AddOwn("V;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(disp))
  return true, disp
end

function ns.VetoName(raw)
  local disp = ns.NormalizeName(raw)
  if not disp then return false end
  if not ns.AmOfficer() then return false, L("solo los oficiales pueden vetar nombres") end
  ns.AddOwn("X;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(disp) .. ns.RankTag())
  return true, disp
end

function ns.SacrificePet(guild, gen, born)
  local S = ns.S
  if not guild or guild ~= ns.GuildKey() or not S or S.guildView or S.stage <= 0
    or S.gen ~= gen or S.start ~= born then return false end
  return ns.AddOwn("SC;" .. ns.Num(GetServerTime()) .. ";" .. ns.Num(gen) .. ";" .. ns.Num(born) .. ns.RankTag())
end

function ns.ProposeEpitaph(raw)
  local txt = ns.SanitizeText(raw, 80)
  if txt == "" then return false end
  ns.AddOwn("E;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(txt))
  return true
end

function ns.VoteEpitaph(id)
  ns.AddOwn("F;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(id))
end

-- segundos que faltan para poder volver a llevartela (0 = ya puedes)
function ns.CarryWait(a)
  local S = ns.S
  a = a or ns.MyKey()
  local last = S and S.carryLast and S.carryLast[a]
  if not last then return 0 end
  return math.max(0, last + ns.C.CARRY_COOLDOWN - GetServerTime())
end

-- segundos de veto por haber matado una mascota en modo valiente (0 = sin veto)
function ns.CarryBan(a)
  local S = ns.S
  a = a or ns.MyKey()
  local b = S and S.carryBan and S.carryBan[a]
  if not b then return 0 end
  return math.max(0, b - GetServerTime())
end

function ns.Carrying(a)
  local S = ns.S
  a = a or ns.Me()
  local u = S and S.carry and S.carry[a]
  return u ~= nil and u > GetServerTime(), u
end

function ns.Carry(on)
  if on then
    local S = ns.S
    if not S or S.stage == 0 then return false, L("un huevo no se puede llevar") end
    if ns.Carrying() then return false, L("ya la llevas contigo") end
    local ban = ns.CarryBan()
    if ban > 0 then return false, L("has matado a una mascota: no puedes llevarte otra durante ") .. ns.FmtTime(ban) end
    local wait = ns.CarryWait()
    if wait > 0 then return false, L("solo puedes llevártela una vez cada 4 h: podrás de nuevo en ") .. ns.FmtTime(wait) end
  end
  ns.AddOwn("K;" .. ns.Num(GetServerTime()) .. ";" .. (on and "1" or "0"))
  return true
end

function ns.VoteCosmetic(key)
  if not ns.COSMETICS[key] then return false end
  ns.AddOwn("W;" .. ns.Num(GetServerTime()) .. ";" .. key)
  return true
end

function ns.AddPhrase(raw)
  local txt = ns.SanitizeText(raw, 80)
  if txt == "" then return false end
  if not ns.AmOfficer() then return false, L("solo los oficiales pueden añadir frases") end
  ns.AddOwn("Y;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(txt) .. ns.RankTag())
  return true
end

-- aventuras
function ns.ProposeAdventure(tier)
  if not ns.ADVENTURES[tier] then return false, L("dificultad no válida (facil, media o peligrosa)") end
  local S = ns.S
  if not S or S.stage == 0 then return false, L("un huevo no puede ir de aventura") end
  if S.rescue then return false, L("está agonizando, no puede ir de aventura") end
  if S.exp then return false, L("ya hay una aventura en marcha") end
  if S.boss then return false, L("está luchando contra un jefe") end
  ns.AddOwn("A;" .. ns.Num(GetServerTime()) .. ";" .. tier)
  return true
end

function ns.VoteAdventure(yes)
  local S = ns.S
  if not S or not S.exp or S.exp.state ~= "vote" then return false end
  ns.AddOwn("B;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(S.exp.id) .. ";" .. (yes and "1" or "0"))
  return true
end

-- casino
function ns.Chips(a)
  local S = ns.S
  a = a or ns.MyKey()
  if not S or not a then return 0 end
  return (S.chips and S.chips[a]) or ns.C.CHIPS_START
end

local lastPlay = 0
-- Solo se puede jugar cuando la partida llega a otros jugadores al momento: fuera de combate,
-- sin bloqueo de mensajes ni cierre de un oficial en banda y con alguien mas conectado con el addon.
-- (Dentro de mazmorras y bandas si se puede jugar.) Asi no sirve de nada cerrar el juego para borrar una mala tirada.
function ns.CanPlay()
  if ns.ToolsSync() then return false, ns.lang=="en" and "Games paused" or "Juegos en pausa" end
  if InCombatLockdown() then return false, L("no se puede jugar en combate") end
  if ns.RaidLocked() then return false, L("un oficial ha cerrado el addon durante la banda") end
  if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
    return false, L("el juego está bloqueando los mensajes ahora mismo; prueba en un momento")
  end
  if not ns.ready then return false, L("espera unos segundos: todavía se están cargando los datos de la guild") end
  if ns.ReadOnly() then return false, L("tu versión del addon es más antigua que la mínima de la guild: actualízala para jugar") end
  ns.UpdateRoster()
  local someone = false
  for _, e in ipairs(ns.AddonPlayers(false)) do
    if e.online then someone = true; break end
  end
  if not someone then return false, L("no hay nadie más conectado con el addon: las partidas tienen que verlas otros jugadores") end
  if not ns.Comm.Idle() then return false, L("espera un momento: todavía se están enviando datos a la guild") end
  return true
end

local function betOk(bet)
  if GetTime() - lastPlay < 1.2 then return nil, L("más despacio...") end
  local can, why = ns.CanPlay()
  if not can then return nil, why end
  lastPlay = GetTime()
  bet = math.floor(tonumber(bet) or 0)
  if bet < 1 or bet > ns.C.MAX_BET then return nil, L("apuesta entre 1 y ") .. ns.C.MAX_BET end
  if bet > ns.Chips() then return nil, L("no tienes tantas fichas (tienes ") .. ns.Chips() .. ")" end
  return bet
end

function ns.PlayDice(bet, choice)
  local b, err = betOk(bet)
  if not b then return false, err end
  if not ns.DICE[choice or ""] then return false, L("elige alto, bajo o siete") end
  return ns.AddOwn("G;" .. ns.Num(GetServerTime()) .. ";dados;" .. b .. ";" .. choice)
end

function ns.PlaySlots(bet)
  local b, err = betOk(bet)
  if not b then return false, err end
  b = b - b % 2 -- apuestas pares: dos iguales pagan x1,5 exacto
  if b < 2 then return false, L("en la tragaperras la apuesta mínima es 2") end
  return ns.AddOwn("G;" .. ns.Num(GetServerTime()) .. ";tragaperras;" .. b .. ";-")
end

-- temporada semanal del casino
function ns.SetPrize(text)
  if not ns.AmOfficer() then return false, L("solo los oficiales pueden poner el premio") end
  local txt = ns.SanitizeText(text, 80)
  if txt == "" then return false, L("escribe el premio, p. ej. 500 de oro") end
  ns.AddOwn("Z;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(txt) .. ns.RankTag())
  return true, txt
end

function ns.ClearPrize(week)
  if not ns.AmOfficer() then return false, L("solo los oficiales pueden quitar el premio") end
  if ns.S and ns.S.prize and not week then
    ns.AddOwn("ZQ;" .. ns.Num(GetServerTime()) .. ";0" .. ns.RankTag())
    return true
  end
  -- sin premio esta semana: el de la ultima semana terminada que aun no se haya entregado (o la que se diga)
  local se
  for _, x in ipairs((ns.S and ns.S.seasons) or {}) do
    if x.prize and not x.delivered and (not week or x.week == week) then se = x end
  end
  if not se then return false, L("no hay premio puesto") end
  ns.AddOwn("ZQ;" .. ns.Num(GetServerTime()) .. ";" .. se.week .. ns.RankTag())
  return true
end

-- Oficiales: cerrar el addon en banda para los demas (que nadie se distraiga). Los oficiales lo siguen pudiendo abrir.
function ns.SetRaidLock(on)
  if not ns.AmOfficer() then return false, L("solo los oficiales pueden cerrar el addon en banda") end
  ns.AddOwn("RL;" .. ns.Num(GetServerTime()) .. ";" .. (on and "1" or "0") .. ns.RankTag())
  return true
end
-- true si a esta persona no le toca abrir el addon ahora mismo
function ns.RaidLocked()
  if not (ns.S and ns.S.raidLock) then return false end
  if ns.AmOfficer() then return false end
  return (IsInRaid and IsInRaid()) and true or false
end

-- Oficiales: invitar al grupo/banda a todos los conectados con rango Raider o superior.
local function pcall1(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a = pcall(f, ...)
  if ok then return a end
  return nil
end
-- indice del rango "Raider" (el de mas arriba que lleve ese nombre) y su nombre
function ns.RaiderRank()
  local n = pcall1(GuildControlGetNumRanks) or 0
  for i = 1, n do
    local nm = pcall1(GuildControlGetRankName, i)
    if type(nm) == "string" and string.find(string.lower(nm), "raider", 1, true) then return i - 1, nm end
  end
  return nil
end

-- lista de quienes se invitarian: { { full, name, rank } ... } o nil y el motivo
function ns.RaiderInviteList()
  local idx, rname = ns.RaiderRank()
  if not idx then return nil, L("No encuentro ningún rango llamado «Raider» en la guild.") end
  local me, list = ns.Me(), {}
  for guid, inf in pairs(ns.rosterInfo or {}) do
    if guid ~= me and inf.online and inf.rank and inf.rank <= idx and inf.full then
      local inGroup = pcall1(UnitInParty, inf.name) or pcall1(UnitInRaid, inf.name)
      if not inGroup then list[#list + 1] = { full = inf.full, name = inf.name, rank = inf.rank, guid = guid } end
    end
  end
  table.sort(list, function(x, y) if x.rank ~= y.rank then return x.rank < y.rank end return x.name < y.name end)
  return list, rname
end

-- manda las invitaciones (una cada medio segundo; pasado de 5 el grupo se convierte en banda)
function ns.InviteRaiders()
  if not ns.AmOfficer() then return false, L("solo los oficiales pueden invitar a la banda") end
  local list, rname = ns.RaiderInviteList()
  if not list then return false, rname end
  if #list == 0 then return false, L("No hay nadie más conectado con rango ") .. rname .. L(" o superior (o ya están en tu grupo).") end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  local convert = (C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid
  local i, origin = 0, ns.GuildKey()
  local function step()
    if ns.GuildKey() ~= origin or not ns.AmOfficer() then return end
    i = i + 1
    local p = list[i]
    if not p then return end
    if #list >= 5 and IsInGroup and IsInGroup() and not (IsInRaid and IsInRaid()) and (GetNumGroupMembers and (GetNumGroupMembers() or 0) >= 2) then
      pcall1(convert)
    end
    local live = ns.rosterInfo and ns.rosterInfo[p.guid]
    local idx = ns.RaiderRank()
    if live and live.online and idx and live.rank <= idx then pcall1(invite, ns.TellName(live.full)) end -- (en Forever, "Nombre-Apellido")
    if list[i + 1] then C_Timer.After(0.5, step) end
  end
  step()
  return true, #list, rname
end

function ns.MarkDelivered(week)
  if not ns.AmOfficer() then return false, L("solo los oficiales") end
  local S = ns.S
  if not week and S then
    for i = #S.seasons, 1, -1 do
      if not S.seasons[i].delivered then week = S.seasons[i].week; break end
    end
  end
  if not week then return false, L("no hay premios pendientes") end
  ns.AddOwn("U;" .. ns.Num(GetServerTime()) .. ";" .. ns.Num(week) .. ns.RankTag())
  return true
end

-- posicion en el ranking semanal (1 = primero)
function ns.ChipRank(a)
  local S = ns.S
  a = a or ns.MyKey()
  if not S or not a then return nil, 0 end
  local mine = ns.Chips(a)
  local pos, n = 1, 0
  for b, v in pairs(S.chips) do
    n = n + 1
    if b ~= a and (v > mine or (v == mine and b < a)) then pos = pos + 1 end
  end
  if not S.chips[a] then n = n + 1 end
  return pos, n
end

-- Wowdle (la partida en curso se guarda en los datos de la cuenta: una al dia por cuenta)
local ACCENTS = { ["á"] = "A", ["é"] = "E", ["í"] = "I", ["ó"] = "O", ["ú"] = "U", ["ü"] = "U", ["ñ"] = "N",
  ["Á"] = "A", ["É"] = "E", ["Í"] = "I", ["Ó"] = "O", ["Ú"] = "U", ["Ü"] = "U", ["Ñ"] = "N" }
function ns.WordleNorm(raw)
  local s = tostring(raw or "")
  for k, v in pairs(ACCENTS) do s = string.gsub(s, k, v) end
  s = string.upper(s)
  s = string.gsub(s, "[^A-Z]", "")
  return s
end

function ns.WordleState()
  if not ns.db then return nil end
  local day = ns.Sim.WordleDay(GetServerTime())
  local w = ns.db.wordle
  if not w or w.day ~= day then
    w = { day = day, guesses = {} }
    ns.db.wordle = w
  end
  local word = ns.Sim.WordleWord(day)
  local S, me = ns.S, ns.MyKey()
  if S and me and not w.done then
    local used = (S.wtry and S.wtry[day] and S.wtry[day][me]) or 0
    while #w.guesses < used and #w.guesses < ns.WOWDLE_TRIES - 1 do w.guesses[#w.guesses + 1] = string.rep("?", #word) end
    local fin = S.wdl and S.wdl[day] and S.wdl[day][me]
    if fin ~= nil then w.done, w.won = true, fin > 0 end
  end
  return w, word
end

-- colores de un intento: "g" verde (bien colocada), "y" amarilla (esta en otro sitio), "x" gris
function ns.WordleColors(guess, word)
  local res, left = {}, {}
  for i = 1, #word do
    local a, b = string.sub(guess, i, i), string.sub(word, i, i)
    if a == b then res[i] = "g" else left[b] = (left[b] or 0) + 1 end
  end
  for i = 1, #word do
    if not res[i] then
      local a = string.sub(guess, i, i)
      if (left[a] or 0) > 0 then res[i] = "y"; left[a] = left[a] - 1 else res[i] = "x" end
    end
  end
  return res
end

-- estado de cada letra para el teclado (verde gana a amarilla, amarilla a gris)
function ns.WordleKeys()
  local w, word = ns.WordleState()
  local keys = {}
  if not w then return keys end
  local rank = { x = 1, y = 2, g = 3 }
  for _, g in ipairs(w.guesses) do
    local cols = ns.WordleColors(g, word)
    for i = 1, #g do
      local l = string.sub(g, i, i)
      if not keys[l] or rank[cols[i]] > rank[keys[l]] then keys[l] = cols[i] end
    end
  end
  return keys
end

function ns.WordleGuess(raw)
  local w, word = ns.WordleState()
  if not w then return false, L("aún cargando") end
  if w.done then return false, L("ya has jugado el Wowdle de hoy: vuelve mañana") end
  local g = ns.WordleNorm(raw)
  if #g ~= #word then return false, L("la palabra de hoy tiene ") .. #word .. L(" letras") end
  local can, why = ns.CanPlay()
  if not can then return false, why end
  w.guesses[#w.guesses + 1] = g
  local solved = (g == word)
  if solved or #w.guesses >= ns.WOWDLE_TRIES then
    w.done, w.won = true, solved
    ns.AddOwn("WD;" .. ns.Num(GetServerTime()) .. ";" .. w.day .. ";" .. (solved and #w.guesses or 0))
  else
    ns.AddOwn("WG;" .. ns.Num(GetServerTime()) .. ";" .. w.day .. ";" .. #w.guesses)
  end
  return true, solved
end

-- crash
function ns.MyCrash()
  local S, me = ns.S, ns.MyKey()
  if not S or not S.crashes then return nil end
  for _, g in pairs(S.crashes) do if g.a == me then return g end end
  return nil
end

function ns.LastCrash()
  local S, me = ns.S, ns.MyKey()
  if not S or not S.crashLog then return nil end
  for i = #S.crashLog, 1, -1 do if S.crashLog[i].a == me then return S.crashLog[i] end end
  return nil
end

function ns.CrashBet(bet)
  do local can, why = ns.CanPlay(); if not can then return false, why end end
  if ns.MyCrash() then return false, L("ya tienes una partida de crash en marcha") end
  local b, err = betOk(bet)
  if not b then return false, err end
  local auto = ns.db.crashAuto
  return ns.AddOwn("CR;" .. ns.Num(GetServerTime()) .. ";" .. b .. ((auto and auto > 0) and (";" .. auto) or ""))
end

-- ---------- blackjack ----------
function ns.MyBJ()
  local S, me = ns.S, ns.MyKey()
  if not S or not S.bjs then return nil end
  for _, g in pairs(S.bjs) do if g.a == me then return g end end
  return nil
end

function ns.LastBJ()
  local S, me = ns.S, ns.MyKey()
  if not S or not S.bjLog then return nil end
  for i = #S.bjLog, 1, -1 do if S.bjLog[i].a == me then return S.bjLog[i] end end
  return nil
end

local bjSent = {}
function ns.BJActs(id)
  ns.db.bjActs = ns.db.bjActs or {}
  return ns.db.bjActs[id] or ""
end
function ns.BJSent(id) return bjSent[id] end

-- Un cálculo iniciado antes del reparto todavía puede publicar la mesa anterior.
function ns.BJPending()
  return pendingDeal ~= nil and pendingDeal.guild == ns.G()
end

function ns.BJStart(bet)
  do local can, why = ns.CanPlay(); if not can then return false, why end end
  if ns.BJPending() or ns.MyBJ() then return false, L("ya tienes una mano en juego") end
  local b, err = betOk(bet)
  if not b then return false, err end
  if ns.Chips() < b then return false, L("no tienes fichas suficientes") end
  ns.db.bjActs = {}
  local ok = ns.AddOwn("BJ;" .. ns.Num(GetServerTime()) .. ";" .. b)
  if ok then pendingDeal = { guild = ns.G() } end
  return ok
end

-- h = pedir carta, s = plantarse, d = doblar. La mano se juega aqui con las cartas de la semilla
-- y, cuando acaba, se manda todo de una vez.
function ns.BJAct(a)
  local g = ns.MyBJ()
  if not g then return false, L("no tienes ninguna mano en juego") end
  if bjSent[g.id] then return false, L("esperando a la banca...") end
  local acts = ns.BJActs(g.id)
  if a == "d" and (#acts > 0 or ns.Chips() < g.bet) then
    return false, (#acts > 0) and L("solo se puede doblar con las dos primeras cartas") or L("no tienes fichas para doblar")
  end
  acts = acts .. a
  ns.db.bjActs[g.id] = acts
  local v = ns.Sim.BJPlay(g.seed, acts, false)
  if v.done then
    bjSent[g.id] = true
    if not ns.AddOwn("BK;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(g.id) .. ";" .. acts) then
      bjSent[g.id] = nil
      ns.db.bjActs[g.id] = string.sub(acts, 1, #acts - #a)
      return false, L("No se pudo guardar la jugada. Vuelve a intentarlo.")
    end
  end
  return true
end

-- ---------- gemas ----------
-- Tablero infinito. La copia de aqui va por delante de la de la simulacion: los movimientos se
-- juegan al momento y se mandan a la guild de 10 en 10 (o al rato de parar), que los rehace igual.
local gemGame, gemPending, gemLastMove, gemPendingPts = nil, {}, 0, 0
local function copyGem(src)
  local g = { x = src.x, b = {}, score = src.score or 0 }
  for i = 1, 64 do g.b[i] = src.b[i] end
  return g
end
local function sameBoard(a, b)
  if not a or not b or a.x ~= b.x then return false end
  for i = 1, 64 do if a.b[i] ~= b.b[i] then return false end end
  return true
end
-- partida actual: la de la guild si ya hay, o una nueva
function ns.GemGame()
  local S, me = ns.S, ns.MyKey()
  local mine = S and S.gems and me and S.gems[me]
  -- si otro personaje de la cuenta ha jugado (o vienes de otro equipo), manda la de la guild
  if #gemPending == 0 and mine and not sameBoard(gemGame, mine) and GetTime() - gemLastMove > 10 then
    gemGame = copyGem(mine)
  end
  if not gemGame then
    local nz = mine and nil or math.random(1, 2147483646)
    gemGame = mine and copyGem(mine) or ns.Sim.GemNew(nz, true)
    gemGame.nz = nz
  end
  return gemGame
end
-- empezar con una semilla concreta (pruebas)
function ns.GemStartSeed(nz)
  gemGame = ns.Sim.GemNew(nz, true)
  gemGame.nz = nz
  gemPending, gemPendingPts = {}, 0
  return gemGame
end
function ns.GemFlush()
  if #gemPending == 0 or not gemGame then return end
  local nz = gemGame.nz
  local S, me = ns.S, ns.MyKey()
  if S and S.gems and S.gems[me] then nz = nil end -- ya tiene tablero: la semilla no se usa
  if not ns.AddOwn("GM;" .. ns.Num(GetServerTime()) .. ";" .. table.concat(gemPending) .. ";~" .. (nz or math.random(1, 2147483646))) then
    gemLastMove = GetTime()
    return false
  end
  gemPending, gemPendingPts = {}, 0
  gemGame.nz = nil
  return true
end
function ns.GemPending() return #gemPending, gemPendingPts end
-- las gemas no apuestan nada: basta con no estar en combate ni con el addon cerrado por un oficial
local function gemCan()
  if InCombatLockdown() then return false, L("no se puede jugar en combate") end
  if ns.RaidLocked() then return false, L("un oficial ha cerrado el addon durante la banda") end
  if not ns.ready then return false, L("espera unos segundos: todavía se están cargando los datos de la guild") end
  return true
end
function ns.GemMove(i, dir, trace)
  local g = ns.GemGame()
  if not g then return false end
  local can, why = gemCan()
  if not can then return false, why end
  -- No ampliar un lote rechazado. Conservar también los puntos y la semilla.
  if #gemPending >= ns.C.GEM_SEND and not ns.GemFlush() then
    return false, L("No se pudo guardar la jugada. Vuelve a intentarlo.")
  end
  g.trace = trace and {} or nil
  local ok, pts, level = ns.Sim.GemMove(g, i, dir)
  local tr = g.trace
  g.trace = nil
  if not ok then return false end
  gemPending[#gemPending + 1] = string.format("%02d", i - 1) .. dir
  gemPendingPts = gemPendingPts + pts
  gemLastMove = GetTime()
  if #gemPending >= ns.C.GEM_SEND then ns.GemFlush() end
  return true, pts, level, tr
end
-- al rato de parar (o al salir) se manda lo que quede
function ns.GemIdle()
  if #gemPending > 0 and GetTime() - gemLastMove > 15 then ns.GemFlush() end
end
function ns.GemPointsToday()
  local S, me = ns.S, ns.MyKey()
  local gc = S and S.gemc
  local base = (gc and gc.p and gc.d == ns.Sim.DayIndex(GetServerTime()) and gc.p[me]) or 0
  return base + gemPendingPts
end
function ns.GemNextChip()
  local S, me = ns.S, ns.MyKey()
  local gs = S and S.gems and S.gems[me]
  local carry = ((gs and gs.carry) or 0) + gemPendingPts
  return ns.C.GEM_PTS - carry % ns.C.GEM_PTS
end
function ns.GemChipsToday()
  local S, me = ns.S, ns.MyKey()
  local gc = S and S.gemc
  if not gc or gc.d ~= ns.Sim.DayIndex(GetServerTime()) then return 0 end
  return gc.u[me] or 0
end

-- ---------- la huida (corre y esquiva) ----------
-- la partida avanza con el tiempo real (en la interfaz), pero el calculo es por ticks discretos y
-- deterministas: cada accion se apunta con el tick en que se hizo, y la guild rehace la partida.
local runGame, runAcc, runMode = nil, 0, "manual"
local runSent = false
-- cuanto dura cada tick: arranca lento y acelera con la distancia (tope para que sea jugable)
local function runTickDur(tick)
  local d = 0.22 - tick * 0.0004
  if d < 0.10 then d = 0.10 end
  return d
end
ns.RUN_TICKDUR = runTickDur
function ns.RunGame() return runGame end
function ns.RunMode() return runMode end
-- parar la partida (al salir del modo/ventana): sin esto el auto se reinicia sin fin
function ns.RunStop() runGame, runAcc, runSent, runMode = nil, 0, false, "manual" end
-- fraccion [0,1) del tick actual, para que la interfaz mueva el pasillo suave
function ns.RunInterp()
  if not runGame or not runGame.alive then return 0 end
  local f = runAcc / runTickDur(runGame.tick)
  return (f < 0 and 0) or (f > 1 and 1) or f
end

local function runCan()
  if InCombatLockdown() then return false, L("no se puede jugar en combate") end
  if ns.RaidLocked() then return false, L("un oficial ha cerrado el addon durante la banda") end
  if not ns.ready then return false, L("espera unos segundos: todavía se están cargando los datos de la guild") end
  return true
end

-- empezar partida. mode "auto" = juega el piloto, no da fichas (modo de fondo mientras leveas).
function ns.RunStart(mode)
  if mode == "auto" then
    runMode = "auto"
  else
    local can, why = runCan()
    if not can then return false, why end
    -- para puntuar hace falta que otros puedan rehacer la partida
    local someone = false
    for _, e in ipairs(ns.AddonPlayers(false)) do if e.online then someone = true; break end end
    if not someone then return false, L("no hay nadie más conectado con el addon: las partidas tienen que verlas otros jugadores") end
    runMode = "manual"
  end
  local nz = math.random(1, 2147483646)
  runGame = ns.Sim.RunNew(nz)
  runGame.nz = nz
  runAcc, runSent = 0, false
  return true
end
-- con semilla fija (pruebas)
function ns.RunStartSeed(nz, mode)
  runMode = mode or "manual"
  runGame = ns.Sim.RunNew(nz)
  runGame.nz = nz
  runAcc, runSent = 0, false
  return runGame
end

local function runEnd()
  local g = runGame
  if not g or runSent then return end
  if runMode == "manual" then
    runSent = true
    local full = ns.Sim.RunEncode(g.moves)
    -- trocear por tokens (<digitos><letra>) en piezas de <=180 bytes
    local toks = {}
    for tk in string.gmatch(full, "%d+[LRJS]") do toks[#toks + 1] = tk end
    local chunks, cur = {}, ""
    for _, tk in ipairs(toks) do
      if #cur + #tk > 180 then chunks[#chunks + 1] = cur; cur = "" end
      cur = cur .. tk
    end
    if #cur > 0 or #chunks == 0 then chunks[#chunks + 1] = cur end
    local tot = #chunks
    local t = ns.Num(GetServerTime())
    for i = 1, tot do
      ns.AddOwn("RN;" .. t .. ";" .. g.nz .. ";" .. i .. ";" .. tot .. ";" .. chunks[i])
    end
  end
end
ns.RunEnd = runEnd

-- avanza la partida segun el tiempo transcurrido (la llama la interfaz en cada fotograma)
function ns.RunTick(dt)
  local g = runGame
  if not g or not g.alive then return end
  runAcc = runAcc + (dt or 0)
  local steps = 0
  while g.alive and runAcc >= runTickDur(g.tick) and steps < 20 do
    runAcc = runAcc - runTickDur(g.tick)
    steps = steps + 1
    if runMode == "auto" then
      local act = ns.Sim.RunBot(g)
      if act then ns.Sim.RunApply(g, act) end
    end
    local coinsBefore = g.coins
    ns.Sim.RunStep(g)
    if ns.Sfx and g.coins > coinsBefore then ns.Sfx("coin") end -- solo en la partida en vivo
  end
  if not g.alive then
    if ns.Sfx then ns.Sfx("hit") end -- te pilló Hogger
    runEnd()
    if runMode == "auto" then
      -- modo de fondo: reiniciar solo con otra semilla
      local nz = math.random(1, 2147483646)
      runGame = ns.Sim.RunNew(nz); runGame.nz = nz; runAcc, runSent = 0, false
    end
  end
end

-- accion del jugador (solo en manual): se aplica ya y se apunta con el tick actual
function ns.RunInput(a)
  local g = runGame
  if not g or not g.alive or runMode == "auto" then return false end
  if ns.Sim.RunApply(g, a) then
    g.moves[#g.moves + 1] = { t = g.tick, a = a }
    if ns.Sfx then
      if a == "J" then ns.Sfx("start") elseif a == "S" then ns.Sfx("fire")
      else ns.Sfx("click") end -- salto / deslizar / cambio de carril
    end
    return true
  end
  return false
end

function ns.RunChipsToday()
  local S, me = ns.S, ns.MyKey()
  local rc = S and S.runc
  if not rc or rc.d ~= ns.Sim.DayIndex(GetServerTime()) then return 0 end
  return rc.u[me] or 0
end

function ns.CrashCashOut()
  local g = ns.MyCrash()
  if not g then return false, L("no tienes ninguna partida de crash") end
  return ns.AddOwn("CO;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(g.id))
end

-- busca a un miembro de la guild por su nombre corto
-- prioriza el nombre exacto con el que su addon firma (lo que ya ha enviado), luego la lista de la guild
-- nombre escrito ("Nombre Apellido", o solo el principio si no hay dudas) -> GUID
function ns.ResolvePlayer(name)
  local raw = ns.Trim(name or "")
  if raw == "" then return nil end
  -- identificador interno de jugador (cuenta "A-..." o personaje "Player-..."), p. ej. desde el desplegable
  local players = ns.AddonPlayers(true)
  for _, p in ipairs(players) do if p.a == raw then return p.a end end
  local S = ns.S
  if S and S.acct then
    for g, acct in pairs(S.acct) do
      if g == raw or acct == raw then return acct end
    end
  end
  name = string.lower(raw)
  local exact, prefix, nPrefix = nil, nil, 0
  for _, p in ipairs(ns.AddonPlayers(true)) do
    local n = string.lower(p.name)
    if n == name then exact = p.a end
    if string.sub(n, 1, #name) == name then prefix = p.a; nPrefix = nPrefix + 1 end
  end
  if exact then return exact end
  if nPrefix == 1 then return prefix end
  return nil
end

-- jugadores de la guild que tienen el addon (los conectados primero)
function ns.AddonPlayers(includeMe)
  local me, g, S = ns.MyKey(), ns.G(), ns.S
  local now = GetTime()
  -- personajes conocidos -> jugador (cuenta); conectado si alguno de sus personajes lo esta
  local players = {}
  local function addChar(c)
    if not ns.GuildOnly() and not ns.GuildSync.SocialPeer(c) then return end
    local p = ns.PlayerOf(c)
    local t = ns.seen[c]
    local e = players[p] or { online = false }
    local ro = ns.rosterOnline
    if t and now - t < 120 then
      e.online = true -- ha mandado algo hace menos de 2 minutos
    elseif ro and next(ns.roster or {}) then
      -- la lista de la guild del juego dice quien esta conectado ahora mismo
      if ro[c] and t and now - t < C.SUMMARY_EVERY * 2 + 60 then e.online = true end
    elseif t and now - t < C.SUMMARY_EVERY + 60 then e.online = true end
    players[p] = e
  end
  if g then for c in pairs(g.maxSeq) do addChar(c) end end
  for c in pairs(ns.seen) do addChar(c) end
  if includeMe and me then players[me] = players[me] or { online = true } end
  local list = {}
  for a, e in pairs(players) do
    if (includeMe or a ~= me) and ns.Short(a) ~= "?" then
      list[#list + 1] = { a = a, name = ns.Short(a), online = e.online,
        chips = (S and S.chips and S.chips[a]) or C.CHIPS_START }
    end
  end
  table.sort(list, function(x, y)
    if x.online ~= y.online then return x.online end
    return string.lower(x.name) < string.lower(y.name)
  end)
  return list
end

function ns.Challenge(name, bet)
  local target = ns.ResolvePlayer(name)
  if not target then return false, L("no encuentro a '") .. tostring(name) .. L("' en la guild") end
  if target == ns.MyKey() or target == ns.Me() then return false, L("no puedes retarte a ti mismo") end
  local S, me = ns.S, ns.MyKey()
  for _, d in pairs(S and S.duels or {}) do
    if d.state == "pending" and d.a == me and d.b == ns.PlayerOf(target) then
      return false, L("ya tienes un reto pendiente con ") .. ns.Short(d.b) .. L(": espera a que acepte, caduque o cancélalo")
    end
  end
  local b, err = betOk(bet)
  if not b then return false, err end
  ns.AddOwn("H;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(target) .. ";" .. b)
  return true, target
end

local function myDuel(state, mineAs)
  local S, me = ns.S, ns.MyKey()
  if not S then return nil end
  local best
  for id, d in pairs(S.duels) do
    if d.state == state and ((mineAs == "b" and ns.SamePlayer(d.b, me) and not ns.SamePlayer(d.a, me)) or (mineAs == "turn" and ns.SamePlayer(d.turn, me))) then
      if not best or d.t > best.t then best = d end
    end
  end
  return best
end

function ns.CancelDuel(id)
  local S, me = ns.S, ns.MyKey()
  if not S then return false, L("aún cargando") end
  local d = id and S.duels[id]
  if not d then
    for _, d2 in pairs(S.duels) do if d2.state == "pending" and d2.a == me and (not d or d2.t > d.t) then d = d2 end end
  end
  if not d or d.state ~= "pending" or d.a ~= me then return false, L("no tienes ningún reto pendiente que cancelar") end
  ns.AddOwn("HC;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(d.id))
  return true, d
end

function ns.AcceptDuel(id)
  local can, why = ns.CanPlay()
  if not can then return false, why end
  local S = ns.S
  local d = id and S and S.duels[id] or myDuel("pending", "b")
  if not d then return false, L("no tienes ningún reto pendiente") end
  if ns.Chips() < d.bet then return false, L("no tienes fichas suficientes") end
  ns.AddOwn("J;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(d.id))
  return true, d
end

function ns.RollDuel(id)
  local can, why = ns.CanPlay()
  if not can then return false, why end
  local S = ns.S
  local d = id and S and S.duels[id] or myDuel("playing", "turn")
  if not d or d.turn ~= ns.MyKey() then return false, L("no es tu turno en ningún deathroll") end
  ns.AddOwn("L;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(d.id))
  return true
end

---------------------------------------------------------------------------
-- Jefes
---------------------------------------------------------------------------
function ns.ProposeBoss(key)
  local def = ns.BOSSES[key or ""]
  if not def then return false, L("jefe no válido (hogger, vancleef, lich u onyxia)") end
  local S = ns.S
  if not S or S.stage < def.minStage then
    return false, def.name .. L(" es demasiado para ella: hace falta que sea ") .. string.lower(ns.STAGES[def.minStage] or "mayor")
  end
  if S.rescue then return false, L("está agonizando, no puede luchar") end
  if S.exp then return false, L("está de aventura") end
  if S.boss then return false, L("ya hay un combate en marcha") end
  if S.bossDay == ns.Sim.DayIndex(GetServerTime()) then return false, L("ya ha luchado hoy contra un jefe; mañana más") end
  ns.AddOwn("BS;" .. ns.Num(GetServerTime()) .. ";" .. key)
  return true
end

function ns.VoteBoss(yes)
  local S = ns.S
  if not S or not S.boss or S.boss.state ~= "vote" then return false, L("no hay ninguna votación de jefe") end
  ns.AddOwn("BV;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(S.boss.id) .. ";" .. (yes and "1" or "0"))
  return true
end

-- turno actual segun el reloj (el estado puede ir un poco por detras)
function ns.BossTurnNow()
  local S = ns.S
  local b = S and S.boss
  if not b or not b.start then return nil end
  local now = GetServerTime()
  if now < b.start then return 0, b.start - now end
  local turn = math.floor((now - b.start) / C.BOSS_TURN) + 1
  return turn, b.start + turn * C.BOSS_TURN - now
end

local myBossActs = {} -- id:turno -> accion elegida (para pintar el boton)
function ns.MyBossAct()
  local S = ns.S
  local b = S and S.boss
  if not b then return nil end
  local turn = ns.BossTurnNow()
  return myBossActs[b.id .. ":" .. tostring(turn)] or (b.state == "fight" and b.turn == turn and b.acts and b.acts[ns.MyKey()])
end

function ns.BossAction(act)
  local S = ns.S
  local b = S and S.boss
  if not ns.BOSS_ACTIONS[act or ""] then return false, L("acción no válida (atacar, curar, defender o animar)") end
  if not b or b.state == "vote" then return false, L("no hay ningún combate en marcha") end
  local turn = ns.BossTurnNow()
  if not turn or turn < 1 then return false, L("el combate aún no ha empezado") end
  if turn > C.BOSS_TURNS then return false, L("el combate ya ha terminado") end
  local key = b.id .. ":" .. turn
  if myBossActs[key] then return false, L("ya has elegido en este turno") end
  myBossActs[key] = act
  ns.AddOwn("BA;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(b.id) .. ";" .. act)
  return true
end

---------------------------------------------------------------------------
-- Torneo de deathroll
---------------------------------------------------------------------------
function ns.TourSignup()
  local S, me = ns.S, ns.MyKey()
  if not S or not me then return false, L("todavía no hay datos de la guild") end
  local now = GetServerTime()
  local w = ns.Sim.WeekIndex(now)
  if now >= ns.Sim.WeekStart(w) + C.TOUR_DRAW then return false, L("las inscripciones cierran el miércoles a medianoche; la semana que viene") end
  local t = S.tour
  if t and t.week == w then
    if t.inscr[me] then return false, L("ya estás apuntado") end
    if #t.players >= C.TOUR_MAX then return false, L("el torneo está completo (") .. C.TOUR_MAX .. ")" end
  end
  if ns.Chips() < C.TOUR_FEE then return false, L("necesitas ") .. C.TOUR_FEE .. L(" fichas") end
  ns.AddOwn("TE;" .. ns.Num(now))
  return true
end

function ns.MyTourMatch()
  local S, me = ns.S, ns.MyKey()
  local t = S and S.tour
  if not t or t.state ~= "running" or not me then return nil end
  local round = t.rounds[t.open or 0]
  if not round then return nil end
  for _, m in ipairs(round) do
    if (m.a == me or m.b == me) then return m, t end
  end
end

function ns.TourReady()
  local can, why = ns.CanPlay()
  if not can then return false, why end
  local m = ns.MyTourMatch()
  if not m then return false, L("no tienes ningún combate del torneo hoy") end
  if m.w then return false, L("tu combate de hoy ya ha terminado") end
  if m.ready[ns.MyKey()] then return false, L("ya estás listo; falta tu rival") end
  ns.AddOwn("TJ;" .. ns.Num(GetServerTime()) .. ";" .. ns.Esc(m.id))
  return true
end

---------------------------------------------------------------------------
-- Eventos del calendario
---------------------------------------------------------------------------
local EV_NEED = { advent = "invierno", trato = "halloween", hoguera = "solsticio" }
---------------------------------------------------------------------------
-- Roster
---------------------------------------------------------------------------
function ns.MyClassLevel()
  local cls
  if UnitClass then
    local ok, _, token = pcall(UnitClass, "player")
    if ok and type(token) == "string" then cls = token end
  end
  return cls or "?", UnitLevel("player") or 0
end

function ns.MyRosterEntry()
  local S = ns.S
  return S and S.roster and S.roster[ns.Me()]
end

-- oficial: apunta, cambia o quita (role nil) del roster a otro personaje. La clase y el nivel salen de la lista de la
-- guild (o de lo que ya tuviera apuntado); main nil = lo que ya tuviera (o main si no estaba).
function ns.OfficerSetRoster(guid, role, main)
  if not ns.AmOfficer() then return false, L("solo los oficiales") end
  local S = ns.S
  if not S or type(guid) ~= "string" then return false, L("todavía cargando") end
  if not role then
    ns.AddOwn("RX;" .. ns.Num(GetServerTime()) .. ";" .. guid .. ";-" .. ns.RankTag())
    return true
  end
  if not ns.ROLES[role] then return false, L("rol no válido (tanque, sanador o dps)") end
  local cur, inf = S.roster[guid], ns.rosterInfo and ns.rosterInfo[guid]
  local cls = (cur and cur.class ~= "?" and cur.class) or (inf and inf.class) or "?"
  local lvl = math.max((inf and tonumber(inf.level)) or 0, (cur and cur.lvl) or 0)
  if not ns.ClassCanRole(cls, role) then return false, L("esa clase no puede hacer ese rol") end
  if main == nil then main = (cur == nil) or cur.main end
  ns.AddOwn("RX;" .. ns.Num(GetServerTime()) .. ";" .. guid .. ";" .. role .. ";" .. (main and "1" or "0") .. ";" .. cls .. ";" .. lvl .. ns.RankTag())
  return true
end

-- rol: tank/heal/dps; main: true/false (nil = lo que ya tuviera; si es el primero de la cuenta, main)
function ns.SetRoster(role, main)
  if not ns.ROLES[role or ""] then return false, L("rol no válido (tanque, sanador o dps)") end
  local S, me = ns.S, ns.MyKey()
  if not S or not me then return false, L("todavía cargando") end
  local cur = ns.MyRosterEntry()
  if main == nil then
    if cur then main = cur.main
    else
      main = true
      for c, e in pairs(S.roster) do if e.main and ns.PlayerOf(c) == me then main = false end end
    end
  end
  local cls, lvl = ns.MyClassLevel()
  if not ns.ClassCanRole(cls, role) then
    local d = ns.CLASSES[cls]
    return false, (d and d.name or L("tu clase")) .. L(" no puede ser ") .. string.lower(ns.ROLES[role].name)
  end
  ns.AddOwn("RO;" .. ns.Num(GetServerTime()) .. ";" .. role .. ";" .. (main and "1" or "0") .. ";" .. cls .. ";" .. lvl)
  return true
end

---------------------------------------------------------------------------
-- Profesiones y equipo, leidos del juego (con alternativas: el cliente de Forever es moderno
-- pero con contenido clasico; si ninguna funciona, simplemente no se manda nada)
---------------------------------------------------------------------------
local function pack(...) return { n = select("#", ...), ... } end
-- llama a una funcion del juego si existe, sin errores; respeta los nil intermedios
local function call(f, ...)
  if type(f) ~= "function" then return nil end
  local r = pack(pcall(f, ...))
  if not r[1] then return nil end
  return (unpack or table.unpack)(r, 2, r.n)
end

function ns.ReadProfessions()
  local out, seen = {}, {}
  local function addP(name, lv, mx)
    if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return end
    if not ns.PROFESSIONS[name] then return end
    name = ns.PROF_ALIAS[name] or ns.PROF_ES[name] or name
    if seen[name] then return end
    seen[name] = true
    out[#out + 1] = { name = name, lv = tonumber(lv) or 0, mx = tonumber(mx) or 0 }
  end
  -- cliente moderno
  if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
    local idx = pack(call(GetProfessions))
    for i = 1, math.max(5, idx.n) do
      if idx[i] then
        local name, _, lv, mx = call(GetProfessionInfo, idx[i])
        addP(name, lv, mx)
      end
    end
  end
  -- cliente clasico: lista de habilidades
  if #out == 0 and type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
    local n = call(GetNumSkillLines) or 0
    for i = 1, n do
      local name, isHeader, _, rank, _, _, maxRank = call(GetSkillLineInfo, i)
      if not isHeader then addP(name, rank, maxRank) end
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

---------------------------------------------------------------------------
-- Recetas: solo se pueden leer con la ventana de la profesion abierta. Lo leido se junta con lo que
-- ya se tenia guardado de este personaje (los filtros de la ventana esconden recetas y las recetas no
-- se olvidan) y se manda si cambia. Van como ids de hechizo en deltas base 36.
---------------------------------------------------------------------------
local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
local function toB36(n)
  if n == 0 then return "0" end
  local s = ""
  while n > 0 do
    local d = n % 36
    s = string.sub(B36, d + 1, d + 1) .. s
    n = (n - d) / 36
  end
  return s
end

local function canonProf(name)
  if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return nil end
  if not ns.PROFESSIONS[name] then return nil end
  return ns.PROF_ALIAS[name] or ns.PROF_ES[name] or name
end

-- ids de receta (y, si se sabe, el id del objeto que fabrican) -> "delta." o "delta:objeto." (ordenados por receta, sin repetir)
function ns.EncodeRecipes(ids, items)
  local list, seen = {}, {}
  for _, id in ipairs(ids) do
    id = tonumber(id)
    if id and id > 0 and not seen[id] then seen[id] = true; list[#list + 1] = id end
  end
  table.sort(list)
  local out, prev = {}, 0
  for i, id in ipairs(list) do
    local it = items and tonumber(items[id])
    out[i] = toB36(id - prev) .. ((it and it > 0) and (":" .. toB36(it)) or "") .. "."
    prev = id
  end
  return table.concat(out)
end

-- devuelve la lista de ids de receta y un mapa receta -> objeto que fabrica
function ns.ParseRecipes(s)
  local out, items, cur = {}, {}, 0
  for tok, it in string.gmatch(s or "", "([0-9a-z]+):?([0-9a-z]*)%.") do
    cur = cur + (tonumber(tok, 36) or 0)
    out[#out + 1] = cur
    if it ~= "" then items[cur] = tonumber(it, 36) end
  end
  return out, items
end

-- nombre de una receta (el del idioma del cliente); en cache porque se pide muchas veces
local recipeNames, itemNames = {}, {}
-- nombre de una receta: el del objeto que fabrica si el juego ya lo conoce; si no, el del hechizo de la receta
function ns.RecipeName(id, item)
  if item and item > 0 then
    local n = itemNames[item]
    if not n then
      local v = ns.ItemInfoName(item)
      if v then n = v; itemNames[item] = v end
    end
    if n then return n end
  end
  local n = recipeNames[id]
  if n then return n end
  if C_Spell and C_Spell.GetSpellName then n = call(C_Spell.GetSpellName, id) end
  if not n and type(GetSpellInfo) == "function" then
    n = call(GetSpellInfo, id)
    if type(n) == "table" then n = n.name end
  end
  if type(n) ~= "string" or n == "" or (issecretvalue and issecretvalue(n)) then return "#" .. id end
  recipeNames[id] = n
  return n
end

-- lee la ventana de profesion abierta: devuelve nombre de la profesion y lista de ids, o nil
function ns.ReadRecipes()
  if call(IsTradeSkillLinked) then return nil end
  if C_TradeSkillUI and (call(C_TradeSkillUI.IsTradeSkillLinked) or call(C_TradeSkillUI.IsTradeSkillGuild)) then return nil end
  local prof, ids, seen, items = nil, {}, {}, {}
  local function addId(id, link)
    id = tonumber(id)
    if id and id > 0 and not seen[id] then
      seen[id] = true; ids[#ids + 1] = id
      local it = tonumber(string.match(link or "", "item:(%d+)"))
      if it then items[id] = it end
    end
  end
  -- cliente moderno
  if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeInfo then
    local info = call(C_TradeSkillUI.GetBaseProfessionInfo)
    if type(info) == "table" then prof = canonProf(info.parentProfessionName) or canonProf(info.professionName) end
    for _, id in ipairs(call(C_TradeSkillUI.GetAllRecipeIDs) or {}) do
      local ri = call(C_TradeSkillUI.GetRecipeInfo, id)
      if type(ri) == "table" and ri.learned then
        local sch = call(C_TradeSkillUI.GetRecipeSchematic, id, false)
        addId(id, (type(sch) == "table" and sch.outputItemID) and ("item:" .. sch.outputItemID) or nil)
      end
    end
  end
  -- cliente clasico: ventana de profesion
  if #ids == 0 and type(GetNumTradeSkills) == "function" then
    prof = canonProf((call(GetTradeSkillLine)))
    for i = 1, call(GetNumTradeSkills) or 0 do
      local _, typ = call(GetTradeSkillInfo, i)
      if typ ~= "header" and typ ~= "subheader" then
        local link = call(GetTradeSkillRecipeLink, i)
        if link and ns.CacheReagents then
          ns.CacheReagents(link,i,GetTradeSkillNumReagents,GetTradeSkillReagentInfo,GetTradeSkillReagentItemLink)
        end
        addId(string.match(link or "", "enchant:(%d+)") or string.match(link or "", "spell:(%d+)"), call(GetTradeSkillItemLink, i))
      end
    end
  end
  -- cliente clasico: ventana de "creaciones" (encantamiento)
  if #ids == 0 and type(GetNumCrafts) == "function" then
    prof = canonProf((call(GetCraftDisplaySkillLine)))
    for i = 1, call(GetNumCrafts) or 0 do
      local _, _, typ = call(GetCraftInfo, i)
      if typ ~= "header" and typ ~= "subheader" then
        local link = call(GetCraftRecipeLink, i)
        if link and ns.CacheReagents then
          ns.CacheReagents(link,i,GetCraftNumReagents,GetCraftReagentInfo,GetCraftReagentItemLink)
        end
        addId(string.match(link or "", "enchant:(%d+)") or string.match(link or "", "spell:(%d+)"), call(GetCraftItemLink, i))
      end
    end
  end
  if not prof or #ids == 0 then return nil end
  return prof, ids, items
end

function ns.RecipeProfCode(name)
  for i, n in ipairs(ns.RECIPE_PROFS) do if n == name then return i end end
  return nil
end

-- manda las recetas de la profesion abierta si hay alguna nueva respecto a lo ya compartido
function ns.SendRecipes()
  if not ns.ready or not ns.S or not ns.cdb then return end
  local prof, ids, items = ns.ReadRecipes()
  if not prof then return end
  local code = ns.RecipeProfCode(prof)
  if not code then return end
  ns.cdb.recipes = ns.cdb.recipes or {}
  local oldIds, oldItems = ns.ParseRecipes(ns.cdb.recipes[prof])
  for _, id in ipairs(oldIds) do ids[#ids + 1] = id; if not items[id] then items[id] = oldItems[id] end end
  local enc = ns.EncodeRecipes(ids, items)
  ns.cdb.recipes[prof] = enc
  local cur = ns.S.rcp and ns.S.rcp[ns.Me()] and ns.S.rcp[ns.Me()][code]
  if cur and cur.s == enc then return end
  -- trozos de ns.RECIPE_CHUNK letras como mucho, cortados entre ids
  local chunks, buf = {}, ""
  for tok in string.gmatch(enc, "[0-9a-z:]+%.") do
    if #buf + #tok > ns.RECIPE_CHUNK then chunks[#chunks + 1] = buf; buf = "" end
    buf = buf .. tok
  end
  if buf ~= "" then chunks[#chunks + 1] = buf end
  while #chunks > ns.RECIPE_MAX_CHUNKS do chunks[#chunks] = nil end -- (muchisimas recetas: se quedan las primeras)
  local tot = #chunks
  if tot == 0 then return end
  local t = ns.Num(GetServerTime())
  for i = 1, tot do
    ns.AddOwn("RC;" .. t .. ";" .. code .. ";" .. i .. ";" .. tot .. ";" .. chunks[i])
  end
end

local todoDue
function ns.QueueTodoScan()
  if todoDue or not ns.TodoScanTradeSkill then return end
  todoDue = true
  C_Timer.After(2, function() todoDue = nil; pcall(ns.TodoScanTradeSkill) end)
end

local recipesDue
function ns.QueueRecipes(delay)
  if recipesDue then return end
  recipesDue = true
  C_Timer.After(delay or 2, function() recipesDue = nil; ns.SendRecipes() end)
end


---------------------------------------------------------------------------
-- Anuncio de reclutamiento. WoW solo deja escribir en canales publicos con un clic o una tecla
-- del jugador, asi que el addon avisa cuando toca y el anuncio sale al pulsar el boton.
---------------------------------------------------------------------------
function ns.RecruitCfg()
  ns.db.recruit = ns.db.recruit or {}
  local r = ns.db.recruit
  if r.on == nil then r.on = false end
  if not r.msg or r.msg == "" then r.msg = ns.RECRUIT_DEFAULT end
  r.every = math.max(ns.RECRUIT_MIN, math.min(ns.RECRUIT_MAX, tonumber(r.every) or ns.RECRUIT_EVERY))
  r.last = r.last or 0
  return r
end

-- canales en los que estas (General, Comercio, BuscarGrupo...)
function ns.RecruitChannels()
  local out = {}
  if type(GetChannelList) ~= "function" then return out end
  local v = pack(call(GetChannelList))
  local i = 1
  while i <= v.n do
    if type(v[i]) == "number" and type(v[i + 1]) == "string" then
      out[#out + 1] = { id = v[i], name = v[i + 1] }
      i = i + 2
      if type(v[i]) == "boolean" then i = i + 1 end -- en el cliente moderno va un tercer valor
    else
      i = i + 1
    end
  end
  return out
end

function ns.RecruitChannel()
  local cfg = ns.RecruitCfg()
  local list = ns.RecruitChannels()
  if cfg.chan then
    for _, ch in ipairs(list) do if ch.name == cfg.chan then return ch end end
  end
  for _, want in ipairs({ "Comercio", "Trade", "BuscarGrupo", "LookingForGroup", "General" }) do
    for _, ch in ipairs(list) do if string.find(ch.name, want, 1, true) then return ch end end
  end
  return list[1]
end

-- tiene que llamarse desde un clic del jugador
function ns.RecruitSend()
  local cfg = ns.RecruitCfg()
  local ch = ns.RecruitChannel()
  if not ch then return false, L("no estás en ningún canal (General, Comercio...)") end
  local id = ch.id
  if type(GetChannelName) == "function" then
    local n = call(GetChannelName, ch.name)
    if type(n) == "number" and n > 0 then id = n end
  end
  local ok = pcall(SendChatMessage, string.sub(cfg.msg, 1, 255), "CHANNEL", nil, id)
  if not ok then return false, L("el juego no ha dejado enviar el mensaje") end
  cfg.last = GetServerTime()
  return true, ch.name
end

-- segundos hasta el siguiente aviso (0 = ya toca)
function ns.RecruitDue()
  local cfg = ns.RecruitCfg()
  return math.max(0, cfg.last + cfg.every * 60 - GetServerTime())
end

function ns.LeaveRoster()
  if not ns.MyRosterEntry() then return false, L("este personaje no está en el roster") end
  ns.AddOwn("RO;" .. ns.Num(GetServerTime()) .. ";-")
  return true
end

-- si cambia el nivel o la clase de un personaje apuntado, se actualiza solo
function ns.RosterAutoUpdate()
  local e = ns.MyRosterEntry()
  if not e or not ns.ready then return end
  local cls, lvl = ns.MyClassLevel()
  if lvl ~= e.lvl or (cls ~= "?" and cls ~= e.class) then ns.SetRoster(e.role, e.main) end
end

function ns.EventAction(kind)
  local S, me = ns.S, ns.MyKey()
  if not S or not me then return false, L("todavía cargando") end
  local need = EV_NEED[kind]
  if not need then return false, L("acción no válida") end
  local now = GetServerTime()
  if not ns.Sim.EventActive(S, now, need) then return false, L("eso solo se puede durante ") .. ns.EVENTS[need].name end
  if ns.EventDoneToday(kind) then return false, L("ya lo has hecho hoy; mañana más") end
  if kind == "hoguera" and (S.stage == 0 or S.rescue) then return false, L("ahora no puede saltar la hoguera") end
  local can, why = ns.CanPlay()
  if not can then return false, why end
  ns.AddOwn("EV;" .. ns.Num(now) .. ";" .. kind)
  return true
end

function ns.EventDoneToday(kind)
  local S, me = ns.S, ns.MyKey()
  local ed = S and S.evd
  return ed and ed.day == ns.Sim.DayIndex(GetServerTime()) and ed.u[me .. ":" .. kind] or false
end

function ns.SendLetter(target, text)
  local S, me = ns.S, ns.MyKey()
  if not S or not me then return false, L("todavía cargando") end
  if not ns.Sim.EventActive(S, GetServerTime(), "amor") then return false, L("las cartas solo se pueden mandar en Amor en el aire") end
  if not target then return false, L("elige primero a quién") end
  if ns.PlayerOf(target) == me then return false, L("no te puedes mandar una carta a ti mismo (aunque te quieras mucho)") end
  text = ns.SanitizeText(text or "", 80)
  if text == "" then return false, L("escribe algo bonito") end
  if ns.EventDoneToday("carta") then return false, L("ya has mandado una carta hoy") end
  ns.AddOwn("EV;" .. ns.Num(GetServerTime()) .. ";carta;" .. ns.Esc(target) .. ";" .. ns.Esc(text))
  return true
end

-- campanadas de Nochevieja: 12 campanadas, una cada 3 s desde las 00:00 del 1 de enero
function ns.UvasStart()
  local now = GetServerTime()
  local _, m, d = ns.MadridDate(now + 120)
  if m == 1 and d == 1 then return ns.Sim.DayStart(ns.Sim.DayIndex(now + 120)) end
end
local uvas = {}
function ns.UvasEat()
  local t0 = ns.UvasStart()
  if not t0 then return false, L("las campanadas son a medianoche del 31 de diciembre") end
  local dt = GetServerTime() - t0
  local i = math.floor(dt / 3)
  if dt < 0 or i > 11 then return false, L("no hay campanada ahora") end
  if dt % 3 > 1 then return false, L("¡demasiado pronto! espera a la campanada") end
  uvas[t0] = uvas[t0] or {}
  if uvas[t0][i] then return false, L("esa uva ya te la has comido") end
  uvas[t0][i] = true
  return true, i + 1
end
function ns.UvasCount()
  local t0 = ns.UvasStart()
  local n = 0
  for _ in pairs(t0 and uvas[t0] or {}) do n = n + 1 end
  return n
end
local uvasSent = {}
function ns.UvasFinish()
  local t0 = ns.UvasStart()
  if not t0 or uvasSent[t0] then return end
  uvasSent[t0] = true
  ns.AddOwn("EV;" .. ns.Num(GetServerTime()) .. ";uvas;" .. ns.UvasCount())
end

function ns.SetGuildBirthday(txt)
  local d, m = string.match(txt or "", "^%s*(%d+)%s*/%s*(%d+)%s*$")
  d, m = tonumber(d), tonumber(m)
  if not d or not m or m < 1 or m > 12 or d < 1 or d > 31 then return false, L("escribe la fecha así: 15/3") end
  if not ns.AmOfficer() then return false, L("solo los oficiales pueden poner el cumpleaños de la guild") end
  ns.AddOwn("GB;" .. ns.Num(GetServerTime()) .. ";" .. m .. ";" .. d .. ns.RankTag())
  return true
end

-- avisos de jefe y torneo (una vez por cosa)
local seenBT = {}
local function onlineSet()
  local on = {}
  for _, e in ipairs(ns.AddonPlayers(false)) do if e.online then on[e.a] = true end end
  return on
end
function ns.CheckBossTour()
  local S, me = ns.S, ns.MyKey()
  if not S or not me or not ns.UI then return end
  -- resultados de eventos y cartas de amor para mi
  for _, e in ipairs(S.evLog or {}) do
    local key = "ev:" .. e.t .. ":" .. e.a .. ":" .. e.kind
    if not seenBT[key] then
      seenBT[key] = true
      if e.a == me and GetServerTime() - e.t < 120 then ns.UI.Notify(e.x, true) end
    end
  end
  for _, l in ipairs(S.letters or {}) do
    local key = "carta:" .. l.id
    if not seenBT[key] then
      seenBT[key] = true
      if l.to == me and GetServerTime() - l.t < 3 * 86400 then
        ns.UI.Notify(L("¡Has recibido una carta de amor anónima! «") .. l.x .. "»", true)
        ns.Print(L("Carta de amor anónima: «") .. l.x .. "»")
      end
    end
  end
  local b = S.boss
  if b and b.state == "fight" and b.log and #b.log > 0 then
    local key = b.id .. ":log" .. #b.log
    if not seenBT[key] then
      seenBT[key] = true
      local l = b.log[#b.log]
      if b.part[me] then
        ns.Print(string.format(L("Turno %d: %s pega %d%% · el jefe hace %d de daño%s · vida %d%% / jefe %d%%"),
          l.turn, ns.S.name or L("La mascota"), math.floor(l.dmg + 0.5), math.floor(l.hit + 0.5), l.heavy and L(" (¡golpe fuerte!)") or "",
          math.floor(b.php + 0.5), math.floor(b.bhp + 0.5)))
      end
      if b.heavy and b.part[me] then ns.UI.Notify(ns.BOSSES[b.key].name .. L(" prepara ") .. ns.BOSSES[b.key].big .. L(" ¡Defended!"), true) end
    end
  end
  local m = ns.MyTourMatch()
  if m and not m.w and m.b then
    local key = m.id .. ":open"
    if not seenBT[key] then
      seenBT[key] = true
      local rival = (m.a == me) and m.b or m.a
      ns.UI.Notify(L("Torneo: hoy juegas contra ") .. ns.Short(rival) .. L(". Entra en Casino > Torneo y pulsa «Estoy listo»."), true)
    end
    local rival = (m.a == me) and m.b or m.a
    local on = onlineSet()
    local key2 = m.id .. ":online"
    if on[rival] and not seenBT[key2] and not S.duels[m.id] then
      seenBT[key2] = true
      ns.UI.Notify(L("Tu combate del torneo contra ") .. ns.Short(rival) .. L(" está listo: está conectado."), true)
    end
  end
end

-- avisos de casino que te afectan (resultados, retos, tu turno)
local seenCasino
function ns.CheckCasino()
  local S, me = ns.S, ns.MyKey()
  if not S or not me or not ns.UI then return end
  local first = (seenCasino == nil)
  seenCasino = seenCasino or {}
  for _, r in ipairs(S.games) do
    if not seenCasino[r.id] then
      seenCasino[r.id] = true
      if not first and r.a == me then ns.UI.GameResult(r) end
    end
  end
  for id, d in pairs(S.duels) do
    local key = id .. ":" .. d.state .. ":" .. #d.rolls
    if not seenCasino[key] then
      seenCasino[key] = true
      do
        if d.state == "pending" and ns.SamePlayer(d.b, me) and not ns.SamePlayer(d.a, me) then
          ns.UI.Notify(ns.Short(d.a) .. L(" te reta a un deathroll por ") .. d.bet .. L(" fichas. Acéptalo en Casino o con /mascota aceptar."), true)
        elseif d.state == "playing" and ns.SamePlayer(d.turn, me) then
          local last = d.rolls[#d.rolls]
          ns.UI.Notify((last and (ns.Short(last.a) .. L(" saca ") .. last.v .. ". ") or "") .. L("¡Te toca tirar (1-") .. d.cur .. ")!", true)
        end
      end
    end
  end
  for _, se in ipairs(S.seasons or {}) do
    local key = "season:" .. se.week
    if not seenCasino[key] then
      seenCasino[key] = true
      local won = false
      for _, a in ipairs(se.winners) do if a == me then won = true end end
      if not first and won then
        ns.UI.Notify(L("¡HAS GANADO LA SEMANA DEL CASINO con ") .. se.chips .. L(" fichas!") ..
          (se.prize and (L(" Premio: ") .. se.prize .. L(". Pídeselo a un oficial.")) or ""))
        if not ns.UI.Quiet() and ns.Notif().sound and ns.NotifOn("personal","screen") then pcall(PlaySound, 888) end
      end
    end
  end
  for _, d in ipairs(S.duelLog) do
    local key = d.id .. ":end"
    if not seenCasino[key] then
      seenCasino[key] = true
      if not first and (d.a == me or ns.SamePlayer(d.b, me)) and not d.winner then
        ns.UI.Notify(L("Deathroll anulado: nadie tiraba. Se han devuelto las fichas."))
      elseif not first and (d.a == me or ns.SamePlayer(d.b, me)) and d.winner then
        local last = d.rolls[#d.rolls]
        ns.UI.Notify((last and (ns.Short(last.a) .. L(" saca un 1. ")) or "") ..
          (d.tour and (d.winner == me and L("¡Ganas tu combate del torneo! Pasas de ronda.") or L("Has caído en el torneo de deathroll."))
            or (d.winner == me and (L("¡Ganas el deathroll! +") .. d.bet * 2 .. L(" fichas.")) or L("Has perdido el deathroll."))))
      end
    end
  end
end

---------------------------------------------------------------------------
-- Reacciones a registros de otros (bocadillos)
---------------------------------------------------------------------------
function ns.OnRemoteRecord(r)
  if not ns.UI or not ns.S then return end
  if r.k == "D" and GetServerTime() - r.t < 120 then
    local list = ns.DEATH_COMMENTS
    ns.UI.Say(string.format(list[math.random(#list)], ns.Short(r.a)))
  elseif r.k == "C" and r.l > 0 and GetServerTime() - r.t < 300 then
    local list = ns.LEVEL_COMMENTS
    ns.UI.Say(string.format(list[math.random(#list)], ns.Short(r.a), r.mx))
  end
end

---------------------------------------------------------------------------
-- Eventos del juego
---------------------------------------------------------------------------
local function safe(fn, ...)
  local ok, a, b, c, d = pcall(fn, ...)
  if ok then return a, b, c, d end
end

local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end


-- al empezar una tirada de dados el objeto puede no estar aun en la cache del juego (GetLootRollItemLink da nil):
-- se reintenta un poco, para que el aviso de BiS salte aunque no abras el cuerpo
local function lootRollItem(rollID, tries)
  if not GetLootRollItemLink then return end
  if GetLootRollItemInfo then safe(GetLootRollItemInfo, rollID) end
  local link = safe(GetLootRollItemLink, rollID)
  if type(link) == "string" and notSecret(link) and string.find(link, "item:", 1, true) then
    ns.BisDrop(link)
  elseif (tries or 0) < 10 and C_Timer then
    C_Timer.After(0.5, function() lootRollItem(rollID, (tries or 0) + 1) end)
  end
end
ns.BisCheckRoll = lootRollItem
local function lootWindow()
  if not (GetNumLootItems and GetLootSlotLink) then return end
  local n = safe(GetNumLootItems) or 0
  for i = 1, n do ns.BisDrop(safe(GetLootSlotLink, i)) end
end

-- texto "Objeto BiS" en el tooltip de los objetos
do
  local function addLine(tip, data)
    local id = data and data.id
    if not id or not notSecret(id) or not tip or not tip.AddLine then return end
    local lines = ns.BisTooltipLines(id)
    local who = ns.BisWhoLines(id) -- de quien de la guild es BiS (opcion, de serie apagada)
    local srl = ns.ReserveTooltipLines and ns.ReserveTooltipLines(id) -- quien lo ha reservado esta semana
    if srl then who = who or {}; for _, l in ipairs(srl) do who[#who + 1] = l end end
    if who then
      lines = lines or {}
      for _, l in ipairs(who) do lines[#lines + 1] = l end
    end
    if lines then
      for _, line in ipairs(lines) do tip:AddLine(line) end
      if tip.Show then tip:Show() end
    end
  end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, addLine)
  end
end

local ev = CreateFrame("Frame")
local lastBoss = {}
local groupMinutes = 0
local loginTime

local function onZone()
  local zone = safe(GetZoneText) or ""
  local sub = safe(GetSubZoneText) or ""
  if zone == "" or not notSecret(zone) or not notSecret(sub) then return end
  local key = zone .. "/" .. sub
  if not ns.cdb.zones[key] then
    ns.cdb.zones[key] = true
    if ns.cdb.zonesInit then ns.AddPending("z", 1) end
  end
end

local function bossKilled(id)
  id = tonumber(id) or 0
  local t = GetTime()
  if lastBoss[id] and t - lastBoss[id] < 120 then return end
  lastBoss[id] = t
  ns.AddPending("b", 1)
end

local function groupTick()
  if InCombatLockdown() then return end
  if not IsInGroup() then return end
  local n = GetNumSubgroupMembers() or 0
  local found = false
  for i = 1, n do
    local isG = safe(UnitIsInMyGuild, "party" .. i)
    if isG and notSecret(isG) then found = true; break end
  end
  if found then
    groupMinutes = groupMinutes + 1
    if groupMinutes >= 10 then
      groupMinutes = 0
      ns.AddPending("g", 1)
    end
  end
end

local sessionKey
local function changeGuild()
  local key = ns.GuildKey()
  if sessionKey == key then return end
  local old = sessionKey and ns.db.guilds[sessionKey]
  if old then
    for _, payload in ipairs(ownQueue) do defer(old, ns.Me(), payload) end
    if hasPending() then
      defer(old, ns.Me(), table.concat({"C", ns.Num(GetServerTime()), pending.q, pending.l, UnitLevel("player") or 0,
        pending.fi, pending.z, pending.b, pending.g, pending.p}, ";"))
    end
  end
  sessionKey, ownQueue = key, {}
  for _, k in ipairs(ns.KEYS) do pending[k] = 0 end
  gemGame, gemPending, gemLastMove, gemPendingPts = nil, {}, 0, 0
  ns.S, ns.ready, ns.names, ns.parseCache = nil, false, {}, {}
  cancelRecompute(); ns.DropSortCache()
  if ns.UI then ns.UI.ClearActivity() end
  ns.Comm.ChangeGuild()
  ns.UpdateRoster()
  ns.ResetLootGuild()
  if key then
    local epoch = ns.guildEpoch
    ns.Comm.SendSummary()
    C_Timer.After(20, function() if epoch == ns.guildEpoch then ns.SetReady() end end)
  end
  ns.MarkDirty()
end

local function startup()
  if ns.started then return end
  if not ns.Me() then return end
  sessionKey = ns.GuildKey()
  ns.started = true
  loginTime = GetTime()
  ns.Comm.Init()
  if IsInGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
  if ns.UI then ns.UI.Create(); pcall(ns.UI.TrinketInit) end
  onZone()
  ns.cdb.zonesInit = true
  ns.EnsureIdentity()
  if not ns.GuildOnly() then pcall(ns.RetryUnknown) end
  ns.Recompute()

  if not ns.GuildOnly() then
    C_Timer.NewTicker(C.FLUSH_EVERY, ns.Flush)
    C_Timer.NewTicker(60, groupTick)
  end
  C_Timer.NewTicker(30, function()
    if dirty or not ns.S or (not ns.GuildOnly() and GetServerTime() - ns.S.t > 60) then ns.Recompute() end
  end)
  -- rehacer la partida es caro (copia el estado y reprocesa 2 dias de registros). En vez de hacerlo
  -- cada 2 s en mitad de una sincronizacion o una rafaga de actividad, se espera a que se calme:
  -- como mucho uno cada 8 s mientras llegan registros, y uno enseguida en cuanto paran.
  local lastCompute = 0
  C_Timer.NewTicker(2, function()
    if not dirty then return end
    local t = GetTime()
    if t - lastRecv < 1.5 and t - lastCompute < 8 then return end
    lastCompute = t
    ns.Recompute()
  end)
  -- pedir la lista de la guild cada 30 s: asi se sabe quien esta conectado de verdad
  C_Timer.NewTicker(30, function()
    if IsInGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
  end)
  if not ns.GuildOnly() then
  C_Timer.NewTicker(1, function()
    ns.GemIdle()
    local S, now = ns.S, GetServerTime()
    for _, g in pairs(S and S.crashes or {}) do
      local due = (g.at and g.at < g.ct) and (g.t + g.at) or (g.t + g.ct)
      if now >= due then ns.Recompute(); return end
    end
  end)
  C_Timer.NewTicker(1, function()
    local b = ns.S and ns.S.boss
    if not b or b.state == "vote" and GetServerTime() < b.t + C.BOSS_VOTE then return end
    local now = GetServerTime()
    local due = (b.state == "vote" and b.t + C.BOSS_VOTE) or (b.state == "prep" and b.start) or (b.start + b.turn * C.BOSS_TURN)
    if now >= due then ns.Recompute() end
  end)
  end
  C_Timer.After(3 + math.random() * 3, function() ns.Comm.SendSummary() end)
  local epoch = ns.guildEpoch
  C_Timer.After(20, function() if epoch == ns.guildEpoch then ns.SetReady() end end) -- si nadie contesta, a los 20 s se empieza igual
  C_Timer.After(120, ns.RosterAutoUpdate)
  C_Timer.After(45, ns.SendProfGear)
  C_Timer.NewTicker(C.SUMMARY_EVERY, function()
    ns.Comm.PeriodicSummary()
    pcall(ns.SendMinVer)
    pcall(ns.ReadOnlyWarn)
    pcall(ns.FlushPendingOwn)
    pcall(ns.WarnOldVersions)
  end)
  C_Timer.NewTicker(15, function() pcall(ns.Comm.RequestGaps) end)
  C_Timer.NewTicker(600, function()
    ns.Comm.CleanBuffers()
    if GetTime() - loginTime > 300 then ns.Comm.MaybeCreateSnapshot() end
  end)
end

ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_GUILD_UPDATE")
ev:RegisterEvent("GUILD_ROSTER_UPDATE")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("PLAYER_DEAD")
ev:RegisterEvent("LOOT_OPENED")
pcall(ev.RegisterEvent, ev, "START_LOOT_ROLL")
ev:RegisterEvent("ZONE_CHANGED")
ev:RegisterEvent("ZONE_CHANGED_INDOORS")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("ENCOUNTER_END")
ev:RegisterEvent("BOSS_KILL")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_LOGOUT")
pcall(ev.RegisterEvent, ev, "PLAYER_EQUIPMENT_CHANGED")
pcall(ev.RegisterEvent, ev, "SKILL_LINES_CHANGED")
pcall(ev.RegisterEvent, ev, "CHAT_MSG_COMBAT_FACTION_CHANGE")
for _,event in ipairs({"BANKFRAME_OPENED","BANKFRAME_CLOSED","PLAYERBANKSLOTS_CHANGED","PLAYERBANKBAGSLOTS_CHANGED"}) do
  pcall(ev.RegisterEvent,ev,event)
end
pcall(ev.RegisterEvent, ev, "BAG_UPDATE_DELAYED")
pcall(ev.RegisterEvent, ev, "BAG_UPDATE_COOLDOWN")
pcall(ev.RegisterEvent, ev, "TRADE_SKILL_LIST_UPDATE")
pcall(ev.RegisterEvent, ev, "TRADE_SKILL_SHOW")
pcall(ev.RegisterEvent, ev, "CRAFT_SHOW")

ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  if event == "ADDON_LOADED" then
    if a1 == ADDON then ns.InitDB() end
  elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
    if not ns.db then ns.InitDB() end
    startup()
    if ns.started then
      changeGuild()
      ns.MarkDirty()
      if ns.TodoLoginReminder and not ns.todoRemindedLogin then
        ns.todoRemindedLogin = true
        C_Timer.After(10, function() pcall(ns.TodoLoginReminder) end)
      end
    end
  elseif not ns.started then
    return
  elseif event == "PLAYER_GUILD_UPDATE" then
    changeGuild()
    ns.EnsureIdentity()
    ns.MarkDirty()
  elseif event == "GUILD_ROSTER_UPDATE" then
    changeGuild()
    ns.RosterEvent()
    -- la partida (Sim) no depende de la lista de la guild: no hace falta rehacerla (era el pico de CPU
    -- de ~150 ms cada pocos segundos, porque este evento salta sin parar). Solo se repinta, con tope.
    local tn = GetTime()
    if ns.UI and (not rosterPaint or tn - rosterPaint >= 5) then rosterPaint = tn; ns.UI.Refresh() end
  elseif event == "QUEST_TURNED_IN" then
    ns.AddPending("q", 1)
    if ns.TodoOnQuest then
      local okN, npc = pcall(UnitName, "npc")
      ns.TodoOnQuest(a1, okN and npc or nil)
    end
  elseif event == "CHAT_MSG_COMBAT_FACTION_CHANGE" then
    if ns.TodoOnFaction then ns.TodoOnFaction(a1) end
  elseif event=="BANKFRAME_OPENED" or event=="BANKFRAME_CLOSED" or event=="PLAYERBANKSLOTS_CHANGED" or event=="PLAYERBANKBAGSLOTS_CHANGED" then
    ns.InvalidateEquipment()
  elseif event == "BAG_UPDATE_DELAYED" or event == "BAG_UPDATE_COOLDOWN" then
    if event=="BAG_UPDATE_DELAYED" then ns.InvalidateEquipment() end
    if ns.UI and ns.UI.QueueTrinketRefresh then ns.UI.QueueTrinketRefresh() end
  elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "SKILL_LINES_CHANGED" or event == "TRADE_SKILL_LIST_UPDATE" then
    if ns.UI and ns.UI.QueueTrinketRefresh then ns.UI.QueueTrinketRefresh() end
    if event=="PLAYER_EQUIPMENT_CHANGED" then ns.InvalidateEquipment() end
    ns.QueueProfGear(15)
    if event == "TRADE_SKILL_LIST_UPDATE" then ns.QueueRecipes(3); ns.QueueTodoScan() end
  elseif event == "TRADE_SKILL_SHOW" or event == "CRAFT_SHOW" then
    ns.QueueRecipes(3); ns.QueueTodoScan()
  elseif event == "PLAYER_LEVEL_UP" then
    ns.AddPending("l", 1)
    C_Timer.After(3, ns.RosterAutoUpdate)
    C_Timer.After(1, ns.Flush)
    if ns.UI then ns.UI.Say(string.format(ns.LEVEL_COMMENTS[1], ns.MyName() or "?", tonumber(a1) or 0)) end
  elseif event == "PLAYER_DEAD" then
    if ns.GuildOnly() then return end
    local inInst = safe(IsInInstance)
    ns.AddOwn("D;" .. ns.Num(GetServerTime()) .. ";" .. (inInst and "1" or "0"))
    if ns.UI then
      local list = ns.DEATH_COMMENTS
      ns.UI.Say(string.format(list[math.random(#list)], ns.MyName() or "?"))
    end
  elseif event == "LOOT_OPENED" then
    ns.Comm.LootPriority()
    if IsFishingLoot and safe(IsFishingLoot) then ns.AddPending("fi", 1) end
    lootWindow()
  elseif event == "START_LOOT_ROLL" then
    ns.Comm.LootPriority()
    if notSecret(a1) then lootRollItem(a1) end
  elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED_NEW_AREA" then
    onZone()
  elseif event == "ENCOUNTER_END" then
    if notSecret(a5) and a5 == 1 then bossKilled(a1) end
  elseif event == "BOSS_KILL" then
    if notSecret(a1) then bossKilled(a1) end
  elseif event == "PLAYER_REGEN_DISABLED" then
    if ns.UI then ns.UI.SetCombat(true) end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if ns.UI then ns.UI.SetCombat(false) end
    if ns.RaidPerf then ns.PerfAfterCombat() end
  elseif event == "PLAYER_LOGOUT" then
    if not ns.GuildOnly() then pcall(ns.GemFlush) end
    ns.SetReady() -- no perder lo pendiente si se sale nada mas entrar
    ns.Flush()
  end
end)

-- Las cantidades son locales. No se envían suposiciones a la hermandad.
local function reagentID(link)
  if type(link)~="string" then return end
  local id=tonumber(link:match("item:(%d+)") or "")
  if id and id>0 then return id end
end

function ns.CacheReagents(link,index,num,info,getLink)
  if not ns.db or not num or not info then return end
  local id=tonumber(link:match("enchant:(%d+)") or link:match("spell:(%d+)") or "")
  if not id then return end
  local old=ns.db.reagents and ns.db.reagents[id]
  local list={}
  for i=1,call(num,index) or 0 do
    local name,_,n=call(info,index,i)
    if not name or not tonumber(n) then return end
    list[i]=n.." × "..name
    local item=reagentID(call(getLink,index,i))
    if not item and old and old[i]==list[i] and old.items then item=old.items[i] end
    if item then
      list.items=list.items or {}
      list.items[i]=item
    end
  end
  if #list>0 then
    ns.db.reagents=ns.db.reagents or {}
    ns.db.reagents[id]=list
  end
end

-- En cachés antiguas sólo hay texto. Resolverlo al consultar esta receta,
-- nunca recorriendo todas las profesiones ni asociando un objeto por aproximación.
local function materialByName(name)
  local found,link=call(C_Item and C_Item.GetItemInfo or GetItemInfo,name)
  local item=found==name and reagentID(link)
  if item then return item end
  local instant=call(C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant,name)
  if type(instant)=="number" and instant>0 and ns.ItemInfoName(instant)==name then return instant end
end

-- Conservar las líneas para la ficha de receta y dar a cada ingrediente su
-- propia fila interactiva. Las alternativas de un hueco no se suman.
function ns.RecipeMaterials(id)
  local sch=call(C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic,id,false)
  local list,rows={},{}
  local product=sch and tonumber(sch.outputItemID)
  if product and product<=0 then product=nil end
  for _,slot in ipairs(sch and sch.reagentSlotSchematics or {}) do
    local n=tonumber(slot.quantityRequired)
    if n and n>0 then
      local opts={}
      for _,r in ipairs(slot.reagents or {}) do
        local item=tonumber(r.itemID)
        if item and item>0 then
          local name=ns.ItemName(item)
          rows[#rows+1]={item=item,name=name,qty=n,alt=#opts>0}
          opts[#opts+1]=name
        end
      end
      if #opts>0 then list[#list+1]=n.." × "..table.concat(opts," / ") end
    end
  end
  if #list==0 then
    list=ns.db and ns.db.reagents and ns.db.reagents[id] or {}
    for i,line in ipairs(list) do
      local qty,name=line:match("^(%d+) × (.+)$")
      local item=list.items and list.items[i]
      if not item and name then
        item=materialByName(name)
        if item then
          list.items=list.items or {}
          list.items[i]=item
        end
      end
      rows[i]={item=item,name=name or line,qty=tonumber(qty)}
    end
  end
  return list,rows,product
end
