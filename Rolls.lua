-- Guild Helper - tiradas de botin: quien elige Necesidad, Codicia o Pasar
--
-- Debajo de las ventanas de tirada del juego sale una lista con lo que ha elegido cada jugador del grupo, su numero
-- cuando sale y quien gana. No hace falta que los demas tengan el addon: se lee de los mensajes de botin del chat
-- (CHAT_MSG_LOOT), con los textos del propio juego (LOOT_ROLL_NEED, LOOT_ROLL_ROLLED_NEED...), asi que vale en
-- cualquier idioma. Opcion de Ajustes, apagada de serie (ns.db.rollsOn). Es solo local: no toca la mascota ni la
-- sincronizacion.
local ADDON, ns = ...
local L = function(...) return ns.L(...) end

local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end

function ns.RollsOn() return ns.db and ns.db.rollsOn and true or false end

---------------------------------------------------------------------------
-- Textos del juego -> patrones
---------------------------------------------------------------------------
-- "%s has selected Need for: %s" -> patron y orden de los datos (soporta "%1$s" de otros idiomas)
local function compile(fmt)
  if type(fmt) ~= "string" or fmt == "" then return nil end
  local pat, order, seq = "^", {}, 0
  local i = 1
  while i <= #fmt do
    local c = fmt:sub(i, i)
    if c == "%" then
      local pos, conv, len = fmt:match("^%%(%d)%$([sd])()", i)
      if pos then
        len = len - i
      else
        conv = fmt:sub(i + 1, i + 1)
        len = 2
      end
      if conv == "s" or conv == "d" then
        seq = seq + 1
        order[#order + 1] = tonumber(pos) or seq
        pat = pat .. (conv == "d" and "(%d+)" or "(.+)")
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
  return { pat = pat .. "$", order = order }
end

-- devuelve los datos del mensaje en el orden del texto original en ingles (1 = primer %s del ingles...)
local function match(p, msg)
  if not p then return nil end
  local caps = { string.match(msg, p.pat) }
  if #caps == 0 then return nil end
  local out = {}
  for k, argIdx in ipairs(p.order) do out[argIdx] = caps[k] end
  return out
end

-- tipo, plantilla global, que significa cada dato (en el orden del ingles)
local DEFS = {
  { "choice", "LOOT_ROLL_NEED", "need", { "name", "item" } },
  { "choice", "LOOT_ROLL_GREED", "greed", { "name", "item" } },
  { "choice", "LOOT_ROLL_DISENCHANT", "de", { "name", "item" } },
  { "choice", "LOOT_ROLL_TRANSMOG", "tmog", { "name", "item" } },
  { "choice", "LOOT_ROLL_PASSED", "pass", { "name", "item" } },
  { "choice", "LOOT_ROLL_PASSED_AUTO", "pass", { "name", "item" } },
  { "choice", "LOOT_ROLL_PASSED_AUTO_FEMALE", "pass", { "name", "item" } },
  { "choice", "LOOT_ROLL_NEED_SELF", "need", { "item" } },
  { "choice", "LOOT_ROLL_GREED_SELF", "greed", { "item" } },
  { "choice", "LOOT_ROLL_DISENCHANT_SELF", "de", { "item" } },
  { "choice", "LOOT_ROLL_TRANSMOG_SELF", "tmog", { "item" } },
  { "choice", "LOOT_ROLL_PASSED_SELF", "pass", { "item" } },
  { "choice", "LOOT_ROLL_PASSED_SELF_AUTO", "pass", { "item" } },
  { "roll", "LOOT_ROLL_ROLLED_NEED", "need", { "num", "item", "name" } },
  { "roll", "LOOT_ROLL_ROLLED_GREED", "greed", { "num", "item", "name" } },
  { "roll", "LOOT_ROLL_ROLLED_DE", "de", { "num", "item", "name" } },
  { "roll", "LOOT_ROLL_ROLLED_TRANSMOG", "tmog", { "num", "item", "name" } },
  { "won", "LOOT_ROLL_WON", nil, { "name", "item" } },
  { "won", "LOOT_ROLL_YOU_WON", nil, { "item" } },
  { "allpass", "LOOT_ROLL_ALL_PASSED", nil, { "item" } },
}
local compiled
local function patterns()
  if compiled then return compiled end
  compiled = {}
  for _, d in ipairs(DEFS) do
    local p = compile(_G[d[2]])
    if p then compiled[#compiled + 1] = { kind = d[1], choice = d[3], fields = d[4], p = p } end
  end
  return compiled
end
function ns.RollsResetPatterns() compiled = nil end -- (para las pruebas)

-- lee un mensaje de botin: { kind, choice, name, item, num } o nil
function ns.ParseLootRollMsg(msg)
  if type(msg) ~= "string" or not notSecret(msg) then return nil end
  for _, d in ipairs(patterns()) do
    local caps = match(d.p, msg)
    if caps then
      local r = { kind = d.kind, choice = d.choice }
      for i, f in ipairs(d.fields) do r[f] = caps[i] end
      if r.num then r.num = tonumber(r.num) end
      if not r.name then r.name = UnitName and UnitName("player") or "?" end
      return r
    end
  end
  return nil
end

---------------------------------------------------------------------------
-- Tiradas en curso
---------------------------------------------------------------------------
local rolls = {}      -- lista de { id, link, item, t0, done, players = { [nombre] = { c, n } }, order = {}, winner, allpass }
local KEEP = 25       -- segundos que se sigue viendo una tirada terminada

local function itemId(link) return tonumber(string.match(tostring(link or ""), "item:(%d+)")) end
local function short(name) return (string.gsub(tostring(name or "?"), "%-.*$", "")) end

local function findRoll(link, name, want)
  local id = itemId(link)
  local best
  for _, r in ipairs(rolls) do
    if (id and r.item == id) or r.link == link then
      local p = r.players[name]
      local free = (want == "choice" and not (p and p.c)) or (want == "roll" and not (p and p.n)) or want == "won"
      if free and not (want ~= "won" and r.winner) then return r end
      best = best or r
    end
  end
  return best
end

function ns.RollsActive() return rolls end

local function refresh()
  if ns.UI and ns.UI.RollsPaint then pcall(ns.UI.RollsPaint, rolls) end
end

local function prune()
  local t = GetTime()
  for i = #rolls, 1, -1 do
    local r = rolls[i]
    if r.done and t - r.done > KEEP then table.remove(rolls, i) end
  end
end

function ns.RollsStart(rollID, rollTime)
  if not ns.RollsOn() then return end
  local link = GetLootRollItemLink and select(2, pcall(GetLootRollItemLink, rollID))
  if type(link) ~= "string" or not notSecret(link) then return end
  prune()
  rolls[#rolls + 1] = { id = rollID, link = link, item = itemId(link), t0 = GetTime(), players = {}, order = {},
    ends = GetTime() + (tonumber(rollTime) or 60000) / 1000 }
  while #rolls > 6 do table.remove(rolls, 1) end
  refresh()
end

local function finish(r)
  if r and not r.done then
    r.done = GetTime()
    C_Timer.After(KEEP + 1, function() prune(); refresh() end)
  end
end

function ns.RollsCancel(rollID)
  for _, r in ipairs(rolls) do if r.id == rollID then finish(r) end end
  refresh()
end

function ns.RollsOnLoot(msg)
  if not ns.RollsOn() or #rolls == 0 then return end
  local m = ns.ParseLootRollMsg(msg)
  if not m then return end
  local name = short(m.name)
  if m.kind == "allpass" then
    local r = findRoll(m.item, name, "won")
    if r then r.allpass = true; finish(r) end
  elseif m.kind == "won" then
    local r = findRoll(m.item, name, "won")
    if r then r.winner = name; finish(r) end
  else
    local r = findRoll(m.item, name, m.kind)
    if not r then return end
    local p = r.players[name]
    if not p then p = {}; r.players[name] = p; r.order[#r.order + 1] = name end
    if m.kind == "choice" then p.c = m.choice else p.c = p.c or m.choice; p.n = m.num end
  end
  refresh()
end

-- quien hay en el grupo (para mostrar a quien le falta elegir), sin el realm
function ns.RollsGroup()
  local out = {}
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  if n > 5 then return out end -- en banda la lista seria enorme: solo se ven los que ya han elegido
  local function add(u) local nm = UnitName and UnitName(u); if nm and notSecret(nm) then out[#out + 1] = short(nm) end end
  add("player")
  for i = 1, 4 do if UnitExists and UnitExists("party" .. i) then add("party" .. i) end end
  return out
end

local f = CreateFrame("Frame")
f:RegisterEvent("START_LOOT_ROLL")
pcall(f.RegisterEvent, f, "CANCEL_LOOT_ROLL")
f:RegisterEvent("CHAT_MSG_LOOT")
f:SetScript("OnEvent", function(_, ev, a1, a2)
  if not ns.RollsOn() then return end
  if ev == "START_LOOT_ROLL" then
    if notSecret(a1) then pcall(ns.RollsStart, a1, a2) end
  elseif ev == "CANCEL_LOOT_ROLL" then
    if notSecret(a1) then pcall(ns.RollsCancel, a1) end
  elseif ev == "CHAT_MSG_LOOT" then
    pcall(ns.RollsOnLoot, a1)
  end
end)

function ns.RollsSetPanel() end

-- etiquetas
ns.ROLL_LABEL = { need = "Necesidad", greed = "Codicia", de = "Desencantar", tmog = "Transfiguración", pass = "Pasar" }
ns.ROLL_COLOR = { need = "ff40d040", greed = "ffffd040", de = "ffc080ff", tmog = "ff80c0ff", pass = "ff909090" }
function ns.RollChoiceText(c) return ns.ROLL_LABEL[c] and L(ns.ROLL_LABEL[c]) or "?" end
