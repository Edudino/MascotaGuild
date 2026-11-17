-- Mascota de Guild - comunicacion entre addons (canal GUILD y susurros)
--
-- Mensajes (separados por ';', maximo 255 bytes):
--   R;autor;seq;payload               un registro (aportacion, voto, etc.)
--   S;proto;ver;dia;n;hash;guid;nombre;lo;hi;lista   resumen: quien soy y que registros tengo
--   Q;dia                              (susurro) pide mi snapshot
--   P;dia;i;n;hash;trozo               (susurro) trozo de snapshot
local ADDON, ns = ...
local C = ns.C
local floor, min, max = math.floor, math.min, math.max

local Comm = {}
ns.Comm = Comm
ns.seen = {}

local highQ, lowQ, whisperQ = {}, {}, {}
local tokens, lastRefill = 8, 0
local wTokens = 10            -- los susurros fuera de instancias tienen su propio limite (mas holgado)
local queuedIds = {}          -- registros que ya estan en la cola (no duplicarlos)
local pushes, pushCount = {}, 0
local summaryDue, lastSummary = nil, -1000
local lastReq = {}
local snapBuf = {}
local sendingSnap = {}
local warnedVersion = false

local function now() return GetTime() end

local function isSecret(v)
  return issecretvalue ~= nil and issecretvalue(v)
end

local function canSend()
  if InCombatLockdown() then return false end
  if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return false end
  return true
end

function Comm.Send(text, channel, target, low, rid)
  if #text > 255 then return end
  local q = (channel == "WHISPER") and whisperQ or (low and lowQ or highQ)
  if #q > 600 then return end
  q[#q + 1] = { text = text, channel = channel or "GUILD", target = target, rid = rid }
  if rid then queuedIds[rid] = true end
end

-- devuelve "ok", "retry" (bloqueo/limite: reintentar sin descartar) o "fail"
local function sendOne(m)
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, m.text, m.channel, m.target)
  if not ok then return "fail" end
  if res == nil or res == true or res == 0 then return "ok" end
  if res == false then return "fail" end
  if res == 3 or res == 8 or res == 11 then return "retry" end -- limite de envio o bloqueo (12.0)
  return "fail"                                                -- p. ej. 12 = destinatario desconectado
end

