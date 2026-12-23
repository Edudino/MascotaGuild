-- Guild Helper - tiradas de botin: quien elige Necesidad, Codicia o Pasar
--
-- Debajo de las ventanas de tirada del juego sale una lista con lo que ha elegido cada jugador del grupo, su numero
-- cuando sale y quien gana. No hace falta que los demas tengan el addon: se lee de los mensajes de botin del chat
-- (CHAT_MSG_LOOT), con los textos del propio juego (LOOT_ROLL_NEED, LOOT_ROLL_ROLLED_NEED...), asi que vale en
-- cualquier idioma. Opcion de Ajustes, activada de serie (ns.db.rollsOn = false la apaga). Es solo local: no toca la mascota ni la
-- sincronizacion.
local ADDON, ns = ...
local L = function(...) return ns.L(...) end

local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end

-- activada de serie: solo se apaga si se quita en Ajustes (rollsOn = false)
function ns.RollsOn() return ns.db ~= nil and ns.db.rollsOn ~= false end

---------------------------------------------------------------------------
-- Textos del juego -> patrones
---------------------------------------------------------------------------
-- "%s has selected Need for: %s" -> patron. Cada dato se reconoce por lo que es (el objeto lleva "item:", el numero
-- es el %d de fuera de los enlaces, el nombre es el otro texto), no por su posicion: asi da igual el orden de cada
-- idioma ("%1$s") y el prefijo "|HlootHistory:%d|h[Botin]|h: " que pone el cliente moderno delante de cada mensaje.
local function compile(fmt)
  if type(fmt) ~= "string" or fmt == "" then return nil end
  local pat, kinds = "^", {}
  local i, inLink = 1, false
  while i <= #fmt do
    local c = fmt:sub(i, i)
    if c == "|" and fmt:sub(i + 1, i + 1) == "H" then
      inLink = true; pat = pat .. "|H"; i = i + 2
    elseif c == "|" and fmt:sub(i + 1, i + 1) == "h" then
      inLink = false; pat = pat .. "|h"; i = i + 2
    elseif c == "%" then
      local conv, len = fmt:match("^%%%d%$([sd])()", i)
      if conv then len = len - i else conv = fmt:sub(i + 1, i + 1); len = 2 end
      if conv == "s" or conv == "d" then
        kinds[#kinds + 1] = inLink and "skip" or conv
        pat = pat .. (conv == "d" and "(%d+)" or "(.-)")
        i = i + len
      elseif conv == "%" then
        pat = pat .. "%%"; i = i + 2
      else
        pat = pat .. "%%"; i = i + 1
      end
    elseif c:match("[%^%$%(%)%.%[%]%*%+%-%?]") then
      pat = pat .. "%" .. c; i = i + 1
    else
      pat = pat .. c; i = i + 1
    end
  end
  return { pat = pat .. "$", kinds = kinds }
end

-- nombre limpio: sin colores, sin enlace de jugador (|Hplayer:...|h[Nombre]|h) y sin el reino
local function cleanName(s)
  s = tostring(s or "")
  s = string.gsub(s, "|c%x%x%x%x%x%x%x%x", ""); s = string.gsub(s, "|r", "")
  s = string.gsub(s, "|H.-|h%[?(.-)%]?|h", "%1")
  s = string.gsub(s, "^%s+", ""); s = string.gsub(s, "%s+$", "")
  return ns.StripRealm(s) or s -- ("Nombre-Apellido" ya no se queda en "Nombre")
end

-- datos del mensaje: { item = enlace, name = nombre, num = numero } o nil
local function match(p, msg)
  if not p then return nil end
  local caps = { string.match(msg, p.pat) }
  if #caps == 0 then return nil end
  local out = {}
  for k, kind in ipairs(p.kinds) do
    local v = caps[k]
    if kind == "d" then out.num = tonumber(v)
    elseif kind == "skip" then out.hid = out.hid or tonumber(v) -- numero del enlace "lootHistory:N" (la tirada)
    elseif kind == "s" then
      if not out.item and string.find(v, "item:", 1, true) then out.item = v
      elseif not out.name then out.name = v end
    end
  end
  if not out.item then return nil end
  return out
end

-- tipo, plantilla global, eleccion, si lleva el nombre de otro jugador
local DEFS = {
  { "choice", "LOOT_ROLL_NEED", "need", true },
  { "choice", "LOOT_ROLL_GREED", "greed", true },
  { "choice", "LOOT_ROLL_DISENCHANT", "de", true },
  { "choice", "LOOT_ROLL_TRANSMOG", "tmog", true },
  { "choice", "LOOT_ROLL_PASSED", "pass", true },
  { "choice", "LOOT_ROLL_PASSED_AUTO", "pass", true },
  { "choice", "LOOT_ROLL_PASSED_AUTO_FEMALE", "pass", true },
  { "choice", "LOOT_ROLL_NEED_SELF", "need", false },
  { "choice", "LOOT_ROLL_GREED_SELF", "greed", false },
  { "choice", "LOOT_ROLL_DISENCHANT_SELF", "de", false },
  { "choice", "LOOT_ROLL_TRANSMOG_SELF", "tmog", false },
  { "choice", "LOOT_ROLL_PASSED_SELF", "pass", false },
  { "choice", "LOOT_ROLL_PASSED_SELF_AUTO", "pass", false },
  { "roll", "LOOT_ROLL_ROLLED_NEED", "need", true },
  { "roll", "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS", "need", true },
  { "roll", "LOOT_ROLL_ROLLED_GREED", "greed", true },
  { "roll", "LOOT_ROLL_ROLLED_DE", "de", true },
  { "roll", "LOOT_ROLL_ROLLED_TRANSMOG", "tmog", true },
  { "won", "LOOT_ROLL_WON", nil, true },
  { "won", "LOOT_ROLL_YOU_WON", nil, false },
  { "allpass", "LOOT_ROLL_ALL_PASSED", nil, false },
}
local compiled
local function patterns()
  if compiled then return compiled end
  compiled = {}
  for _, d in ipairs(DEFS) do
    local p = compile(_G[d[2]])
    if p then compiled[#compiled + 1] = { kind = d[1], choice = d[3], other = d[4], p = p } end
  end
  return compiled
end
function ns.RollsResetPatterns() compiled = nil end -- (para las pruebas)

-- lee un mensaje de botin: { kind, choice, name, item, num } o nil
function ns.ParseLootRollMsg(msg)
  if type(msg) ~= "string" or not notSecret(msg) then return nil end
  for _, d in ipairs(patterns()) do
    local m = match(d.p, msg)
    if m and (not d.other or m.name) and (d.kind ~= "roll" or m.num) then
      local r = { kind = d.kind, choice = d.choice, item = m.item, num = m.num, hid = m.hid }
      if d.other then r.name = cleanName(m.name) else r.name = cleanName(ns.UnitFullName("player") or "?") end
      return r
    end
  end
  return nil
end

-- ultimos mensajes de botin que no se entendieron con una tirada abierta (para /mascota tiradas)
local unread = {}
function ns.RollsUnread() return unread end

---------------------------------------------------------------------------
-- Tiradas en curso
---------------------------------------------------------------------------
local rolls = {}      -- lista de { id, link, item, t0, done, players = { [nombre] = { c, n } }, order = {}, winner, allpass }
local KEEP = 25       -- segundos que se sigue viendo una tirada terminada

local function itemId(link) return tonumber(string.match(tostring(link or ""), "item:(%d+)")) end
-- el mismo jugador puede venir escrito distinto (con reino, como enlace, "Tu"/"You", con otras mayusculas):
-- se busca el que ya esta en la tirada para no sacarlo dos veces
local function lower(x) return string.lower(tostring(x or "")) end
-- para comparar: sin mayusculas, espacios, guiones ni apostrofes ("Nombre Apellido-Reino" ~ "nombreapellidoreino")
local function norm(x) return (string.gsub(lower(x), "[%s%-'`]", "")) end
local function rawName(s)
  s = tostring(s or "")
  s = string.gsub(s, "|c%x%x%x%x%x%x%x%x", ""); s = string.gsub(s, "|r", "")
  s = string.gsub(s, "|H.-|h%[?(.-)%]?|h", "%1")
  return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end
-- el nombre tal como lo da el juego para alguien del grupo (asi el chat y la lista del grupo usan el mismo)
-- Una lectura por rafaga de eventos, invalidada si cambia la banda.
local roster
local function snapshot()
  if roster then return roster end
  local units = { "player" }
  for i = 1, 4 do units[#units + 1] = "party" .. i end
  if IsInRaid and IsInRaid() then for i = 1, 40 do units[#units + 1] = "raid" .. i end end
  local data = { full = {}, exact = {}, classes = {}, units = {} }
  for _, u in ipairs(units) do
    local nm = ns.UnitFullName(u)
    if nm then
      local key = norm(nm)
      data.full[#data.full + 1] = nm
      data.exact[key] = nm
      data.units[u] = nm
      if UnitClass then
        local ok, _, cls = pcall(UnitClass, u)
        if ok and type(cls) == "string" and notSecret(cls) and ns.CLASSES[cls] then data.classes[key] = cls end
      end
      if not data.classes[key] and UnitGUID then
        local ok, guid = pcall(UnitGUID, u)
        if ok and type(guid) == "string" and notSecret(guid) then data.classes[key] = ns.DisplayClass(ns.S, guid) end
      end
    end
  end
  return data
end

ns.RollsSnapshot = snapshot

local function groupName(raw)
  if not UnitName then return nil end
  local r = norm(raw)
  if r == "" then return nil end
  local data = snapshot()
  if data.exact[r] then return data.exact[r] end
  local full = data.full
  for _, nm in ipairs(full) do
    local a = norm(nm)
    if #a >= 3 and string.sub(r, 1, #a) == a and string.find(raw, "-", 1, true) then return nm end
  end
  -- si el chat trae solo el nombre de pila, vale si en el grupo hay uno solo con ese nombre (con dos, no se adivina)
  local found
  for _, nm in ipairs(full) do
    if norm((string.match(nm, "^([^%s%-]+)")) or "") == r then
      if found then return nil end
      found = nm
    end
  end
  if found then return found end
  return nil
end
local function resolveName(name)
  local raw = rawName(name)
  local l = lower(raw)
  if l == lower(_G.YOU) or l == "you" or l == "tú" or l == "tu" then raw = ns.UnitFullName("player") or raw end
  local g = groupName(raw)
  if g then return (string.gsub(g, "%s+", " ")) end
  return (string.gsub(cleanName(raw), "%s+", " "))
end
local function short(name)
  if not roster or type(name)~="string" then return resolveName(name) end
  roster.aliases=roster.aliases or {}
  if not roster.aliases[name] then roster.aliases[name]=resolveName(name) end
  return roster.aliases[name]
end
ns.RollsCanonName = short
local function playerIn(r, name)
  if r.players[name] then return name end
  -- Solo indexar jugadores ya registrados. La búsqueda de un nombre no lo añade.
  if r.indexFor~=r.players then r.indexFor,r.byName,r.indexed=r.players,{},0 end
  for i=r.indexed+1,#r.order do
    local k=r.order[i]
    r.byName[norm(k)]=k
  end
  r.indexed=#r.order
  return r.byName[norm(name)] or name
end

-- a que tirada va un mensaje: si sale otra vez el mismo objeto, el mensaje es de la tirada que aun le falta ese dato
-- (las abiertas antes que las terminadas); nunca se pisa lo que ya tenia una tirada vieja
-- Si el mensaje trae el numero de la tirada (enlace "lootHistory:N" del cliente moderno) y es de una tirada nuestra,
-- va a esa directamente: asi dos objetos iguales a la vez no se mezclan.
local function findRoll(link, name, want, hid)
  local id = itemId(link)
  local function same(r) return (id and r.item == id) or r.link == link end
  if hid then
    for _, r in ipairs(rolls) do if r.id == hid and same(r) then return r end end
  end
  local function free(r)
    if want == "won" then return not r.winner and not r.allpass end
    if r.winner or r.allpass then return false end
    local p = r.players[playerIn(r, name)]
    if want == "choice" then return not (p and p.c) end
    return not (p and p.n)
  end
  for _, r in ipairs(rolls) do if same(r) and not r.done and free(r) then return r end end
  for i = #rolls, 1, -1 do local r = rolls[i]; if same(r) and r.done and free(r) then return r end end
  return nil
end

function ns.RollsActive() return rolls end

local batching, queued, dirty, history, schedule, previousDrops
local function refresh()
  if batching then dirty = true; return end
  if ns.UI and ns.UI.RollsPaint then
    roster = snapshot()
    pcall(ns.UI.RollsPaint, rolls)
    roster = nil
  end
end

function ns.SetRollsOn(on)
  ns.db.rollsOn = on
  if not on then
    previousDrops=nil
    for i = #rolls, 1, -1 do table.remove(rolls, i) end
    dirty, history, roster = nil, nil, nil
  end
  if ns.UI and ns.UI.RollsPaint then ns.UI.RollsPaint(rolls) end
end

local function prune()
  local t = GetTime()
  for i = #rolls, 1, -1 do
    local r = rolls[i]
    if r.done and t - r.done > KEEP then table.remove(rolls, i) end
  end
end

function ns.RollsStart(rollID, rollTime, tries, started)
  started = started or GetTime()
  if not ns.RollsOn() then return end
  for _, o in ipairs(rolls) do if o.id == rollID and not o.done then return end end
  if GetLootRollItemInfo then pcall(GetLootRollItemInfo, rollID) end -- (pide el objeto al juego si no lo tiene)
  local link = GetLootRollItemLink and select(2, pcall(GetLootRollItemLink, rollID))
  if type(link) ~= "string" or not notSecret(link) or not string.find(link, "item:", 1, true) then
    -- objeto aun sin cargar (pasa con llaves, recetas, cosas que no has visto nunca): se reintenta un poco
    if (tries or 0) < 10 and C_Timer then
      C_Timer.After(0.5, function() pcall(ns.RollsStart, rollID, rollTime, (tries or 0) + 1, started) end)
    end
    return
  end
  prune()
  local r = { id = rollID, link = link, item = itemId(link), t0 = started, players = {}, order = {},
    ends = started + (tonumber(rollTime) or 60000) / 1000 }
  -- si vuelve a salir el mismo objeto, las tiradas terminadas de antes de ese objeto se quitan de la ventana
  for i = #rolls, 1, -1 do
    local o = rolls[i]
    if o.item == r.item and (o.done or o.winner or o.allpass or GetTime() > (o.ends or 0)) then table.remove(rolls, i) end
  end
  -- lo que ya habia en el historial de botin de este mismo objeto es de tiradas de antes: no es de esta
  r.oldDrops = ns.RollsHistoryKeys and ns.RollsHistoryKeys(r.item) or {}
  rolls[#rolls + 1] = r
  -- Solo retirar resultados terminados, nunca una tirada que siga viva.
  for i = #rolls - 1, 1, -1 do
    if #rolls <= 6 then break end
    if rolls[i].done then table.remove(rolls,i) end
  end
  local visible = 0
  for _, prev in ipairs(rolls) do
    if prev ~= r and not prev.uiHidden and not prev.uiMini then visible = visible + 1 end
  end
  if visible >= 3 then
    for _, prev in ipairs(rolls) do
      if prev ~= r and not prev.uiHidden and not prev.uiMini then prev.uiMini = true; break end
    end
  end
  -- por si el juego no avisa del final (desconexion, tirada que no llega a cerrarse): se da por terminada al rato
  if C_Timer then
    C_Timer.After((r.ends - GetTime()) + 10, function()
      if not r.done and not r.finishing then pcall(ns.RollsCancel,r.id,r) end
    end)
  end
  refresh()
end

local function finish(r)
  if r and not r.done then
    r.done = GetTime()
    C_Timer.After(KEEP + 1, function()
      local count=#rolls
      prune()
      if #rolls~=count then dirty=true; schedule() end
    end)
  end
end

-- CANCEL_LOOT_ROLL salta tambien cuando TU eliges (se cierra tu ventana), no solo al acabar la tirada: no se da por
-- terminada (si no, dejaban de salir los que aun no habian elegido). Se termina con el ganador, "todos pasan" o al
-- pasar su tiempo.
function ns.RollsCancel(rollID,expired)
  for _, r in ipairs(rolls) do
    if r.id == rollID and not r.done and not r.finishing and (not expired or r==expired) then
      r.finishing=true
      local left = math.max(0, (r.ends or GetTime()) - GetTime())
      C_Timer.After(left + 3, function()
        r.finishing=nil
        if not r.done and ns.RollsOn() then finish(r); dirty=true; schedule() end
      end)
    end
  end
  if not expired then refresh() end
end

function ns.RollsOnLoot(msg, parsed)
  if not ns.RollsOn() or #rolls == 0 then return end
  local m = parsed
  if m == nil then m = ns.ParseLootRollMsg(msg) end
  if not m then
    if type(msg) == "string" and notSecret(msg) then
      unread[#unread + 1] = msg
      while #unread > 15 do table.remove(unread, 1) end
    end
    return
  end
  local name = short(m.name)
  if m.kind == "allpass" then
    local r = findRoll(m.item, name, "won", m.hid)
    if r then r.allpass = true; finish(r) end
  elseif m.kind == "won" then
    local r = findRoll(m.item, name, "won", m.hid)
    if r then r.winner = playerIn(r, name); finish(r) end
  else
    local r = findRoll(m.item, name, m.kind, m.hid)
    if not r then return end
    name = playerIn(r, name)
    local p = r.players[name]
    if not p then p = {}; r.players[name] = p; r.order[#r.order + 1] = name end
    if m.kind == "choice" then p.c = m.choice else p.c = p.c or m.choice; p.n = m.num end
  end
  refresh()
end

-- clase (MAGE, PRIEST...) de alguien del grupo por su nombre, para pintarlo con su color
function ns.RollsClassOf(name, data)
  if type(name) ~= "string" then return nil end
  return (data or snapshot()).classes[norm(name)]
end

-- quien hay en el grupo o la banda (para mostrar a quien le falta elegir); en banda salen en columnas de 5
function ns.RollsGroup(data)
  local out = {}
  local function add(u)
    local nm
    if data then nm = data.units[u] else nm = ns.UnitFullName(u) end -- nombre completo: dos personas con el mismo nombre de pila salen las dos
    if nm then out[#out + 1] = nm end
  end
  if IsInRaid and IsInRaid() then
    for i = 1, 40 do if UnitExists and UnitExists("raid" .. i) then add("raid" .. i) end end
    if #out > 0 then return out end
  end
  add("player")
  for i = 1, 4 do if UnitExists and UnitExists("party" .. i) then add("party" .. i) end end
  return out
end

-- Historial de botin del juego: trae la eleccion y el numero de cada uno aunque el chat no lo diga (o lo diga en
-- otro formato). Se prueban las dos versiones de la API (la de 10.1+ por encuentro y la antigua por objeto).
local MODERN_STATE = { [0] = "need", [1] = "need", [2] = "tmog", [3] = "greed", [5] = "pass" }
local OLD_TYPE = { [0] = "pass", [1] = "need", [2] = "greed", [3] = "de" }
local function fill(r, name, choice, num, isWinner)
  if type(name) ~= "string" or not notSecret(name) then return end
  name = playerIn(r, short(name))
  local p = r.players[name]
  if not p and (choice or num) then p = {}; r.players[name] = p; r.order[#r.order + 1] = name end
  if p then
    if choice then p.c = choice end
    if tonumber(num) and tonumber(num) > 0 then p.n = tonumber(num) end
  end
  if isWinner then r.winner = name end
end

-- historial moderno: cada objeto que cae es un "drop" (encuentro + lista); cada drop es de una sola tirada nuestra
local function eachModernDrop(fn,filter)
  local H = C_LootHistory
  if not (H and H.GetAllEncounterInfos and H.GetSortedDropsForEncounter) then return false end
  for _, e in ipairs(H.GetAllEncounterInfos() or {}) do
    for _, d in ipairs(H.GetSortedDropsForEncounter(e.encounterID) or {}) do
      if type(d.itemHyperlink) == "string" and notSecret(d.itemHyperlink) then
        local id=itemId(d.itemHyperlink)
        if id and (not filter or filter[id]) then
          fn(tostring(e.encounterID) .. ":" .. tostring(d.lootListID or d.itemHyperlink), d,id)
        end
      end
    end
  end
  return true
end
function ns.RollsHistoryKeys(item)
  -- Un solo recorrido por ráfaga de START_LOOT_ROLL. Las actualizaciones
  -- reales invalidan la lectura, incluso dentro del mismo fotograma.
  local frame=GetTime()
  if not batching or not previousDrops or previousDrops.frame~=frame or previousDrops.source~=C_LootHistory then
    local map={}
    local ok=pcall(eachModernDrop,function(key,d,id)
      if d.winner or d.allPassed then
        if id then map[id]=map[id] or {}; map[id][key]=true end
      end
    end)
    if not ok then return {} end
    previousDrops={frame=frame,source=C_LootHistory,items=map}
  end
  return previousDrops.items[item] or {}
end

function ns.RollsFromHistory()
  if not ns.RollsOn() or #rolls == 0 or not C_LootHistory then return end
  local H = C_LootHistory
  local claimed,active = {},{}
  for _,r in ipairs(rolls) do
    if r.drop then claimed[r.drop]=r end
    if r.item then
      local t=active[r.item] or {}
      t[#t+1]=r
      active[r.item]=t
    end
  end
  local modern = eachModernDrop(function(key, d,id)
    local r = claimed[key]
    -- ¿hay otra tirada abierta o reciente del mismo objeto? (dos iguales a la vez: el chat no siempre sabe de cual es)
    local matching=active[id]
    if not matching then return end
    local twins=#matching
    if not r then
      -- un drop nuevo es de la tirada de ese objeto que aun no tiene el suyo y no lo tenia ya de antes: la de su
      -- mismo numero si coincide, si no la que mas se parece a lo que ya ha dicho el chat, si no la primera
      local best, bestScore
      for _, x in ipairs(matching) do
        if not x.drop and not (x.oldDrops and x.oldDrops[key]) then
          local score = 0
          if d.lootListID and x.id == d.lootListID then score = 1000 end
          for _, ri in ipairs(d.rollInfos or {}) do
            local nm = type(ri.playerName) == "string" and notSecret(ri.playerName) and playerIn(x, short(ri.playerName))
            local p = nm and x.players[nm]
            if p then
              local ch = MODERN_STATE[ri.state]
              if p.c and ch then score = score + ((p.c == ch) and 1 or -1) end
              if p.n and tonumber(ri.roll) and tonumber(ri.roll) > 0 then score = score + ((p.n == tonumber(ri.roll)) and 2 or -2) end
            end
          end
          if not best or score > bestScore then best, bestScore = x, score end
        end
      end
      r = best
      if not r then return end
      r.drop = key; claimed[key] = r
    end
    if twins > 1 then
      -- con dos iguales el historial manda: la tirada queda exactamente como su drop (lo que el chat puso en la
      -- otra se corrige), y se termina o se reabre segun diga el juego
      r.players, r.order, r.winner = {}, {}, nil
      if not (d.winner or d.allPassed) and r.done and GetTime() < (r.ends or 0) + 3 then r.done = nil end
    end
    for _, ri in ipairs(d.rollInfos or {}) do fill(r, ri.playerName, MODERN_STATE[ri.state], ri.roll, ri.isWinner) end
    if twins > 1 then
      if not r.winner and type(d.winner) == "table" and type(d.winner.playerName) == "string" and notSecret(d.winner.playerName) then
        r.winner = playerIn(r, short(d.winner.playerName))
      end
      r.allpass = d.allPassed and true or nil
      if r.winner or r.allpass then finish(r) end
    end
  end,active)
  if not modern and H.GetNumItems and H.GetItem and H.GetPlayerInfo then
    -- historial antiguo: cada objeto lleva el rollID de START_LOOT_ROLL, asi que se casa exacto
    for i = 1, H.GetNumItems() or 0 do
      local rollID, link, numPlayers = H.GetItem(i)
      for _, r in ipairs(rolls) do
        if r.id == rollID and itemId(link) == r.item then
          for pi = 1, tonumber(numPlayers) or 0 do
            local name, _, rollType, roll, isWinner = H.GetPlayerInfo(i, pi)
            fill(r, name, OLD_TYPE[rollType], roll, isWinner)
          end
        end
      end
    end
  end
end
-- Los resultados se guardan al recibirlos. Solo se difiere el trabajo comun.
local function flush()
  queued,previousDrops = nil,nil
  if history and #rolls > 0 and ns.RollsOn() then
    roster = snapshot()
    if pcall(ns.RollsFromHistory) then dirty = true end
  end
  history = nil
  if dirty then dirty = nil; refresh() end
  roster = nil
end

schedule=function()
  if queued or not (dirty or history) then return end
  queued=true
  if C_Timer and C_Timer.After then C_Timer.After(0.1,flush) else flush() end
end
local f = CreateFrame("Frame")
for _, ev in ipairs({ "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_ROLL_CHANGED", "LOOT_HISTORY_ROLL_COMPLETE",
    "LOOT_HISTORY_FULL_UPDATE", "LOOT_HISTORY_UPDATE_ENCOUNTER" }) do
  pcall(f.RegisterEvent, f, ev)
end
f:RegisterEvent("START_LOOT_ROLL")
pcall(f.RegisterEvent, f, "CANCEL_LOOT_ROLL")
f:RegisterEvent("CHAT_MSG_LOOT")
f:SetScript("OnEvent", function(_, ev, a1, a2)
  if ev~="START_LOOT_ROLL" then previousDrops=nil end
  if ev == "GROUP_ROSTER_UPDATE" then
    roster = nil
    if #rolls == 0 then return end
    dirty = true
  end
  local parsed
  if ev == "CHAT_MSG_LOOT" then
    local ok, m = pcall(ns.ParseLootRollMsg, a1)
    parsed = ok and m or false
    if parsed and m.kind == "choice" and m.item and ns.BisDrop and ns.ready then pcall(ns.BisDrop, m.item) end
  end
  if not ns.RollsOn() then return end
  batching = true
  if ev == "START_LOOT_ROLL" then
    if notSecret(a1) then pcall(ns.RollsStart, a1, a2) end
  elseif ev == "CANCEL_LOOT_ROLL" then
    if notSecret(a1) then pcall(ns.RollsCancel, a1) end
  elseif ev == "CHAT_MSG_LOOT" then
    if parsed and #rolls > 0 then roster = snapshot() end
    pcall(ns.RollsOnLoot, a1, parsed)
    if #rolls>0 and (parsed or (type(a1)=="string" and notSecret(a1) and a1:find("item:",1,true))) then
      ns.Comm.LootPriority()
      history=true
    end
  elseif ev ~= "GROUP_ROSTER_UPDATE" and #rolls > 0 then
    history = true
  end
  batching = nil
  schedule()
end)
f:RegisterEvent("GROUP_ROSTER_UPDATE")

function ns.RollsSetPanel() end

-- etiquetas
ns.ROLL_LABEL = { need = "Necesidad", greed = "Codicia", de = "Desencantar", tmog = "Transfiguración", pass = "Pasar" }
ns.ROLL_COLOR = { need = "ff40d040", greed = "ffffd040", de = "ffc080ff", tmog = "ff80c0ff", pass = "ff909090" }
function ns.RollChoiceText(c) return ns.ROLL_LABEL[c] and L(ns.ROLL_LABEL[c]) or "?" end
