-- Guild Helper - comunicacion entre addons (canal GUILD y susurros). Descripcion completa: PROTOCOLO.md
--
-- Mensajes (separados por ';', maximo 255 bytes):
--   R;autor;seq;payload               un registro (aportacion, voto, etc.)
--   S;proto;ver;dia;n;hash;guid;nombre;lo;hi;huella;lista   resumen: quien soy, que registros tengo
--        y una huella de lo que tengo y de como veo la mascota (para comprobar que coincidimos)
--   Q;dia                              (susurro) pide mi snapshot
--   P;dia;i;n;hash;trozo               (susurro) trozo de snapshot
--   K;dia[;guid]                       pide una puesta al dia (por susurro; por GUILD si va con el guid del ayudante)
--   Y;turno                            fin de tanda privada (se negocia en el sexto campo de K)
--   B;autor;seq=payload,seq=payload... varios registros del mismo autor juntos (susurro o guild)
--   N;autor;desde;hasta                (susurro) pide un trozo pequeno que falta de un autor
--   Z;id;i;n;trozo                     (susurro) paquete comprimido (Bundle.lua); se pide con "z" al final de K, N o Q
--   V;version;hora;guid                version minima fijada por un oficial (MinVer.lua)
--   D;proto;ver;guid;nombre;dia;n;hash;huella-de-lo-que-tengo;huella-mascota   resumen corto (1 mensaje): si la
--        huella coincide con la mia no hace falta nada mas; si no, se manda el resumen completo (S)
local ADDON, ns = ...
local L = function(...) return ns.L(...) end
local C = ns.C
local floor, min, max = math.floor, math.min, math.max

local Comm = {}
ns.Comm = Comm
ns.seen = {}
ns.guildEpoch = 0
local function afterReady()
  local epoch = ns.guildEpoch
  C_Timer.After(6, function() if epoch == ns.guildEpoch then ns.SetReady() end end)
end

local highQ, lowQ, whisperQ = {}, {}, {}
local tokens, lastRefill = 8, 0
local wTokens = 10            -- los susurros fuera de instancias tienen su propio limite (mas holgado)
local queuedIds = {}          -- registros que ya estan en la cola (no duplicarlos)
local pushes, pushCount = {}, 0
local summaryDue, lastSummary, helloDue = nil, -1000, nil
local snapBuf = {}
local sendingSnap = {}
local warnedVersion = false
local lastCatchupTick, pendingMatch
local catchup = nil      -- puesta al dia en marcha: { from, guid, last, miss, fails, guildMode }

local function now() return GetTime() end

-- cuando he oido cada registro por la guild (para no reenviar un empuje que otro ya ha hecho)
local heard, heardN = {}, 0
local function noteHeard(id)
  if not heard[id] then heardN = heardN + 1 end
  heard[id] = GetTime()
  if heardN > 6000 then
    local cut = GetTime() - 600
    heardN = 0
    for k, v in pairs(heard) do if v < cut then heard[k] = nil else heardN = heardN + 1 end end
  end
end
local function allHeardSince(ids, t0)
  for _, id in ipairs(ids) do
    local h = heard[id]
    if not h or h < t0 then return false end
  end
  return true
end

local function isSecret(v)
  return issecretvalue ~= nil and issecretvalue(v)
end

local function canSend(loot)
  -- La pausa de sincronización es nuestra. WoW puede restringir el chat por separado.
  if not loot and InCombatLockdown() then return false end
  if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return false end
  return true
end

-- mensajes que no se mandan por pasarse de 255 bytes (para /mascota debug): si un registro propio es demasiado
-- largo, nadie lo recibe y a los demas les faltaria para siempre
Comm.oversize = { n = 0, last = {} }
Comm.srcStat = {}   -- mensajes metidos en cola desde el inicio, por origen (diagnostico)
function Comm.Send(text, channel, target, low, rid, prefix)
  if ns.ToolsSync() and not prefix and not ns.GuildSync.Outgoing(text) then return end
  if #text > 255 then
    local ov = Comm.oversize
    ov.n = ov.n + 1
    ov.last[#ov.last + 1] = #text .. " " .. string.sub(text, 1, 50)
    if #ov.last > 3 then table.remove(ov.last, 1) end
    return
  end
  local q = (channel == "WHISPER") and whisperQ or (low and lowQ or highQ)
  if #q > ((channel == "WHISPER") and 3000 or 600) then
    Comm.oversize.full = (Comm.oversize.full or 0) + 1 -- cola llena: se pierde el mensaje (se vuelve a intentar en el siguiente resumen)
    return
  end
  local k1 = string.sub(text, 1, 1)
  local src = Comm.curSrc or (k1 == "S" and "resumen") or (k1 == "R" and "propio") or "otro"
  Comm.srcStat[src] = (Comm.srcStat[src] or 0) + 1
  local pos = #q + 1
  -- Las acciones propias adelantan los resumenes sin reordenar otros registros.
  if q == highQ and k1 == "R" then
    while pos > 1 and string.sub(q[pos - 1].text, 1, 1) == "S" do pos = pos - 1 end
  end
  table.insert(q, pos, { prefix = prefix, text = text, channel = channel or "GUILD", target = target, rid = rid, src = src, ids = Comm.curIds, qt = now(), guild = ns.GuildKey() })
  if rid then queuedIds[rid] = true end
end

-- Los avisos de botín se envían directamente. La apertura sólo se reintenta
-- desde la tirada activa, nunca a través de la cola de sincronización.
local function trackSend(ok, res)
  local d = ns.RaidPerf
  if not d then return end
  if ok and (res == nil or res == true or res == 0) then d.tx = d.tx + 1
  else d.failed = d.failed + 1 end
end

function Comm.SendNow(text, channel, target, prefix)
  local loot = text:sub(1,2) == "L;" and (channel == "RAID" or channel == "PARTY")
  if loot then Comm.LootPriority() end
  if #text > 255 then return false end
  if canSend(loot) then
    local ok, res = pcall(C_ChatInfo.SendAddonMessage, prefix or ns.PREFIX, text, channel, target)
    trackSend(ok, res)
    Comm.lastUrgent = { t = now(), ok = ok, res = res, channel = channel } -- para /mascota botin
    if ok and (res == nil or res == true or res == 0) then return true end
  else
    Comm.lastUrgent = { t = now(), blocked = true, channel = channel }
  end
  if not prefix and text:sub(1,4) ~= "L;r;" then
    table.insert(highQ, 1, { text = text, channel = channel or "GUILD", target = target, src = "urgente", qt = now(), guild = ns.GuildKey() })
  end
  return false
end

-- devuelve "ok", "retry" (bloqueo/limite: reintentar sin descartar) o "fail"
local function sendOne(m)
  if m.guild ~= ns.GuildKey() then return "fail" end
  if ns.ToolsSync() and not m.prefix and not ns.GuildSync.Outgoing(m.text) then return "ok" end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, m.prefix or ns.PREFIX, m.text, m.channel, m.target)
  trackSend(ok, res)
  if not ok then return "fail" end
  Comm.lastRes = res
  if res == nil or res == true or res == 0 then return "ok" end
  if res == false then return "fail" end
  if res == 3 or res == 8 or res == 11 then return "retry" end -- limite de envio o bloqueo (12.0)
  return "fail"                                                -- p. ej. 12 = destinatario desconectado
end

-- Susurros a alguien que se ha desconectado: el servidor contesta en el chat "No se ha encontrado al jugador X" (un
-- mensaje por susurro: spam). Si el aviso llega justo despues de un susurro del addon, se oculta, se tiran los
-- susurros que quedaban para esa persona y no se le vuelve a susurrar en 5 minutos. (La lista de la guild no sirve
-- para saberlo: tarda en actualizarse y a veces da por desconectado a quien si esta.)
local recentW, goneAt = {}, {}
Comm.notFoundHidden = 0
local function wkey(name) return ns.NameKey(name) end
local function isGone(target)
  local k = wkey(target)
  return goneAt[k] ~= nil and now() - goneAt[k] < 300
end
Comm.IsGone = isGone
local function dropWhispersTo(k)
  for i = #whisperQ, 1, -1 do if wkey(whisperQ[i].target) == k then table.remove(whisperQ, i) end end