local function sendWhispers()
  local sent = 0
  while wTokens >= 1 and sent < 6 and #whisperQ > 0 do
    if not canSend() then return end
    local m = whisperQ[1]
    local r = sendOne(m)
    if r == "ok" then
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
  local dt = t - lastRefill
  tokens = min(8, tokens + dt * 1.0)
  wTokens = min(10, wTokens + dt * 4.0)
  lastRefill = t
  sendWhispers()
  Comm.ProcessPushes(t)
  if summaryDue and t >= summaryDue then summaryDue = nil; Comm.SendSummary() end
  local sent = 0
  while tokens >= 1 and sent < 4 do
    local q = (#highQ > 0) and highQ or lowQ
    if #q == 0 or not canSend() then return end
    local m = q[1]
    if m.channel == "GUILD" and not IsInGuild() then table.remove(q, 1); if m.rid then queuedIds[m.rid] = nil end
    else
      local r = sendOne(m)
      if r == "ok" then
        table.remove(q, 1)
        if m.rid then queuedIds[m.rid] = nil end
        tokens = tokens - 1
        sent = sent + 1
      elseif r == "retry" then
        tokens = 0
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
function Comm.BroadcastRecord(id, payload, low)
  local a, s = string.match(id, "^(.+)#(%d+)$")
  if a then Comm.Send("R;" .. a .. ";" .. s .. ";" .. payload, "GUILD", nil, low, low and id or nil) end
end

function Comm.SchedulePushRange(g, a, from, to, minT)
  local t = now()
  for s = from, to do
    if pushCount >= 300 then return end
    local id = a .. "#" .. s
    local payload = g.recs[id]
    if payload and not pushes[id] and not queuedIds[id] then
      local rt = ns.RecTime(payload)
      if rt and rt >= minT then
        pushes[id] = t + 1 + math.random() * 3
        pushCount = pushCount + 1
      end
    end
  end
end

function Comm.ProcessPushes(t)
  if pushCount == 0 then return end
  local g = ns.G()
  if not g then pushes, pushCount = {}, 0; return end
  local n = 0
  for id, due in pairs(pushes) do
    if due <= t then
      pushes[id] = nil
      pushCount = pushCount - 1
      local payload = g.recs[id]
      if payload then Comm.BroadcastRecord(id, payload, true) end
      n = n + 1
      if n >= 10 then return end
    end
  end
end

---------------------------------------------------------------------------
-- Resumen (vector de versiones)
---------------------------------------------------------------------------
function Comm.ScheduleSummary(delay)
  local t = now() + (delay or 0)
  if t < lastSummary + 20 then t = lastSummary + 20 end
  if not summaryDue or t < summaryDue then summaryDue = t end
end

function Comm.SendSummary()
  local g = ns.G()
  if not g then return end
  lastSummary = now()
  local snap = g.snap
  local head = table.concat({ "S", ns.Num(ns.PROTO), ns.VERSION,
    ns.Num(snap and snap.day or 0), ns.Num(snap and snap.count or 0), ns.Num(snap and snap.hash or 0),
    ns.Me() or "", ns.Esc(ns.Utf8Trunc(ns.MyName() or "", 40)) }, ";")
  local authors = {}
  for a, c in pairs(g.contig) do if c > 0 then authors[#authors + 1] = a end end
  table.sort(authors)
  local budget = 240 - #head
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
  for i, ch in ipairs(chunks) do
    local lo = (i == 1) and "" or ch[1].a
    local hi = (i < #chunks) and chunks[i + 1][1].a or ""
    local items = {}
    for _, it in ipairs(ch) do items[#items + 1] = it.item end
    Comm.Send(head .. ";" .. lo .. ";" .. hi .. ";" .. table.concat(items, ","), "GUILD")
  end
end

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

local function onSummary(sender, f)
  local guid, name = f[7], ns.Unesc(f[8] or "")
  if guid == nil or guid == "" or guid == ns.Me() then return end
  ns.seen[guid] = GetTime()
  if name ~= "" then ns.names[guid] = name end
  local proto = tonumber(f[2])
  if proto ~= ns.PROTO or f[3] ~= ns.VERSION then
    if not warnedVersion then
      warnedVersion = true
      ns.Print((name ~= "" and name or ns.StripRealm(sender) or "?") .. " usa otra versión del addon (" .. tostring(f[3]) .. "). Tú tienes la " .. ns.VERSION .. ". Actualizad todos a la misma.")
    end
    if proto ~= ns.PROTO then return end
  end
  local g = ns.G()
  if not g then return end
  local day, count, hash = tonumber(f[4]) or 0, tonumber(f[5]) or 0, tonumber(f[6]) or 0
  local lo, hi, list = f[9] or "", f[10] or "", f[11] or ""

  local cmp = Comm.CompareSnap(day, count, hash, g.snap)
  if cmp > 0 then Comm.RequestSnapshot(sender, day)
  elseif cmp < 0 then Comm.ScheduleSummary(2 + math.random() * 3) end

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
    C_Timer.After(6, ns.SetReady)
  end
  local needMine = false
  for a, n in pairs(theirs) do
    if n > (g.contig[a] or 0) then needMine = true end
  end
  local minT = max(day, g.snap and g.snap.day or 0)
  local pushed = false
  for a, c in pairs(g.contig) do
    if inRange(a, lo, hi) then
      local tn = theirs[a] or 0
      if c > tn then Comm.SchedulePushRange(g, a, tn + 1, c, minT); pushed = true end
    end
  end
  if needMine then Comm.ScheduleSummary(2 + math.random() * 4) end
  -- si le estoy enviando cosas, al rato le mando mi resumen: asi, si aun le falta
  -- algo (los envios van por tandas), lo vuelve a pedir sin esperar 10 minutos
  if pushed then Comm.ScheduleSummary(25 + math.random() * 10) end
end

local function onRecord(f)
  local a, s, payload = f[2], tonumber(f[3]), f[4]
  if not a or not s or not payload or payload == "" then return end
  local id = a .. "#" .. s
  if pushes[id] then pushes[id] = nil; pushCount = pushCount - 1 end
  ns.StoreRecord(id, payload, true)
end

---------------------------------------------------------------------------
-- Snapshots (compactacion de datos antiguos)
---------------------------------------------------------------------------
function Comm.RequestSnapshot(sender, day)
  local key = sender .. ":" .. day
  local t = now()
  if lastReq[key] and t - lastReq[key] < 120 then return end
  lastReq[key] = t
  Comm.Send("Q;" .. ns.Num(day), "WHISPER", sender)
end

local function snapPayload(snap)
  return ns.Serialize({ day = snap.day, count = snap.count, seqAt = snap.seqAt, state = snap.state })
end

local function onQuery(sender, f)
  local g = ns.G()
  if not g or not g.snap then return end
  local day = tonumber(f[2])
  if day ~= g.snap.day then return end
  local t = now()
  if sendingSnap[sender] and t - sendingSnap[sender] < 120 then return end
  sendingSnap[sender] = t
  local str = snapPayload(g.snap)
  local size = 190
  local n = math.ceil(#str / size)
  for i = 1, n do
    local chunk = string.sub(str, (i - 1) * size + 1, i * size)
    Comm.Send("P;" .. ns.Num(day) .. ";" .. i .. ";" .. n .. ";" .. ns.Num(g.snap.hash) .. ";" .. chunk, "WHISPER", sender, true)
  end
end

function Comm.AdoptSnapshot(str, hash, sender)
  local g = ns.G()
  if not g then return false end
  local obj = ns.Deserialize(str)
  if type(obj) ~= "table" or type(obj.state) ~= "table" or type(obj.day) ~= "number" then return false end
  if type(obj.state.gen) ~= "number" or type(obj.state.album) ~= "table" then return false end
  if Comm.CompareSnap(obj.day, obj.count or 0, hash, g.snap) <= 0 then return false end
  g.snap = { day = obj.day, count = obj.count or 0, hash = hash, seqAt = obj.seqAt or {}, state = obj.state }
  ns.PruneBefore(g, obj.day)
  for a, s in pairs(g.snap.seqAt) do
    if s > (g.maxSeq[a] or 0) then g.maxSeq[a] = s end
  end
  for a in pairs(g.maxSeq) do ns.UpdateContig(g, a) end
  if sender then ns.Debug("Snapshot del día " .. obj.day .. " recibido de " .. (ns.StripRealm(sender) or "?")) end
  ns.MarkDirty()
  Comm.ScheduleSummary(3)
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
    if ns.Hash(str) == hash then Comm.AdoptSnapshot(str, hash, sender) end
  end
end

-- crea un snapshot propio de los datos de hace mas de SNAP_LAG_DAYS dias
function Comm.MaybeCreateSnapshot()
  local g = ns.G()
  if not g then return end
  -- sin la lista de la guild cargada no se sabe quien es oficial: esperar
  if not next(ns.rosterByName) then return end
  local serverNow = GetServerTime()
  local target = floor(serverNow / C.DAY) * C.DAY - C.SNAP_LAG_DAYS * C.DAY
  local cur = g.snap and g.snap.day or 0
  if cur >= target then return end
  local list = ns.SortedRecords(g, cur)
  local before = {}
  for _, r in ipairs(list) do
    if r.t < target then before[#before + 1] = r else break end
  end
  if #before == 0 then return end
  local S
  if g.snap then S = ns.DeepCopy(g.snap.state) else S = ns.Sim.NewState(before[1].t) end
  ns.Sim.Run(S, before, target)
  local seqAt = {}
  if g.snap then for a, s in pairs(g.snap.seqAt) do seqAt[a] = s end end
  for _, r in ipairs(before) do
    if r.s > (seqAt[r.a] or 0) then seqAt[r.a] = r.s end
  end
  local obj = { day = target, count = (g.snap and g.snap.count or 0) + #before, seqAt = seqAt, state = S }
  local str = ns.Serialize(obj)
  local hash = ns.Hash(str)
  local parsed = ns.Deserialize(str)
  g.snap = { day = target, count = obj.count, hash = hash, seqAt = parsed.seqAt, state = parsed.state }
  ns.PruneBefore(g, target)
  for a in pairs(g.maxSeq) do ns.UpdateContig(g, a) end
  ns.MarkDirty()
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
  local kind = string.sub(text, 1, 1)
  if kind == "R" then
    onRecord(ns.Split(text, ";", 4))
  elseif kind == "S" then
    onSummary(sender, ns.Split(text, ";", 11))
  elseif kind == "Q" then
    onQuery(sender, ns.Split(text, ";"))
  elseif kind == "P" then
    onSnapPart(sender, ns.Split(text, ";", 6))
  end
end

function Comm.Init()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX)
  end
  local f = CreateFrame("Frame")
  f:RegisterEvent("CHAT_MSG_ADDON")
  f:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
    if isSecret(prefix) or prefix ~= ns.PREFIX then return end
    Comm.OnMessage(text, channel, sender)
  end)
  C_Timer.NewTicker(0.25, Comm.Pump)
end

-- cierto si un mensaje nuevo saldria ahora mismo (cola vacia y sin limite de envio)
function Comm.Idle()
  return #highQ == 0 and tokens >= 1 and canSend()
end

function Comm.QueueSizes() return #highQ, #lowQ, pushCount, #whisperQ end
