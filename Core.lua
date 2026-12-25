-- Guild Helper - utilidades y base de datos
local ADDON, ns = ...
local L = function(...) return ns.L(...) end
local floor = math.floor

function ns.Print(msg)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00[Guild Helper]|r " .. tostring(msg))
  end
end

-- hash determinista (igual en todos los clientes)
-- Se procesan 4 bytes por vuelta: h*33^4 + a*33^3 + b*33^2 + c*33 + d  (mod P) es exactamente lo mismo
-- que 4 pasos seguidos, y cabe sin perder precision en un double (maximo ~2,6e15 < 2^53).
local sbyte = string.byte
function ns.Hash(s)
  local h, n, i = 5381, #s, 1
  while i + 3 <= n do
    local a, b, c, d = sbyte(s, i, i + 3)
    h = (h * 1185921 + a * 35937 + b * 1089 + c * 33 + d) % 2147483647
    i = i + 4
  end
  while i <= n do
    h = (h * 33 + sbyte(s, i)) % 2147483647
    i = i + 1
  end
  return h
end

-- Hash por trozos: HashNew / HashAdd(st, s)... / HashEnd(st) da lo mismo que ns.Hash de la cadena entera.
function ns.HashNew() return { h = 5381, buf = "" } end
function ns.HashAdd(st, s)
  s = st.buf .. s
  local h, n, i = st.h, #s, 1
  while i + 3 <= n do
    local a, b, c, d = sbyte(s, i, i + 3)
    h = (h * 1185921 + a * 35937 + b * 1089 + c * 33 + d) % 2147483647
    i = i + 4
  end
  st.h = h
  st.buf = string.sub(s, i)
end
function ns.HashEnd(st)
  local h, s = st.h, st.buf
  for i = 1, #s do h = (h * 33 + sbyte(s, i)) % 2147483647 end
  return h
end

-- mezclador no lineal (multiplicacion modular exacta en doubles de 53 bits)
local P = 2147483647
local function mulmod(a, b)
  local ahi, alo = floor(a / 65536), a % 65536
  return ((ahi * b) % P * 65536 + alo * b) % P
end
local function mix(x)
  x = mulmod(x % P + 1, 48271)
  x = mulmod(x, x)
  x = (x + 1013904223) % P
  x = mulmod(x, 16807)
  x = mulmod(x + 7, x + 7)
  return x