end
local notFoundPat
function Comm.OnNotFound(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return false end
  if not notFoundPat then
    local tpl = ERR_CHAT_PLAYER_NOT_FOUND_S or "No player named '%s' is currently playing."
    notFoundPat = "^" .. string.gsub(string.gsub(tpl, "([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1"), "%%s", "(.+)") .. "$"
  end
  local name = string.match(msg, notFoundPat)
  if not name then return false end
  local k = wkey(name)
  if recentW[k] and now() - recentW[k] < 30 then
    goneAt[k] = now()
    dropWhispersTo(k)
    Comm.notFoundHidden = Comm.notFoundHidden + 1
    return true
  end
  return false
end
do
  local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
  if type(add) == "function" then
    pcall(add, "CHAT_MSG_SYSTEM", function(_, _, msg) return Comm.OnNotFound(msg) end)
  end
end

-- El tráfico de fondo puede esperar. Los registros vivos, el botín y el repaso siguen su ruta normal.
local background = { Y=true, S=true, D=true, K=true, Q=true, N=true, P=true, Z=true, B=true, X=true }
local inbox, firstIn, lastIn = {}, 1, 0
local queuedCost = 0
function Comm.InboxSize() return lastIn - firstIn + 1 end
local resumeAt, stopped, pendingFull, pendingDigest, pendingSnap
local offerAt, coveredAt, coveredVersion
-- Ventana breve y renovable para abrir el botín, elegir y actualizar las tiradas.
-- No esperar a que caduque la última tarjeta ni a que se cierre la ventana.
local lootUntil = 0
function Comm.LootPriority()
  lootUntil = now() + 0.75
end
function Comm.LootBusy()
  return now() < lootUntil
end
function Comm.Paused()
  return InCombatLockdown() or stopped or now() < lootUntil or (resumeAt and now() < resumeAt)
end
function Comm.Job(fn, done, budget, label)
  return ns.RunSliced(fn, done, budget, nil, true, label or "Sync")
end
local receive
local function process(text, channel, sender)
  local started, previous = ns.SyncStart()
  receive(text, channel, sender)
  local elapsed = ns.SyncEnd(started, previous)
  if ns.RaidPerf then ns.PerfSpan("Sync.Rx." .. text:sub(1,1), elapsed) end
end
local function drain(t)
  for _ = 1, 6 do
    if firstIn > lastIn or (not ns.SliceSync and ns.SyncRemaining() <= 0) then break end
    local m = inbox[firstIn]
    inbox[firstIn], firstIn = nil, firstIn + 1
    queuedCost = queuedCost - (m.cost or 0)
    -- El solicitante ya habrá cambiado de ayudante si su petición es antigua.
    if not m.expires or m.expires > t then process(m.text, m.channel, m.sender) end
  end
  if firstIn > lastIn and lastIn > 0 then inbox, firstIn, lastIn = {}, 1, 0 end
end
local function sendWhispers()
  local sent = 0
  while wTokens >= 1 and sent < 6 and #whisperQ > 0 do
    if not canSend() then return end
    local m = whisperQ[1]
    local r = isGone(m.target) and "fail" or sendOne(m)
    if r == "ok" then
      recentW[wkey(m.target)] = now()
      table.remove(whisperQ, 1); wTokens = wTokens - 1; sent = sent + 1
    elseif r == "retry" then
      wTokens = 0; return
    else
      table.remove(whisperQ, 1) -- destinatario desconectado: se descarta
    end
  end
end

function Comm.Pump()
  local t = now()
  if InCombatLockdown() then stopped = true; return end
  if stopped then
    stopped = nil
    resumeAt = t + 1 + math.random() * 4
    if catchup then catchup.last = resumeAt end
    if offerAt then offerAt = max(offerAt, resumeAt + math.random() * 12) end
    tokens, wTokens, lastRefill = 1, 1, t
  end
  local dt = t - lastRefill
  tokens = min(8, tokens + dt * 1.0)
  wTokens = min(10, wTokens + dt * 5.0)
  lastRefill = t
  local hold = t < lootUntil or (resumeAt and t < resumeAt)
  if not hold then
    resumeAt = nil
    ns.GuildSync.CheckMode()
    drain(t)
    if pendingMatch and t >= pendingMatch.nextAt and lastIn == 0 then Comm.CheckPendingMatch(t) end
    if pendingFull or (offerAt and t >= offerAt) then
      pendingFull, summaryDue = nil, nil
      Comm.SendSummary()
    elseif pendingDigest then
      pendingDigest = nil
      Comm.SendDigest()
    end
    if pendingSnap and lastIn == 0 then pendingSnap = nil; Comm.MaybeCreateSnapshot() end
    ns.GuildSync.Pump(t)
    sendWhispers()
    Comm.ProcessPushes(t)
    Comm.DripTick(t)
    if summaryDue and t >= summaryDue then summaryDue = nil; Comm.SendSummary() end
    if helloDue and t >= helloDue then
      helloDue = nil
      if not summaryDue then Comm.SendDigest() end
    end
    if catchup and lastIn == 0 and (not lastCatchupTick or t - lastCatchupTick >= 1) then
      lastCatchupTick = t
      Comm.CatchupTick()
    end
  end
  local sent = 0
  while tokens >= 1 and sent < 4 do
    local q = (#highQ > 0) and highQ or lowQ
    if #q == 0 or not canSend() then return end
    -- lo de segundo plano (registros de otros, puesta al dia) deja siempre 1 token libre: si no, se lo gastaba todo y
    -- los juegos decian "espera un momento" porque Comm.Idle() exige un token para mandar la partida al instante
    if q == lowQ and tokens < 2 then return end
    local m = q[1]
    if hold and (q == lowQ or background[m.text:sub(1,1)]) then return end
    if m.channel == "GUILD" and not IsInGuild() then table.remove(q, 1); if m.rid then queuedIds[m.rid] = nil end
    elseif m.ids and m.channel == "GUILD" and allHeardSince(m.ids, m.qt) then
      -- empuje que otro ya ha hecho mientras esperaba: no gasta envio
      table.remove(q, 1); Comm.skippedDup = (Comm.skippedDup or 0) + 1
    else
      local r = sendOne(m)
      if r == "ok" then
        table.remove(q, 1)
        if m.rid then queuedIds[m.rid] = nil end
        tokens = tokens - 1
        sent = sent + 1
      elseif r == "retry" then
        tokens = 0
        -- si el juego lleva 5 min rechazando este mensaje, se descarta: asi no bloquea la cola para siempre
        m.retryFrom = m.retryFrom or t
        if t - m.retryFrom > 300 then
          table.remove(q, 1); if m.rid then queuedIds[m.rid] = nil end
          Comm.dropped = (Comm.dropped or 0) + 1
        end
        return
      else
        m.tries = (m.tries or 0) + 1
        if m.tries >= 3 then table.remove(q, 1); if m.rid then queuedIds[m.rid] = nil end end
        tokens = 0
        return
      end
    end
  end
end

---------------------------------------------------------------------------
-- Envio de registros a otros
---------------------------------------------------------------------------
-- Intento inmediato y una segunda copia con el MISMO id. SendNow ya
-- encola el primer intento bloqueado. Nunca crear otro registro al reintentar.
function Comm.SendAward(id, payload)
  local author, seq = string.match(id, "^(.+)#(%d+)$")
  local msg = "R;" .. author .. ";" .. seq .. ";" .. payload
  local epoch = ns.guildEpoch
  if not Comm.SendNow(msg, "GUILD") then
    ns.Print(ns.L("Reparto en cola. Espera a sincronizar antes de salir."))
  end
  C_Timer.After(3, function()
    if epoch ~= ns.guildEpoch or ns.Me() ~= author then return end
    local g = ns.G()
    if g and g.recs[id] == payload then Comm.BroadcastRecord(id, payload, true) end
  end)
end

function Comm.BroadcastRecord(id, payload, low)
  local a, s = string.match(id, "^(.+)#(%d+)$")
  if a then Comm.Send("R;" .. a .. ";" .. s .. ";" .. payload, "GUILD", nil, low, low and id or nil) end
end

-- Reparacion: si dos jugadores tienen los mismos registros en numero pero ven mascotas distintas, algun numero
-- vale cosas distintas en cada PC. Se reenvian poco a poco los registros (a baja prioridad) para que se
-- crucen las dos versiones; en cada PC gana la misma (ver ns.StoreRecord) y todos terminan igual.
local repairSent, dripIds, dripPos, lastDrip = {}, nil, 1, 0
function Comm.RepairSend(id, payload)
  local key = id .. "|" .. #payload .. ":" .. ns.Hash(payload)
  if repairSent[key] then return end
  repairSent[key] = true
  Comm.curSrc = "reparar"; Comm.BroadcastRecord(id, payload, true); Comm.curSrc = nil
end

function Comm.StartRepair(secs)
  if not Comm.repairUntil or now() >= Comm.repairUntil then dripIds, dripPos = nil, 1 end
  Comm.repairUntil = now() + (secs or 2400)
end

function Comm.DripTick(t)
  if not Comm.repairUntil or t >= Comm.repairUntil or t - lastDrip < 0.7 then return end
  if #lowQ > 15 then return end
  local g = ns.G()
  if not g then return end
  lastDrip = t
  if not dripIds then
    dripIds = {}
    for id in pairs(g.recs) do dripIds[#dripIds + 1] = id end
    table.sort(dripIds)
    dripPos = 1
  end
  local id = dripIds[dripPos]
  dripPos = dripPos + 1
  if dripPos > #dripIds then dripIds = nil end
  local payload = id and g.recs[id]
  if payload then Comm.curSrc = "goteo"; Comm.BroadcastRecord(id, payload, true); Comm.curSrc = nil end
end

-- Con la cola de baja prioridad ocupada (sale 1 mensaje por segundo y el tope es 600) los envios de registros
-- esperan: si no, la cola se llenaba y descartaba en silencio justo lo que alguien necesitaba.
local QUEUE_BUSY = 250
function Comm.QueueBusy() return #lowQ > QUEUE_BUSY end
-- los empujes de registros a otros (que se repiten con cada resumen de quien va atrasado) paran antes: si no, mantenian
-- la cola siempre en el tope y no quedaba sitio para atender las peticiones de huecos (N) ni la puesta al dia (K)
local PUSH_BUSY = 100
local function pushBusy() return #lowQ > PUSH_BUSY end

-- cuantas veces he empujado cada registro (en la ultima media hora). Quien tiene una version que no acepta un
-- registro sigue diciendo en cada resumen que le falta, y todos se lo volvian a mandar cada 3 minutos para siempre.
-- Tras 3 empujes en 30 min se deja (quien lo necesite de verdad y tenga version nueva lo pide con N).
local pushedN = {}
local function pushTired(id, t)
  local p = pushedN[id]
  if p and t - p.t > 1800 then pushedN[id] = nil; return false end
  return p and p.n >= 3
end
-- Mi puesto entre los conectados que tambien tienen ese trozo (por GUID): el primero empuja enseguida y los demas
-- esperan unos segundos mas cada uno; si oyen que otro ya lo ha mandado, no lo mandan (onRecord/onBulk). Asi lo que
-- falta lo manda uno solo en vez de todos a la vez.
function Comm.PushRank(a, to)
  local me = ns.Me()
  if not me then return 0 end
  local t, rank = now(), 0
  for guid, p in pairs(Comm.peers) do
    local ps = Comm.peerSeq[guid]
    if guid < me and ps and (ps[a] or 0) >= to and p.proto == ns.PROTO and t - (p.t or 0) < C.SUMMARY_EVERY * 2 + 60 then
      rank = rank + 1
    end
  end
  return rank
end

function Comm.SchedulePushRange(g, a, from, to, minT)
  if pushBusy() then return end
  local t = now()
  local wait = 1 + math.min(Comm.PushRank(a, to), 5) * 6
  for s = from, to do
    if pushCount >= 300 then return end
    local id = a .. "#" .. s
    local payload = ns.RawPayload(g, id)
    if payload and not pushes[id] and not queuedIds[id] and not pushTired(id, t) then
      local rt = ns.RecTime(payload)
      if (rt and rt >= minT) or not g.recs[id] then
        pushes[id] = t + wait + math.random() * 2
        pushCount = pushCount + 1
      end
    end
  end
end

function Comm.ProcessPushes(t)
  if pushCount == 0 then return end
  local g = ns.G()
  if not g then pushes, pushCount = {}, 0; return end
  if pushBusy() then return end -- se quedan pendientes hasta que la cola baje
  local due = {}
  for id, d in pairs(pushes) do
    if d <= t then due[#due + 1] = id end
  end
  if #due == 0 then return end
  table.sort(due)
  for _, id in ipairs(due) do
    pushes[id] = nil; pushCount = pushCount - 1
    local p = pushedN[id]
    if not p or t - p.t > 1800 then pushedN[id] = { n = 1, t = t } else p.n = p.n + 1 end
  end
  Comm.curSrc = "empuje"
  Comm.SendPacked(due, "GUILD", nil, true)
  Comm.curSrc = nil
end

---------------------------------------------------------------------------
-- Resumen (vector de versiones)
---------------------------------------------------------------------------
-- minGap: separacion minima con el ultimo resumen (8 s por defecto: ayudar a quien acaba de entrar o va muy atrasado).
-- Un resumen son 5-15 mensajes por la guild (1 por segundo): los que solo dicen "a mi me falta algo" o "te he
-- empujado algo" (con huecos que no se cierran, cada resumen ajeno pedia uno mio) van con 45 s, o se comian la cola.
function Comm.ScheduleSummary(delay, minGap)
  local t = now() + (delay or 0)
  local gap = minGap or 8
  if t < lastSummary + gap then t = lastSummary + gap end
  if not summaryDue or t < summaryDue then summaryDue = t end
end

-- huella: cuantos registros tengo y como veo la mascota (generacion, nombre, XP)
function Comm.RecCount()
  if ns.GuildOnly() then
    local g,n=ns.G(),0
    if g then for _ in pairs(g.recs) do n=n+1 end end
    return n
  end
  local g = ns.G()
  local n = 0
  if g then
    for a, c in pairs(g.contig) do
      local base = (g.snap and g.snap.seqAt and g.snap.seqAt[a]) or 0
      if c > base then n = n + c - base end
    end
  end
  return n
end
function Comm.PetPrint(S)
  if not S then return "-" end
  return tostring(ns.Hash((S.gen or 0) .. ":" .. (S.name or "") .. ":" .. floor(S.xp or 0) .. ":" .. (S.stage or 0)) % 100000)
end
-- Huella para comprobar que todos vemos lo mismo: la mascota calculada en un mismo instante
-- (la ultima hora "en punto de 10 min" de hace al menos 10 min) con los registros hasta entonces.
-- Formato: instante:registros:huella. Solo se comparan huellas del mismo instante y con los mismos registros.
local printCache = {}
local printJob

-- La huella se calcula como un trabajo repartido en fotogramas (ns.RunSliced): ordenar los registros, copiar el estado,
-- aplicarlos por lotes, avanzar y serializar + hash. El resultado es el mismo que de golpe. Mientras tanto se
-- devuelve la huella anterior (que nadie compara si no es del mismo instante).
function Comm.MyPrint()
  if ns.GuildOnly() then return "0:0:0" end
  local g = ns.G()
  if not g then return "0:0:0" end
  local G = floor(GetServerTime() / C.STEP) * C.STEP - C.STEP
  local snapDay = g.snap and g.snap.day or 0
  -- Evitar recorrer todos los registros antes de ceder el primer fotograma.
  local version,snap=ns.RecordsVersion(),g.snap
  if printCache.g==g and printCache.snap==snap and printCache.cut==G and printCache.version==version then
    return printCache.value
  end
  if printJob and printJob.g==g and printJob.snap==snap and printJob.cut==G then
    return printCache.value or "0:0:0"
  end
  if printJob then printJob.cancelled=true; if printJob.h then printJob.h.cancelled=true end end
  local j={g=g,snap=snap,cut=G}
  printJob=j
  j.h = Comm.Job(function(tick)
    local list = ns.SortedRecords(g,snapDay)
    local lo,hi=0,#list
    while lo<hi do
      local mid=floor((lo+hi+1)/2)
      if list[mid].t<=G then lo=mid else hi=mid-1 end
    end
    j.count=lo
    if printCache.g==g and printCache.snap==snap and printCache.cut==G and printCache.count==lo then
      return printCache.value
    end
    local S, done = ns.CopyCheckpoint(g, snap, list, j.count, tick)
    if not S then
      if snap then S = ns.DeepCopy(snap.state) elseif j.count > 0 then S = ns.Sim.NewState(list[1].t) end
    end
    if not S or S.t > G then return G .. ":" .. j.count + (snap and snap.count or 0) .. ":0" end
    local i = done + 1
    while i <= j.count do
      local batch, n = {}, 0
      while i <= j.count and n < 25 do n = n + 1; batch[n] = list[i]; i = i + 1 end
      ns.Sim.RunPart(S, batch)
      tick(true)
    end
    ns.Sim.Finish(S, G)
    S.t = nil
    local st, pieces, np = ns.HashNew(), {}, 0
    ns.SerializeTo(S, function(x)
      np = np + 1; pieces[np] = x
      if np >= 256 then ns.HashAdd(st, table.concat(pieces, "", 1, np)); np = 0; tick(true) end
    end)
    if np > 0 then ns.HashAdd(st, table.concat(pieces, "", 1, np)) end
    return G .. ":" .. j.count + (snap and snap.count or 0) .. ":" .. (ns.HashEnd(st) % 1000000)
  end, function(ok, value)
    if printJob == j then printJob = nil end
    if j.cancelled or ns.G() ~= g or g.snap~=snap then return end
    if ok then
      printCache={g=g,snap=snap,cut=G,count=j.count,version=version,value=value}
    end
  end, Comm.PrintBudget, "Sync.Digest")
  return printCache.value or "0:0:0"
end

-- un resumen son muchos mensajes (2-3 autores por mensaje) y se pedia uno nuevo cada vez que otro jugador decia
-- algo: la cola urgente llegaba a 450+ mensajes (30 resumenes viejos) y no dejaba salir nada mas. El ultimo resumen
-- sustituye a los que sigan sin enviarse.
local function dropQueuedSummaries()
  local j = 0
  for i = 1, #highQ do
    local m = highQ[i]
    if not (m.channel == "GUILD" and string.sub(m.text, 1, 2) == "S;") then
      j = j + 1
      if j ~= i then highQ[j] = m end
    end
  end
  for i = #highQ, j + 1, -1 do highQ[i] = nil end
end

-- cuantos mensajes de cada tipo hay en cada cola (para /mascota debug)
-- que origen ha metido lo que hay ahora en la cola de fondo, y cuanto ha metido cada origen desde el inicio
function Comm.QueueSources()
  local c, keys, out = {}, {}, {}
  for _, m in ipairs(lowQ) do local k = m.src or "otro"; c[k] = (c[k] or 0) + 1 end
  for k in pairs(c) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. c[k] end
  local all, ak = {}, {}
  for k in pairs(Comm.srcStat) do ak[#ak + 1] = k end
  table.sort(ak)
  for _, k in ipairs(ak) do all[#all + 1] = k .. "=" .. Comm.srcStat[k] end
  return table.concat(out, " "), table.concat(all, " ")
end

function Comm.QueueTypes()
  local function count(q)
    local c = {}
    for _, m in ipairs(q) do
      local k = string.sub(m.text, 1, 1)
      c[k] = (c[k] or 0) + 1
    end
    local keys = {}
    for k in pairs(c) do keys[#keys + 1] = k end
    table.sort(keys)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. c[k] end
    return table.concat(out, " ")
  end
  return count(highQ), count(lowQ)
end

local lastFull = -1000
function Comm.SendSummary(target, compact)
  if ns.ToolsSync() then return ns.GuildSync.Hello() end
  if Comm.Paused() then pendingFull = true; return end
  local g = ns.G()
  if not g then return end
  if not target then
    pendingDigest, offerAt = nil, nil
    dropQueuedSummaries()
    helloDue = nil
    lastSummary = now()
    lastFull = lastSummary
  end
  local snap = g.snap
  local head = table.concat({ "S", ns.Num(ns.PROTO), ns.VERSION,
    ns.Num(snap and snap.day or 0), ns.Num(snap and snap.count or 0), ns.Num(snap and snap.hash or 0),
    ns.Me() or "", ns.Esc(ns.Utf8Trunc(ns.MyName() or "", 40)) }, ";")
  local authors = {}
  for a, c in pairs(g.contig) do if c > 0 then authors[#authors + 1] = a end end
  table.sort(authors)
  -- Solo para el ayudante de la misma versión. Recibe las secuencias, sin
  -- calcular huellas ni repetir nombres e intervalos en cada fragmento.
  if compact and target then
    local prefix = table.concat({"S",ns.Num(ns.PROTO),ns.VERSION,"","","",ns.Me(),"","","","",""},";")
    local items, bytes = {}, #prefix
    for _, a in ipairs(authors) do
      local item = a .. "=" .. ns.Num(g.contig[a])
      if bytes + #item > 240 and #items > 0 then
        Comm.Send(prefix .. table.concat(items, ","), "WHISPER", target)
        items, bytes = {}, #prefix
      end
      items[#items+1], bytes = item, bytes + #item + 1
    end
    if #items > 0 then Comm.Send(prefix .. table.concat(items, ","), "WHISPER", target) end
    return
  end
  local print_ = Comm.MyPrint()
  head = head .. ";"
  local budget = 240 - #head - #print_ - 1
  local chunks, cur, curLen = {}, {}, 0
  for _, a in ipairs(authors) do
    local item = a .. "=" .. ns.Num(g.contig[a])
    if curLen + #item + 1 > budget - 55 and #cur > 0 then
      chunks[#chunks + 1] = cur
      cur, curLen = {}, 0
    end
    cur[#cur + 1] = { a = a, item = item }
    curLen = curLen + #item + 1
  end
  chunks[#chunks + 1] = cur
  -- El primer fragmento indica que ya se está enviando el resumen completo.
  -- Los 11 bytes opcionales caben en el margen de 15. Los lectores antiguos
  -- siguen leyendo los mismos rangos y no comparan huellas de otra versión.
  local prefix = print_
  if not target and #chunks > 1 then prefix = print_ .. "~" .. ns.Num(Comm.ContigDigest(true)) end
  for i, ch in ipairs(chunks) do
    local lo = (i == 1) and "" or ch[1].a
    local hi = (i < #chunks) and chunks[i + 1][1].a or ""
    local items = {}
    for _, it in ipairs(ch) do items[#items + 1] = it.item end
    Comm.Send(head .. lo .. ";" .. hi .. ";" .. (i == 1 and prefix or print_) .. ";" .. table.concat(items, ","), target and "WHISPER" or "GUILD", target)
  end
end

---------------------------------------------------------------------------
-- Resumen corto (D): una huella de todo lo que tengo en 1 mensaje en vez de 5-15
---------------------------------------------------------------------------
local DIGEST_VER = "1.55.0" -- primera version que entiende D
local digestCache, digestAt = nil, -1000
function Comm.ContigDigest(fresh)
  local g = ns.G()
  if not g then return 0 end
  local t = now()
  if not fresh and digestCache and t - digestAt < 5 then return digestCache end
  local list = {}
  for a, c in pairs(g.contig) do if c > 0 then list[#list + 1] = a .. "=" .. c end end
  table.sort(list)
  digestCache, digestAt = ns.Hash(table.concat(list, ",")) % 2147483647, t
  return digestCache
end

function Comm.SendDigest()
  if ns.ToolsSync() then return ns.GuildSync.Hello() end
  if Comm.Paused() then pendingDigest = true; return end
  local g = ns.G()
  if not g then return end
  local snap = g.snap
  lastSummary = now()
  Comm.Send(table.concat({ "D", ns.Num(ns.PROTO), ns.VERSION, ns.Me() or "", ns.Esc(ns.Utf8Trunc(ns.MyName() or "", 30)),
    ns.Num(snap and snap.day or 0), ns.Num(snap and snap.count or 0), ns.Num(snap and snap.hash or 0),
    ns.Num(Comm.ContigDigest(true)), Comm.MyPrint() }, ";"), "GUILD")
end

-- cada 3 min: el resumen completo si hay alguien conectado con una version que no entiende D (o cada 15 min, para
-- que nadie se quede con datos viejos de los demas); si no, solo la huella
function Comm.PeriodicSummary()
  if ns.ToolsSync() then return ns.GuildSync.Hello() end
  local t = now()
  local needFull = t - lastFull >= 900
  if not needFull then
    for _, p in pairs(Comm.peers) do
      if t - p.t < C.SUMMARY_EVERY * 2 + 60 and p.proto == ns.PROTO and ns.VersionNewer(DIGEST_VER, p.ver or "0") then needFull = true; break end
    end
  end
  if needFull then Comm.SendSummary() else Comm.SendDigest() end
end

local mismatchKey = {}
local onDigest -- (definida mas abajo: usa cosas de onSummary)

local function inRange(a, lo, hi)
  if lo ~= "" and a < lo then return false end
  if hi ~= "" and a >= hi then return false end
  return true
end

-- >0 si el snapshot remoto es mejor que el mio
function Comm.CompareSnap(day, count, hash, my)
  local mday, mcount, mhash = 0, 0, 0
  if my then mday, mcount, mhash = my.day, my.count, my.hash end
  if day ~= mday then return (day > mday) and 1 or -1 end
  if day == 0 or hash == mhash then return 0 end
  if count ~= mcount then return (count > mcount) and 1 or -1 end
  return (hash < mhash) and 1 or -1
end

-- La serie 1.80 anterior usa los mismos registros individuales, pero sus copias compactadas
-- no son intercambiables. Pedir solo huecos acotados, sin adoptar su estado.
local legacyAsked = {}
local function legacyGap(sender, author, first, last)
  local t = now()
  if first > last or t - (legacyAsked[author] or -1000) < 30 then return end
  legacyAsked[author] = t
  Comm.Send("N;" .. author .. ";" .. first .. ";" .. min(last, first + 59), "WHISPER", sender)
end

local function legacySummary(sender, f)
  local g = ns.G()
  if not g then return end
  local lo, hi, theirs = f[9] or "", f[10] or "", {}
  local since = max(tonumber(f[4]) or 0, g.snap and g.snap.day or 0)
  for author, seq in string.gmatch(f[12] or "", "([^,=]+)=(%d+)") do
    local last = tonumber(seq)
    theirs[author] = last
    g.maxSeq[author] = max(last, g.maxSeq[author] or 0)
    legacyGap(sender, author, (g.contig[author] or 0) + 1, last)
  end
  for author, last in pairs(g.contig) do
    if inRange(author, lo, hi) then
      local first = max(theirs[author] or 0, g.snap and g.snap.seqAt and g.snap.seqAt[author] or 0) + 1
      if first <= last then Comm.SchedulePushRange(g, author, first, min(first + 59, last), since) end
    end
  end
end

-- Una entrada simultanea de muchos clientes solo necesita una respuesta por jugador.
-- Si no coinciden los datos se sigue usando el resumen completo.
local function greet(proto, ver)
  if proto == ns.PROTO and ver == ns.VERSION then
    if not helloDue then helloDue = max(lastSummary + 8, now() + 1 + math.random() * 3) end
  else
    Comm.ScheduleSummary(1 + math.random() * 3, 8)
  end
end

-- Solo se cancela una oferta redundante, nunca una petición propia ni el resumen periódico.
local function offer(delay, gap)
  if not ns.LightRaid() then Comm.ScheduleSummary(delay, gap); return end
  local t = now()
  if coveredAt and t - coveredAt < 25 and coveredVersion == ns.RecordsVersion() then return end
  local due = max(lastSummary + (gap or 12), t + delay + math.random() * 12)
  if not offerAt or due < offerAt then offerAt = due end
end
local function checkCoverage(g, ps)
  for a, c in pairs(g.contig) do if c > (ps[a] or 0) then return end end
  coveredAt, coveredVersion, offerAt = now(), ns.RecordsVersion(), nil
end
local function onSummary(sender, f, private)
  local guid, name = f[7], ns.Unesc(f[8] or "")
  if guid == nil or guid == "" or guid == ns.Me() then return end
  -- alguien a quien no veia (acaba de entrar, o entro yo): le contesto con mi resumen para que me vea ya
  -- Progreso privado antes de la siguiente tanda. No dispara ofertas ni otra sincronización.
  if private and f[3] == ns.VERSION and tonumber(f[2]) == ns.PROTO then
    if Comm.peerName[guid] ~= sender then return end
    local ps = Comm.peerSeq[guid] or {}
    for a, n in string.gmatch(f[12] or "", "([^,=]+)=(%d+)") do ps[a] = tonumber(n) end
    Comm.peerSeq[guid] = ps
    return
  end
  local wasSeen = ns.seen[guid] and GetTime() - ns.seen[guid] < C.SUMMARY_EVERY * 2
  ns.seen[guid] = GetTime()
  if not wasSeen then coveredAt = nil; greet(tonumber(f[2]), f[3]) end
  Comm.peerName[guid] = sender -- tambien los de otra version (para avisarles por susurro, MinVer.lua)
  if name ~= "" then ns.names[guid] = name end
  local proto = tonumber(f[2])
  -- alguien tiene una version mas nueva: se avisa una vez por version y queda marcado en la ventana
  local newer = ns.VersionNewer(f[3], ns.VERSION)
  if newer and ns.db and (not ns.db.newVer or ns.VersionNewer(f[3], ns.db.newVer)) then
    ns.db.newVer = f[3]
    ns.Print(L("|cffffaa33Hay una versión nueva del addon: ") .. tostring(f[3]) .. L("|r (tú tienes la ") .. ns.VERSION .. L("). Actualízala desde CurseForge."))
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
  end
  if proto ~= ns.PROTO or f[3] ~= ns.VERSION then
    if not warnedVersion and not newer then
      warnedVersion = true
      ns.Print((name ~= "" and name or ns.StripRealm(sender) or "?") .. L(" usa otra versión del addon (") .. tostring(f[3]) .. L("). Tú tienes la ") .. ns.VERSION .. L(". Actualizad todos a la misma."))
    end
    Comm.peers[guid] = { ver = f[3], proto = proto, t = now(), old = true }
    if (proto == 54 and f[3] == "1.80.0") or (proto == 55 and f[3] == "1.80.1") then return legacySummary(sender, f) end
    if proto ~= ns.PROTO then return end
  end
  local g = ns.G()
  if not g then return end
  Comm.gotSummary = true
  local day, count, hash = tonumber(f[4]) or 0, tonumber(f[5]) or 0, tonumber(f[6]) or 0
  local lo, hi, print_, list = f[9] or "", f[10] or "", f[11] or "", f[12] or ""
  local incoming = tonumber(string.match(print_, "~(%d+)$"))
  if incoming then print_ = string.gsub(print_, "~%d+$", "") end
  local pG, pN, pH = string.match(print_, "^(%d+):(%d+):(%d+)$")
  Comm.peers[guid] = { ver = f[3], proto = proto, t = now(), at = tonumber(pG), recs = tonumber(pN), pet = pH }
  -- mismos datos (en numero) pero otra mascota: se cruzan las versiones de los registros
  if pG and f[3] == ns.VERSION then
    local myAt, myRecs, myPet = string.match(Comm.MyPrint(), "^(%d+):(%d+):(%d+)$")
    if myAt and tonumber(pG) == tonumber(myAt) and tonumber(pN) == tonumber(myRecs) and pH ~= myPet then Comm.StartRepair(2400) end
  end

  local cmp = Comm.CompareSnap(day, count, hash, g.snap)
  if cmp > 0 then Comm.RequestSnapshot(sender, day, guid)
  elseif cmp < 0 then offer(2 + math.random() * 3) end

  local theirs = {}
  for item in string.gmatch(list, "[^,]+") do
    local a, n = string.match(item, "^(.+)=(%d+)$")
    if a then
      n = tonumber(n)
      theirs[a] = n
      -- nunca reutilizar numeros de registro que otro ya tiene (p. ej. de mis propios personajes)
      if n > (g.maxSeq[a] or 0) then g.maxSeq[a] = n end
    end
  end
  -- primer resumen recibido: dejar unos segundos para que lleguen mis registros y empezar
  if not ns.ready and not Comm.readyScheduled then
    Comm.readyScheduled = true
    afterReady()
  end
  local needMine = false
  for a, n in pairs(theirs) do
    -- solo si es algo que no sabia que existia: un hueco ya conocido se pide con N (Comm.RequestGaps), y repetir mi
    -- resumen cada vez que otro manda el suyo no lo cierra
    if n > (g.contig[a] or 0) and n > (Comm.remoteSeq[a] or 0) then needMine = true end
  end
  local minT = max(day, g.snap and g.snap.day or 0)
  -- lo que le falta a el y lo que me falta a mi
  local deficit, behind = 0, 0
  for a, c in pairs(g.contig) do
    if inRange(a, lo, hi) and c > (theirs[a] or 0) then deficit = deficit + c - (theirs[a] or 0) end
  end
  local ps = Comm.peerSeq[guid]
  if not ps then ps = {}; Comm.peerSeq[guid] = ps end
  Comm.peerName[guid] = sender
  for a, n in pairs(theirs) do
    ps[a] = n
    if n > (Comm.remoteSeq[a] or 0) then Comm.remoteSeq[a] = n end
    if n > (g.contig[a] or 0) then behind = behind + n - (g.contig[a] or 0) end
  end
  -- me falta mucho: pido una puesta al dia por susurro a quien me ha mandado el resumen
  if not catchup then
    -- El último fragmento puede contener muy poco aunque falten cientos
    -- repartidos entre muchos autores. Basta revisar a este compañero.
    if hi == "" and behind < C.CATCHUP_MIN then
      behind = 0
      for a, seq in pairs(ps) do
        local base = max(g.contig[a] or 0, (g.snap and g.snap.seqAt and g.snap.seqAt[a]) or 0)
        if seq > base then behind = behind + seq - base end
        if behind >= C.CATCHUP_MIN then break end
      end
    end
    if behind >= C.CATCHUP_MIN then Comm.StartCatchup(sender, guid) end
  end
  local pushed = false
  -- si a el le falta mucho, no lo inundo por la guild: le mando mi resumen para que me pida una puesta al dia
  if cmp == 0 and f[3] == ns.VERSION and ns.LightRaid() then
    if lo == "" and incoming and incoming == Comm.ContigDigest() then
      coveredAt, coveredVersion, offerAt = now(), ns.RecordsVersion(), nil
    elseif hi == "" then
      checkCoverage(g, ps)
    end
  end
  if deficit >= C.CATCHUP_MIN then offer(1 + math.random() * 4) end
  if deficit < C.CATCHUP_MIN then
    for a, c in pairs(g.contig) do
      if inRange(a, lo, hi) then
        local tn = theirs[a] or 0
        if c > tn then Comm.SchedulePushRange(g, a, tn + 1, c, minT); pushed = true end
      end
    end
  end
  if needMine then Comm.ScheduleSummary(2 + math.random() * 4, 45) end
  -- si le estoy enviando cosas, al rato le mando mi resumen: asi, si aun le falta
  -- algo (los envios van por tandas), lo vuelve a pedir sin esperar 10 minutos
  if pushed then offer(25 + math.random() * 10, 45) end
end

-- Una ráfaga de registros pequeños puede terminar después de recibir D.
-- Revalidar la huella al cambiar el historial, sin esperar al próximo resumen.
local function matched(guid)
  mismatchKey[guid], pendingMatch, Comm.gotSummary = nil, nil, true
  if not ns.ready and not Comm.readyScheduled then Comm.readyScheduled = true; afterReady() end
end
function Comm.CheckPendingMatch(t)
  local p, g = pendingMatch, ns.G()
  if not p or not g or Comm.gotSummary or t > p.untilAt or p.snap ~= g.snap then pendingMatch = nil; return end
  p.nextAt = t + 0.5
  if p.version ~= ns.RecordsVersion() then
    p.version = ns.RecordsVersion()
    if Comm.ContigDigest(true) == p.dig then matched(p.guid) end
  end
end

function onDigest(sender, f)
  local proto, ver, guid, name = tonumber(f[2]), f[3], f[4], ns.Unesc(f[5] or "")
  if not guid or guid == "" or guid == ns.Me() then return end
  if (proto == 54 and ver == "1.80.0") or (proto == 55 and ver == "1.80.1") then
    local db = ns.G()
    if db and tonumber(f[9]) ~= Comm.ContigDigest() then
      for _, author in ipairs({ guid, ns.Me() }) do
        local first = (db.contig[author] or 0) + 1
        legacyGap(sender, author, first, first + 59)
      end
    end
    return
  end
  if proto ~= ns.PROTO then return end
  local wasSeen = ns.seen[guid] and GetTime() - ns.seen[guid] < C.SUMMARY_EVERY * 2
  ns.seen[guid] = GetTime()
  Comm.peerName[guid] = sender
  if name ~= "" then ns.names[guid] = name end
  local g = ns.G()
  if not g then return end
  local day, count, hash, dig = tonumber(f[6]) or 0, tonumber(f[7]) or 0, tonumber(f[8]) or 0, tonumber(f[9])
  local pG, pN, pH = string.match(f[10] or "", "^(%d+):(%d+):(%d+)$")
  Comm.peers[guid] = { ver = ver, proto = proto, t = now(), at = tonumber(pG), recs = tonumber(pN), pet = pH, dig = dig, digT = now() }
  if pG and ver == ns.VERSION then
    local myAt, myRecs, myPet = string.match(Comm.MyPrint(), "^(%d+):(%d+):(%d+)$")
    if myAt and tonumber(pG) == tonumber(myAt) and tonumber(pN) == tonumber(myRecs) and pH ~= myPet then Comm.StartRepair(2400) end
  end
  if not wasSeen then greet(tonumber(f[2]), f[3]) end
  local cmp = Comm.CompareSnap(day, count, hash, g.snap)
  if cmp > 0 then Comm.RequestSnapshot(sender, day, guid); return end
  local mine = Comm.ContigDigest()
  if cmp == 0 and dig == mine then
    -- tenemos lo mismo: ya se que tienen los demas
    matched(guid)
    return
  end
  if not Comm.gotSummary and cmp == 0 and dig and ver == ns.VERSION then
    if not pendingMatch or pendingMatch.dig ~= dig then
      pendingMatch = { guid=guid, dig=dig, snap=g.snap, nextAt=now()+0.5, untilAt=now()+30 }
    end
  end
  -- no coincidimos: mi resumen completo (una vez por cada pareja de huellas distinta), y con el los demas me mandan
  -- lo que me falta o me piden lo que les falta
  local key = tostring(dig) .. ":" .. mine .. ":" .. cmp
  if mismatchKey[guid] ~= key then
    mismatchKey[guid] = key
    offer(2 + math.random() * 4, 20)
  end
end

local function onRecord(f, channel, sender)
  local a, s, payload = f[2], tonumber(f[3]), f[4]
  if not a or not s or not payload or payload == "" then return end
  -- quien lo manda esta conectado. Solo cuenta para el autor si lo manda el mismo: un R tambien puede ser un registro
  -- de otro que alguien reenvia (empujes, reparaciones), y entonces el autor podia salir "conectado" sin estarlo
  local tNow = GetTime()
  if Comm.peerName[a] == sender then ns.seen[a] = tNow end
  for guid, name in pairs(Comm.peerName) do
    if name == sender then ns.seen[guid] = tNow; break end
  end
  local id = a .. "#" .. s
  if pushes[id] then pushes[id] = nil; pushCount = pushCount - 1 end
  if channel == "GUILD" then noteHeard(id) end
  ns.StoreRecord(id, payload, true)
end

---------------------------------------------------------------------------
-- Snapshots (compactacion de datos antiguos)
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Puesta al dia de quien acaba de entrar (o vuelve tras dias sin jugar)
---------------------------------------------------------------------------
Comm.peers = {}      -- version, registros y huella de la mascota de cada uno (de su resumen)
Comm.remoteSeq = {}
Comm.peerName = {}   -- guid -> nombre para susurrarle (de su ultimo resumen)
Comm.peerSeq = {}    -- lo que tiene cada uno segun su ultimo resumen
local serving, tickets = {}, {}
local requestId = 0
local function compatible(p)
  return p.proto == ns.PROTO and (p.ver == ns.VERSION or p.ver == "1.90.3" or p.ver == "1.90.2" or p.ver == "1.90.1" or p.ver == "1.90.0")
end

-- Lo que dicen tener los demas, por autor. Estricto: el maximo que haya dicho cualquiera alguna vez. No estricto
-- (el aviso "Sincronizando"): solo lo que dicen quienes estan conectados con MI version, y lo de quien tiene otra
-- version o se ha ido solo si la diferencia es grande (una puesta al dia de verdad). Asi alguien con una version
-- vieja que no manda sus ultimos registros no deja a los que estan al dia en "Sincronizando" para siempre; esos
-- registros se aceptan igual cuando llegan, por lo que el estado final es el mismo para todos.
function Comm.RemoteClaims(strict)
  if strict then return Comm.remoteSeq end
  local g = ns.G()
  local claims = {}
  if not g then return claims end
  local t = now()
  for guid, ps in pairs(Comm.peerSeq) do
    local p = Comm.peers[guid]
    if p and p.t >= (Comm.resetT or 0) then
      local trusted = compatible(p) and t - p.t < C.SUMMARY_EVERY * 2 + 60
      for a, n in pairs(ps) do
        local base = (g.snap and g.snap.seqAt and g.snap.seqAt[a]) or 0
        local c = max(g.contig[a] or 0, base)
        if (trusted or n - c >= C.CATCHUP_MIN) and n > (claims[a] or 0) then claims[a] = n end
      end
    end
  end
  return claims
end

-- registros que me faltan segun lo que dicen los demas
function Comm.SyncMissing(strict)
  if ns.ToolsSync() then return 0,Comm.RecCount() end
  local g = ns.G()
  if not g then return 0, 0 end
  local miss, total = 0, 0
  for a, n in pairs(Comm.RemoteClaims(strict)) do
    local base = (g.snap and g.snap.seqAt and g.snap.seqAt[a]) or 0
    if n > base then
      total = total + n - base
      local c = max(g.contig[a] or 0, base)
      if n > c then miss = miss + n - c end
    end
  end
  return miss, total
end

-- detalle para diagnostico: autores de los que me faltan registros (los que mas faltan primero)
function Comm.SyncDetail(maxn)
  local g = ns.G()
  local out = {}
  if not g then return out end
  for a, n in pairs(Comm.remoteSeq) do
    local base = (g.snap and g.snap.seqAt and g.snap.seqAt[a]) or 0
    local c = max(g.contig[a] or 0, base)
    if n > c then out[#out + 1] = { a = a, remote = n, mine = c, miss = n - c } end
  end
  table.sort(out, function(x, y) if x.miss ~= y.miss then return x.miss > y.miss end return x.a < y.a end)
  while #out > (maxn or 5) do table.remove(out) end
  return out
end

-- sincronizando = todavia no se sabe que tienen los demas (primer minuto) o falta algo de verdad
local lastContigSum, lastProgress = 0, nil
function Comm.Syncing(strict)
  if ns.ToolsSync() then return ns.GuildSync.Status() end
  local miss, total = Comm.SyncMissing(strict)
  local t = now()
  if not Comm.gotSummary and t - (Comm.startT or 0) < 60 then return true, miss, total, true end
  local g = ns.G()
  if g and miss > 0 then
    -- un hueco pequeno que lleva 8 minutos sin avanzar (quien lo tiene tiene una version vieja que no contesta, o se
    -- ha ido) no deja la mascota en "Sincronizando" para siempre: los registros se aceptan igual cuando lleguen
    local sum = 0
    for _, c in pairs(g.contig) do sum = sum + c end
    if sum ~= lastContigSum or not lastProgress then lastContigSum, lastProgress = sum, t end
    if miss < C.CATCHUP_MIN and t - lastProgress >= 480 then return false, miss, total end
    -- uno grande que lleva 15 min sin avanzar nada (nadie conectado puede darlo: p. ej. registros anteriores a la
    -- copia compactada que nadie guardo): tampoco. Se sigue pidiendo y se acepta cuando llegue
    if t - lastProgress >= 900 then return false, miss, total end
  else
    lastProgress = nil
  end
  return miss >= C.SYNC_SHOW, miss, total
end

-- comparacion con un jugador: registros que le faltan a el y que me faltan a mi (segun su ultimo resumen completo;
-- si su ultimo resumen corto coincide con el mio, 0 y 0). nil si aun no se sabe.
function Comm.PeerDiff(guid)
  local g, p = ns.G(), Comm.peers[guid]
  if not g or not p or p.proto ~= ns.PROTO then return nil end
  if p.dig and p.digT and now() - p.digT < C.SUMMARY_EVERY * 2 + 60 and p.dig == Comm.ContigDigest() then return 0, 0 end
  local ps = Comm.peerSeq[guid]
  if not ps then return nil end
  local theyLack, iLack = 0, 0
  local seqAt = g.snap and g.snap.seqAt or {}
  for a, c in pairs(g.contig) do
    local t = max(ps[a] or 0, seqAt[a] or 0)
    if c > t then theyLack = theyLack + c - t end
  end
  for a, n in pairs(ps) do
    local c = max(g.contig[a] or 0, seqAt[a] or 0)
    if n > c then iLack = iLack + n - c end
  end
  return theyLack, iLack
end

-- porcentaje recibido (nil si aun no se sabe)
function Comm.SyncPct()
  local syncing, miss, total, unknown = Comm.Syncing()
  if not syncing then return 100 end
  if unknown or total == 0 then return nil end
  return floor((total - miss) / total * 100)
end

-- El panel ya conoce la cantidad pendiente. No volver a recorrer a todos
-- los jugadores para dibujar el porcentaje y el motivo.
function Comm.SyncText(miss, total, unknown, short)
  local en, t, c = ns.lang == "en", now(), catchup
  local pct = not unknown and total and total > 0 and (floor((total-miss)/total*100).."%") or nil
  local reason, brief
  if InCombatLockdown() then
    reason, brief = en and "Paused in combat" or "En pausa por combate", en and "Combat" or "Combate"
  elseif t < lootUntil then
    reason, brief = en and "Loot in progress" or "Botín en curso", en and "Loot" or "Botín"
  elseif stopped or (resumeAt and t < resumeAt) then
    reason, brief = en and "Resuming after combat" or "Reanudando tras el combate", en and "Resume" or "Retomando"
  elseif lastIn > 0 then
    reason, brief = en and "Applying data" or "Aplicando datos", en and "Saving" or "Guardando"
  elseif ns.ToolsSync() and ns.GuildSync.Verifying() then
    reason, brief = en and "Verifying changes" or "Verificando cambios", en and "Checking" or "Verificando"
  elseif unknown then
    reason, brief = en and "Waiting for guild data" or "Esperando datos de la guild", en and "Checking" or "Buscando"
  elseif c and c.guildMode then
    reason, brief = en and "Using the slower guild channel" or "Canal de guild · más lento", "Guild"
  elseif c and c.retryAt and c.retryAt > t then
    reason, brief = en and "Waiting for an available player" or "Esperando a un compañero disponible", en and "Waiting" or "Espera"
  elseif c and c.progress and not c.finished and t-c.last < 2 then
    reason, brief = en and "Receiving data" or "Recibiendo datos", en and "Sync" or "En curso"
  elseif c then
    reason, brief = en and "Waiting for the next batch" or "Esperando el siguiente bloque", en and "Waiting" or "Espera"
  else
    reason, brief = en and "Checking missing data" or "Comprobando datos pendientes", en and "Check" or "Revisión"
  end
  return (pct and (pct.." · ") or "") .. (short and brief or reason), pct
end

local helpers = {}   -- guid -> nombre para susurrar (quien me ha mandado resumenes)

-- a quien pedir una puesta al dia grande: quien tenga mas de lo que me falta, contando 5 veces mas a quien manda
-- comprimido (version 1.55.0 o mas nueva); a igualdad, la version mas nueva y luego el GUID menor (todos eligen igual)
local ZIP_VER = "1.55.0"
function Comm.BestHelper(exclude, cooldowns)
  local g = ns.G()
  if not g then return nil end
  local t = now()
  local best, bs, bver, bguid
  for guid, name in pairs(Comm.peerName) do
    local p, ps = Comm.peers[guid], Comm.peerSeq[guid]
    if guid ~= exclude and not (cooldowns and cooldowns[guid] and cooldowns[guid] > t)
      and not isGone(name) and p and ps and p.proto == ns.PROTO and t - p.t < C.SUMMARY_EVERY * 2 + 60 then
      local score = 0
      for a, n in pairs(ps) do
        local c = max(g.contig[a] or 0, (g.snap and g.snap.seqAt and g.snap.seqAt[a]) or 0)
        if n > c then score = score + n - c end
      end
      if not ns.VersionNewer(ZIP_VER, p.ver or "0") then score = score * 5 end
      local better = not best or score > bs or (score == bs and (ns.VersionNewer(p.ver, bver) or (p.ver == bver and guid < bguid)))
      if better and score > 0 then best, bs, bver, bguid = name, score, p.ver, guid end
    end
  end
  return best, bguid
end

-- Y confirma el fin de una tanda privada. Si se pierde, queda el reintento
-- normal. No adelantar otra petición mientras se siguen aplicando datos.
local function nextDelay(c)
  if c.guildMode then return 30 end
  if c.finished and c.progress then return 0.4 end
  return 15
end

function Comm.StartCatchup(sender, guid)
  local g = ns.G()
  if not g then return end
  helpers[guid] = sender
  local t, c = now(), catchup
  local continuing, ack = false, nil
  local miss = Comm.SyncMissing()
  if miss < C.SYNC_SHOW then return end
  if c then
    if t - c.last < nextDelay(c) then return end
    -- NoteProgress ya fechó la recepción. No volver a arrancar el reloj
    -- al observar el mismo avance desde el temporizador.
    if not c.progress and miss < c.miss then c.miss, c.last = miss, t; return end
    local peer = Comm.peers[c.guid]
    if c.progress and not c.guildMode and peer and compatible(peer) and not isGone(c.from) then
      continuing = true
      sender, guid = c.from, c.guid
      if peer.ver == ns.VERSION then
        if c.finished then ack = c.token end
      else
        -- Las 1.90.0/1 limitan al mismo solicitante a una tanda por minuto.
        -- Alternar ayudantes disponibles y avisar al elegido de lo ya recibido.
        local bn, bg = Comm.BestHelper(nil, c.cooldowns)
        if bn then sender, guid = bn, bg
        elseif (c.cooldowns[guid] or 0) > t then c.retryAt = c.cooldowns[guid]; return end
      end
    else
      if not c.guildMode then
        c.fails = c.fails + 1
        if c.fails >= 2 then c.guildMode = true; Comm.whisperBad = true end
      end
      local bn, bg = Comm.BestHelper(c.guid)
      if bn then sender, guid = bn, bg
      else for og, os in pairs(helpers) do if og ~= c.guid and not isGone(os) then guid, sender = og, os; break end end end
    end
  else
    c = { fails = 0, cooldowns = {} }
    catchup = c
    local bn, bg = Comm.BestHelper()
    if bn then sender, guid = bn, bg end
  end
  c.from, c.guid, c.last, c.miss = sender, guid, t, miss
  c.sentAt = t
  c.progress, c.finished, c.token, c.retryAt = nil, nil, nil, nil
  local day = ns.Num(g.snap and g.snap.day or 0)
  if c.guildMode then
    Comm.Send("K;" .. day .. ";" .. guid .. ";" .. (ns.Me() or ""), "GUILD")
  else
    local peer = Comm.peers[guid]
    local fast = peer and peer.ver == ns.VERSION and ns.CanZip()
    if continuing then Comm.SendSummary(sender, fast) end
    local suffix = ns.CanZip() and "z" or ""
    if fast then
      requestId = requestId + 1
      c.token = tostring(requestId)
      suffix = "z;" .. c.token .. ";" .. (ack or "")
    else
      c.cooldowns[guid] = t + 61
    end
    local requester = continuing and ns.Me() or ""
    Comm.Send("K;" .. day .. ";;" .. requester .. ";" .. suffix, "WHISPER", sender)
  end
  ns.Debug(L("Pidiendo la puesta al día a ") .. (ns.StripRealm(sender) or "?") .. (c.guildMode and L(" (por la guild)") or ""))
end

function Comm.CatchupTick()
  local c = catchup
  if not c or not c.from or now() - c.last < nextDelay(c) then return end
  if c.finished and now() - c.sentAt < 6 then return end
  if not Comm.Syncing() then catchup = nil; return end
  if c.retryAt and now() < c.retryAt then
    if not Comm.BestHelper(nil, c.cooldowns) then return end
  end
  Comm.StartCatchup(c.from, c.guid)
end

-- Tope total de lo que se atiende, sea quien sea quien lo pida: cada jugador ya tiene su pausa, pero con varios
-- personajes (o un addon modificado) se podria pedir sin parar. Cubo de 40 puntos que se rellena a 1 por segundo:
-- una puesta al dia (K) o una copia (Q) cuestan 10 y un hueco (N) 1. Si no llega, se ignora (el otro vuelve a pedir).
local serveBudget, serveAt = 40, 0
function Comm.ServeOK(cost, probe)
  local t = now()
  serveBudget = math.min(40, serveBudget + (t - serveAt))
  serveAt = t
  if serveBudget < cost then
    Comm.servedRefused = (Comm.servedRefused or 0) + 1
    return false
  end
  if not probe then serveBudget = serveBudget - cost end
  return true
end

local function onCatchupRequest(sender, f, viaGuild)
  local g = ns.G()
  if not g then return end
  if viaGuild and f[3] ~= ns.Me() then return end
  local t = now()
  local peer = Comm.peers[f[4]]
  local continuation = peer and peer.ver == ns.VERSION and Comm.peerName[f[4]] == sender
  local token = not viaGuild and f[5] == "z" and f[6] and #f[6] <= 10 and f[6]:match("^%d+$")
  local confirmed = continuation and token and tickets[sender] and tickets[sender] == f[7]
  local delay = viaGuild and 20 or confirmed and 6 or continuation and 15 or 60
  if serving[sender] and t - serving[sender] < delay then return end
  -- con la cola llena no se encola mas (antes, quien tenia una version vieja y pedia la puesta al dia cada 20 s
  -- mantenia mi cola de fondo siempre llena: no salian mis registros ni mis peticiones). Lo vuelve a pedir.
  -- la respuesta por susurro va por su propia cola (5 mensajes/s): solo se mira esa; la de la guild, la de fondo
  if viaGuild then if Comm.QueueBusy() then return end
  elseif #whisperQ > 1500 then return end
  if not Comm.ServeOK(10) then return end
  serving[sender], tickets[sender] = t, nil
  local epoch = ns.guildEpoch
  Comm.Job(function(tick)
    local theirDay = tonumber(f[2]) or 0
    -- (el snapshot lo pide el otro aparte, con Q, a una sola persona)
    local minT = max(theirDay, g.snap and g.snap.day or 0)
    local list = ns.SortedRecords(g, minT)
    -- los que tengo guardados sin entender tambien (al final): al otro le hacen falta para cuadrar
    if g.unk or g.old then
      local extra = {}
      for _, store in ipairs({ g.unk or {}, g.old or {} }) do
        for id in pairs(store) do -- (se ordena justo despues)
          local a, s = string.match(id, "^(.+)#(%d+)$")
          if a then extra[#extra + 1] = { id = id, a = a, s = tonumber(s) } end
        end
      end
      ns.SortList(extra, function(x, y) return x.id < y.id end)
      if #extra > 0 then
        local l2 = {}
        for i = 1, #list do l2[i] = list[i]; tick() end
        for _, e in ipairs(extra) do l2[#l2 + 1] = e end
        list = l2
      end
    end
    local ids, has = {}, {}
    if viaGuild then
      has = Comm.peerSeq[f[4] or ""] or {}
    else
      for guid, name in pairs(Comm.peerName) do
        if name == sender and Comm.peerSeq[guid] then has = Comm.peerSeq[guid]; break end
      end
    end
    for _, r in ipairs(list) do
      if r.s > (has[r.a] or 0) then
        ids[#ids + 1] = r.id
        if #ids == 600 then break end
      end
      tick()
    end
    if ns.G() ~= g or ns.guildEpoch ~= epoch or now() - t > 14 then return end
    if viaGuild then
      Comm.curSrc = "K-guild"
      Comm.SendPacked(ids, "GUILD", nil, true)
      Comm.SendSkips(g, has, theirDay, "GUILD", nil)
      Comm.curSrc = nil
      return
    end
    Comm.SendSkips(g, has, theirDay, "WHISPER", sender)
    if f[5] == "z" and ns.CanZip() then
      Comm.SendRecordBundles(ids, sender, "K-zip", function(ok)
        if ok and token and #ids == 600 and epoch == ns.guildEpoch and serving[sender] == t then
          tickets[sender] = token
          Comm.Send("Y;" .. token, "WHISPER", sender)
        end
      end)
      return
    end
    Comm.curSrc = "K-susurro"
    Comm.SendPacked(ids, "WHISPER", sender, true)
    Comm.curSrc = nil
  end, nil, nil, "Sync.Catchup")
end

-- "X;dia;autor;a-b,c,...": registros que cuento como recibidos pero de los que ya no tengo el texto. Solo pasa con
-- los anteriores a la copia compactada (los posteriores se guardan siempre), asi que quien tenga la misma copia
-- (mismo dia) no los usaria aunque le llegaran: los apunta como saltados y deja de esperarlos. Sin esto, si se
-- habian borrado en todas partes, a quien le faltaban se quedaba en "Sincronizando" para siempre.
function Comm.SendSkips(g, has, theirDay, channel, target)
  if not (g.snap and g.snap.day and g.snap.day == theirDay) then return 0 end
  local sent = 0
  local authors = {}
  for a in pairs(g.contig) do authors[#authors + 1] = a end
  table.sort(authors)
  for _, a in ipairs(authors) do
    local from, to = (has[a] or 0) + 1, g.contig[a] or 0
    if to - from > 5000 then to = from + 5000 end
    local ranges, rs = {}, nil
    for sq = from, to do
      local id = a .. "#" .. sq
      local gone = not ns.RawPayload(g, id)
      if gone then
        if rs and rs[2] == sq - 1 then rs[2] = sq else rs = { sq, sq }; ranges[#ranges + 1] = rs end
      end
    end
    if #ranges > 0 then
      local head = "X;" .. g.snap.day .. ";" .. a .. ";"
      local cur = {}
      local function flush()
        if #cur > 0 then Comm.Send(head .. table.concat(cur, ","), channel, target, true); sent = sent + 1 end
        cur = {}
      end
      for _, r in ipairs(ranges) do
        local txt = (r[1] == r[2]) and tostring(r[1]) or (r[1] .. "-" .. r[2])
        if #head + #table.concat(cur, ",") + #txt + 1 > 240 then flush() end
        cur[#cur + 1] = txt
      end
      flush()
    end
  end
  return sent
end

local function onSkips(sender, f)
  local g = ns.G()
  local day, a, list = tonumber(f[2]), f[3], f[4]
  if not (g and day and a and list and a ~= "") then return end
  if not (g.snap and g.snap.day == day) then return end
  if a == ns.Me() then return end -- lo mio lo se yo
  local n, top = 0, 0
  g.skip = g.skip or {}
  for part in string.gmatch(list, "[^,]+") do
    local x, y = string.match(part, "^(%d+)%-(%d+)$")
    x = tonumber(x or part); y = tonumber(y or x)
    if x and y and y >= x and y - x <= 5000 then
      for sq = x, y do
        local id = a .. "#" .. sq
        if not g.recs[id] and not g.skip[id] then g.skip[id] = true; n = n + 1 end
        if sq > top then top = sq end
        if n > 6000 then break end
      end
    end
  end
  if n > 0 then
    if (g.maxSeq[a] or 0) < top then g.maxSeq[a] = top end
    ns.UpdateContig(g, a)
    ns.Debug("Saltados " .. n .. " registros viejos de " .. a .. " (ya no los tiene nadie)")
  end
end

-- manda registros agrupados por autor: B;autor;seq=payload,seq=payload...
function Comm.SendPacked(ids, channel, target, low)
  local g = ns.G()
  if not g then return 0 end
  local byA, order = {}, {}
  for _, id in ipairs(ids) do
    local a, sq = string.match(id, "^(.+)#(%d+)$")
    if a and ns.RawPayload(g, id) then
      if not byA[a] then byA[a] = {}; order[#order + 1] = a end
      byA[a][#byA[a] + 1] = tonumber(sq)
    end
  end
  table.sort(order)
  local n = 0
  for _, a in ipairs(order) do
    local list = byA[a]
    table.sort(list)
    local head = "B;" .. a .. ";"
    local cur, curIds, len = {}, {}, #head
    local track = (Comm.curSrc == "empuje")
    local function flush()
      if track then Comm.curIds = curIds end
      Comm.Send(head .. table.concat(cur, ","), channel, target, low); n = n + 1
      Comm.curIds = nil
      cur, curIds, len = {}, {}, #head
    end
    for _, sq in ipairs(list) do
      local id = a .. "#" .. sq
      local payload = ns.RawPayload(g, id)
      local item = sq .. "=" .. payload
      if string.find(payload, ",", 1, true) then
        -- las listas (profesiones, equipo) llevan comas: van sueltas, que en un paquete se cortarian
        if track then Comm.curIds = { id } end
        Comm.Send("R;" .. a .. ";" .. sq .. ";" .. payload, channel, target, low); n = n + 1
        Comm.curIds = nil
      else
        if len + #item + 1 > 250 and #cur > 0 then flush() end
        if #head + #item <= 250 then cur[#cur + 1] = item; curIds[#curIds + 1] = id; len = len + #item + 1 end
      end
    end
    if #cur > 0 then flush() end
  end
  return n
end

function Comm.ForgetPush(id)
  if pushes[id] then pushes[id] = nil; pushCount = pushCount - 1 end
end

local function onBulk(sender, text, channel)
  local a, rest = string.match(text, "^B;([^;]+);(.*)$")
  if not a then return end
  for item in string.gmatch(rest, "[^,]+") do
    local sq, payload = string.match(item, "^(%d+)=(.+)$")
    if sq then
      local id = a .. "#" .. sq
      if pushes[id] then pushes[id] = nil; pushCount = pushCount - 1 end -- otro ya lo ha mandado
      if channel == "GUILD" then noteHeard(id) end
      ns.StoreRecord(id, payload, true)
    end
  end
end

-- Pide la copia compactada a una sola persona. Si en 60 s no ha llegado por susurro, la siguiente
-- vez se pide por el canal de la guild (mas lento, pero llega aunque los susurros no funcionen).
local snapReq = {}
-- Huecos pequenos (menos de CATCHUP_MIN): la puesta al dia completa no se pide, y que el otro me empuje lo que falta
-- depende de que su cola no este llena. Si llevo un rato en "Sincronizando", pido por susurro justo el trozo que
-- falta (N;autor;desde;hasta) a alguien que dice tenerlo.
local gapAsked, gapServed = {}, {}
function Comm.RequestGaps()
  if ns.ToolsSync() then return end
  if Comm.Paused() or lastIn > 0 then return end
  local g = ns.G()
  if not g or not Comm.gotSummary then return end
  -- mira lo que falta de verdad (no Syncing: tras 8 min sin avanzar deja de marcar "Sincronizando", pero el hueco
  -- se sigue pidiendo)
  local miss = Comm.SyncMissing()
  if miss <= 0 then Comm.syncSince = nil; return end
  local t = now()
  Comm.syncSince = Comm.syncSince or t
  if t - Comm.syncSince < 20 then return end
  -- Evitar que se pidan las mismas filas a otros tres mientras avanza la copia masiva.
  if catchup and miss >= C.CATCHUP_MIN and t - catchup.last < 30 and not catchup.guildMode then return end
  local asked = 0
  for _, d in ipairs(Comm.SyncDetail(6)) do
    if asked >= 3 then break end
    if t - (gapAsked[d.a] or -1000) >= 30 then
      local from, to = d.mine + 1, math.min(d.remote, d.mine + 60)
      local names = {}
      for guid, name in pairs(Comm.peerName) do
        local ps, p = Comm.peerSeq[guid], Comm.peers[guid]
        if ps and p and not p.old and (ps[d.a] or 0) >= to and t - p.t < C.SUMMARY_EVERY * 2 + 60 and not isGone(name)
          and (p.ver == ns.VERSION or ns.VersionNewer(p.ver, "1.53.1")) then names[#names + 1] = name end
      end
      table.sort(names)
      if #names > 0 then
        gapAsked[d.a] = t
        asked = asked + 1
        Comm.Send("N;" .. d.a .. ";" .. from .. ";" .. to .. (ns.CanZip() and ";z" or ""), "WHISPER", names[((floor(t / 30) + asked) % #names) + 1])
      end
    end
  end
end

local function onGapRequest(sender, f)
  local g = ns.G()
  local a, from, to = f[2], tonumber(f[3]), tonumber(f[4])
  if not g or not a or a == "" or not from or not to or to < from or to - from > 60 then return end
  local t = now()
  local gk = sender .. "|" .. a -- se pueden pedir varios autores a la vez a la misma persona
  if gapServed[gk] and t - gapServed[gk] < 5 then return end
  if #whisperQ > 1500 then return end -- la respuesta va por susurro; el que pide lo vuelve a pedir
  if not Comm.ServeOK(1) then return end
  gapServed[gk] = t
  local ids = {}
  for s = from, to do
    if ns.RawPayload(g, a .. "#" .. s) then ids[#ids + 1] = a .. "#" .. s end
  end
  if #ids > 0 and f[5] == "z" and ns.CanZip() then
    Comm.SendRecordBundles(ids, sender, "N-zip")
  elseif #ids > 0 then
    Comm.curSrc = "N"
    Comm.SendPacked(ids, "WHISPER", sender, true)
    Comm.curSrc = nil
  end
end

function Comm.RequestSnapshot(sender, day, guid)
  local t = now()
  local r = snapReq[day]
  if r and t - r.t < ((r.n >= 2) and 300 or 60) then return end
  r = r or { n = 0 }
  r.n, r.t = r.n + 1, t
  snapReq[day] = r
  if r.n >= 2 and guid then
    Comm.whisperBad = true
    Comm.Send("Q;" .. ns.Num(day) .. ";" .. guid, "GUILD")
  else
    Comm.Send("Q;" .. ns.Num(day) .. (ns.CanZip() and ";;z" or ""), "WHISPER", sender)
  end
end

local onQuery
local function snapPayload(snap)
  return ns.Serialize({ day = snap.day, count = snap.count, seqAt = snap.seqAt, state = snap.state })
end

function Comm.SendSnapshot(sender)
  onQuery(sender, { "Q", ns.Num(ns.G().snap.day) })
end

function onQuery(sender, f, viaGuild)
  local g = ns.G()
  if not g or not g.snap then return end
  if viaGuild and f[3] ~= ns.Me() then return end
  local day = tonumber(f[2])
  if day ~= g.snap.day then return end
  local t = now()
  local key = viaGuild and "GUILD" or sender
  if sendingSnap[key] and t - sendingSnap[key] < (viaGuild and 120 or 30) then return end
  if not Comm.ServeOK(10) then return end
  sendingSnap[key] = t
  local snap = g.snap
  -- serializar la copia es pesado: se reparte en fotogramas y luego se envia
  Comm.Job(function(tick)
    return snapPayload(snap)
  end, function(ok, str)
    if not ok or ns.G() ~= g or type(str) ~= "string" or g.snap ~= snap then return end
    if not viaGuild and f[4] == "z" and ns.CanZip() then
      Comm.SendSnapBundle(str, day, snap.hash, sender)
      return
    end
    local size = 215
    local n = math.ceil(#str / size)
    -- por la guild no se manda a medias (con la cola casi llena se perderian trozos y el otro no la completaria nunca)
    if viaGuild and #lowQ + n > 590 then sendingSnap[key] = nil; return end
    for i = 1, n do
      local chunk = string.sub(str, (i - 1) * size + 1, i * size)
      if viaGuild then
        Comm.Send("P;" .. ns.Num(day) .. ";" .. i .. ";" .. n .. ";" .. ns.Num(snap.hash) .. ";" .. chunk, "GUILD", nil, true)
      else
        Comm.Send("P;" .. ns.Num(day) .. ";" .. i .. ";" .. n .. ";" .. ns.Num(snap.hash) .. ";" .. chunk, "WHISPER", sender, true)
      end
    end
  end, nil, "Sync.Serialize")
end

-- Adopta una copia compactada recibida (hash ya comprobado). Deserializar es pesado: se reparte en fotogramas.
-- Devuelve true si ya esta adoptada al volver (cabe en un trozo) o queda en marcha; false si no vale.
local adopting = false
function Comm.AdoptSnapshot(str, hash, sender)
  local g = ns.G()
  if not g then return false end
  if adopting then return false end
  adopting = true
  Comm.Job(function(tick)
    return ns.Deserialize(str)
  end, function(ok, obj)
    adopting = false
    if not ok then return end
    if type(obj) ~= "table" or type(obj.state) ~= "table" or type(obj.day) ~= "number" then return end
    if type(obj.state.gen) ~= "number" or type(obj.state.album) ~= "table" then return end
    if ns.G() ~= g then return end
    if Comm.CompareSnap(obj.day, obj.count or 0, hash, g.snap) <= 0 then return end
    g.snap = { day = obj.day, count = obj.count or 0, hash = hash, seqAt = obj.seqAt or {}, state = obj.state }
    for a, s2 in pairs(g.snap.seqAt) do
      if s2 > (g.maxSeq[a] or 0) then g.maxSeq[a] = s2 end
    end
    ns.PruneBefore(g, obj.day, function()
      for a in pairs(g.maxSeq) do ns.UpdateContig(g, a) end
      ns.MarkDirty()
    end)
    if sender then ns.Debug("Snapshot del día " .. obj.day .. " recibido de " .. (ns.StripRealm(sender) or "?")) end
    ns.MarkDirty()
    Comm.ScheduleSummary(3, 8)
  end, nil, "Sync.Adopt")
  return true
end

local function onSnapPart(sender, f)
  local day, i, n, hash, chunk = tonumber(f[2]), tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), f[6]
  if not day or not i or not n or not hash or not chunk or n > 2000 then return end
  local key = sender .. ":" .. day .. ":" .. hash
  local b = snapBuf[key]
  if not b then b = { n = n, parts = {}, got = 0, t = now() }; snapBuf[key] = b end
  if not b.parts[i] then b.parts[i] = chunk; b.got = b.got + 1 end
  b.t = now()
  if b.got == b.n then
    snapBuf[key] = nil
    local str = table.concat(b.parts)
    -- el hash de una copia grande tambien se reparte en fotogramas
    local epoch = ns.guildEpoch
    Comm.Job(function(tick) return ns.HashSliced(str) end, function(ok, hv)
      if epoch == ns.guildEpoch and ok and hv == hash then Comm.AdoptSnapshot(str, hash, sender) end
    end, nil, "Sync.Hash")
  end
end

-- crea un snapshot propio de los datos de hace mas de SNAP_LAG_DAYS dias
local creatingSnap = false
function Comm.MaybeCreateSnapshot()
  if ns.ToolsSync() then return end
  if Comm.Paused() or lastIn > 0 then pendingSnap = true; return end
  local g = ns.G()
  if not g then return end
  -- con datos a medias la copia saldria mal (y luego habria que pedir la buena)
  if Comm.Syncing(true) then return end
  -- sin la lista de la guild cargada no se sabe quien es oficial: esperar
  if not next(ns.rosterByName) then return end
  local serverNow = GetServerTime()
  local target = floor(serverNow / C.DAY) * C.DAY - C.SNAP_LAG_DAYS * C.DAY
  local cur = g.snap and g.snap.day or 0
  if cur >= target then return end
  if creatingSnap then return end
  creatingSnap = true
  -- todo el trabajo (ordenar, copiar, aplicar, serializar, hash, deserializar) se reparte en fotogramas
  Comm.Job(function(tick)
    local list = ns.SortedRecords(g, cur)
    local before = {}
    for _, r in ipairs(list) do
      if r.t < target then before[#before + 1] = r else break end
    end
    if #before == 0 then return nil end
    local S
    if g.snap then S = ns.DeepCopy(g.snap.state) else S = ns.Sim.NewState(before[1].t) end
    local i = 1
    while i <= #before do
      local batch, n = {}, 0
      while i <= #before and n < 25 do n = n + 1; batch[n] = before[i]; i = i + 1 end
      ns.Sim.RunPart(S, batch)
      tick(true)
    end
    ns.Sim.Finish(S, target)
    local seqAt = {}
    if g.snap then for a, s2 in pairs(g.snap.seqAt) do seqAt[a] = s2 end end
    for _, r in ipairs(before) do
      if r.s > (seqAt[r.a] or 0) then seqAt[r.a] = r.s end
    end
    local obj = { day = target, count = (g.snap and g.snap.count or 0) + #before, seqAt = seqAt, state = S }
    local str = ns.Serialize(obj)
    local hash = ns.HashSliced(str)
    local parsed = ns.Deserialize(str)
    return obj.count, hash, parsed
  end, function(ok, count, hash, parsed)
    creatingSnap = false
    if not ok or not count or ns.G() ~= g then return end
    if (g.snap and g.snap.day or 0) ~= cur then return end -- mientras tanto llego otra copia
    g.snap = { day = target, count = count, hash = hash, seqAt = parsed.seqAt, state = parsed.state }
    ns.PruneBefore(g, target, function()
      for a in pairs(g.maxSeq) do ns.UpdateContig(g, a) end
      ns.MarkDirty()
    end)
    ns.MarkDirty()
  end, nil, "Sync.Snapshot")
end

function Comm.CleanBuffers()
  local t = now()
  for k, b in pairs(snapBuf) do
    if t - b.t > 300 then snapBuf[k] = nil end
  end
end

---------------------------------------------------------------------------
-- Recepcion
---------------------------------------------------------------------------
function Comm.OnMessage(text, channel, sender)
  if isSecret(text) or isSecret(sender) or isSecret(channel) then return end
  -- sender se usa tal cual solo para contestar por susurro; la identidad va dentro del mensaje
  if type(sender) ~= "string" or sender == "" then return end
  if ns.RaidPerf then ns.RaidPerf.rx = ns.RaidPerf.rx + 1 end
  local kind = string.sub(text, 1, 1)
  if ns.ToolsSync() and not ns.GuildSync.Legacy(kind,text,channel,sender) then return end
  if kind=="S" and not ns.ToolsSync() then
    local guid=text:match("^S;[^;]*;[^;]*;[^;]*;[^;]*;[^;]*;([^;]+)")
    if guid then ns.GuildSync.FullPeer(guid) end
  end
  if background[kind] and (Comm.Paused() or lastIn > 0 or (not ns.SliceSync and ns.SyncRemaining() <= 0)) then
    if InCombatLockdown() then stopped = true end
    if lastIn - firstIn >= 2047 then pendingFull = true; return end
    local cost = kind == "N" and 1 or (kind == "K" or kind == "Q") and 10
    if cost then
      if kind == "N" and channel ~= "WHISPER" then return end
      if channel == "GUILD" and ns.Split(text, ";", 4)[3] ~= ns.Me() then return end
      -- Mantener el límite también si las solicitudes llegan en un mismo fotograma.
      -- El coste real se descuenta al atenderlas, nunca al caducar.
      if not Comm.ServeOK(queuedCost + cost, true) then return end
      queuedCost = queuedCost + cost
    end
    lastIn = lastIn + 1
    inbox[lastIn] = { text=text, channel=channel, sender=sender, cost=cost, expires=cost and now()+14 or nil }
    return
  end
  if background[kind] then process(text, channel, sender) else receive(text, channel, sender) end
end

-- Un paquete comprimido puede terminar de aplicarse varios fotogramas después.
function Comm.NoteProgress(sender)
  if catchup and catchup.from == sender then
    catchup.progress, catchup.last, catchup.fails = true, now(), 0
  end
end
function receive(text, channel, sender)
  local kind = string.sub(text, 1, 1)
  if channel == "WHISPER" then Comm.whisperOK = true end -- los susurros entre addons funcionan
  if kind == "R" then
    onRecord(ns.Split(text, ";", 4), channel, sender)
  elseif kind == "S" then
    onSummary(sender, ns.Split(text, ";", 12), channel == "WHISPER")
  elseif kind == "Q" then
    onQuery(sender, ns.Split(text, ";"), channel == "GUILD")
  elseif kind == "P" then
    onSnapPart(sender, ns.Split(text, ";", 6))
  elseif kind == "Y" then
    local c = catchup
    if channel == "WHISPER" and c and c.from == sender and c.token and text == "Y;" .. c.token then
      c.finished = true
    end
  elseif kind == "K" then
    onCatchupRequest(sender, ns.Split(text, ";"), channel == "GUILD")
  elseif kind == "D" then
    if channel == "GUILD" then onDigest(sender, ns.Split(text, ";", 10)) end
  elseif kind == "Z" then
    if channel == "WHISPER" and ns.OnBundle then ns.OnBundle(sender, ns.Split(text, ";", 5)) end
  elseif kind == "V" then
    if channel == "GUILD" and ns.OnMinVer then ns.OnMinVer(sender, ns.Split(text, ";")) end
  elseif kind == "N" then
    if channel == "WHISPER" then onGapRequest(sender, ns.Split(text, ";")) end
  elseif kind == "B" then
    local before = ns.RecordsVersion()
    onBulk(sender, text, channel)
    if channel == "WHISPER" and before ~= ns.RecordsVersion() then Comm.NoteProgress(sender) end
  elseif kind == "X" then
    if channel == "GUILD" or channel == "WHISPER" then onSkips(sender, ns.Split(text, ";", 4)) end
  elseif kind == "C" then
    -- repaso de la banda (RaidCheck.lua): pregunta del oficial y respuestas
    local private = channel == "WHISPER" and text:sub(1,4) == "C;w;"
    if (private or channel == "RAID" or channel == "PARTY" or channel == "INSTANCE_CHAT") and ns.OnCheckMsg then
      ns.OnCheckMsg(sender, ns.Split(text, ";"), channel)
    end
  elseif kind == "L" then
    -- tirada de botin del maestro despojador (Botin.lua): ventanita con botones para tirar
    if (channel == "RAID" or channel == "PARTY" or channel == "INSTANCE_CHAT") and ns.OnLootMsg then
      Comm.LootPriority()
      ns.OnLootMsg(sender, ns.Split(text, ";"))
    end
  end
end

function Comm.Init()
  Comm.startT = now()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX)
    C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX_GUILD)
    if ns.PREFIX_LOOT then C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX_LOOT) end
  end
  local f = CreateFrame("Frame")
  f:RegisterEvent("CHAT_MSG_ADDON")
  f:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
    if isSecret(prefix) then return end
    if prefix == ns.PREFIX_GUILD then
      if not isSecret(text) and not isSecret(sender) and not isSecret(channel) then ns.GuildSync.Receive(text,channel,sender) end
      return
    end
    if prefix == ns.PREFIX_LOOT then
      -- canal propio de las tiradas de botin: solo mensajes L
      if not isSecret(text) and type(text) == "string" and (string.sub(text, 1, 2) == "L;" or string.sub(text, 1, 2) == "C;") then Comm.OnMessage(text, channel, sender) end
      return
    end
    if prefix ~= ns.PREFIX then return end
    Comm.OnMessage(text, channel, sender)
  end)
  C_Timer.NewTicker(0.25, Comm.Pump)
end

-- cierto si un mensaje nuevo saldria ahora mismo (cola vacia y sin limite de envio)
-- olvidar lo que se sabia de la sincronizacion (para resincronizar desde cero)
function Comm.InvalidatePrint()
  if printJob then
    printJob.cancelled = true
    if printJob.h then printJob.h.cancelled = true end
  end
  digestCache, digestAt, printCache, printJob = nil, -1000, {}, nil
end

function Comm.ResetSync()
  ns.GuildSync.Reset()
  lootUntil, queuedCost = 0, 0
  inbox, firstIn, lastIn = {}, 1, 0
  resumeAt, stopped, pendingFull, pendingDigest, pendingSnap = nil, nil, nil, nil, nil
  offerAt, coveredAt, coveredVersion = nil, nil, nil
  Comm.InvalidatePrint()
  catchup, tickets, lastCatchupTick = nil, {}, nil
  for k in pairs(snapReq) do snapReq[k] = nil end
  for k in pairs(Comm.remoteSeq) do Comm.remoteSeq[k] = nil end
  for k in pairs(snapBuf) do snapBuf[k] = nil end
  pushes, pushCount = {}, 0
  pendingMatch = nil
  Comm.gotSummary = false
  Comm.startT = now()
  Comm.resetT = now()
end

function Comm.ChangeGuild()
  helloDue = nil
  legacyAsked = {}
  ns.guildEpoch = ns.guildEpoch + 1
  highQ, lowQ, whisperQ, queuedIds = {}, {}, {}, {}
  ns.seen, Comm.peers, Comm.peerName, Comm.peerSeq = {}, {}, {}, {}
  heard, heardN, repairSent, dripIds, dripPos, lastDrip = {}, 0, {}, nil, 1, 0
  sendingSnap, pushedN, mismatchKey, serving, helpers, gapAsked, gapServed = {}, {}, {}, {}, {}, {}, {}
  summaryDue, lastSummary, lastFull, lastCatchupTick = nil, -1000, -1000, nil
  lastContigSum, lastProgress = 0, nil
  recentW, goneAt = {}, {}
  Comm.readyScheduled = false
  Comm.ResetSync()
  ns.ResetBundles()
end

function Comm.Idle()
  -- sin exigir un token libre ni la cola urgente vacia: un par de mensajes urgentes pendientes (un logro, un resumen)
  -- salen en un par de segundos y la partida va detras; antes cualquiera de ellos bloqueaba los juegos
  -- los resumenes (S, de 4 a 15 mensajes y casi siempre en cola con tantos jugadores) no cuentan: solo se espera por
  -- registros de otros juegos o logros
  if not canSend() then return false end
  local n = 0
  for i = 1, #highQ do
    if string.sub(highQ[i].text, 1, 1) ~= "S" then
      n = n + 1
      if n > 3 then return false end
    end
  end
  return true
end

function Comm.QueueSizes() return #highQ, #lowQ, pushCount, #whisperQ end
