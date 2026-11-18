-- Guild Helper - idiomas (español e inglés)
-- La simulacion trabaja siempre en español (asi todos calculan lo mismo). Lo que se ve se traduce:
--  * ns.L("texto") para los textos de la interfaz (la clave es el texto en español)
--  * los datos (nombres, frases, logros...) se traducen en su sitio al cargar, pero la simulacion
--    usa una copia en español (ns.SIM_DATA) hecha antes
--  * los textos que escribe la simulacion (actividad, album, diario...) se traducen al mostrarlos
--    con ns.TS(texto), con reglas de patrones
local _, ns = ...

ns.EN = ns.EN or {}          -- interfaz: texto en español -> inglés
ns.EN_DATA = ns.EN_DATA or {} -- datos
ns.EN_RULES = ns.EN_RULES or {} -- textos de la simulacion: { patron, funcion o formato }
local EN, EN_DATA = ns.EN, ns.EN_DATA

local function detect()
  local l = (GetLocale and GetLocale()) or "esES"
  return (string.sub(l, 1, 2) == "es") and "es" or "en"
end
ns.lang = detect()
function ns.DetectLang() return detect() end
-- el idioma elegido en Ajustes manda; si no hay, el del cliente
function ns.SetLangFromDB()
  local d = ns.db and ns.db.lang
  ns.lang = (d == "es" or d == "en") and d or detect()
end

function ns.L(s, ...)
  if ns.lang == "en" and s then
    local t = EN[s] or EN_DATA[s]
    if t then s = t end
  end
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

-- puesto: 3º / 3rd
function ns.Ord(n)
  n = tonumber(n)
  if not n then return "?" end
  if ns.lang ~= "en" then return n .. "º" end
  local d, dd = n % 10, n % 100
  local suf = (dd >= 11 and dd <= 13) and "th" or (d == 1 and "st") or (d == 2 and "nd") or (d == 3 and "rd") or "th"
  return n .. suf
end

-- copia en español de los datos que usa la simulacion
local SIM_TABLES = { "STAGES", "BRANCHES", "CAUSES", "PERSONAS", "BOSSES", "BOSS_ACTIONS", "CAPRICHOS", "RESCUES",
  "COSMETICS", "PHRASES", "DEATH_COMMENTS", "LEVEL_COMMENTS", "ADVENTURES", "LOOT", "DICE", "SLOT_SYMBOLS",
  "ACH_CATS", "ACHIEVEMENTS", "EVENTS", "INOCENTADAS", "ROLES", "CLASSES" }
local function deep(t)
  if type(t) ~= "table" then return t end
  local r = {}
  for k, v in pairs(t) do r[k] = deep(v) end
  return r
end
ns.SIM_DATA = {}
for _, n in ipairs(SIM_TABLES) do ns.SIM_DATA[n] = deep(ns[n]) end
ns.SIM_DATA.ACH = {}
for _, a in ipairs(ns.SIM_DATA.ACHIEVEMENTS) do ns.SIM_DATA.ACH[a.key] = a end

-- traduce los datos en su sitio (solo para lo que se ve)
local TR_FIELDS = { name = true, desc = true, how = true, txt = true, why = true, up = true, effect = true, hit = true,
  big = true, plural = true, diff = true, vejez = true, valiente = true, jefe = true, hambre = true, aventura = true }
local NO_ARRAYS = { roles = true, kinds = true }
local function walk(t, arraysOk)
  for k, v in pairs(t) do
    if type(v) == "string" then
      if (TR_FIELDS[k] or (type(k) == "number" and arraysOk)) and EN_DATA[v] then t[k] = EN_DATA[v] end
    elseif type(v) == "table" then
      walk(v, not NO_ARRAYS[k])
    end
  end
end
local applied = false
function ns.ApplyDataLocale()
  if ns.lang ~= "en" or applied then return end
  applied = true
  local list = { "STAGES", "BRANCHES", "CAUSES", "PERSONAS", "BOSSES", "BOSS_ACTIONS", "CAPRICHOS", "RESCUES",
    "COSMETICS", "PHRASES", "DEATH_COMMENTS", "LEVEL_COMMENTS", "ADVENTURES", "LOOT", "DICE", "SLOT_SYMBOLS",
    "ACH_CATS", "ACHIEVEMENTS", "NOTIF_CATS", "EVENTS", "INOCENTADAS", "ROLES", "CLASSES", "SLOT_NAMES" }
  for _, n in ipairs(list) do if type(ns[n]) == "table" then walk(ns[n], n ~= "ALERT_TYPES") end end
end

-- textos de la simulacion: se traducen al mostrarlos
local cache, cacheN = {}, 0
local dataPairs
local function trName(x) return EN[x] or EN_DATA[x] or x end
ns.TrName = trName
function ns.TS(s)
  if ns.lang ~= "en" or type(s) ~= "string" or s == "" then return s end
  local hit = cache[s]
  if hit then return hit end
  local out = EN[s] or EN_DATA[s]
  if not out then
    out = s
    -- 1) frases de los datos que aparecen dentro (diario de la personalidad, de los eventos...)
    if not dataPairs then
      dataPairs = {}
      for es, en in pairs(EN_DATA) do
        if #es >= 12 and string.find(es, " ", 1, true) then dataPairs[#dataPairs + 1] = { es, en } end
      end
      table.sort(dataPairs, function(a, b) if #a[1] ~= #b[1] then return #a[1] > #b[1] end return a[1] < b[1] end)
    end
    for _, pr in ipairs(dataPairs) do
      local i, j = string.find(out, pr[1], 1, true)
      while i do
        out = string.sub(out, 1, i - 1) .. pr[2] .. string.sub(out, j + 1)
        i, j = string.find(out, pr[1], i + #pr[2], true)
      end
    end
    -- 2) plantillas de la simulacion
    for _, rule in ipairs(ns.EN_RULES) do
      out = string.gsub(out, rule[1], rule[2])
    end
  end
  cacheN = cacheN + 1
  if cacheN > 2000 then cache, cacheN = {}, 0 end
  cache[s] = out
  return out
end
