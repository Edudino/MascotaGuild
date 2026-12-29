-- Simulador de la API de WoW con varios clientes conectados a la misma guild.
-- Uso: texlua harness.lua <carpeta del addon>
local ROOT = arg[1] or "../MascotaGuild"
local FILES = { "Data.lua", "Locale.lua", "Locale_data_en.lua", "Locale_en.lua", "Locale_sim_en.lua", "libs/LibDeflate/LibDeflate.lua", "Core.lua", "Sim.lua", "BiS.lua", "BisT1.lua", "BisAlt.lua", "BisSources.lua", "Grindr.lua", "ClueWoW.lua", "Comm.lua", "MinVer.lua", "Bundle.lua", "GuildSync.lua", "Events.lua", "Equipo.lua", "Prep.lua", "PrepEnch.lua", "Tareas.lua", "Trinkets.lua", "BisHere.lua", "Rolls.lua", "BotinData.lua", "Botin.lua", "libs/WowSimsTalents/WowSimsTalents.lua", "SimExport.lua", "SimImport.lua", "UI.lua", "UI_TabsMascota.lua", "UI_TabsJuegos.lua", "UI_TabsGuild.lua", "UI_TabsTu.lua", "UI_TabsBotin.lua", "UI_RaidViews.lua", "UI_LootPanel.lua", "GroupLoot.lua", "RaidPlan.lua", "RaidCheck.lua", "UI_RollPopup.lua", "BossTrinkets.lua", "RaidHelp.lua", "Commands.lua" }

local H = {}
local world = { rng = 20261117, server = 1795305600 + 10 * 3600, gt = 1000, bus = {}, clients = {}, roster = {}, msgCount = 0, maxLen = 0 }
H.world = world

