-- Guild Helper - comandos
local ADDON, ns = ...
local L = ns.L

-- Medidor ligero (2 lecturas de reloj por llamada): apunta las llamadas lentas para /mascota perf
local perfLog = {}
local clock = debugprofilestop or function() return (GetTimePreciseSec or GetTime)() * 1000 end
local function perfWrap(tbl, key, name)
  local f = tbl and tbl[key]
  if type(f) ~= "function" then return end
  tbl[key] = function(...)
    local t0 = clock()
    local a, b, c = f(...)
    local ms = clock() - t0
    if ms > 30 then
      perfLog[#perfLog + 1] = { name = name, ms = ms, at = GetTime(), extra = (key == "Recompute") and ns.lastRecompute or nil }
      if #perfLog > 12 then table.remove(perfLog, 1) end
    end
    return a, b, c
  end
end
perfWrap(ns, "Recompute", "Recompute")
perfWrap(ns.Comm, "MyPrint", "MyPrint (resumen)")
perfWrap(ns.Comm, "MaybeCreateSnapshot", "copia compactada")
perfWrap(ns.Comm, "SendSummary", "SendSummary")
perfWrap(ns.UI, "Refresh", "UI.Refresh")

-- Captura local y acotada. Los tiempos incluyen las llamadas anidadas.
local session
local function sample(d)
  local a, b, c, w = ns.Comm.QueueSizes()
  d.queue = math.max(d.queue, a + b + c + w + ns.Comm.InboxSize())
  local api = C_AddOns or {}
  local update = api.UpdateAddOnMemoryUsage or UpdateAddOnMemoryUsage
  local get = api.GetAddOnMemoryUsage or GetAddOnMemoryUsage
  d.sampleAt = GetTime()
  local combat = InCombatLockdown and InCombatLockdown()
  if get then
    -- En combate solo leer la última muestra disponible. Actualizar todos
    -- los addons en pleno reparto alteraría la medición.
    if update and not combat and not ns.Comm.LootBusy() then pcall(update) end
    local ok, kb = pcall(get, ADDON)
    if ok and type(kb) == "number" and not (issecretvalue and issecretvalue(kb)) then
      d.memoryStart, d.memoryLast = d.memoryStart or kb, kb
      if not d.memory or kb > d.memory then
        d.memory, d.memoryAt = kb, GetTime() - d.start
      end
    end
  end
end

local function peak(d,key,ms)
  if ms<2 then return end
  local log=d.spikes
  if #log==10 and ms<=log[10].ms then return end
  log[#log+1]={key=key,ms=ms,at=GetTime()-d.start,combat=InCombatLockdown and InCombatLockdown(),
    size=GetNumGroupMembers and GetNumGroupMembers() or 0, loot=ns.Comm.LootBusy()}
  table.sort(log,function(a,b) return a.ms>b.ms end)
  log[11]=nil
end
function ns.PerfSpan(key,elapsed)
  local d=ns.RaidPerf
  if not d then return end
  local stat=d.stats[key] or {calls=0,total=0,peak=0,errors=0}
  stat.calls,stat.total,stat.peak=stat.calls+1,stat.total+elapsed,math.max(stat.peak,elapsed)
  d.stats[key]=stat
  peak(d,key,elapsed)
end
function ns.PerfAfterCombat()
  local d = ns.RaidPerf
  if not d or d.waiting then return end
  d.waiting = true
  C_Timer.After(6, function()
    d.waiting = nil
    if ns.RaidPerf == d and GetTime() - (d.sampleAt or d.start) >= 5 then sample(d) end
  end)
end
local function instrument(d, tbl, key)
  local original = tbl[key]
  if type(original) ~= "function" then return end
  local s = { calls = 0, total = 0, peak = 0, errors = 0 }
  d.stats[key] = s
  local function finish(t, ok, ...)
    local elapsed = math.max(0, clock() - t)
    peak(d,key,elapsed)
    s.calls, s.total, s.peak = s.calls + 1, s.total + elapsed, math.max(s.peak, elapsed)
    if not ok then
      s.errors = s.errors + 1
      error((...), 0)
    end
    return ...
  end
  local function timed(...)
    if d ~= ns.RaidPerf then return original(...) end
    return finish(clock(), pcall(original, ...))
  end
  tbl[key] = timed
  d.restore[#d.restore + 1] = function() if tbl[key] == timed then tbl[key] = original end end
end

local function stopPerf()
  local d = ns.RaidPerf
  if not d then return end
  ns.RaidPerf = nil
  for _, undo in ipairs(d.restore) do undo() end
  d.restore, d.stop = nil, GetTime()
  sample(d)
end

local function startPerf()
  stopPerf()
  local d = { start = GetTime(), spikes={}, stats = {}, restore = {}, tx = 0, rx = 0, failed = 0, queue = 0, loot = {} }
  session, ns.RaidPerf = d, d
  for _, key in ipairs({ "Recompute", "LootPanelPaint", "LootOnSystem", "LootWindowItems", "OnLootMsg",
      "RollsFromHistory", "RollsOnLoot", "BisDrop", "LootGive", "GLAdd", "GLEnd", "LootHint",
      "BisWho", "BisSpecsOf", "RollsHistoryKeys", "RCPaint", "RCMyStatus", "PrepScan", "UpdateRoster", "SendProfGear" }) do instrument(d, ns, key) end
  for _, key in ipairs({ "Refresh", "RefreshWindow", "RollsPaint", "ShowRecipes", "TrinketRefresh", "RaidView" }) do instrument(d, ns.UI, key) end
  for _, key in ipairs({ "OnMessage", "MyPrint", "SendSummary", "MaybeCreateSnapshot" }) do instrument(d, ns.Comm, key) end
  local function tick()
    if ns.RaidPerf ~= d then return end
    if GetTime() - d.start >= 1800 then stopPerf(); return end
    sample(d)
    C_Timer.After(15, tick)
  end
  tick()
end

local function reportPerf()
  local d = session
  if not d then return end
  ns.Print(string.format("Raid %s %.0fs | TX %d RX %d | %s %d | %s %d | %s %s",
    d.stop and "OFF" or "ON", (d.stop or GetTime()) - d.start, d.tx, d.rx, L("Fallos de envío"), d.failed,
    L("Cola máx."), d.queue, L("Memoria máx."), d.memory and string.format("%.0f KB", d.memory) or "N/D"))
  local keys = {}
  if d.memory then
    local fmt = ns.lang=="en" and "Memory samples (KB) · start %.0f · peak %.0f (+%.1fs) · last %.0f" or
      "Muestras de RAM (KB) · inicio %.0f · máximo %.0f (+%.1fs) · última %.0f"
    ns.Print(string.format(fmt, d.memoryStart, d.memory, d.memoryAt, d.memoryLast))
  end
  for k, s in pairs(d.stats) do if s.calls > 0 then keys[#keys + 1] = k end end
  table.sort(keys, function(a,b) return d.stats[a].peak > d.stats[b].peak end)
  for _, k in ipairs(keys) do
    local s = d.stats[k]
    ns.Print(string.format("%s x%d · %.2f ms total · %.2f ms max · %d err", k, s.calls, s.total, s.peak, s.errors))
  end
  for _, line in ipairs(d.loot) do ns.Print(line) end
  for _,p in ipairs(d.spikes) do
    ns.Print(string.format("+%.1fs  %s  %.2f ms  (%d%s)",p.at,p.key,p.ms,p.size,
      (p.combat and (ns.lang=="en" and ", combat" or ", combate") or "") ..
      (p.loot and (ns.lang=="en" and ", loot" or ", botín") or "")))
  end
end

local HELP = {
  "|cffffcc00/mascota raton|r - dice qué marco hay debajo del ratón (si algo invisible tapa los clics) y, si es del addon, lo cierra",
  "|cffffcc00/mascota repaso|r - (oficiales) repasa frascos, comida, elixires, encantamientos y durabilidad de la banda",
  "/mascota perf on | off | reset · diagnóstico local de banda (30 min)",
  "|cffffcc00/mascota|r - abre o cierra la ventana",
  "|cffffcc00/mascota nombre <Nombre>|r - propone un nombre (o lo guarda para la próxima)",
  "|cffffcc00/mascota votar <Nombre>|r - vota un nombre (3 votos por persona)",
  "|cffffcc00/mascota epitafio <frase>|r - propone el epitafio de la última mascota muerta",
  "|cffffcc00/mascota acariciar|r - le das mimos (también con clic en la mascota)",
  "|cffffcc00/mascota llevar|r / |cffffcc00soltar|r - modo valiente (1 h, una vez cada 4 h)",
  "|cffffcc00/mascota aventura facil|media|peligrosa|r - propone mandarla de aventura",
  "|cffffcc00/mascota si|r / |cffffcc00no|r - vota la aventura propuesta",
  "|cffffcc00/mascota dados <apuesta> alto|bajo|siete|r · |cffffcc00/mascota tragaperras <apuesta>|r",
  "|cffffcc00/mascota reto <Nombre Apellido> <apuesta>|r · |cffffcc00aceptar|r · |cffffcc00tirar|r · |cffffcc00cancelar|r - deathroll",
  "|cffffcc00/mascota jefe hogger|vancleef|lich|onyxia|r - propone un combate · |cffffcc00/mascota jefe si|no|r - vota",
  "|cffffcc00/mascota luchar atacar|curar|defender|animar|r - tu acción en el turno",
  "|cffffcc00/mascota torneo|r - te apunta al torneo semanal de deathroll · |cffffcc00/mascota torneo listo|r - tu combate de hoy",
  "|cffffcc00/mascota wowdle <palabra>|r - juega al Wowdle del día (o ábrelo sin palabra)",
  "|cffffcc00/mascota grindr|r - abre el Grindr: desliza perfiles, like o nope",
  "|cffffcc00/mascota cluewow|r - abre el ClueWoW: el misterio del culpable del día",
  "|cffffcc00/mascota fichas|r - tus fichas",
  "|cffffcc00/mascota apodo <nombre>|r - tu nombre visible (una vez al día)",
  "|cffffcc00/mascota apostar bien|herida|muerta <fichas>|r - apuesta a cómo vuelve de la aventura",
  "|cffffcc00/mascota estado|r - resumen en el chat",
  "|cffffcc00/mascota minimizar|r / |cffffcc00desplegar|r - mascota en icono pequeño",
  "|cffffcc00/mascota mostrar|r - muestra u oculta el marco pequeño",
  "|cffffcc00/mascota tamaño ventana 120|r · |cffffcc00/mascota tamaño mascota 80|r - en % (60-160)",
  "|cffffcc00/mascota compacto|r - cuadro de la mascota pequeño y transparente (otra vez: completo)",
  "|cffffcc00/mascota reset|r - vuelve al tamaño y posición iniciales",
  "|cffffcc00/mascota sync|r - fuerza la sincronización con la guild",
  "Oficiales: |cffffcc00/mascota vetar <Nombre>|r · |cffffcc00/mascota frase <texto>|r",
  "Oficiales: |cffffcc00/mascota premio <texto>|r (premio semanal del casino) · |cffffcc00/mascota premio quitar|r · |cffffcc00/mascota entregado|r · |cffffcc00/mascota banda|r (cierra o abre el addon en banda) · |cffffcc00/mascota invitar|r (invita a los Raider o superior)",
}

local HELP_EN = {
  "|cffffcc00/mascota mouse|r - tells which frame is under the mouse (if something invisible blocks clicks) and closes it if it is the addon's",
  "|cffffcc00/mascota check|r - (officers) checks flasks, food, elixirs, enchants and durability of the raid",
  "/mascota perf on | off | reset · local raid diagnostics (30 min)",
  "|cffffcc00/mascota|r - opens or closes the window",
  "|cffffcc00/mascota name <Name>|r - proposes a name (or saves it for the next one)",
  "|cffffcc00/mascota vote <Name>|r - votes for a name (3 votes per person)",
  "|cffffcc00/mascota epitaph <line>|r - proposes the epitaph of the last pet that died",
  "|cffffcc00/mascota pet|r - give her some love (also by clicking the pet)",
  "|cffffcc00/mascota carry|r / |cffffcc00release|r - brave mode (1 h, once every 4 h)",
  "|cffffcc00/mascota adventure easy|medium|dangerous|r - proposes sending her on an adventure",
  "|cffffcc00/mascota yes|r / |cffffcc00no|r - vote on the proposed adventure",
  "|cffffcc00/mascota dice <bet> high|low|seven|r · |cffffcc00/mascota slots <bet>|r",
  "|cffffcc00/mascota challenge <Name Surname> <bet>|r · |cffffcc00accept|r · |cffffcc00roll|r · |cffffcc00cancel|r - deathroll",
  "|cffffcc00/mascota boss hogger|vancleef|lich|onyxia|r - proposes a fight · |cffffcc00/mascota boss yes|no|r - vote",
  "|cffffcc00/mascota fight attack|heal|defend|cheer|r - your action this turn",
  "|cffffcc00/mascota tournament|r - signs you up for the weekly deathroll tournament · |cffffcc00/mascota tournament ready|r - your match today",
  "|cffffcc00/mascota wowdle <word>|r - plays the daily Wowdle (or opens it with no word)",
  "|cffffcc00/mascota grindr|r - opens Grindr: swipe profiles, like or nope",
  "|cffffcc00/mascota cluewow|r - opens ClueWoW: the culprit mystery of the day",
  "|cffffcc00/mascota chips|r - your chips",
  "|cffffcc00/mascota nickname <name>|r - your visible name (once a day)",
  "|cffffcc00/mascota bet fine|hurt|dead <chips>|r - bet on how she comes back from the adventure",
  "|cffffcc00/mascota status|r - summary in chat",
  "|cffffcc00/mascota minimize|r / |cffffcc00expand|r - pet as a small icon",
  "|cffffcc00/mascota show|r - shows or hides the small frame",
  "|cffffcc00/mascota size window 120|r · |cffffcc00/mascota size pet 80|r - in % (60-160)",
  "|cffffcc00/mascota compact|r - small see-through pet frame (again: full)",
  "|cffffcc00/mascota reset|r - back to the initial size and position",
  "|cffffcc00/mascota sync|r - forces a sync with the guild",
  "Officers: |cffffcc00/mascota veto <Name>|r · |cffffcc00/mascota phrase <text>|r",
  "Officers: |cffffcc00/mascota prize <text>|r (weekly casino prize) · |cffffcc00/mascota delivered|r · |cffffcc00/mascota raid|r (close or open the addon in raids) · |cffffcc00/mascota invite|r (invite Raider rank or higher)",
}

-- comandos en ingles: se pasan a los de siempre
local CMD_EN = {
  name = "nombre", vote = "votar", veto = "vetar", epitaph = "epitafio", phrase = "frase", pet = "acariciar",
  carry = "llevar", release = "soltar", adventure = "aventura", yes = "si", gift = "regalo", treat = "trato",
  bonfire = "hoguera", grape = "uva", guildbirthday = "cumpleguild", cancel = "cancelar", boss = "jefe",
  fight = "luchar", tournament = "torneo", dice = "dados", slots = "tragaperras", challenge = "reto",
  raid = "banda", invite = "invitar", accept = "aceptar", roll = "tirar", nickname = "apodo", bet = "apostar", chips = "fichas", prize = "premio",
  delivered = "entregado", status = "estado", size = "tamaño", minimize = "minimizar", expand = "desplegar",
  show = "mostrar", recruit = "reclutar", resync = "resincronizar",
}
local ARG_EN = {
  easy = "facil", medium = "media", dangerous = "peligrosa", high = "alto", low = "bajo", seven = "siete",
  fine = "bien", hurt = "herida", dead = "muerta", attack = "atacar", heal = "curar", defend = "defender",
  cheer = "animar", ready = "listo", window = "ventana", pet = "mascota", yes = "si",
}

local function status()
  local S = ns.S
  if not S then ns.Print(L("Aún no hay datos de la mascota (¿estás en una guild?).")) return end
  local name = S.name or L("(sin nombre)")
  ns.Print(name .. " · gen. " .. S.gen .. " · " .. (ns.STAGES[S.stage] or "?") .. " · " .. L(S.status) ..
    " · XP " .. math.floor(S.xp))
  if S.stage > 0 then
    ns.Print(string.format(L("Hambre %d · Felicidad %d · Aventura %d"), math.floor(S.H + 0.5), math.floor(S.F + 0.5), math.floor(S.A + 0.5)))
  end
end

SLASH_MASCOTAGUILD1 = "/mascota"
SLASH_MASCOTAGUILD2 = "/mguild"
SLASH_GUILDHELPER1 = "/guildhelper"
SlashCmdList["GUILDHELPER"] = function(msg)
  local cmd=string.lower(ns.Trim(msg or ""))
  if cmd=="resumen" or cmd=="summary" then msg="dia" end
  return SlashCmdList["MASCOTAGUILD"](msg)
end
SlashCmdList["MASCOTAGUILD"] = function(msg)
  msg = ns.Trim(msg or "")
  local cmd, rest = string.match(msg, "^(%S+)%s*(.*)$")
  cmd = cmd and string.lower(cmd) or ""
  if CMD_EN[cmd] then cmd = CMD_EN[cmd] end
  -- palabras en ingles de los argumentos (facil/easy, atacar/attack...)
  -- (solo en los comandos con opciones fijas, para no tocar nombres de jugadores)
  local ARG_CMDS = { aventura = true, dados = true, apostar = true, luchar = true, torneo = true, ["tamaño"] = true, jefe = true }
  if ARG_CMDS[cmd] then
    rest = string.gsub(rest or "", "(%a+)", function(w) return ARG_EN[string.lower(w)] or w end)
  end
  if not ns.started then ns.Print(L("El addon aún se está cargando.")) return end
  if cmd=="dia" or cmd=="día" or cmd=="today" then ns.UI.OpenTab("midia");return end
  if cmd=="ajustes" or cmd=="settings" then ns.UI.OpenTab("ajustes");return end
  if ns.GuildOnly() then
    if cmd=="resumen" or cmd=="summary" then return end
    if cmd=="ayuda" or cmd=="help" then ns.UI.OpenTab("ayuda");return end
    if cmd=="resincronizar" then cmd="sync" end
    local tools={perf=true,prepids=true,apodo=true,invitar=true,banda=true,reset=true,raton=true,mouse=true,repaso=true,
      check=true,botin=true,loot=true,sim=true,simulador=true,importar=true,import=true,tiradas=true,rolls=true,trinkets=true,
      trinket=true,reclutar=true,sync=true,bis=true,minima=true,minversion=true,tamano=true,["tamaño"]=true,escala=true}
    if cmd~="" and not tools[cmd] then
      ns.Print(ns.lang=="en" and "Guild only · /guildhelper settings" or "Solo Guild · /guildhelper ajustes")
      return
    end
  end
  if cmd == "" then
    ns.UI.Toggle()
  elseif cmd == "resumen" or cmd == "summary" then
    ns.UI.ShowActivity(rest)
  elseif cmd == "perf" then
    rest = string.lower(rest)
    if rest == "on" then startPerf(); ns.Print("Raid ON · 30 min · /mascota perf off"); return end
    if rest == "reset" then stopPerf(); session, perfLog = nil, {}; ns.Print("Raid OFF · reset"); return end
    if rest == "off" then stopPerf() end
    if session then reportPerf(); return end
    -- medidor: lista las ultimas operaciones del addon que tardaron mas de 30 ms
    if #perfLog == 0 then ns.Print("perf: nada lento todavia (> 30 ms)") end
    for _, e in ipairs(perfLog) do ns.Print(string.format("perf: %s %.0f ms (hace %d s)%s", e.name, e.ms, math.floor(GetTime() - e.at), e.extra and (" - " .. e.extra) or "")) end
  elseif cmd == "prepids" then
    -- ids de la tabla de preparacion de raid que el juego no reconoce (pueden ser erroneos o no estar cargados aun)
    local bad = ns.PrepUnknown()
    if #bad == 0 then ns.Print("prepids: el juego reconoce todos los objetos de la preparacion de raid")
    else ns.Print("prepids: sin reconocer (" .. #bad .. "): " .. table.concat(bad, ", ")) end
  elseif cmd == "ayuda" or cmd == "help" then
    for _, l in ipairs(ns.lang == "en" and HELP_EN or HELP) do ns.Print(l) end
  elseif cmd == "nombre" then
    local ok, res = ns.ProposeName(rest)
    if ok then ns.Print(L("Has propuesto el nombre: ") .. res) else ns.Print(L("Nombre no válido: ") .. tostring(res)) end
  elseif cmd == "votar" then
    local ok, res = ns.VoteName(rest)
    if ok then ns.Print(L("Has votado por: ") .. res) else ns.Print(L("Nombre no válido.")) end
  elseif cmd == "vetar" then
    if not ns.AmOfficer() then ns.Print(L("Solo los oficiales pueden vetar nombres.")) return end
    local ok, res = ns.VetoName(rest)
    if ok then ns.Print(L("Has vetado: ") .. res) end
  elseif cmd == "epitafio" then
    if not (ns.S and ns.S.epi) then ns.Print(L("Ahora mismo no hay ningún funeral.")) return end
    if ns.ProposeEpitaph(rest) then ns.Print(L("Epitafio propuesto.")) end
  elseif cmd == "frase" then
    if not ns.AmOfficer() then ns.Print(L("Solo los oficiales pueden añadir frases.")) return end
    if ns.AddPhrase(rest) then ns.Print(L("Frase añadida.")) end
  elseif cmd == "acariciar" then
    ns.Pet()
  elseif cmd == "llevar" then
    local ok, err = ns.Carry(true)
    if ok then ns.Print(L("Te llevas a la mascota durante 1 hora (XP doble). Si mueres, 10% de que muera contigo y pierdas ") .. ns.C.BRAVE_FINE .. L(" fichas.")) else ns.Print(err) end
  elseif cmd == "soltar" then
    ns.Carry(false); ns.Print(L("Has dejado a la mascota a salvo."))
  elseif cmd == "aventura" then
    local tier = string.lower(rest or "")
    if tier == "fácil" then tier = "facil" end
    local ok, err = ns.ProposeAdventure(tier)
    if ok then ns.Print(L("Has propuesto la aventura. Los demás tienen 3 minutos para votar.")) else ns.Print(err) end
  elseif cmd == "si" or cmd == "sí" or cmd == "no" then
    if ns.VoteAdventure(cmd ~= "no") then ns.Print(L("Voto registrado.")) else ns.Print(L("No hay ninguna aventura en votación.")) end
  elseif cmd == "regalo" or cmd == "trato" or cmd == "hoguera" then
    local kind = (cmd == "regalo") and "advent" or cmd
    local ok, err = ns.EventAction(kind)
    if not ok then ns.Print(err) end
  elseif cmd == "uva" then
    local ok, res = ns.UvasEat()
    ns.Print(ok and (L("¡Uva ") .. res .. "!") or res)
  elseif cmd == "cumpleguild" then
    local ok, err = ns.SetGuildBirthday(rest)
    ns.Print(ok and L("Cumpleaños de la guild guardado.") or err)
  elseif cmd == "cancelar" then
    local ok, res = ns.CancelDuel()
    ns.Print(ok and (L("Reto a ") .. ns.Short(res.b) .. L(" cancelado.")) or res)
  elseif cmd == "jefe" then
    local arg = string.lower(rest or "")
    if arg == "si" or arg == "sí" or arg == "no" then
      local ok, err = ns.VoteBoss(arg ~= "no")
      ns.Print(ok and L("Voto registrado.") or err)
    elseif arg == "" then
      ns.UI.OpenTab("aventuras")
    else
      local ok, err = ns.ProposeBoss(arg)
      ns.Print(ok and L("Has propuesto el combate. Los demás tienen 2 minutos para votar.") or err)
    end
  elseif cmd == "luchar" then
    local map = { atacar = "atk", curar = "cur", defender = "def", animar = "ani" }
    local ok, err = ns.BossAction(map[string.lower(rest or "")] or string.lower(rest or ""))
    if not ok then ns.Print(err) end
  elseif cmd == "torneo" then
    local arg = string.lower(rest or "")
    local ok, err
    if arg == "listo" or arg == "jugar" then ok, err = ns.TourReady() else ok, err = ns.TourSignup() end
    if ok then ns.Print(arg == "" and (L("Te has apuntado al torneo (") .. ns.C.TOUR_FEE .. L(" fichas).")) or L("Listo. En cuanto tu rival también lo esté, empieza el deathroll."))
    else ns.Print(err) end
  elseif cmd == "dados" then
    local bet, choice = string.match(rest or "", "^(%d+)%s+(%S+)")
    local ok, err = ns.PlayDice(bet, choice and string.lower(choice))
    if not ok and err then ns.Print(err) end
  elseif cmd == "tragaperras" then
    local ok, err = ns.PlaySlots(string.match(rest or "", "^(%d+)"))
    if not ok and err then ns.Print(err) end
  elseif cmd == "reto" then
    local who, bet = string.match(rest or "", "^(.-)%s+(%d+)%s*$") -- el nombre puede llevar espacios
    local ok, res = ns.Challenge(who, bet)
    if ok then ns.Print(L("Has retado a ") .. ns.Short(res) .. L(" por ") .. bet .. L(" fichas.")) else ns.Print(res) end
  elseif cmd == "aceptar" then
    local ok, err = ns.AcceptDuel()
    if ok then ns.Print(L("¡Reto aceptado! Empieza tirando quien te retó.")) else ns.Print(err) end
  elseif cmd == "tirar" then
    local ok, err = ns.RollDuel()
    if not ok then ns.Print(err) end
  elseif cmd == "apodo" then
    local ok, res = ns.SetNick(rest)
    if ok then ns.Print(L("Ahora te llamas ") .. res .. ".") else ns.Print(res) end
  elseif cmd == "apostar" then
    local outcome, bet = string.match(rest or "", "^(%S+)%s+(%d+)")
    local map = { bien = "bien", herida = "herida", muerta = "muerta", muere = "muerta", ["novuelve"] = "muerta" }
    local ok, err = ns.BetAdventure(map[outcome or ""] or outcome, bet)
    if ok then ns.Print(L("Apuesta hecha.")) else ns.Print(err) end
  elseif cmd == "cluewow" then
    ns.UI.OpenTab("cluewow")
  elseif cmd == "grindr" then
    ns.UI.OpenTab("grindr")
  elseif cmd == "wowdle" then
    if rest == "" then ns.UI.OpenTab("wowdle") return end
    local ok, res = ns.WordleGuess(rest)
    if not ok then ns.Print(res) return end
    local w, word = ns.WordleState()
    local g = w.guesses[#w.guesses]
    local cols = ns.WordleColors(g, word)
    local out = {}
    for i = 1, #g do
      local hex = (cols[i] == "g") and "ff40c050" or (cols[i] == "y") and "ffe0b030" or "ff808080"
      out[i] = "|c" .. hex .. string.sub(g, i, i) .. "|r"
    end
    ns.Print("Wowdle " .. #w.guesses .. "/" .. ns.WOWDLE_TRIES .. ":  " .. table.concat(out, " ") ..
      (w.done and (w.won and L("   ¡Acertado!") or (L("   Era ") .. word)) or ""))
  elseif cmd == "crash" then
    local bet = tonumber(string.match(rest or "", "^(%d+)"))
    local ok, err
    if ns.MyCrash() then ok, err = ns.CrashCashOut() else ok, err = ns.CrashBet(bet or 10) end
    if not ok then ns.Print(err) end
  elseif cmd == "fichas" then
    local pos, n = ns.ChipRank()
    ns.Print(L("Tienes ") .. ns.Chips() .. L(" fichas · vas ") .. ns.Ord(pos) .. L(" de ") .. n .. L(" esta semana.") ..
      (ns.S and ns.S.prize and (L(" Premio: ") .. ns.S.prize) or ""))
  elseif cmd == "premio" and (rest == "quitar" or rest == "borrar" or rest == "remove") then
    local ok, err = ns.ClearPrize()
    if ok then ns.Print(L("Premio de la semana retirado.")) else ns.Print(err) end
  elseif cmd == "premio" then
    local ok, res = ns.SetPrize(rest)
    if ok then ns.Print(L("Premio de la semana: ") .. res) else ns.Print(res) end
  elseif cmd == "invitar" then
    local ok, a1, a2 = ns.InviteRaiders()
    if ok then ns.Print(L("Invitando a ") .. a1 .. L(" personas (rango ") .. a2 .. L(" o superior).")) else ns.Print(a1) end
  elseif cmd == "banda" then
    local want = (rest == "on" or rest == "si" or rest == "sí") or (rest ~= "off" and rest ~= "no" and not (ns.S and ns.S.raidLock))
    local ok, err = ns.SetRaidLock(want)
    if ok then ns.Print(want and L("Addon cerrado en banda para los demás.") or L("Addon abierto otra vez en banda.")) else ns.Print(err) end
  elseif cmd == "entregado" then
    local ok, err = ns.MarkDelivered()
    if ok then ns.Print(L("Premio marcado como entregado.")) else ns.Print(err) end
  elseif cmd == "estado" then
    status()
  elseif cmd == "tamaño" or cmd == "tamano" or cmd == "escala" then
    local what, n = string.match(rest or "", "^(%S+)%s+(%d+)")
    n = tonumber(n)
    if not what or not n then ns.Print(L("Uso: /mascota tamaño ventana 120  o  /mascota tamaño mascota 80")) return end
    if what == "ventana" then ns.UI.CreateWindow(); ns.UI.SetWinScale(n / 100)
    elseif what == "mascota" then ns.UI.SetPetScale(n / 100); ns.Print(L("Tamaño de la mascota: ") .. n .. "%")
    else ns.Print(L("Elige 'ventana' o 'mascota'.")) end
  elseif cmd == "compacto" or cmd == "compact" then
    ns.UI.SetPetCompact(not ns.UI.PetCompact())
    ns.Print(ns.UI.PetCompact() and L("Cuadro de la mascota: compacto.") or L("Cuadro de la mascota: completo."))
  elseif cmd == "reset" then
    ns.UI.ResetLayout()
  elseif cmd == "raton" or cmd == "mouse" then
    -- que marco hay debajo del raton (por si algo invisible tapa los clics). Si es de este addon, se cierra.
    local foci = {}
    if type(GetMouseFoci) == "function" then
      local ok, l = pcall(GetMouseFoci); if ok and type(l) == "table" then foci = l end
    elseif type(GetMouseFocus) == "function" then
      local ok, f = pcall(GetMouseFocus); if ok and f then foci = { f } end
    end
    if #foci == 0 then ns.Print(L("Debajo del ratón no hay ningún marco (el clic llega al juego).")) return end
    for _, f in ipairs(foci) do
      local chain, ours, top = {}, nil, f
      local cur = f
      while cur and #chain < 6 do
        local ok, nm = pcall(cur.GetName, cur)
        nm = ok and nm or nil
        chain[#chain + 1] = nm or "(sin nombre)"
        if nm and string.find(nm, "^MascotaGuild") then ours = cur end
        top = cur
        local ok2, p = pcall(cur.GetParent, cur)
        cur = ok2 and p or nil
        if cur == UIParent then break end
      end
      ns.Print(L("Debajo del ratón: ") .. table.concat(chain, " < "))
      if ours and ours.Hide then pcall(ours.Hide, ours); ns.Print(L("Era de este addon: cerrado.")) end
      if not ours and top then
        -- marcos sin nombre del addon (tarjetas de botin): se reconocen por estar dentro de uno nuestro
        local ok, p = pcall(top.GetName, top)
        if ok and p == nil and f.card and ns.GLDismiss then ns.GLDismiss(f.card.id) end
      end
    end
  elseif cmd == "repaso" or cmd == "check" then
    local ok, e = ns.RCStart(); if not ok then ns.Print(e) end
  elseif cmd == "botin" or cmd == "loot" then
    -- por que sale o no la ventanita de reparto (diagnostico)
    for _, line in ipairs(ns.LootDiag()) do ns.Print(line) end
  elseif cmd == "sim" or cmd == "simulador" then
    ns.SimExportShow()
  elseif cmd == "importar" or cmd == "import" then
    ns.UI.ShowInput(L("Importar del simulador (BiS, consumibles, encantamientos)"),
      L("Pega el texto del simulador (Ctrl+V) y pulsa Importar."), function(txt) return ns.SimImport(txt) end)
  elseif (cmd == "tiradas" or cmd == "rolls") and rest == "reset" then
    ns.UI.RollsResetPos()
    ns.Print(L("Ventana de tiradas: vuelta a su sitio (debajo de las tiradas del juego)."))
  elseif cmd == "tiradas" or cmd == "rolls" then
    -- para ver por que no se reconoce una tirada: plantillas del juego y mensajes de botin que no se entendieron
    local esc = function(t) return (string.gsub(tostring(t), "|", "!")) end
    local lines = { "rollsOn=" .. tostring(ns.RollsOn()) .. "  tiradas abiertas=" .. #ns.RollsActive(), "", "Plantillas:" }
    for _, k in ipairs({ "LOOT_ROLL_NEED", "LOOT_ROLL_GREED", "LOOT_ROLL_PASSED", "LOOT_ROLL_NEED_SELF", "LOOT_ROLL_ROLLED_NEED",
        "LOOT_ROLL_ROLLED_GREED", "LOOT_ROLL_WON", "LOOT_ROLL_ALL_PASSED" }) do
      lines[#lines + 1] = k .. " = " .. esc(_G[k])
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Mensajes no entendidos:"
    for _, m in ipairs(ns.RollsUnread()) do lines[#lines + 1] = esc(m) end
    for _, r in ipairs(ns.RollsActive()) do
      local ps = {}
      for _, nm in ipairs(r.order) do local p = r.players[nm]; ps[#ps + 1] = nm .. "=" .. tostring(p.c) .. "/" .. tostring(p.n) end
      lines[#lines + 1] = "Tirada " .. tostring(r.id) .. " " .. esc(r.link) .. ": " .. table.concat(ps, ", ")
    end
    if ns.UI and ns.UI.ShowCopy then pcall(ns.UI.ShowCopy, "Guild Helper /mascota tiradas", table.concat(lines, "\n")) end
  elseif (cmd == "trinkets" or cmd == "trinket") and (rest == "bloquear" or rest == "lock" or rest == "desbloquear" or rest == "unlock") then
    local on = (rest == "bloquear" or rest == "lock")
    ns.UI.TrinketSetLock(on)
    ns.Print(on and L("Barra de trinkets bloqueada (sin asa ni botón de cerrar). /mascota trinkets desbloquear la vuelve a dejar mover.") or L("Barra de trinkets desbloqueada: ya se puede mover y cerrar."))
  elseif (cmd == "trinkets" or cmd == "trinket") and (rest == "siempre" or rest == "always" or rest == "combate" or rest == "combat" or rest == "instancia" or rest == "instance") then
    local m = (rest == "combate" or rest == "combat") and "combate" or ((rest == "instancia" or rest == "instance") and "instancia") or nil
    ns.UI.TrinketSetShow(m)
    ns.Print(L("Barra de trinkets: se ve ") .. ((m == "combate" and L("solo en combate")) or (m == "instancia" and L("solo en mazmorras y bandas")) or L("siempre")) .. ".")
  elseif (cmd == "trinkets" or cmd == "trinket") and (rest == "menu 1" or rest == "menu 2") then
    ns.BindTrinketMenu(rest == "menu 2" and 2 or 1) -- (atajo de teclado de Bindings.xml)
  elseif (cmd == "trinkets" or cmd == "trinket") and rest == "reset" then
    ns.UI.TrinketResetPos()
    ns.Print(L("Barra de trinkets: vuelta a su sitio."))
  elseif cmd == "trinkets" or cmd == "trinket" then
    ns.UI.TrinketInit(not ns.UI.TrinketShown())
    ns.Print(ns.UI.TrinketShown() and L("Barra de trinkets: activada. Clic derecho en un trinket para cambiarlo.") or L("Barra de trinkets: desactivada."))
  elseif cmd == "minimizar" or cmd == "mini" then
    ns.UI.SetMini(true)
  elseif cmd == "desplegar" then
    ns.UI.SetMini(false)
  elseif cmd == "mostrar" then
    ns.UI.TogglePet()
  elseif cmd == "reclutar" then
    local arg = string.lower(rest or "")
    local cfg = ns.RecruitCfg()
    if arg == "on" or arg == "activar" then cfg.on = true; ns.Print(L("Anuncio de reclutamiento activado (cada ") .. cfg.every .. " min).")
    elseif arg == "off" or arg == "desactivar" then cfg.on = false; ns.Print(L("Anuncio de reclutamiento desactivado."))
    else ns.UI.OpenTab("reclutar") end
  elseif cmd == "resincronizar" then
    local ok, err = ns.Resync()
    ns.Print(ok and L("Datos borrados de este PC. Pidiéndolo todo a la guild otra vez (tarda unos minutos)...") or err)
  elseif cmd == "sync" then
    ns.Flush()
    ns.Comm.SendSummary()
    ns.Print(L("Sincronizando con la guild..."))
  elseif cmd == "modelos" then
    local pg, zm = string.match(rest or "", "^(%d+)%s*([%d%.]*)")
    ns.UI.ModelTest(tonumber(pg), tonumber(zm))
  elseif cmd == "huella" then
    -- diagnostico para comparar con otro jugador cuando "ve otra mascota": mismos numeros = mismos datos
    local g = ns.G()
    if not g then ns.Print("estado: sin datos de guild") return end
    local C = ns.C
    local G = math.floor(GetServerTime() / C.STEP) * C.STEP - C.STEP
    local list = ns.SortedRecords(g, g.snap and g.snap.day or 0)
    -- /mascota huella <nombre> [desde hasta]: detalle de un autor (grupos de 25 registros, o uno a uno en un tramo)
    local q, f1, f2 = string.match(rest or "", "^(%S+)%s*(%d*)%s*(%d*)")
    if q then
      q = string.lower(q)
      local mine = {}
      for _, r in ipairs(list) do
        if r.t <= G then
          local nm = string.lower(tostring(ns.Short(r.a) or r.a))
          if string.find(nm, q, 1, true) then mine[#mine + 1] = r end
        end
      end
      if #mine == 0 then ns.Print("huella: nadie llamado " .. q) return end
      table.sort(mine, function(x, y) if x.a ~= y.a then return x.a < y.a end return x.s < y.s end)
      local lo, hi = tonumber(f1), tonumber(f2)
      local out, line, bucket, bn, ba, blo, bhi = {}, "", {}, 0, nil, nil, nil
      local function flush()
        if ba and #bucket > 0 then
          local it = tostring(ns.Short(ba) or ba):sub(1, 8) .. " " .. blo .. "-" .. bhi .. "/" .. (ns.Hash(table.concat(bucket, "|")) % 10000) .. "   "
          if #line + #it > 190 then out[#out + 1] = line line = "" end
          line = line .. it
        end
        bucket, bn, blo, bhi = {}, 0, nil, nil
      end
      for _, r in ipairs(mine) do
        if lo and hi then
          if r.s >= lo and r.s <= hi then
            local pl = tostring(g.recs[r.id])
            local it = r.s .. ":" .. r.k .. "/" .. (ns.Hash(pl) % 10000) .. " " .. string.sub(pl, 1, 28) .. "   "
            if #line + #it > 190 then out[#out + 1] = line line = "" end
            line = line .. it
          end
        else
          if ba ~= r.a then flush() ba = r.a end
          bucket[#bucket + 1] = r.s .. "=" .. tostring(g.recs[r.id])
          blo = blo or r.s
          bhi = r.s
          bn = bn + 1
          if bn >= 25 then flush() end
        end
      end
      if not (lo and hi) then flush() end
      out[#out + 1] = line
      ns.Print("huella de " .. q .. (lo and hi and (" " .. lo .. "-" .. hi) or " (grupos de 25)") .. ":")
      for _, l in ipairs(out) do ns.Print("  " .. l) end
      return
    end
    local upto, kinds, ids = {}, {}, {}
    for _, r in ipairs(list) do
      if r.t <= G then
        upto[#upto + 1] = r
        local k = kinds[r.k]
        if not k then k = { n = 0, ids = {} } kinds[r.k] = k end
        k.n = k.n + 1
        k.ids[#k.ids + 1] = r.id .. "=" .. tostring(g.recs[r.id])
        ids[#ids + 1] = r.id .. "=" .. tostring(g.recs[r.id])
      end
    end
    ns.Print("estado v" .. ns.VERSION .. " proto " .. ns.PROTO .. " · hasta " .. G .. " · registros " .. #upto ..
      " (snapshot " .. tostring(g.snap and g.snap.count or 0) .. ", dia " .. tostring(g.snap and g.snap.day or 0) .. ", hash " .. tostring(g.snap and g.snap.hash or 0) .. ")" ..
      " · todos: " .. (ns.Hash(table.concat(ids, "|")) % 1000000))
    local names = {}
    for k in pairs(kinds) do names[#names + 1] = k end
    table.sort(names)
    local parts = {}
    for _, k in ipairs(names) do parts[#parts + 1] = k .. ":" .. kinds[k].n .. "/" .. (ns.Hash(table.concat(kinds[k].ids, "|")) % 10000) end
    ns.Print("por tipo: " .. table.concat(parts, "  "))
    -- por autor: cuantos registros tiene cada jugador y la huella de sus ids y textos (para ver de quien es el que falta)
    local au, an = {}, {}
    for _, r in ipairs(upto) do
      local x = au[r.a]
      if not x then x = { n = 0, ids = {}, lo = r.s, hi = r.s } au[r.a] = x an[#an + 1] = r.a end
      x.n = x.n + 1
      x.ids[#x.ids + 1] = r.id .. "=" .. tostring(g.recs[r.id])
      if r.s < x.lo then x.lo = r.s end
      if r.s > x.hi then x.hi = r.s end
    end
    table.sort(an)
    local ap, aline = {}, ""
    for _, a2 in ipairs(an) do
      local x = au[a2]
      local item = tostring(ns.Short(a2) or a2):sub(1, 10) .. " " .. x.n .. " (" .. x.lo .. "-" .. x.hi .. ")/" .. (ns.Hash(table.concat(x.ids, "|")) % 10000) .. "   "
      if #aline + #item > 200 then ap[#ap + 1] = aline aline = "" end
      aline = aline .. item
    end
    ap[#ap + 1] = aline
    ns.Print("ids repetidos con otro contenido desde que entraste: " .. tostring(ns.idConflicts or 0))
    for _, l in ipairs(ns.idConflictLast or {}) do ns.Print("  " .. l) end
    ns.Print("por autor (nombre registros (desde-hasta)/huella):")
    for _, l in ipairs(ap) do ns.Print("  " .. l) end
    local S
    if g.snap then S = ns.DeepCopy(g.snap.state) elseif #upto > 0 then S = ns.Sim.NewState(upto[1].t) end
    if S and S.t <= G then
      ns.Sim.Run(S, upto, G)
      S.t = nil
      local keys = {}
      for k in pairs(S) do keys[#keys + 1] = tostring(k) end
      table.sort(keys)
      local out, line = {}, ""
      for _, k in ipairs(keys) do
        local v = S[k]
        if v == nil then v = S[tonumber(k)] end
        local item = k .. "=" .. (ns.Hash(ns.Serialize(v)) % 10000) .. "  "
        if #line + #item > 200 then out[#out + 1] = line line = "" end
        line = line .. item
      end
      out[#out + 1] = line
      ns.Print("estado de la mascota por campo (compara con otro jugador):")
      for _, l in ipairs(out) do ns.Print("  " .. l) end
      if type(S.xp) == "number" then ns.Print("  xp " .. S.xp) end
    end
  elseif cmd == "bis" and (rest == "aqui" or rest == "aquí" or rest == "here") then
    ns.BisHereCheck(true)
  elseif cmd == "minima" or cmd == "minversion" then
    local v = string.match(rest or "", "^(%S+)")
    if not v then
      ns.Print(L("Versión mínima de la guild: ") .. tostring(ns.MinVerActive() or L("ninguna")) .. (ns.ReadOnly() and L(" (la tuya es más antigua: solo lectura)") or ""))
    else
      local ok, err = ns.SetMinVer((v ~= "off" and v ~= "no" and v ~= "0") and v or nil)
      if ok then ns.Print(L("Versión mínima: ") .. tostring(ns.MinVerActive() or L("ninguna"))) else ns.Print(err) end
    end
  elseif cmd == "debug" then
    local lines, realPrint = {}, ns.Print
    ns.Print = function(m) lines[#lines + 1] = tostring(m); realPrint(m) end
    local okD, errD = pcall(function()
    ns.debug = not ns.debug
    local g = ns.G()
    local n = 0
    if g then for _ in pairs(g.recs) do n = n + 1 end end
    local h, l, p = ns.Comm.QueueSizes()
    ns.Print("debug " .. (ns.debug and "on" or "off") .. " · v" .. ns.VERSION .. " · yo: " .. tostring(ns.MyName()) .. " (" .. tostring(ns.Me()) .. ") · registros: " .. n ..
      " · snapshot día: " .. tostring(g and g.snap and g.snap.day or 0) .. " · cola: " .. h .. "/" .. l .. "/" .. p)
    local th, tl = ns.Comm.QueueTypes()
    ns.Print("  cola urgente: " .. (th ~= "" and th or "vacia") .. " · cola de fondo: " .. (tl ~= "" and tl or "vacia"))
    local qs, qa = ns.Comm.QueueSources()
    ns.Print("  quien llena la cola de fondo ahora: " .. (qs ~= "" and qs or "nadie") .. " · metido desde que entré: " .. (qa ~= "" and qa or "nada") ..
      " · empujes ahorrados (ya los mandó otro): " .. (ns.Comm.skippedDup or 0) .. " · peticiones no atendidas (tope): " .. (ns.Comm.servedRefused or 0))
    ns.Print("envio: ultimo resultado " .. tostring(ns.Comm.lastRes) .. " · descartados por bloqueo: " .. (ns.Comm.dropped or 0) ..
      " · combate: " .. tostring(InCombatLockdown() and true or false))
    local memKB
    pcall(function()
      if UpdateAddOnMemoryUsage then UpdateAddOnMemoryUsage() end
      local f = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
      if f then memKB = f("MascotaGuild") end
    end)
    ns.Print("  memoria del addon: " .. (memKB and string.format("%.1f MB", memKB / 1024) or "?") ..
      " · ultimo recalculo: " .. tostring(ns.lastRecomputeMs or "?") .. " ms (" .. tostring(ns.lastRecomputeN or 0) .. " registros aplicados)")
    local ncp, how = ns.CheckpointInfo()
    ns.Print("  ultimo recalculo: " .. tostring(how) .. " · puntos de control: " .. ncp .. " · registros sin entender: " .. tostring((ns.G() or {}).unkN or 0) .. " · guardados para reenviar: " .. tostring((ns.G() or {}).oldN or 0) ..
      " · version minima: " .. tostring(ns.MinVerActive() or "-") .. (ns.ReadOnly() and " (solo lectura)" or ""))
    local miss, total = ns.Comm.SyncMissing()
    ns.Print("sync: faltan " .. miss .. " de " .. total .. " · resumen recibido: " .. tostring(ns.Comm.gotSummary and true or false) ..
      " · modo guild: " .. tostring(ns.Comm.whisperBad and true or false))
    local rj = ns.rejects
    if rj and (rj.parse > 0 or rj.futuro > 0) then
      ns.Print("registros de otros no guardados: no validos " .. rj.parse .. " · con hora en el futuro " .. rj.futuro)
      for _, l in ipairs(rj.last) do ns.Print("  " .. l) end
    end
    local ov = ns.Comm.oversize
    if ov and (ov.full or 0) > 0 then
      ns.Print("mensajes mios perdidos por cola llena: " .. ov.full)
    end
    if ov and ov.n > 0 then
      ns.Print("mensajes mios descartados por largos (mas de 255 bytes): " .. ov.n)
      for _, l in ipairs(ov.last) do ns.Print("  " .. l) end
    end
    for _, d in ipairs(ns.Comm.SyncDetail(5)) do
      ns.Print("  falta de " .. tostring(ns.Short(d.a) or d.a) .. ": ellos " .. d.remote .. " · yo " .. d.mine .. " (faltan " .. d.miss .. ")")
    end
    if ns.S then
      for _, d in pairs(ns.S.duels) do
        ns.Print("duelo: " .. ns.Short(d.a) .. " -> " .. ns.Short(d.b) .. " · " .. d.bet .. " fichas · " .. d.state ..
          (d.turn and (" · turno " .. d.turn) or ""))
      end
    end
    end)
    ns.Print = realPrint
    if not okD then ns.Print(tostring(errD)) end
    -- todo en una ventana con el texto ya seleccionado: Ctrl+C y se pega donde quieras
    if ns.UI and ns.UI.ShowCopy then pcall(ns.UI.ShowCopy, "Guild Helper /mascota debug", table.concat(lines, "\n")) end
  else
    for _, l in ipairs(HELP) do ns.Print(l) end
  end
end