end
-- Aspecto de la mascota (solo visual, no afecta a la simulacion): especie y brillo salen de la generacion y
-- del inicio de la partida, asi que todos los clientes ven lo mismo. Devuelve itemID, especie, brillante.
function ns.PetLook(S, stage)
  stage = stage or S.stage or 0
  local seed = tostring(S.gen or 0) .. ":" .. tostring(S.start or 0)
  local sp = ns.SPECIES[ns.Hash("especie" .. seed) % #ns.SPECIES + 1]
  local shiny = ns.Hash("brillo" .. seed) % ns.SHINY_ONE_IN == 0
  -- huevo: itemID comun (se tine por especie); resto: ruta del icono del animal
  -- con arte propio (art/pet_<especie>_<fase>.tga) cada fase tiene su dibujo; si no, icono de animal
  if sp.art then return ns.ART_PATH .. sp.art .. "_" .. math.max(0, math.min(4, stage)), sp, shiny, true end
  local id = (stage <= 0) and ns.STAGE_ICON[0] or ("Interface\\Icons\\" .. sp.icon)
  return id, sp, shiny, false
end

-- numero "aleatorio" determinista entre 1 y n; i = numero de la tirada para la misma semilla
function ns.Rand(seed, n, i)
  local x = ns.Hash(seed)
  for _ = 1, (i or 1) do x = mix(x) end
  return x % n + 1
end

-- Hora de Madrid (UTC+1, y UTC+2 en verano: del ultimo domingo de marzo al ultimo
-- domingo de octubre, cambiando a la 01:00 UTC). Calculo puro para que sea igual en todos.
local function daysFromCivil(y, m, d)
  if m <= 2 then y = y - 1 end
  local era = floor(y / 400)
  local yoe = y - era * 400
  local mp = (m + 9) % 12
  local doy = floor((153 * mp + 2) / 5) + d - 1
  local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
  return era * 146097 + doe - 719468
end
local function lastSunday(y, m) -- dia (desde 1970) del ultimo domingo del mes
  local last = daysFromCivil(m == 12 and y + 1 or y, m == 12 and 1 or m + 1, 1) - 1
  local wd = (last + 4) % 7 -- 0 = domingo (el 1/1/1970 fue jueves)
  return last - wd
end
local dstCache = {}
local lastDay, lastYear -- los registros van ordenados por hora: casi siempre es el mismo dia que la vez anterior
function ns.MadridOffset(T)
  local day = floor(T / 86400)
  local y
  if day == lastDay then y = lastYear
  else
    y = 1970 + floor(day / 365.2425)
    if daysFromCivil(y, 1, 1) > day then y = y - 1 elseif daysFromCivil(y + 1, 1, 1) <= day then y = y + 1 end
    lastDay, lastYear = day, y
  end
  local c = dstCache[y]
  if not c then
    c = { lastSunday(y, 3) * 86400 + 3600, lastSunday(y, 10) * 86400 + 3600 }
    dstCache[y] = c
  end
  return (T >= c[1] and T < c[2]) and 7200 or 3600
end

-- true si la version a ("1.25.14") es mas nueva que la b
function ns.VersionNewer(a, b)
  local function parts(v) local t = {}; for n in string.gmatch(tostring(v or ""), "%d+") do t[#t + 1] = tonumber(n) end; return t end
  local x, y = parts(a), parts(b)
  if #x == 0 then return false end
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end

-- multiplicador con coma decimal ("x1,5", "x25", "x2,35")
function ns.Mult(v, dec)
  local s = string.format("%." .. (dec or 1) .. "f", v)
  if not dec or dec == 1 then s = string.gsub(s, "%.0$", "") end
  return "x" .. (string.gsub(s, "%.", ","))
end
-- "1 día" / "3 días"
function ns.Plural(n, one, many) return n .. " " .. ((n == 1) and one or many) end

-- fecha de Madrid: anio, mes, dia, hora (calculo puro, igual en todos los clientes)
local function civilFromDays(z)
  z = z + 719468
  local era = floor(z / 146097)
  local doe = z - era * 146097
  local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
  local y = yoe + era * 400
  local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
  local mp = floor((5 * doy + 2) / 153)
  local d = doy - floor((153 * mp + 2) / 5) + 1
  local m = (mp < 10) and (mp + 3) or (mp - 9)
  if m <= 2 then y = y + 1 end
  return y, m, d
end
function ns.MadridDate(T)
  local lt = T + ns.MadridOffset(T)
  local y, m, d = civilFromDays(floor(lt / 86400))
  return y, m, d, floor((lt % 86400) / 3600)
end
ns.DaysFromCivil = daysFromCivil
-- domingo de Pascua (calendario gregoriano) como dia desde 1970
function ns.EasterDay(y)
  local a, b, c = y % 19, floor(y / 100), y % 100
  local d, e = floor(b / 4), b % 4
  local f = floor((b + 8) / 25)
  local g = floor((b - f + 1) / 3)
  local h = (19 * a + b - d - g + 15) % 30
  local i, k = floor(c / 4), c % 4
  local l = (32 + 2 * e + 2 * i - h - k) % 7
  local mm = floor((a + 11 * h + 22 * l) / 451)
  local month = floor((h + l - 7 * mm + 114) / 31)
  local day = ((h + l - 7 * mm + 114) % 31) + 1
  return daysFromCivil(y, month, day)
end

function ns.R3(x) return floor(x * 1000 + 0.5) / 1000 end

-- numero -> texto estable (enteros sin decimales, resto con 3)
function ns.Num(n)
  if n == floor(n) then return string.format("%d", n) end
  return string.format("%.3f", n)
end

function ns.Split(s, sep, maxParts)
  local t, start = {}, 1
  while true do
    if maxParts and #t == maxParts - 1 then t[#t + 1] = string.sub(s, start); break end
    local i = string.find(s, sep, start, true)
    if not i then t[#t + 1] = string.sub(s, start); break end
    t[#t + 1] = string.sub(s, start, i - 1)
    start = i + 1
  end
  return t
end

-- escapado para campos de texto en los mensajes (conserva UTF-8)
function ns.Esc(s)
  return (string.gsub(s, "[%%;|,=\r\n]", function(c) return string.format("%%%02X", string.byte(c)) end))
end
function ns.Unesc(s)
  return (string.gsub(s, "%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
-- escapado total (solo ASCII) para la serializacion de snapshots
local function escAll(s)
  return (string.gsub(s, "[^%w_%.%- ]", function(c) return string.format("%%%02X", string.byte(c)) end))
end

function ns.Utf8Len(s)
  local _, n = string.gsub(s, "[^\128-\191]", "")
  return n
end

function ns.Utf8Trunc(s, maxBytes)
  if #s <= maxBytes then return s end
  local cut = maxBytes
  while cut > 0 do
    local b = string.byte(s, cut + 1)
    if not b or b < 128 or b >= 192 then break end
    cut = cut - 1
  end
  return string.sub(s, 1, cut)
end

local function trim(s)
  s = string.gsub(s, "^%s+", "")
  s = string.gsub(s, "%s+$", "")
  return s
end
ns.Trim = trim

-- valida y normaliza un nombre de mascota. Devuelve nombreBonito, clave  o  nil, error
function ns.NormalizeName(raw)
  if type(raw) ~= "string" then return nil, L("nombre vacío") end
  local s = trim(raw)
  local i, n, len = 1, #s, 0
  local keyParts, dispParts = {}, {}
  while i <= n do
    local b = string.byte(s, i)
    if (b >= 65 and b <= 90) or (b >= 97 and b <= 122) then
      local ch = string.sub(s, i, i)
      keyParts[#keyParts + 1] = string.lower(ch)
      dispParts[#dispParts + 1] = (len == 0) and string.upper(ch) or string.lower(ch)
      i = i + 1
    elseif b == 195 then
      local b2 = string.byte(s, i + 1)
      if not b2 or b2 < 128 or b2 > 191 or b2 == 151 or b2 == 183 then
        return nil, L("solo se permiten letras")
      end
      local low = (b2 >= 128 and b2 <= 158) and b2 + 32 or b2
      local up = (b2 >= 160 and b2 <= 190) and b2 - 32 or b2
      keyParts[#keyParts + 1] = string.char(195, low)
      dispParts[#dispParts + 1] = string.char(195, (len == 0) and up or low)
      i = i + 2
    else
      return nil, L("solo se permiten letras (sin espacios, números ni símbolos)")
    end
    len = len + 1
  end
  if len < 2 or len > 16 then return nil, L("el nombre debe tener entre 2 y 16 letras") end
  return table.concat(dispParts), table.concat(keyParts)
end

function ns.SanitizeText(raw, maxBytes)
  local s = tostring(raw or "")
  s = string.gsub(s, "[%c|]", "")
  s = trim(s)
  return ns.Utf8Trunc(s, maxBytes or 80)
end

function ns.DeepCopy(v)
  if type(v) ~= "table" then return v end
  local tk = ns.activeTick -- dentro de un trabajo repartido (ns.RunSliced) cede el turno si se pasa de tiempo
  if tk then tk() end
  local t = {}
  local n=0
  for k,x in pairs(v) do
    t[k]=ns.DeepCopy(x)
    if tk then
      n=n+1
      if n%256==0 then tk(true) end
    end
  end
  return t
end

-- Una caché de interfaz no debe retener copias antiguas de toda la guild.
local stamps=setmetatable({},{__mode="k"})
function ns.CacheStamp(source)
  if not source then return nil end
  if not stamps[source] then stamps[source]={} end
  return stamps[source]
end

---------------------------------------------------------------------------
-- Trabajo repartido en fotogramas. WoW corta con "script ran too long" cualquier trozo de codigo que tarde
-- demasiado de golpe. ns.RunSliced(fn, onDone) ejecuta fn(tick) en una corrutina: las funciones que lo saben
-- (DeepCopy, Serialize, Deserialize, SortedRecords...) llaman a ns.activeTick y la corrutina cede el turno
-- cuando se pasa del presupuesto. Sigue en el fotograma siguiente. Si todo cabe en un solo trozo, termina
-- antes de devolver el control (h.done). onDone(ok, ...) recibe lo que devuelva fn (o el error).
-- tick(true) fuerza la comprobacion del reloj (para llamar una vez por lote). ns.SliceBudget (pruebas) lo cambia.
---------------------------------------------------------------------------
local unpack = unpack or table.unpack
-- Las acciones del usuario y el reparto no pasan por este planificador.
function ns.LightRaid()
  if ns.db and ns.db.ui and ns.db.ui.fullRaid then return false end
  if (IsInRaid and IsInRaid()) or (IsInGroup and IsInGroup()) then return true end
  if GetNumGroupMembers and (GetNumGroupMembers() or 0)>1 then return true end
  if IsInInstance then
    local inside,kind=IsInInstance()
    return inside and (kind=="party" or kind=="raid") or false
  end
  return false
end
function ns.LightCombat()
  return InCombatLockdown and InCombatLockdown() and ns.LightRaid()
end
-- GetTime permanece fijo durante el fotograma. Compartir el presupuesto entre
-- trabajos evita que cada corrutina se gaste otros 2 ms al reanudarse.
local frameAt, spent = nil, 0
local FRAME_MS = 2
local sliceClock = debugprofilestop or function() return (GetTimePreciseSec or os.clock)() * 1000 end
function ns.SyncRemaining()
  local frame = GetTime()
  if frame ~= frameAt then frameAt, spent = frame, 0 end
  return FRAME_MS - spent
end
-- Incluir el tiempo de recepción sin cobrar dos veces las tareas que haya iniciado.
function ns.SyncStart()
  return sliceClock(), FRAME_MS - ns.SyncRemaining()
end
function ns.SyncEnd(started, previous)
  local elapsed = math.max(0, sliceClock() - started)
  spent = math.max(spent, previous + elapsed)
  return elapsed
end
function ns.RunSliced(fn, onDone, budget, onYield, background, label)
  local h = { done = false }
  local n, t0, limit = 0, 0, 25
  local co
  local function tick(force, reserve)
    n = n + 1
    if force or n >= 64 then
      n = 0
      if sliceClock() - t0 + (reserve or 0) >= limit then coroutine.yield() end
    end
  end
  local function step()
    if h.cancelled or h.done then return end
    if background and ns.Comm.Paused() then C_Timer.After(0.25, step); return end
    local shared = not ns.SliceSync and (background or ns.LightRaid())
    local remaining = shared and ns.SyncRemaining()
    if shared and (remaining <= 0 or ns.activeTick) then C_Timer.After(0.02,step); return end
    limit=ns.SliceBudget or budget or 25
    if shared then limit=math.min(limit,remaining) end
    t0 = sliceClock()
    local prev = ns.activeTick
    ns.activeTick = tick
    local r = { coroutine.resume(co, tick) }
    ns.activeTick = prev
    local elapsed=math.max(0,sliceClock()-t0)
    if shared then spent=spent+elapsed end
    if ns.RaidPerf and ns.PerfSpan then ns.PerfSpan(label or "RunSliced",elapsed) end
    if not r[1] then
      h.done, h.err = true, r[2]
      if ns.Debug then ns.Debug("Trabajo repartido con error: " .. tostring(r[2])) end
      if onDone then onDone(false, r[2]) end
    elseif coroutine.status(co) == "dead" then
      h.done = true
      if onDone then onDone(true, unpack(r, 2)) end
    else
      if onYield then onYield(h) end
      if ns.SliceSync then return step() end -- (pruebas) se reanuda al instante: todo sigue siendo sincrono
      C_Timer.After(0.02, step)
    end
  end
  co = coroutine.create(fn)
  h.step = step
  step()
  return h
end

-- ordena list con less; dentro de un trabajo repartido usa una ordenacion por mezcla que puede ceder el turno
-- (table.sort no puede). Con un orden total (sin empates) el resultado es el mismo.
function ns.SortList(list, less)
  local tk = ns.activeTick
  if not tk then table.sort(list, less); return list end
  local n = #list
  if n < 2 then return list end
  local src, dst, width = list, {}, 1
  while width < n do
    local i = 1
    while i <= n do
      local mid = i + width; if mid > n + 1 then mid = n + 1 end
      local hi = i + 2 * width; if hi > n + 1 then hi = n + 1 end
      local a, b, k = i, mid, i
      while a < mid and b < hi do
        if less(src[b], src[a]) then dst[k] = src[b]; b = b + 1 else dst[k] = src[a]; a = a + 1 end
        k = k + 1
        tk()
      end
      while a < mid do dst[k] = src[a]; a = a + 1; k = k + 1 end
      while b < hi do dst[k] = src[b]; b = b + 1; k = k + 1 end
      i = i + 2 * width
    end
    src, dst = dst, src
    width = width * 2
  end
  if src ~= list then for i = 1, n do list[i] = src[i] end end
  return list
end

---------------------------------------------------------------------------
-- Serializador determinista (claves ordenadas). Sin loadstring: seguro.
---------------------------------------------------------------------------
local function keyLess(a, b)
  local ta, tb = type(a), type(b)
  if ta ~= tb then return ta < tb end
  return a < b
end

local function ser(v, emit)
  local tv = type(v)
  if tv == "number" then
    emit("n" .. ns.Num(v) .. ";")
  elseif tv == "string" then
    emit("s" .. escAll(v) .. ";")
  elseif tv == "boolean" then
    emit(v and "T" or "F")
  elseif tv == "table" then
    emit("{")
    local keys = {}
    for k in pairs(v) do
      local tk = type(k)
      if tk == "string" or tk == "number" then keys[#keys + 1] = k end
    end
    table.sort(keys, keyLess)
    for _, k in ipairs(keys) do
      local x = v[k]
      local tx = type(x)
      if tx == "number" or tx == "string" or tx == "boolean" or tx == "table" then
        ser(k, emit); ser(x, emit)
      end
    end
    emit("}")
  end
end

local function deser(s, i, depth)
  if depth > 40 then error("demasiado profundo") end
  local tk = ns.activeTick
  if tk then tk() end
  local c = string.sub(s, i, i)
  if c == "n" then
    local j = string.find(s, ";", i, true)
    local v = tonumber(string.sub(s, i + 1, j - 1))
    if v == nil then error("numero") end
    return v, j + 1
  elseif c == "s" then
    local j = string.find(s, ";", i, true)
    return ns.Unesc(string.sub(s, i + 1, j - 1)), j + 1
  elseif c == "T" then return true, i + 1
  elseif c == "F" then return false, i + 1
  elseif c == "{" then
    local t = {}
    i = i + 1
    while string.sub(s, i, i) ~= "}" do
      local k, v
      k, i = deser(s, i, depth + 1)
      v, i = deser(s, i, depth + 1)
      if type(k) ~= "string" and type(k) ~= "number" then error("clave") end
      t[k] = v
    end
    return t, i + 1
  end
  error("token")
end

function ns.Serialize(v)
  local out, n = {}, 0
  local tk = ns.activeTick
  if tk then
    ser(v, function(s) n = n + 1; out[n] = s; tk() end)
  else
    ser(v, function(s) n = n + 1; out[n] = s end)
  end
  return table.concat(out)
end
-- hash de una cadena larga (igual que ns.Hash) repartido en trozos si se llama dentro de un trabajo repartido
function ns.HashSliced(s)
  local tk = ns.activeTick
  if not tk or #s < 20000 then return ns.Hash(s) end
  local st, i, n = ns.HashNew(), 1, #s
  while i <= n do
    ns.HashAdd(st, string.sub(s, i, i + 15999))
    i = i + 16000
    tk(true)
  end
  return ns.HashEnd(st)
end
-- igual pero entrega cada trozo a emit(s) (para repartirlo en el tiempo con una corrutina)
function ns.SerializeTo(v, emit) ser(v, emit) end

function ns.Deserialize(s)
  -- dentro de un trabajo repartido no se puede usar pcall (en Lua 5.1 no se puede ceder el turno a traves de el):
  -- un error corta el trabajo y lo recibe onDone
  if ns.activeTick then return (deser(s, 1, 0)) end
  local ok, v = pcall(deser, s, 1, 0)
  if ok then return v end
  return nil
end

---------------------------------------------------------------------------
-- Identidad del jugador y de la guild
---------------------------------------------------------------------------
-- Cada jugador se identifica por su GUID (unico e invariable). Los nombres de
-- Forever llevan espacios y el reino puede venir escrito de varias formas, asi
-- que el nombre solo se usa para mostrarlo.
function ns.Me()
  if ns._me then return ns._me end
  local guid = UnitGUID and UnitGUID("player")
  if type(guid) ~= "string" or guid == "" then return nil end
  ns._me = guid
  return guid
end

-- nombre del personaje sin reino ("Nombre Apellido")
function ns.MyName()
  -- nombre completo ("Nombre Apellido"): con solo el de pila, dos "Juan" de la guild salian iguales en todo el addon
  local name = (ns.UnitFullName and ns.UnitFullName("player")) or UnitName("player")
  if type(name) ~= "string" or name == "" then return nil end
  return name
end

-- Nombre guardado de un personaje, sin reino y con espacio: "Nombre Apellido". El juego lo da de varias formas:
-- "Nombre Apellido-Reino", "Nombre-Apellido-Reino" o "Nombre-Apellido" (sin reino). Antes se quitaba siempre lo que
-- iba tras el ultimo guion, y "Nombre-Apellido" se quedaba en "Nombre".
local function myRealm()
  local r = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName())
  return type(r) == "string" and string.lower((string.gsub(r, "[%s%-]", ""))) or nil
end
function ns.StripRealm(name)
  if type(name) ~= "string" then return nil end
  local _, hy = string.gsub(name, "%-", "")
  if hy == 0 then return name end
  local a, b = string.match(name, "^(.-)%-([^%-]+)$")
  if not a then return name end
  if hy >= 2 or string.find(a, " ", 1, true) or string.lower(b) == myRealm() then
    name = a -- lo de despues del ultimo guion es el reino
  end
  return (string.gsub(name, "%-", " ")) -- "Nombre-Apellido" -> "Nombre Apellido"
end

-- nombre para susurrar o invitar: en Forever el juego lo quiere con guion y sin espacio ("Nombre-Apellido")
function ns.TellName(name)
  local n = ns.StripRealm(name)
  if not n then return nil end
  return (string.gsub(n, " ", "-"))
end

-- Nombre completo de una unidad del grupo. En Forever UnitName puede dar solo el nombre de pila y el apellido aparte
-- (como si fuera el reino): con eso dos "Juan" del grupo se juntaban en uno. Si lo segundo no es tu reino, se une.
function ns.UnitFullName(u)
  if not UnitName then return nil end
  local ok, nm, realm = pcall(UnitName, u)
  if not ok or type(nm) ~= "string" or nm == "" or (issecretvalue and issecretvalue(nm)) then return nil end
  if type(realm) == "string" and realm ~= "" and not (issecretvalue and issecretvalue(realm)) then
    local r = string.lower((string.gsub(realm, "[%s%-]", "")))
    if r ~= myRealm() and not string.find(nm, " ", 1, true) then nm = nm .. " " .. realm end
  end
  return (string.gsub(nm, "%s+", " "))
end

-- clave para comparar nombres escritos de formas distintas (con espacio, con guion, con o sin reino)
function ns.NameKey(name)
  local n = ns.StripRealm(name)
  return n and string.lower((string.gsub(n, "[%s']", ""))) or ""
end

ns.names = {} -- GUID -> nombre (de la lista de la guild y de los resumenes)

-- nombre visible de un personaje (GUID) o de un jugador (cuenta, con su apodo)
function ns.Short(a)
  if not a then return "?" end
  local S = ns.S
  if S and ns.Sim and ns.Sim.Who then
    local n = ns.Sim.Who(S, a)
    if n ~= "Alguien" then return n end
  end
  local n = ns.names[a]
  if n then return n end
  if string.find(a, "^Player%-") or string.find(a, "^A%-") then return "?" end
  return ns.StripRealm(a) or a
end

-- Solo presentación. La lista local de WoW incluye a los desconectados.
-- Nunca se modifica el estado compartido ni se busca por nombre o por cuenta.
function ns.DisplayClass(S, guid, unitClass)
  if ns.CLASSES[unitClass] then return unitClass end
  local info = ns.rosterInfo and ns.rosterInfo[guid]
  if info and ns.CLASSES[info.class] then return info.class end
  local saved = S and S.roster and S.roster[guid]
  if saved and ns.CLASSES[saved.class] then return saved.class end
end

function ns.ClassText(cls, text)
  local def = ns.CLASSES[cls]
  return "|c" .. (def and def.color or "ffaaaaaa") .. text .. "|r"
end

function ns.CharacterText(S, guid, text, unitClass)
  return ns.ClassText(ns.DisplayClass(S, guid, unitClass), text)
end

function ns.SamePlayer(a, b)
  return a ~= nil and a == b
end

function ns.GuildKey()
  if not IsInGuild() then return nil end
  local name, _, _, realm = GetGuildInfo("player")
  if not name or name == "" then return nil end
  return name .. "@" .. (realm or "") .. "|v2"
end

ns.roster, ns.rosterByName = {}, {}
function ns.UpdateRoster()
  if not IsInGuild() then ns.roster, ns.rosterByName, ns.rosterOnline, ns.rosterInfo = {}, {}, {}, {}; return end
  local byGuid, byName, online, info2 = {}, {}, {}, {}
  local n = GetNumGuildMembers() or 0
  for i = 1, n do
    local full, _, rankIndex, level, _, _, _, _, connected, _, class, _, _, _, _, _, guid = GetGuildRosterInfo(i)
    local name = ns.StripRealm(full)
    if name and rankIndex then
      byName[string.lower(name)] = rankIndex
      if type(guid) == "string" and guid ~= "" then
        byGuid[guid] = rankIndex
        if connected == true then online[guid] = true end
        info2[guid] = { name = name, full = full, rank = rankIndex, level = level, class = class, online = connected == true }
        ns.names[guid] = ns.names[guid] or name
      end
    end
  end
  ns.roster, ns.rosterByName, ns.rosterOnline, ns.rosterInfo = byGuid, byName, online, info2
end

-- mi rango en la guild (0 = jefe de guild, 1 = oficial), sacado del juego, no de la lista
function ns.MyRank()
  if not IsInGuild() then return nil end
  local ok, _, _, idx = pcall(GetGuildInfo, "player")
  if ok and type(idx) == "number" then return idx end
  return ns.roster[ns.Me()]
end
function ns.AmOfficer()
  local r = ns.MyRank()
  return r ~= nil and r <= 1
end
-- texto que se pone al final de las acciones de oficial
function ns.RankTag() return ";r" .. (ns.MyRank() or 9) end

-- rango 0 = jefe de guild, 1 = oficial
function ns.IsOfficer(a)
  local r = ns.roster[a]
  if r == nil then
    local n = ns.Short(a)
    if n and n ~= "?" then r = ns.rosterByName[string.lower(n)] end
  end
  return r ~= nil and r <= 1
end

---------------------------------------------------------------------------
-- Base de datos
---------------------------------------------------------------------------
-- ajustes de avisos (por defecto, todo activado como siempre)
function ns.Notif()
  local db = ns.db or {}
  db.notif = db.notif or {}
  local n = db.notif
  n.screen = n.screen or {}
  n.chat = n.chat or {}
  if n.screenAll == nil then n.screenAll = true end
  if n.sound == nil then n.sound = true end
  if n.bubble == nil then n.bubble = true end
  if n.gsnd == nil then n.gsnd = 2 end -- sonido de juegos: 2 normal, 1 bajo, 0 mudo
  return n
end
-- ¿se avisa de este tipo por este medio? medio = "screen" (grande en pantalla) o "chat"
function ns.NotifAllowed(cat)
  return not ns.GuildOnly() or cat == "bis" or cat == "tareas"
end
function ns.NotifOn(cat, how)
  if not ns.NotifAllowed(cat) then return false end
  local n = ns.Notif()
  if how == "screen" and not n.screenAll then return false end
  return n[how][cat or "otros"] ~= false
end

-- Version de los datos guardados (MascotaGuildDB / MascotaGuildCharDB). Si cambia la forma de guardar algo, se sube
-- DB_SCHEMA y se anade aqui su conversion: se aplican en orden, una vez, al entrar con datos de una version anterior.
-- Asi las conversiones estan en un solo sitio y no repartidas por el codigo. (Los datos de la guild que se comparten
-- no van aqui: esos los decide el protocolo, ns.PROTO.)
ns.DB_SCHEMA = 1
ns.DB_MIGRATIONS = {
  -- 1 (1.60.0): punto de partida. Deja en su sitio las tablas que el codigo da por hechas y recuenta g.unkN.
  [1] = function(db, cdb)
    db.guilds = type(db.guilds) == "table" and db.guilds or {}
    db.ui = type(db.ui) == "table" and db.ui or {}
    for _, g in pairs(db.guilds) do
      if type(g) == "table" then
        g.recs = type(g.recs) == "table" and g.recs or {}
        g.maxSeq = type(g.maxSeq) == "table" and g.maxSeq or {}
        g.contig = type(g.contig) == "table" and g.contig or {}
        if type(g.unk) == "table" then
          local n = 0
          for _ in pairs(g.unk) do n = n + 1 end
          g.unkN = n
        else
          g.unk, g.unkN = nil, nil
        end
      end
    end
    cdb.zones = type(cdb.zones) == "table" and cdb.zones or {}
  end,
}

function ns.MigrateDB(db, cdb)
  local from = tonumber(db.schema) or 0
  for v = from + 1, ns.DB_SCHEMA do
    local f = ns.DB_MIGRATIONS[v]
    if f then f(db, cdb) end
    db.schema = v
  end
end

function ns.GuildOnly() return ns.onlyGuild == true end
function ns.ToolsSync()
  return ns.onlyGuild or (ns.db and ns.db.ui.pauseSocialRaid and IsInRaid and IsInRaid()) or false
end

function ns.InitDB()
  ns.firstInstall = MascotaGuildDB == nil
  -- Las migraciones no se repiten al cargar una base del esquema actual.
  -- Conservar los valores danados por separado antes de reparar su estructura.
  local function root(v)
    if type(v) == "table" then return v end
    return { damagedRoot = v }
  end
  MascotaGuildDB, MascotaGuildCharDB = root(MascotaGuildDB), root(MascotaGuildCharDB)
  local db = MascotaGuildDB
  local function repair(parent, key)
    local value = parent[key]
    if type(value) == "table" then return value end
    if value ~= nil then
      if type(db.damagedFields) ~= "table" then db.damagedFields = {} end
      table.insert(db.damagedFields, { key = key, value = value })
    end
    parent[key] = {}
    return parent[key]
  end
  local guilds = repair(db, "guilds")
  local ui = repair(db, "ui")
  repair(MascotaGuildCharDB, "zones")
  for key in pairs(guilds) do
    local g = repair(guilds, key)
    repair(g, "recs")
    repair(g, "maxSeq")
    repair(g, "contig")
  end
  for _, key in ipairs({ "winScale", "petScale" }) do
    local v = ui[key]
    if v ~= nil and not (type(v) == "number" and v >= 0.6 and v <= 1.6) then ui[key] = nil end
  end
  local sz = ui.winSize
  if type(sz) ~= "table" or type(sz[1]) ~= "number" or type(sz[2]) ~= "number"
      or not (sz[1] > 0 and sz[2] > 0) then ui.winSize = nil end
  ns.MigrateDB(db, MascotaGuildCharDB)
  ns.db, ns.cdb = db, MascotaGuildCharDB
  ns.onlyGuild = ui.onlyGuild == true
  if ns.firstInstall then ui.chooseMode=true end
  -- idioma: el elegido en Ajustes o, si no, el del cliente (español si el juego esta en español)
  ns.SetLangFromDB()
  ns.ApplyDataLocale()
  if ns.UI and ns.UI.Localize then ns.UI.Localize() end
end

-- datos de la guild actual
function ns.G()
  if not ns.db then return nil end
  local key = ns.GuildKey()
  if not key then return nil end
  local g = ns.db.guilds[key]
  if not g then
    g = { recs = {}, maxSeq = {}, contig = {}, snap = nil, lastSeen = 0 }
    ns.db.guilds[key] = g
  end
  if key ~= ns._lastGuildKey then
    ns._lastGuildKey = key
    ns.parseCache = {}
  end
  ns.GuildSync.Attach(g)
  return g, key
end

function ns.RecTime(payload)
  return tonumber(string.match(payload, "^%a+;(%d+)"))
end

function ns.UpdateContig(g, a)
  local base = (g.snap and g.snap.seqAt and g.snap.seqAt[a]) or 0
  local c = g.contig[a] or 0
  if c < base then c = base end
  while g.recs[a .. "#" .. (c + 1)] or (g.skip and g.skip[a .. "#" .. (c + 1)]) do c = c + 1 end
  g.contig[a] = c
end

function ns.FmtTime(sec)
  if sec < 0 then sec = 0 end
  local h = floor(sec / 3600)
  local m = floor((sec % 3600) / 60)
  if h >= 48 then return floor(h / 24) .. " d" end
  if h > 0 then return h .. " h " .. m .. " min" end
  if m > 0 then return m .. " min " .. floor(sec % 60) .. " s" end
  return floor(sec) .. " s"
end

---------------------------------------------------------------------------
-- Aviso grande en pantalla, en un marco propio. Antes se usaba el de avisos de banda del juego (RaidWarningFrame),
-- pero escribir en el desde un addon lo "contamina": en banda, cuando luego llega un aviso de verdad con valores
-- secretos, el juego da error en RaidWarning.lua ("execution tainted by MascotaGuild"). No volver a usar
-- RaidNotice_AddMessage.
---------------------------------------------------------------------------
local bigF, bigLines
-- linea de tooltip "Etiqueta: a, b, c..." que no pasa de unas ~48 letras visibles: si no caben todos, corta con
-- "..." y el numero de los que faltan (p. ej. "Reservado por: Ana Luz, Beto Gil... (+5)"). Asi no se ensancha el tooltip.
ns.TIP_MAX = 60
function ns.TipList(label, list, maxLen)
  maxLen = maxLen or ns.TIP_MAX
  local function vis(s) return #(string.gsub(string.gsub(s, "|c%x%x%x%x%x%x%x%x", ""), "|r", "")) end
  local used = vis(label) + 1
  local shown = {}
  for i, n in ipairs(list or {}) do
    local add = vis(n) + ((i > 1) and 2 or 0)
    if i > 1 and used + add > maxLen then break end
    shown[#shown + 1] = n
    used = used + add
  end
  local txt = label .. " " .. table.concat(shown, ", ")
  local rest = #(list or {}) - #shown
  if rest > 0 then txt = txt .. "... (+" .. rest .. ")" end
  return txt
end

function ns.BigAlert(text, color)
  if type(text) ~= "string" or text == "" then return end
  if ns.BigAlertHook then pcall(ns.BigAlertHook, text) end -- (las pruebas lo usan para ver los avisos)
  if not CreateFrame or not UIParent then return end
  if not bigF then
    bigF = CreateFrame("Frame", "MascotaGuildBigAlert", UIParent)
    bigF:SetSize(800, 120)
    bigF:SetPoint("TOP", UIParent, "TOP", 0, -215)
    if bigF.SetFrameStrata then bigF:SetFrameStrata("HIGH") end
    if bigF.EnableMouse then bigF:EnableMouse(false) end
    bigLines = {}
    for i = 1, 3 do
      local fs = bigF:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
      -- cada linea va debajo de la anterior (no a una altura fija): si un aviso ocupa dos lineas, no se pisan
      if i == 1 then fs:SetPoint("TOP", bigF, "TOP", 0, 0)
      else fs:SetPoint("TOP", bigLines[i - 1].fs, "BOTTOM", 0, -6) end
      fs:SetWidth(800)
      if fs.SetWordWrap then fs:SetWordWrap(true) end
      fs:Hide()
      bigLines[i] = { fs = fs, t = 0 }
    end
    bigF:SetScript("OnUpdate", function()
      local now, any = GetTime(), false
      for _, l in ipairs(bigLines) do
        if l.fs:IsShown() then
          local age = now - l.t
          if age > 8 then l.fs:Hide()
          else
            any = true
            if l.fs.SetAlpha then l.fs:SetAlpha(age > 6 and (8 - age) / 2 or 1) end
          end
        end
      end
      if not any then bigF:Hide() end
    end)
  end
  -- la mas nueva arriba; las demas bajan una linea
  for i = #bigLines, 2, -1 do
    local prev, cur = bigLines[i - 1], bigLines[i]
    cur.t = prev.t
    cur.fs:SetText(prev.fs:GetText() or "")
    if prev.fs:IsShown() then cur.fs:Show() else cur.fs:Hide() end
    local r, g, b = prev.fs:GetTextColor()
    if r then cur.fs:SetTextColor(r, g, b) end
  end
  local c = color or { r = 1, g = 0.82, b = 0 }
  local first = bigLines[1]
  first.fs:SetText(text)
  first.fs:SetTextColor(c.r or 1, c.g or 0.82, c.b or 0)
  if first.fs.SetAlpha then first.fs:SetAlpha(1) end
  first.t = GetTime()
  first.fs:Show()
  bigF:Show()
end