---------------------------------------------------------------------------
-- objetos de interfaz falsos
---------------------------------------------------------------------------
H_CAPTURE = nil -- si es una tabla, guarda todo lo que se escribe en pantalla
local function newStub()
  local o = { _shown = true, _scripts = {}, _events = {}, _text = "" }
  local mt = {}
  mt.__index = function(t, k)
    if k == "IsShown" then return function(self) return self._shown end end
    if k == "Show" then return function(self) self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end end
    if k == "Hide" then return function(self) self._shown = false end end
    if k == "SetScript" then return function(self, n, fn) self._scripts[n] = fn end end
    if k == "GetScript" then return function(self, n) return self._scripts[n] end end
    if k == "RegisterEvent" then return function(self, e) self._events[e] = true end end
    if k == "SetText" then return function(self, s) self._text = s; if H_CAPTURE and type(s) == "string" then H_CAPTURE[#H_CAPTURE + 1] = s end end end
    if k == "GetText" then return function(self) return self._text end end
    if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
    if string.sub(k, 1, 6) == "Create" then return function() return newStub() end end
    return function() return nil end
  end
  return setmetatable(o, mt)
end

local function deepcopy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = deepcopy(x) end
  return t
end

---------------------------------------------------------------------------
-- clientes
---------------------------------------------------------------------------
local nextGuid = 0
function H.Client(name, rank, rosterName)
  nextGuid = nextGuid + 1
  local cl = { name = name, full = name .. "-Forever", online = false, saved = nil, savedChar = nil, rank = rank or 3, level = 10,
    guid = string.format("Player-4184-%08X", 0x1A2B0000 + nextGuid) }
  world.clients[name] = cl
  table.insert(world.roster, { name = rosterName or cl.full, rank = cl.rank, guid = cl.guid })
  return cl
end

local function makeEnv(cl)
  local env = setmetatable({}, { __index = _G })
  if os.getenv("AUDIT") then -- auditoria: anota los nombres globales que se leen sin existir
    H.missing = H.missing or {}
    getmetatable(env).__index = function(_, k)
      local v = _G[k]
      if v == nil then H.missing[k] = (H.missing[k] or 0) + 1 end
      if v == nil and os.getenv("AUDIT_TRACE") == k and (H.missing[k] or 0) <= 2 then print("TRACE " .. k .. ": " .. debug.traceback("", 2)) end
      return v
    end
  end
  cl.timers, cl.frames, cl.chat = {}, {}, {}
  env.GetServerTime = function() return math.floor(world.server) end
  env.GetLocale = function() return cl.locale or "esES" end
  env.ReloadUI = function() cl.reloaded = (cl.reloaded or 0) + 1 end
  env.GetTime = function() return world.gt end
  env.date = os.date
  env.issecretvalue = function() return false end
  env.UnitFullName = function() return cl.name, "Forever" end
  env.UnitName = function() return cl.name end
  env.UnitGUID = function() return cl.guid end
  env.GetNormalizedRealmName = function() return "Forever" end
  env.IsInGuild = function() return true end
  env.GetGuildInfo = function() return "Los Pacos", "Rango", cl.rank, "Forever" end
  env.GetNumGuildMembers = function() return #world.roster end
  env.GetGuildRosterInfo = function(i)
    local m = world.roster[i]
    local on, cls = false, "WARRIOR"
    for _, c2 in pairs(world.clients) do
      if c2.guid == m.guid then on, cls = c2.online, c2.class or cls; break end
    end
    return m.name, "r", m.rank, 10, "Guerrero", "Zona", "", "", on, 0, cls, 0, 0, false, false, 0, m.guid
  end
  env.GuildControlGetNumRanks = function() return 5 end
  env.GuildControlGetRankName = function(i) return ({ "Jefe", "Oficial", "Veterano", "Raider", "Miembro" })[i] end
  env.InviteUnit = function(name) cl.invited = cl.invited or {}; table.insert(cl.invited, name) end
  env.C_GuildInfo = { GuildRoster = function() end }
  -- azar reproducible (igual en Lua 5.1 y 5.3) para que las pruebas no dependan de la suerte
  env.math = setmetatable({ random = function(a, b)
    world.rng = (world.rng * 48271) % 2147483647
    local u = world.rng / 2147483647
    if not a then return u end
    if not b then a, b = 1, a end
    return a + math.floor(u * (b - a + 1))
  end }, { __index = math })
  env.InCombatLockdown = function() return cl.combat or false end
  env.IsInGroup = function() return cl.group ~= nil end
  env.GetNumSubgroupMembers = function() return cl.group and #cl.group or 0 end
  env.UnitIsInMyGuild = function() return true end
  env.UnitLevel = function() return cl.level end
  env.UnitClass = function() return "Clase", cl.class or "WARRIOR", 1 end
  env.IsInInstance = function() return cl.inInstance or false end
  env.BNGetInfo = function() if cl.bnet then return 1, cl.bnet end return nil end
  env.IsInRaid = function() return cl.raid or false end
  env.IsFishingLoot = function() return cl.fishing or false end
  env.GetZoneText = function() return cl.zone or "Elwynn" end
  env.GetSubZoneText = function() return cl.sub or "" end
  env.C_Item = { GetItemIconByID = function(id) return 100000 + id end,
    GetItemQualityByID = function(link) return cl.gearQ or 3 end,
    GetDetailedItemLevelInfo = function(link) return cl.gearIl or 50 end }
  env.GetChannelList = function() return 1, "General", false, 2, "Comercio", false, 4, "BuscarGrupo", false end
  env.GetChannelName = function(name) for id, n in pairs({ "General", "Comercio", nil, "BuscarGrupo" }) do if n == name then return id, n end end return 0 end
  env.SendChatMessage = function(msg, kind, lang, target)
    assert(#msg <= 255, "mensaje de chat demasiado largo")
    cl.chatSent = cl.chatSent or {}
    table.insert(cl.chatSent, { msg = msg, kind = kind, target = target })
  end
  env.GetInventoryItemLink = function(unit, slot)
    if not cl.gear then return nil end
    local id = cl.gear[slot]
    return id and ("|cff0070dd|Hitem:" .. id .. "::::::::60:::::|h[Objeto]|h|r") or nil
  end
  env.GetProfessions = function()
    local p = cl.profs or {}
    return p[1] and 1 or nil, p[2] and 2 or nil, nil, p[3] and 3 or nil, p[4] and 4 or nil
  end
  env.GetProfessionInfo = function(i) local e = (cl.profs or {})[i]; if e then return e[1], 0, e[2], e[3] end end
  -- ventana de profesion (cliente clasico): cl.trade = { line = "Herrería", recipes = { ids } }
  env.GetTradeSkillLine = function() return cl.trade and cl.trade.line or "UNKNOWN", 1, 300 end
  env.GetNumTradeSkills = function() return cl.trade and (#cl.trade.recipes + 1) or 0 end
  env.GetTradeSkillInfo = function(i) if i == 1 then return "Cabecera", "header" end return "Receta", "optimal" end
  env.GetTradeSkillRecipeLink = function(i)
    local id = cl.trade and cl.trade.recipes[i - 1]
    return id and ("|cffffd000|Henchant:" .. id .. "|h[x]|h|r") or nil
  end
  env.GetTradeSkillItemLink = function(i)
    local id = cl.trade and cl.trade.recipes[i - 1]
    local it = id and cl.trade.items and cl.trade.items[id]
    return it and ("|cffffffff|Hitem:" .. it .. "::::::::60:::::|h[x]|h|r") or nil
  end
  env.GetSpellInfo = function(id) return cl.spells and cl.spells[id] or nil end
  env.C_ChatInfo = {
    RegisterAddonMessagePrefix = function(p) assert(#p <= 16); return 0 end,
    SendAddonMessage = function(prefix, text, chan, target)
      if cl.lockdown then return 11 end
      assert(type(text) == "string" and #text <= 255, "mensaje demasiado largo: " .. #text)
      assert(not string.find(text, "\0", 1, true), "byte nulo")
      if #text > world.maxLen then world.maxLen = #text end
      world.msgCount = world.msgCount + 1
      world.kinds = world.kinds or {}
      local kk = string.sub(text, 1, 1) .. "/" .. string.sub(chan, 1, 1)
      world.kinds[kk] = (world.kinds[kk] or 0) + 1
      cl.sent = (cl.sent or 0) + 1
      table.insert(world.bus, { from = cl, prefix = prefix, text = text, chan = chan, target = target })
      return 0
    end,
  }
  env.Enum = { SendAddonMessageResult = { Success = 0 } }
  env.C_Timer = {
    After = function(d, fn) table.insert(cl.timers, { due = world.gt + d, fn = fn }) end,
    NewTicker = function(d, fn) local t = { due = world.gt + d, fn = fn, every = d }; table.insert(cl.timers, t); return t end,
  }
  env.CreateFrame = function() local f = newStub(); table.insert(cl.frames, f); return f end
  env.UIParent = newStub()
  env.GameTooltip = newStub()
  env.RaidWarningFrame = newStub()
  env.RaidNotice_AddMessage = function(_, msg) table.insert(cl.chat, "[RW] " .. msg) end
  env.ChatTypeInfo = { RAID_WARNING = {} }
  env.PlaySound = function() end
  env.UISpecialFrames = {}
  env.SlashCmdList = {}
  env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(cl.chat, m) end }
  env.MascotaGuildDB = deepcopy(cl.saved)
  env.MascotaGuildCharDB = deepcopy(cl.savedChar)
  if H.setupUI then H.setupUI(env) end
  return env
end

function H.Fire(cl, event, ...)
  for _, f in ipairs(cl.frames) do
    if f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
  end
end

function H.Login(cl)
  local env = makeEnv(cl)
  -- lo que pone el simulador antes de cargar el addon: todo lo demas que aparezca en env es una global del addon
  cl.envBase = {}
  for k in pairs(env) do cl.envBase[k] = true end
  local ns = {}
  for _, f in ipairs(FILES) do
    local chunk
    if setfenv then -- Lua 5.1 (la de WoW)
      chunk = assert(loadfile((cl.root or ROOT) .. "/" .. f))
      setfenv(chunk, env)
    else            -- Lua 5.2+
      chunk = assert(loadfile((cl.root or ROOT) .. "/" .. f, "t", env))
    end
    chunk("MascotaGuild", ns)
  end
  -- los avisos grandes del addon (ns.BigAlert) se apuntan en el chat de prueba como antes los de RaidNotice
  ns.BigAlertHook = function(msg) table.insert(cl.chat, "[RW] " .. msg) end
  cl.envKeys0 = {}
  if os.getenv("AUDIT") then for k in pairs(env) do cl.envKeys0[k] = true end end
  if world.caps then ns.HOUR_CAPS = world.caps end
  if os.getenv("SLICE_STRESS") then ns.SliceBudget = -1; ns.SliceSync = true end -- prueba de estres: todo el trabajo repartido al maximo
  cl.env, cl.ns, cl.online = env, ns, true
  H.Fire(cl, "ADDON_LOADED", "MascotaGuild")
  H.Fire(cl, "PLAYER_LOGIN")
  -- las pruebas de BiS de antes usan la lista pre-raid (la de banda se prueba aparte)
  if cl.ns.db then cl.ns.db.ui = cl.ns.db.ui or {}; if cl.ns.db.ui.bisPhase == nil then cl.ns.db.ui.bisPhase = "pre" end end
  H.Fire(cl, "PLAYER_ENTERING_WORLD")
  H.Fire(cl, "GUILD_ROSTER_UPDATE")
end

-- topes por hora para las pruebas (nil = los reales); se aplica a todos y a los que entren despues
function H.SetCaps(caps)
  world.caps = caps
  for _, cl in pairs(world.clients) do if cl.ns then cl.ns.HOUR_CAPS = caps or cl.realCaps or cl.ns.HOUR_CAPS end end
end

function H.Logout(cl)
  H.Fire(cl, "PLAYER_LOGOUT")
  cl.saved = deepcopy(cl.env.MascotaGuildDB)
  cl.savedChar = deepcopy(cl.env.MascotaGuildCharDB)
  cl.online = false
  -- se pierden los mensajes en vuelo hacia/desde este cliente
end

function H.Slash(cl, msg) cl.env.SlashCmdList["MASCOTAGUILD"](msg) end

---------------------------------------------------------------------------
-- tiempo y red
---------------------------------------------------------------------------
local function deliver()
  local n = 0
  while #world.bus > 0 do
    local m = table.remove(world.bus, 1)
    n = n + 1
    for _, cl in pairs(world.clients) do
      if cl.online then
        local to = false
        if m.chan == "GUILD" then to = true
        elseif world.routeRaid and m.chan == "RAID" then to = cl.raid and cl ~= m.from
        elseif m.chan == "WHISPER" then to = (m.target == cl.full) and not cl.noWhisper end
        -- perdidas: cl.dropIn = mensajes de la guild que no le llegan; world.lossRate = parte que se pierde al azar
        if to and m.chan == "GUILD" and cl.dropIn and cl.dropIn > 0 then cl.dropIn = cl.dropIn - 1; to = false end
        if to and world.raidFilter and m.chan == "RAID" then to = world.raidFilter(cl, m) end
        if to and world.lossRate and world.lossRate > 0 then
          world.lrng = ((world.lrng or 12345) * 1103515245 + 12345) % 2147483648
          if world.lrng / 2147483648 < world.lossRate then to = false end
        end
        -- versiones viejas: no entienden los mensajes nuevos (los ignoran)
        if to and cl.oldProto and cl.oldProto[string.sub(m.text, 1, 1)] then to = false end
        if to then H.Fire(cl, "CHAT_MSG_ADDON", m.prefix, m.text, m.chan, m.from.full) end
      end
    end
  end
  return n
end

local function runTimers(cl)
  local due = {}
  for i, t in ipairs(cl.timers) do if t.due <= world.gt then due[#due + 1] = t end end
  for _, t in ipairs(due) do
    if t.every then t.due = world.gt + t.every
    else for i, x in ipairs(cl.timers) do if x == t then table.remove(cl.timers, i) break end end end
  end
  if world.timeTimers and #due>0 then world.timeTimers(cl,due)
  else for _, t in ipairs(due) do t.fn() end end
end

function H.Advance(dt)
  world.server = world.server + dt
  world.gt = world.gt + dt
  for _, cl in pairs(world.clients) do if cl.online then runTimers(cl) end end
  deliver()
end

-- avanza con pasos cortos (red activa)
function H.Settle(seconds, step)
  step = step or 0.5
  local t = 0
  while t < seconds do H.Advance(step); t = t + step end
end

-- avanza mucho tiempo con pasos grandes, dejando sincronizar un poco en cada uno
function H.Wait(seconds, big)
  big = big or 1800
  local t = 0
  while t < seconds do
    local d = math.min(big, seconds - t)
    H.Advance(d)
    H.Settle(20)
    t = t + d + 20
  end
end

function H.StateHash(cl)
  cl.ns.Recompute()
  if not cl.ns.S then return "nil" end
  local S = deepcopy(cl.ns.S)
  S.t = nil -- cada cliente recalcula en un instante distinto
  return cl.ns.Hash(cl.ns.Serialize(S))
end

-- recalcula todos en el mismo instante
function H.Hashes(list)
  local out = {}
  for _, cl in ipairs(list) do out[#out + 1] = H.StateHash(cl) end
  return out
end

return H
