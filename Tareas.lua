-- Guild Helper - recordatorio de tareas diarias y semanales (Guild > Tareas).
-- Todo es local a tu personaje (MascotaGuildCharDB.todo): no se comparte ni entra en la simulacion de la mascota.
-- Fuentes (WoW Forever): Wowhead y ConquestCapped (Craftsman's Writs: cada orden es una quest diaria; In Demand de
-- Pix Xizzix y Field of Honor: semanales) y Wowhead/Icy Veins (Dedicated Study: perk de Legacy de cuenta, 23 h).
local ADDON, ns = ...
local L = ns.L

ns.DS_SPELL = 1225469 -- Estudio dedicado (Legacy, perk de cuenta: lo puede tener cualquier clase)

local function call(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
  return nil
end

local function now() return tonumber(GetServerTime and GetServerTime()) or 0 end

function ns.TodoData()
  local cdb = ns.cdb or {}
  cdb.todo = cdb.todo or {}
  local t = cdb.todo
  t.tracked = t.tracked or {}
  t.done = t.done or {}   -- clave -> hora (servidor) en la que caduca la marca
  t.pcd = t.pcd or {}     -- cooldowns de profesion leidos: clave -> { prof, name, exp }
  return t
end

-- hora del proximo reset diario (la da el propio cliente: no se escribe a mano porque Blizzard no la ha publicado)
function ns.TodoDailyExpire()
  local s = tonumber(call(GetQuestResetTime))
  if s and s > 0 then return now() + s end
  return now() + 86400
end

-- proximo reset semanal; si el cliente no tiene la funcion se aproxima (ver ns.TodoWeeklyApprox)
function ns.TodoWeeklyExpire()
  local s = tonumber(call(C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset))
  if s and s > 0 then return now() + s, false end
  return ns.TodoDailyExpire() + 6 * 86400, true
end

ns.TODO_ITEMS = {
  -- key, texto, periodo, si se puede marcar a mano
  { key = "writ", label = "Libranza del artesano entregada (cualquiera)", period = "d" },
  { key = "indemand", label = "Encargo semanal de Pix Xizzix (Bahía del Botín)", period = "w", minLevel = 60 },
  { key = "foh", label = "Misión JcJ semanal: Campo de honor (Wizzik Dustfizz, Gadgetzan)", period = "w", minLevel = 60 },
}

-- ¿esta tarea esta disponible para este personaje? (las semanales son solo de nivel 60 segun las guias de Forever)
function ns.TodoAvailable(it)
  if not it.minLevel then return true end
  local lv = tonumber(call(UnitLevel, "player")) or 0
  return lv >= it.minLevel
end

-- Preferencias por personaje. No confundir "sin seguimiento" con "hecha".
function ns.TodoTracked(key)
  local value = ns.TodoData().tracked[key]
  if value == nil then return key ~= "writ" end
  return value == true
end

function ns.TodoToggleTracking(key)
  ns.TodoData().tracked[key] = not ns.TodoTracked(key)
end

function ns.TodoDone(key)
  local t = ns.TodoData()
  return (tonumber(t.done[key]) or 0) > now()
end

function ns.TodoSet(key, on, period)
  local t = ns.TodoData()
  if not on then t.done[key] = nil; return end
  local exp, approx
  if period == "w" then exp, approx = ns.TodoWeeklyExpire() else exp = ns.TodoDailyExpire() end
  t.done[key] = exp
  if period == "w" then t.wkApprox = approx or nil end
end

function ns.TodoToggle(key, period)
  ns.TodoSet(key, not ns.TodoDone(key), period)
end

function ns.TodoLeft(key)
  local t = ns.TodoData()
  return math.max(0, (tonumber(t.done[key]) or 0) - now())
end

-- Estudio dedicado: solo se enseña si el personaje tiene la perk aprendida. Devuelve nil, o segundos que faltan (0 = listo)
local function spellLeft(id)
  local start, dur
  if C_Spell and C_Spell.GetSpellCooldown then
    local cd = call(C_Spell.GetSpellCooldown, id)
    if type(cd) == "table" then start, dur = cd.startTime, cd.duration end
  end
  if not start and type(GetSpellCooldown) == "function" then start, dur = call(GetSpellCooldown, id) end
  start, dur = tonumber(start) or 0, tonumber(dur) or 0
  if dur <= 1.5 or start <= 0 then return 0 end
  return math.max(0, start + dur - (GetTime and GetTime() or 0))
end
ns.TodoSpellLeft = spellLeft

function ns.TodoDedicatedStudy()
  local id = ns.DS_SPELL
  local known = call(IsPlayerSpell, id) or call(IsSpellKnown, id)
  if not known then return nil end
  return spellLeft(id)
end

---------------------------------------------------------------------------
-- Deteccion automatica
---------------------------------------------------------------------------
-- Las writs (y su reputacion) dan reputacion con la Azeroth Commerce Authority / Durotar Supply and Logistics.
-- Se marca si, justo al entregar una quest, sale un mensaje de reputacion de esas facciones (nombre en minusculas, por trozos
-- para valer en español e ingles).
local FACTION_HINTS = { "commerce", "comercia", "supply", "suministr", "logistic", "logístic" }
local lastQuest = { t = -100 }

-- ids de quests semanales conocidos (Wowhead Forever); no dependen del idioma del cliente
-- (Wowhead Forever / Warcraft Wiki): las cuatro "In Demand" de Pix Xizzix y las "Field of Honor: Week N" de Wizzik
-- Dustfizz (una por semana; las de semanas pasadas se pueden recuperar, cualquiera cuenta como la semanal hecha)
ns.TODO_WEEKLY_QUEST = {
  [96075] = "indemand", -- In Demand - Blackrock Legal Records
  [96076] = "indemand", -- In Demand - Ancient Elven Curiosities
  [96087] = "indemand", -- In Demand - Plague Records
  [96088] = "indemand", -- In Demand - Titan Relics
  [96912] = "foh",      -- Field of Honor: Week 1 (ganar 10 duelos)
  [96913] = "foh",      -- Field of Honor: Week 2 (3 Garganta Grito de Guerra)
  [96914] = "foh",      -- Field of Honor: Week 3 (25 muertes en Garganta Grito de Guerra)
}
-- nombres propios de quien da/recibe la quest (no se traducen): se mira "npc" en el momento de entregar
local TODO_WEEKLY_NPC = { { "pix xizzix", "indemand" }, { "wizzik", "foh" } }

function ns.TodoOnQuest(questID, npcName)
  lastQuest.t = GetTime and GetTime() or 0
  lastQuest.id = tonumber(questID)
  if ns.TodoAvailable({ minLevel = 60 }) then
    local k = ns.TODO_WEEKLY_QUEST[lastQuest.id]
    if k then ns.TodoSet(k, true, "w") end
    if type(npcName) == "string" and not (issecretvalue and issecretvalue(npcName)) then
      local ln = string.lower(npcName)
      for _, p in ipairs(TODO_WEEKLY_NPC) do
        if string.find(ln, p[1], 1, true) then ns.TodoSet(p[2], true, "w") end
      end
    end
  end
  -- semanales de nombre conocido (cliente en ingles; en otro idioma se marcan a mano)
  local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and call(C_QuestLog.GetTitleForQuestID, questID)
  if type(title) == "string" and ns.TodoAvailable({ minLevel = 60 }) then
    local lt = string.lower(title)
    if string.find(lt, "in demand", 1, true) then ns.TodoSet("indemand", true, "w") end
    if string.find(lt, "field of honor", 1, true) then ns.TodoSet("foh", true, "w") end
  end
end

function ns.TodoOnFaction(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return end
  local t = GetTime and GetTime() or 0
  if t - lastQuest.t > 5 then return end
  local lm = string.lower(msg)
  for _, h in ipairs(FACTION_HINTS) do
    if string.find(lm, h, 1, true) then ns.TodoSet("writ", true, "d"); return end
  end
end

-- Cooldowns de profesion (transmutaciones, tela de luna...): solo se pueden leer con la ventana de la profesion abierta.
-- Se guardan con su hora de fin y se enseñan solo si el personaje sigue teniendo esa profesion.
function ns.TodoScanTradeSkill()
  local t = ns.TodoData()
  local prof
  if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo then
    local info = call(C_TradeSkillUI.GetBaseProfessionInfo)
    if type(info) == "table" then prof = info.parentProfessionName or info.professionName end
  end
  local found = 0
  local function store(name, secs)
    secs = tonumber(secs)
    if not name or not secs or secs <= 0 then return end
    prof = prof or "?"
    t.pcd[prof .. ":" .. name] = { prof = prof, name = name, exp = now() + secs }
    found = found + 1
  end
  if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeCooldown then
    for _, id in ipairs(call(C_TradeSkillUI.GetAllRecipeIDs) or {}) do
      local cd = call(C_TradeSkillUI.GetRecipeCooldown, id)
      if tonumber(cd) and cd > 0 then
        local ri = call(C_TradeSkillUI.GetRecipeInfo, id)
        store(type(ri) == "table" and ri.name or ("#" .. id), cd)
      end
    end
  elseif type(GetNumTradeSkills) == "function" and type(GetTradeSkillCooldown) == "function" then
    prof = prof or call(GetTradeSkillLine)
    for i = 1, call(GetNumTradeSkills) or 0 do
      local cd = call(GetTradeSkillCooldown, i)
      if tonumber(cd) and cd > 0 then store((call(GetTradeSkillInfo, i)), cd) end
    end
  end
  return found
end

-- Cooldowns conocidos que se leen sin abrir la profesion (hechizo o objeto): salen tambien cuando estan listos.
-- Si un id no existe en Forever simplemente no se conoce y no sale. Las transmutaciones comparten cooldown: una linea.
ns.PROF_CD_SPELLS = {
  { prof = "Costura", ids = { 18560 } },                         -- Tela lunar
  { prof = "Peletería", ids = { 19047 } },                       -- Pellejo basto curtido
  { prof = "Alquimia", name = "Transmutación", ids = { 17187, 11479, 11480, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566 } },
}
ns.PROF_CD_ITEMS = {
  { prof = "Peletería", id = 15846 },                            -- Salero (Sal refinada)
}
local function profNorm(p) return (p and (ns.PROF_ALIAS[p] or ns.PROF_ES[p])) or p end
ns.ProfNorm = profNorm

local function spellName(id)
  local n = C_Spell and C_Spell.GetSpellName and call(C_Spell.GetSpellName, id)
  if not n and type(GetSpellInfo) == "function" then n = call(GetSpellInfo, id) end
  return type(n) == "string" and n or nil
end
local function itemLeft(id)
  local start, dur
  local f = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if type(f) == "function" then start, dur = call(f, id) end
  start, dur = tonumber(start) or 0, tonumber(dur) or 0
  if dur <= 1.5 or start <= 0 then return 0 end
  return math.max(0, start + dur - (GetTime and GetTime() or 0))
end
function ns.TodoKnownCooldowns()
  local out = {}
  for _, e in ipairs(ns.PROF_CD_SPELLS) do
    for _, id in ipairs(e.ids) do
      if call(IsPlayerSpell, id) or call(IsSpellKnown, id) then
        out[#out + 1] = { prof = e.prof, name = e.name and L(e.name) or spellName(id) or ("#" .. id), left = spellLeft(id) }
        break
      end
    end
  end
  for _, e in ipairs(ns.PROF_CD_ITEMS) do
    local n = tonumber(call(GetItemCount, e.id)) or 0
    if n > 0 then
      local nm = ns.ItemName and ns.ItemName(e.id) or ("#" .. e.id)
      out[#out + 1] = { prof = e.prof, name = nm, left = itemLeft(e.id) }
    end
  end
  return out
end

-- cooldowns guardados que siguen ahi y de profesiones que el personaje tiene, mas los conocidos; lista ordenada
-- (el nombre de la profesion se normaliza: el juego dice "Sastrería" o "Tailoring" y la lista de profesiones "Costura")
function ns.TodoProfCooldowns(profs)
  local t = ns.TodoData()
  local has = {}
  for _, p in ipairs(profs or {}) do has[profNorm(p.name)] = true end
  local out, seen = {}, {}
  local function addE(prof, name, left)
    prof = profNorm(prof)
    if string.find(string.lower(name or ""), "ransmut", 1, true) then name = L("Transmutación") end
    local key = prof .. ":" .. tostring(name)
    if seen[key] then
      local o = out[seen[key]]
      o.left = math.max(o.left, left)
      return
    end
    out[#out + 1] = { prof = prof, name = name, left = left, key = "cd:" .. key }
    seen[key] = #out
  end
  for _, e in ipairs(ns.TodoKnownCooldowns()) do addE(e.prof, e.name, e.left) end
  for k, e in pairs(t.pcd) do -- orden indiferente: se ordena al final
    if type(e) == "table" and (has[profNorm(e.prof)] or e.prof == "?" or next(has) == nil) then
      if (tonumber(e.exp) or 0) < now() - 86400 then t.pcd[k] = nil -- ya listo desde hace mas de un dia: se olvida
      else addE(e.prof, e.name, math.max(0, (tonumber(e.exp) or 0) - now())) end
    end
  end
  table.sort(out, function(a, b) if a.prof ~= b.prof then return a.prof < b.prof end return a.name < b.name end)
  return out
end

---------------------------------------------------------------------------
-- Aviso al entrar al juego: cooldowns que ya se pueden usar (una vez por sesion; se silencia en Ajustes, tipo "tareas")
---------------------------------------------------------------------------
function ns.TodoReadyList()
  local list = {}
  local ds = ns.TodoDedicatedStudy()
  if ds and ds <= 0 and ns.TodoTracked("study") then list[#list + 1] = L("Estudio dedicado") end
  for _, e in ipairs(ns.TodoProfCooldowns(ns.ReadProfessions and ns.ReadProfessions() or {})) do
    if e.left <= 0 and ns.TodoTracked(e.key) then list[#list + 1] = e.name .. " (" .. L(e.prof) .. ")" end
  end
  return list
end

-- tareas diarias o semanales (segun period) que aun no estan hechas y que este personaje puede hacer
function ns.TodoPendingList(period,keys)
  local list = {}
  for _, it in ipairs(ns.TODO_ITEMS) do
    if it.period == period and ns.TodoTracked(it.key) and ns.TodoAvailable(it) and not ns.TodoDone(it.key) then
      list[#list + 1] = L(it.label)
      if keys then keys[#list]=it.key end
    end
  end
  return list
end

-- al entrar, si el juego dice que la quest semanal conocida ya esta hecha, se marca (sin depender del idioma)
function ns.TodoSyncFlags()
  if not ns.TodoAvailable({ minLevel = 60 }) then return end
  for id, key in pairs(ns.TODO_WEEKLY_QUEST) do
    local done = call(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted, id) or call(IsQuestFlaggedCompleted, id)
    if done and not ns.TodoDone(key) then ns.TodoSet(key, true, "w") end
  end
end

function ns.TodoLoginReminder()
  ns.TodoSyncFlags()
  local lines = {}
  local ready = ns.TodoReadyList()
  if #ready > 0 then lines[#lines + 1] = L("Cooldowns listos:") .. " " .. table.concat(ready, ", ") end
  local d = ns.TodoPendingList("d")
  if #d > 0 then lines[#lines + 1] = L("Diaria pendiente:") .. " " .. table.concat(d, ", ") end
  local w = ns.TodoPendingList("w")
  if #w > 0 then lines[#lines + 1] = L("Semanal pendiente:") .. " " .. table.concat(w, ", ") end
  if #lines == 0 then return false end
  for _, txt in ipairs(lines) do
    if not ns.UI.DeferAlert("tareas",txt) then
      if ns.NotifOn("tareas", "chat") then ns.Print("|cffffc247" .. txt .. "|r") end
      if ns.NotifOn("tareas", "screen") then pcall(ns.BigAlert, txt) end
    end
  end
  return true
end
