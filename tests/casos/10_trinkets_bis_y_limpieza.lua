-- 10_trinkets_bis_y_limpieza (sacado de run.lua en la 1.60.0)
-- 103: barra de trinkets: bloqueo, cerrar y cuando se ve
local _ = (function()
  print("103. barra de trinkets: bloqueo y visibilidad")
  local n, env = eva.ns, eva.env
  local U = n.UI
  local drv
  env.RegisterStateDriver = function(f, k, v) drv = v end
  env.UnregisterStateDriver = function() drv = nil end
  local inInst = false
  env.IsInInstance = function() return inInst end
  U.TrinketInit(true)
  local f = U.TrinketFrame()
  check(f and f:IsShown(), "la barra se ve")
  U.TrinketSetLock(true)
  check(U.TrinketLocked() and not f.grip:IsShown() and not f.close:IsShown(), "bloqueada: sin asa ni boton de cerrar")
  U.TrinketSetLock(false)
  check(f.grip:IsShown() and f.close:IsShown(), "desbloqueada: vuelven el asa y el boton")
  U.TrinketSetShow("combate")
  check(drv == "[combat] show; hide", "solo en combate: lo lleva el juego (" .. tostring(drv) .. ")")
  U.TrinketSetShow("instancia")
  check(drv == nil and not f:IsShown(), "solo en mazmorras: fuera de ellas no se ve")
  inInst = true; U.TrinketApply()
  check(f:IsShown(), "y dentro si")
  U.TrinketSetShow(nil)
  local ok = pcall(function() n.UI.OpenTab("ajustes"); n.UI.RefreshWindow() end)
  check(ok, "Ajustes con las opciones de la barra se pinta bien")
  f.close._scripts.OnClick(f.close)
  check(not U.TrinketShown() and not f:IsShown(), "el boton de cerrar la apaga")
  H.Slash(eva, "trinkets bloquear"); check(U.TrinketLocked(), "/mascota trinkets bloquear")
  H.Slash(eva, "trinkets desbloquear"); check(not U.TrinketLocked(), "/mascota trinkets desbloquear")
  env.RegisterStateDriver, env.UnregisterStateDriver, env.IsInInstance = nil, nil, nil
end)()

-- 104: aviso por susurro a versiones viejas, comparacion por jugador y memoria en el debug
local _ = (function()
  print("104. aviso a versiones viejas")
  for _, cl in ipairs({ ana, beto, caro }) do if not cl.online then H.Login(cl) end end
  H.Settle(30)
  local sent = {}
  for _, cl in ipairs({ ana, beto, caro }) do
    cl.env.SendChatMessage = function(msg, chan, _, to) sent[#sent + 1] = { from = cl.name, msg = msg, chan = chan, to = to } end
    local C = cl.ns.Comm
    C.peers["Player-4184-0FFFFFFF"] = { ver = "1.50.4", proto = cl.ns.PROTO, t = cl.env.GetTime() }
    C.peerName["Player-4184-0FFFFFFF"] = "Viejo Gomez-Forever"
  end
  local a = ana.ns.WarnOldVersions()
  local b = beto.ns.WarnOldVersions()
  local c = caro.ns.WarnOldVersions()
  check(a == 1 and b == 0 and c == 0, "solo avisa un oficial (" .. tostring(a) .. "/" .. tostring(b) .. "/" .. tostring(c) .. ")")
  check(sent[1] and sent[1].chan == "WHISPER" and sent[1].to == "Viejo-Gomez" and string.find(sent[1].msg, "1.50.4", 1, true), "por susurro, con su version")
  check(not string.find(sent[1] and sent[1].msg or "", "|", 1, true), "el susurro no lleva codigos de color")
  check(ana.ns.WarnOldVersions() == 0, "una vez al dia")
  ana.ns.db.oldWarnOff = true
  ana.ns.Comm.peers["Player-4184-0FFFFFFE"] = { ver = "1.40.0", proto = ana.ns.PROTO, t = ana.env.GetTime() }
  ana.ns.Comm.peerName["Player-4184-0FFFFFFE"] = "Otro Viejo-Forever"
  check(ana.ns.WarnOldVersions() == 0, "se puede apagar")
  ana.ns.db.oldWarnOff = nil
  check(ana.ns.IsOldVersion("1.55.0") and not ana.ns.IsOldVersion(ana.ns.VERSION), "que version cuenta como vieja")
  for _, cl in ipairs({ ana, beto, caro }) do
    cl.ns.Comm.peers["Player-4184-0FFFFFFF"] = nil; cl.ns.Comm.peers["Player-4184-0FFFFFFE"] = nil
    cl.env.SendChatMessage = nil
  end
  -- comparacion exacta con cada jugador
  H.Settle(400)
  local tl, il = eva.ns.Comm.PeerDiff(ana.guid)
  check(tl ~= nil, "la pestana Tu sabe cuanto le falta a cada uno (" .. tostring(tl) .. "/" .. tostring(il) .. ")")
  local ok = pcall(function() eva.ns.UI.OpenTab("perfil"); eva.ns.UI.RefreshWindow() end)
  check(ok, "la lista de sincronizacion se pinta")
  check(eva.ns.lastRecomputeMs ~= nil, "se mide lo que tarda el recalculo")
end)()

-- 105: lo que te falta de tu BiS en la mazmorra en la que estas
local _ = (function()
  print("105. BiS: que me falta de aqui")
  local n, env = eva.ns, eva.env
  local spec = n.MySpec()
  check(n.SetBis(spec, 8, 16711), "pongo en los pies un objeto de Scholomance")
  H.Settle(10)
  local owned = false
  env.GetInventoryItemID = function(_, slot) return (owned and slot == 8) and 16711 or nil end
  env.GetItemCount = function() return 0 end
  env.IsInInstance = function() return true, "party" end
  env.GetInstanceInfo = function() return "Scholomance", "party", 1, "", 5, 0, false, 289 end
  local here = n.BisMissingHere(289)
  local found
  for _, e in ipairs(here) do if e.id == 16711 then found = e end end
  check(found and found.boss == "Rattlegore", "en Scholomance (289) sale el objeto y su jefe")
  check(#n.BisMissingHere(329) == 0 or not (function() for _, e in ipairs(n.BisMissingHere(329)) do if e.id == 16711 then return true end end end)(), "en Stratholme no sale")
  local printed = {}
  local p0 = n.Print
  n.Print = function(m) printed[#printed + 1] = tostring(m) end
  n.BisHereCheck(true)
  H.Settle(2)
  n.Print = p0
  local all = table.concat(printed, "\n")
  check(string.find(all, "Rattlegore", 1, true) ~= nil, "el aviso del chat lo dice")
  owned = true
  local still = false
  for _, e in ipairs(n.BisMissingHere(289)) do if e.id == 16711 then still = true end end
  check(not still, "si ya lo llevas, no sale")
  owned = false
  local ok = pcall(function() n.UI.OpenTab("bis"); n.UI.RefreshWindow() end)
  check(ok, "la pestana BiS con lo que falta por mazmorra se pinta")
  n.SetBis(spec, 8, 0); H.Settle(5)
  env.GetInventoryItemID, env.GetItemCount, env.IsInInstance, env.GetInstanceInfo = nil, nil, nil, nil
end)()

-- 106: el addon no crea variables globales por error (solo sus datos guardados, sus comandos y sus ventanas con nombre)
local _ = (function()
  print("106. variables globales")
  local bad = {}
  for _, cl in ipairs({ ana, eva }) do
    if cl.env and cl.envBase then
      for k in pairs(cl.env) do
        if not cl.envBase[k] and type(k) == "string" and not (k == "MascotaGuildDB" or k == "MascotaGuildCharDB" or
            string.find(k, "^SLASH_") or string.find(k, "^MascotaGuild") or k == "BINDING_HEADER_MASCOTAGUILD" or string.find(k, "^BINDING_NAME_")) then
          bad[k] = true
        end
      end
    end
  end
  local list = {}
  for k in pairs(bad) do list[#list + 1] = k end
  table.sort(list)
  if #list > 0 then print("     globales: " .. table.concat(list, ", ")) end
  check(#list == 0, "sin globales accidentales (" .. #list .. ")")
end)()

-- 107: en la simulacion, todo recorrido sin orden (pairs) o se ordena despues o dice por que el orden da igual
local _ = (function()
  print("107. determinismo de Sim.lua")
  local root = arg and arg[1] or ".."
  local fh = io.open(root .. "/Sim.lua", "r")
  local lines = {}
  for l in fh:lines() do lines[#lines + 1] = l end
  fh:close()
  local bad = {}
  for i, l in ipairs(lines) do
    local code = string.gsub(l, "%-%-.*$", "")
    if string.find(code, "%f[%w_]pairs%(") then
      local sorted = false
      for j = i + 1, math.min(#lines, i + 3) do if string.find(lines[j], "table.sort", 1, true) then sorted = true end end
      if not sorted and not string.find(l, "orden indiferente", 1, true) then bad[#bad + 1] = i end
    end
  end
  if #bad > 0 then print("     lineas: " .. table.concat(bad, ", ")) end
  check(#bad == 0, "ningun pairs() sin ordenar ni justificar en Sim.lua (" .. #bad .. ")")
end)()


-- 108: version de los datos guardados: las conversiones se aplican una vez y en orden
local _ = (function()
  print("108. version de los datos guardados")
  local n = eva.ns
  check(n.db.schema == n.DB_SCHEMA, "los datos guardados estan en la version actual (" .. tostring(n.db.schema) .. ")")
  local db = { guilds = { x = { recs = {}, unk = { ["a#1"] = { p = "x", t = 0 }, ["a#2"] = { p = "y", t = 0 } }, unkN = 7 } } }
  local cdb = {}
  n.MigrateDB(db, cdb)
  check(db.schema == n.DB_SCHEMA and db.guilds.x.unkN == 2 and type(db.guilds.x.contig) == "table" and type(cdb.zones) == "table",
    "unos datos viejos se ponen al dia")
  local calls = 0
  local saved = n.DB_MIGRATIONS[1]
  n.DB_MIGRATIONS[1] = function(...) calls = calls + 1; return saved(...) end
  n.MigrateDB(db, cdb)
  n.DB_MIGRATIONS[1] = saved
  check(calls == 0, "y no se vuelven a convertir")
end)()

-- 109: la mascota ya no lleva circulo de color detras (ni en la ventanita ni minimizada)
local _ = (function()
  print("109. sin circulo detras de la mascota")
  local ok = pcall(function() eva.ns.UI.RefreshPet() end)
  check(ok, "la ventanita de la mascota se pinta")
  local pet = eva.ns.UI.PetFrameForTests and eva.ns.UI.PetFrameForTests()
  check(pet and pet.ring and not pet.ring:IsShown(), "sin circulo en la ventanita")
  local mini = eva.ns.UI.MiniFrameForTests and eva.ns.UI.MiniFrameForTests()
  check(mini and mini.ring and not mini.ring:IsShown(), "sin circulo en la minimizada")
end)()

-- 110: alguien que instala el addon por primera vez: su nombre va antes que todo lo que hizo mientras cargaba
local _ = (function()
  print("110. jugador nuevo: el nombre antes que sus registros")
  if not ana.online then H.Login(ana) end
  H.Settle(30)
  local nAlb = #S(ana).album
  local lola = H.Client("Lola Vega", 3)
  H.Login(lola)
  -- antes de estar lista: lo que haga se guarda con su hora y se manda despues
  quests(lola, 45); lola.ns.Flush()
  H.Settle(5)
  quests(lola, 5); lola.ns.Flush()
  H.Settle(400)
  local g = lola.ns.G()
  local me = lola.ns.Me()
  local tI, tMin
  for id, p in pairs(g.recs) do
    if string.sub(id, 1, #me + 1) == me .. "#" then
      local t = lola.ns.RecTime(p)
      if string.sub(p, 1, 2) == "I;" then tI = t elseif t and (not tMin or t < tMin) then tMin = t end
    end
  end
  check(tI and tMin and tI < tMin, "su registro de nombre va antes que el resto (" .. tostring(tI) .. " < " .. tostring(tMin) .. ")")
  check(S(ana).names[me] == "Lola Vega", "los demas la conocen por su nombre")
  local bad
  for i = nAlb + 1, #S(ana).album do
    local x = S(ana).album[i].x or ""
    if string.find(x, "Alguien", 1, true) then bad = x end
  end
  check(not bad, "y ningun aviso nuevo sale como 'Alguien' (" .. tostring(bad) .. ")")
  -- quien ya tenia el nombre detras (versiones anteriores): al entrar lo vuelve a mandar con la hora de antes
  local s0 = (g.maxSeq[me] or 0) + 1
  lola.ns.StoreRecord(me .. "#" .. s0, "I;" .. lola.ns.Num(lola.env.GetServerTime() + 5) .. ";Lola Vega;" .. lola.ns.AccountId(), false)
  local early = {}
  for id, p in pairs(g.recs) do if string.sub(id, 1, #me + 1) == me .. "#" and string.sub(p, 1, 2) == "I;" then early[#early + 1] = id end end
  for _, id in ipairs(early) do if id ~= me .. "#" .. s0 then g.recs[id] = nil; lola.ns.parseCache[id] = nil end end
  g.idFix = nil
  check(lola.ns.FixLateIdentity(), "con el nombre detras, lo vuelve a mandar antes")
  check(not lola.ns.FixLateIdentity(), "solo una vez")
  H.Logout(lola)
end)()

-- 111: mensajes basura (cualquiera con el addon puede mandar lo que quiera): el addon nunca da error
local _ = (function()
  print("111. mensajes basura")
  local n = eva.ns
  local C = n.Comm
  local ALPHA = { "", "0", "1", "-1", "99999999999999999999", "1e308", "nan", "x", "Player-4184-0A1B2C3D", "Player-1-X",
    ";", "=", ",", "#", ":", "~", "|", "%", "1=2", "a#1", "1.2.3", "ñ", string.rep("z", 200), "C;1;2", "I;1;Nombre;1",
    "s1.2.3", "r1", "999:abc", "5:abc", "z" }
  local KINDS = { "R", "S", "D", "Q", "P", "K", "B", "N", "Z", "V", "X", "", "RR", "L", "C" }
  local seed = 12345
  local function rnd(m) seed = (seed * 1103515245 + 12345) % 2147483648; return (seed % m) + 1 end
  local errors, first = 0, nil
  for i = 1, 4000 do
    local parts = { KINDS[rnd(#KINDS)] }
    for _ = 1, rnd(11) - 1 do parts[#parts + 1] = ALPHA[rnd(#ALPHA)] end
    local text = string.sub(table.concat(parts, ";"), 1, 255)
    local chan = (rnd(2) == 1) and "GUILD" or "WHISPER"
    local ok, err = pcall(C.OnMessage, text, chan, "Malo" .. rnd(5) .. "-Forever")
    if not ok then errors = errors + 1; first = first or (text .. " -> " .. tostring(err)) end
    if i % 500 == 0 then
      local ok2, err2 = pcall(H.Settle, 2)
      if not ok2 then errors = errors + 1; first = first or ("(al seguir) " .. tostring(err2)) end
    end
  end
  if first then print("     primero: " .. first) end
  check(errors == 0, "4000 mensajes basura sin un solo error (" .. errors .. ")")
  -- registros basura guardados como si vinieran de otro
  local rerr = 0
  for i = 1, 500 do
    local p = KINDS[rnd(#KINDS)] .. ";" .. ALPHA[rnd(#ALPHA)] .. ";" .. ALPHA[rnd(#ALPHA)] .. ";" .. ALPHA[rnd(#ALPHA)]
    local ok = pcall(n.StoreRecord, "Player-4184-0FA22" .. rnd(9) .. "#" .. i, p, true)
    if not ok then rerr = rerr + 1 end
  end
  local ok3 = pcall(function() n.Recompute(); H.Settle(10) end)
  check(rerr == 0 and ok3, "y registros basura tampoco (" .. rerr .. ")")
  H.Settle(600, 2)
  local list = {}
  for _, cl in pairs(H.world.clients) do if cl.online then list[#list + 1] = cl end end
  check(allEqual(H.Hashes(list)), "despues todos siguen viendo la misma mascota")
end)()

-- 112: tope total de peticiones atendidas (aunque las pidan muchos personajes distintos)
local _ = (function()
  print("112. tope de peticiones")
  local C = eva.ns.Comm
  local r0 = C.servedRefused or 0
  local me = eva.ns.Me()
  for i = 1, 60 do C.OnMessage("N;" .. me .. ";1;5", "WHISPER", "Pesado" .. i .. "-Forever") end
  check((C.servedRefused or 0) > r0, "con 60 peticiones seguidas de 60 personajes, parte se ignora (" .. ((C.servedRefused or 0) - r0) .. ")")
  H.Settle(60)
  check(C.ServeOK(10), "al rato se vuelve a atender")
end)()

-- 113: tiradas de botin: quien elige Necesidad, Codicia o Pasar (leido del chat de botin, en cualquier idioma)
local _ = (function()
  print("113. tiradas de botin")
  local n, env = eva.ns, eva.env
  local G = _G
  G.LOOT_ROLL_NEED = "%s ha seleccionado Necesidad para: %s"
  G.LOOT_ROLL_GREED = "%s ha seleccionado Codicia para: %s"
  G.LOOT_ROLL_PASSED = "%s ha pasado de: %s"
  G.LOOT_ROLL_NEED_SELF = "Has seleccionado Necesidad para: %s"
  G.LOOT_ROLL_ROLLED_NEED = "Tirada de Necesidad: %1$d para %2$s por %3$s"
  G.LOOT_ROLL_ROLLED_GREED = "Tirada de Codicia - %d para %s por %s"
  G.LOOT_ROLL_WON = "%s gana: %s"
  G.LOOT_ROLL_ALL_PASSED = "Todos han pasado de: %s"
  n.RollsResetPatterns()
  local link = "|cff0070dd|Hitem:16711::::::::60:::::|h[Botas Oficioscuro]|h|r"
  local link2 = "|cff1eff00|Hitem:12345::::::::60:::::|h[Cosa verde]|h|r"
  local saved = { env.GetLootRollItemLink, env.GetNumGroupMembers, env.UnitExists, env.UnitName }
  env.GetLootRollItemLink = function(id) return id == 1 and link or link2 end
  env.GetNumGroupMembers = function() return 3 end
  env.UnitExists = function(u) return u == "party1" or u == "party2" end
  env.UnitName = function(u) return ({ player = "Eva Luz", party1 = "Ana Ruiz", party2 = "Beto Sol" })[u] end
  local r = n.ParseLootRollMsg("Tirada de Necesidad: 87 para " .. link .. " por Ana Ruiz-Forever")
  check(r and r.kind == "roll" and r.num == 87 and r.name == "Ana Ruiz" and r.item == link, "lee una tirada con el orden cambiado (%1$d...)")
  check(n.RollsOn(), "viene activada de serie")
  -- apagado: no hace nada
  n.db.rollsOn = false
  n.RollsStart(1, 60000)
  check(#n.RollsActive() == 0, "apagado no sigue nada")
  n.db.rollsOn = true
  n.RollsStart(1, 60000); n.RollsStart(2, 60000)
  n.RollsOnLoot("Ana Ruiz-Forever ha seleccionado Necesidad para: " .. link)
  n.RollsOnLoot("Has seleccionado Necesidad para: " .. link)
  n.RollsOnLoot("Beto Sol ha pasado de: " .. link)
  n.RollsOnLoot("Ana Ruiz ha seleccionado Codicia para: " .. link2)
  local rp = n.UI.RollsPanelForTests()
  local txt = rp and rp.txt:GetText() or ""
  check(rp and rp:IsShown(), "sale el panel")
  check(string.find(txt, "Ana Ruiz  |cff40d040Necesidad", 1, true) and string.find(txt, "Beto Sol  |cff909090Pasar", 1, true), "cada uno con lo que eligio")
  check(string.find(txt, "Beto Sol  |cff606060...", 1, true) ~= nil, "y quien aun no ha elegido en la otra tirada")
  n.RollsOnLoot("Tirada de Necesidad: 87 para " .. link .. " por Ana Ruiz-Forever")
  n.RollsOnLoot("Tirada de Necesidad: 12 para " .. link .. " por Eva Luz")
  n.RollsOnLoot("Ana Ruiz gana: " .. link)
  txt = rp.txt:GetText()
  check(string.find(txt, "Necesidad|r  |cffffffff87|r", 1, true) and string.find(txt, "gana Ana Ruiz", 1, true), "con su numero y quien gana")
  check(select(2, string.gsub(txt, "\n", "\n")) >= 5, "una fila por persona")
  -- el historial del juego da la eleccion y el numero aunque el chat no lo diga
  env.C_LootHistory = { GetAllEncounterInfos = function() return { { encounterID = 9 } } end,
    GetSortedDropsForEncounter = function() return { { itemHyperlink = link2, rollInfos = {
      { playerName = "Eva Luz", state = 3, roll = 42 }, { playerName = "Ana Ruiz-Forever", state = 3, roll = 77, isWinner = true } } } } end }
  n.RollsFromHistory()
  n.UI.RollsPaint(n.RollsActive())
  txt = rp.txt:GetText()
  check(string.find(txt, "Eva Luz  |cffffd040Codicia|r  |cffffffff42|r", 1, true) and string.find(txt, "77|r  |cffffd040<< ", 1, true), "lee el historial de botin (eleccion, numero y quien gana)")
  env.C_LootHistory = nil
  n.RollsActive()[2].winner = nil -- (en el juego el ganador solo llega al final; aqui se sigue probando la tirada)
  -- cliente moderno: prefijo |HlootHistory:%d|h[Botin]|h: y nombre como enlace de jugador
  G.LOOT_ROLL_NEED = "|HlootHistory:%d|h[Botin]|h: %s ha seleccionado Necesidad para: %s"
  G.LOOT_ROLL_ROLLED_GREED = "|HlootHistory:%d|h[Botin]|h: Tirada de Codicia - %d para %s por %s"
  n.RollsResetPatterns()
  local m1 = n.ParseLootRollMsg("|HlootHistory:7|h[Botin]|h: |Hplayer:Beto Sol-Forever|h[Beto Sol]|h ha seleccionado Necesidad para: " .. link2)
  check(m1 and m1.kind == "choice" and m1.choice == "need" and m1.name == "Beto Sol" and m1.item == link2, "lee el formato del cliente moderno (prefijo y enlace de jugador)")
  local m2 = n.ParseLootRollMsg("|HlootHistory:7|h[Botin]|h: Tirada de Codicia - 55 para " .. link2 .. " por Beto Sol")
  check(m2 and m2.kind == "roll" and m2.num == 55 and m2.name == "Beto Sol", "y su tirada con el numero bueno (no el del prefijo)")
  n.RollsOnLoot("|HlootHistory:7|h[Botin]|h: |Hplayer:Beto Sol-Forever|h[Beto Sol]|h ha seleccionado Necesidad para: " .. link2)
  check(string.find(rp.txt:GetText(), "Beto Sol  |cff40d040Necesidad", 1, true) ~= nil, "y sale en el panel")
  n.RollsOnLoot("mensaje raro con " .. link2)
  check(n.RollsUnread()[#n.RollsUnread()] == "mensaje raro con " .. link2, "guarda lo que no entiende para /mascota tiradas")
  check(pcall(env.SlashCmdList["MASCOTAGUILD"], "tiradas"), "/mascota tiradas sin error")
  -- el mismo jugador escrito distinto no sale dos veces
  n.RollsOnLoot("Tirada de Codicia - 31 para " .. link2 .. " por ana ruiz-OtroReino")
  local plain = string.lower(string.gsub(string.gsub(rp.txt:GetText(), "|c%x%x%x%x%x%x%x%x", ""), "|r", ""))
  local cnt = select(2, string.gsub(plain, "\n   ana ruiz", ""))
  check(cnt == 2, "sin nombres repetidos (una vez por tirada) " .. cnt)
  check(n.RollsCanonName(G.YOU or "You") == "Eva Luz" or G.YOU == nil, "'Tu' es uno mismo")
  check(n.RollsCanonName("Beto-Sol") == "Beto Sol" and n.RollsCanonName("BetoSol-Forever") == "Beto Sol", "el nombre del chat se casa con el del grupo")
  n.RollsStart(3, 60000)
  n.RollsOnLoot("Beto-Sol ha seleccionado Codicia para: " .. link2)
  local plain2 = string.gsub(string.gsub(rp.txt:GetText(), "|c%x%x%x%x%x%x%x%x", ""), "|r", "")
  local _, betos = string.gsub(plain2, "\n   Beto Sol", "")
  check(betos == 3, "quien ya ha elegido no vuelve a salir con ... (" .. betos .. ")")
  -- se mueve y recuerda el sitio
  n.db.ui.rollsPos = { "CENTER", "CENTER", 10, 20 }
  n.UI.RollsPaint(n.RollsActive())
  check(rp:GetPoint() == "CENTER", "recuerda la posicion")
  -- arrastrando: un repintado no la devuelve al sitio de antes (no se recoloca: ni SetPoint)
  local moves = 0
  rp.SetPoint = function() moves = moves + 1 end
  rp:GetScript("OnDragStart")(rp)
  n.RollsOnLoot("Ana Ruiz ha seleccionado Codicia para: " .. link2)
  n.UI.RollsPaint(n.RollsActive())
  check(moves == 0, "no salta al sitio de antes mientras se arrastra")
  rp:GetScript("OnDragStop")(rp)
  n.UI.RollsPaint(n.RollsActive())
  check(moves == 0 and n.db.ui.rollsPos ~= nil, "y se queda donde se suelta")
  rp.SetPoint = nil
  check(pcall(env.SlashCmdList["MASCOTAGUILD"], "tiradas reset") and n.db.ui.rollsPos == nil, "/mascota tiradas reset")
  -- el mismo objeto otra vez: la tirada nueva empieza vacia (ni el chat ni el historial le ponen lo de la vieja)
  local link3 = "|cff0070dd|Hitem:777::::::::60:::::|h[Anillo repetido]|h|r"
  env.GetLootRollItemLink = function() return link3 end
  local drops = { { lootListID = 1, itemHyperlink = link3, rollInfos = { { playerName = "Ana Ruiz", state = 0, roll = 99, isWinner = true } } } }
  env.C_LootHistory = { GetAllEncounterInfos = function() return { { encounterID = 5 } } end,
    GetSortedDropsForEncounter = function() return drops end }
  n.RollsStart(10, 60000)
  n.RollsFromHistory()
  n.RollsOnLoot("Ana Ruiz gana: " .. link3)
  local r10 = n.RollsActive()[#n.RollsActive()]
  check(r10.players["Ana Ruiz"] and r10.players["Ana Ruiz"].n == 99 and r10.winner == "Ana Ruiz", "primera tirada del anillo")
  drops[1].winner = { playerName = "Ana Ruiz" }
  n.RollsStart(11, 60000)
  local r11 = n.RollsActive()[#n.RollsActive()]
  n.RollsFromHistory()
  check(next(r11.players) == nil and not r11.winner, "la segunda tirada del mismo objeto no coge lo de la primera")
  drops[2] = { lootListID = 2, itemHyperlink = link3, rollInfos = { { playerName = "Beto Sol", state = 3, roll = 12 } } }
  n.RollsFromHistory()
  check(r11.players["Beto Sol"] and r11.players["Beto Sol"].n == 12 and not r11.players["Ana Ruiz"], "y si coge lo suyo")
  n.RollsOnLoot("Ana Ruiz ha seleccionado Codicia para: " .. link3)
  check(r11.players["Ana Ruiz"] and r11.players["Ana Ruiz"].c == "greed" and r10.players["Ana Ruiz"].c == "need", "el chat va a la tirada nueva")
  local still = false
  for _, x in ipairs(n.RollsActive()) do if x == r10 then still = true end end
  check(not still, "la tirada terminada del mismo objeto se quita al salir la nueva")
  env.C_LootHistory = nil
  env.GetLootRollItemLink = function(id) return id == 1 and link or link2 end
  -- objeto que aun no esta cargado al empezar (una llave): se reintenta y sale igual
  local keyLink = "|cffffffff|Hitem:31704::::::::70:::::|h[Llave]|h|r"
  local kc = 0
  env.GetLootRollItemLink = function() kc = kc + 1; if kc < 3 then return nil end return keyLink end
  local nBefore = #n.RollsActive()
  n.RollsStart(30, 60000)
  H.Settle(3)
  local gotKey = false
  for _, x in ipairs(n.RollsActive()) do if x.link == keyLink then gotKey = true end end
  check(gotKey and kc >= 3 and #n.RollsActive() >= math.min(nBefore + 1, 6), "un objeto que tarda en cargar (llave) sale igual")
  -- cerrar tu ventana al elegir (CANCEL_LOOT_ROLL) no termina la tirada: siguen saliendo los que faltan
  local link5 = "|cff1eff00|Hitem:999::::::::60:::::|h[Capa]|h|r"
  env.GetLootRollItemLink = function() return link5 end
  n.RollsStart(40, 4000)
  n.RollsOnLoot("Has seleccionado Codicia para: " .. link5)
  n.RollsCancel(40)
  local r40 = n.RollsActive()[#n.RollsActive()]
  check(r40.link == link5 and not r40.done and string.find(rp.txt:GetText(), "Beto Sol  |cff606060...", 1, true), "al elegir tu siguen saliendo los que faltan por elegir")
  H.Settle(9)
  check(r40.done, "y se termina al pasar su tiempo")
  -- en banda: columnas de 5 personas
  local oldUE, oldUN = env.UnitExists, env.UnitName
  env.IsInRaid = function() return true end
  env.UnitExists = function(u) local i = tonumber(string.match(u, "^raid(%d+)$")); return i ~= nil and i <= 12 end
  env.UnitName = function(u) local i = string.match(u, "^raid(%d+)$"); if i then return "Jugador" .. i end return oldUN(u) end
  local link4 = "|cffa335ee|Hitem:888::::::::60:::::|h[Botas de banda]|h|r"
  env.GetLootRollItemLink = function() return link4 end
  n.RollsStart(20, 60000)
  for i = 1, 8 do n.RollsOnLoot("Jugador" .. i .. " ha seleccionado Codicia para: " .. link4) end
  check(n.UI.RollsColumnsForTests() == 1, "en banda una columna: se ven 5 y el resto con la rueda")
  local r20
  for _, x in ipairs(n.RollsActive()) do if x.id == 20 then r20 = x end end
  n.UI.RollsScroll(r20, -1, 12)
  check(r20.uiScroll == 1, "la rueda baja una persona")
  n.UI.RollsScroll(r20, -50, 12)
  check(r20.uiScroll == 7, "y no pasa del final (" .. tostring(r20.uiScroll) .. ")")
  n.UI.RollsScroll(r20, 50, 12)
  check(r20.uiScroll == 0, "ni del principio")
  local function findPair(roll)
    for _, pair in ipairs(n.UI.RollControlsForTests()) do if pair.roll == roll then return pair end end
  end
  local function click(button) button:GetScript("OnClick")(button) end
  local prior = rp.txt:GetText()
  click(findPair(r20).toggle)
  check(r20.uiMini and rp:IsShown(), "minimizar conserva el resultado")
  click(findPair(r20).toggle)
  check(not r20.uiMini, "restaurar la tirada")
  click(findPair(r20).close)
  check(r20.uiHidden and not findPair(r20), "la X cierra solo la tirada elegida")
  n.RollsOnLoot("Jugador9 ha seleccionado Codicia para: " .. link4)
  check(not findPair(r20), "no vuelve a salir por la misma tirada")
  for _, x in ipairs(n.RollsActive()) do x.uiHidden = nil end
  local blk = string.match(prior, "Botas de banda.*$") or ""
  blk = string.match(blk, "^(.-)\n|c") or blk -- solo el bloque de esta tirada
  local _, pend = string.gsub(blk, "Jugador%d+  |cff606060%.%.%.", "")
  check(pend == 4, "en banda tambien salen los que aun no han elegido (" .. pend .. ")")
  env.IsInRaid, env.UnitExists, env.UnitName = nil, oldUE, oldUN
  env.GetNumGroupMembers = function() return 3 end
  env.GetLootRollItemLink = function(id) return id == 1 and link or link2 end
  n.RollsOnLoot("Todos han pasado de: " .. link2)
  check(string.find(rp.txt:GetText(), "todos pasan", 1, true) ~= nil, "y cuando todos pasan")
  check(pcall(n.RollsOnLoot, "un mensaje cualquiera de botin"), "otros mensajes de botin no molestan")
  local ok = pcall(function() n.UI.OpenTab("ajustes"); n.UI.RefreshWindow() end)
  check(ok, "Ajustes con la opcion se pinta")
  for _,modern in ipairs({true,false}) do
    n.UI.RollsSetModern(modern)
    env.GetLootRollItemLink = function() return link4 end
    n.RollsStart(modern and 61 or 63,60000); n.RollsStart(modern and 62 or 64,60000)
    local list = n.RollsActive()
    local a,b = list[#list-1],list[#list]
    click(findPair(b).toggle)
    check(b.uiMini and not a.uiMini, "dos objetos iguales, minimizar solo uno")
    click(findPair(a).close)
    check(rp:IsShown() and a.uiHidden and not b.uiHidden and findPair(b) and b.uiMini, "cerrar uno mantiene el otro minimizado")
    click(findPair(b).toggle)
    check(not b.uiMini and not findPair(a), "controles reutilizados apuntan a la tirada correcta")
    click(findPair(b).close)
  end
  n.db.rollsOn = false
  for _, k in ipairs({ "LOOT_ROLL_NEED", "LOOT_ROLL_GREED", "LOOT_ROLL_PASSED", "LOOT_ROLL_NEED_SELF", "LOOT_ROLL_ROLLED_NEED",
      "LOOT_ROLL_ROLLED_GREED", "LOOT_ROLL_WON", "LOOT_ROLL_ALL_PASSED" }) do G[k] = nil end
  n.RollsResetPatterns()
  env.GetLootRollItemLink, env.GetNumGroupMembers, env.UnitExists, env.UnitName = saved[1], saved[2], saved[3], saved[4]
end)()

-- 114: quitar el premio de una semana que acaba de terminar (si se quita justo despues del cierre)
local _ = (function()
  print("114. premio de una semana ya terminada")
  H.Slash(beto, "premio 50g"); H.Settle(5)
  check(S(eva).prize == "50g", "premio puesto")
  local wk = S(ana).casinoWeek
  H.Wait(ana.ns.Sim.WeekStart(wk + 1) - H.world.server + 600, 2 * 86400)
  local se = S(eva).seasons[#S(eva).seasons]
  check(se and se.week == wk and se.prize == "50g", "la semana se cierra con el premio")
  H.Slash(caro, "premio quitar"); H.Settle(5)
  check(S(eva).seasons[#S(eva).seasons].prize == "50g", "un no-oficial no lo puede quitar")
  H.Slash(beto, "premio quitar"); H.Settle(10)
  check(S(eva).seasons[#S(eva).seasons].prize == nil and S(ana).seasons[#S(ana).seasons].prize == nil, "el oficial quita el premio de la semana ya terminada")
  check(lastChat(eva, "ya terminada"), "todos ven el aviso")
  check(allEqual(H.Hashes({ ana, beto, caro, eva })), "todos coinciden")
  local okUI = pcall(function() beto.ns.UI.OpenTab("fichas") end)
  check(okUI, "pestaña del casino sin errores")
end)()

-- 115: exportar equipo puesto + bolsas para el simulador (formato de WowSimsExporter + bagItems)
local _ = (function()
  print("115. exportar para el simulador")
  local n, env = eva.ns, eva.env
  local keys = { "UnitClass", "UnitRace", "UnitLevel", "UnitFullName", "GetInventoryItemLink", "C_Container", "C_Item", "C_Traits",
    "C_ClassTalents", "GetProfessions", "GetProfessionInfo", "UnitFactionGroup" }
  local saved = {}
  for _, k in ipairs(keys) do saved[k] = env[k] end
  env.UnitClass = function() return "Mago", "MAGE" end
  env.UnitRace = function() return "No-muerto", "Scourge" end
  env.UnitLevel = function() return 60 end
  env.UnitFullName = function() return "Eva Luz", "Forever" end
  env.UnitFactionGroup = function() return "Horde" end
  local equipped = { [1] = "|cnIQ4:|Hitem:16914:2588:::::::60:::::|h[Corona]|h|r", [16] = "|cff0070dd|Hitem:19356::::::-12:::60|h[Baston]|h|r" }
  env.GetInventoryItemLink = function(_, slot) return equipped[slot] end
  local bag = { "|cff1eff00|Hitem:111::::::::60|h[Botas verdes]|h|r", "|cffffffff|Hitem:222::::::::60|h[Gris]|h|r",
    "|cff0070dd|Hitem:333::::::::60|h[Pocion]|h|r", "|cffa335ee|Hitem:444::::::::60|h[Sin cargar]|h|r" }
  env.C_Container = { GetContainerNumSlots = function(b) return b == 0 and #bag or 0 end,
    GetContainerItemLink = function(b, s) return bag[s] end }
  local info = { [111] = { 2, 4 }, [222] = { 1, 4 }, [333] = { 3, 0 } }
  env.C_Item = { IsEquippableItem = function(l) local id = tonumber(string.match(l, "item:(%d+)")); return id ~= 333 end,
    GetItemInfo = function(l)
      local i = info[tonumber(string.match(l, "item:(%d+)"))]
      if not i then return nil end
      return "x", l, i[1], 60, 60, "", "", 1, "", 0, 0, i[2]
    end }
  -- talentos: arcano 2 puntos en el 2o, escarcha 5 en el 1o (gana escarcha)
  local ids = n.WOWSIMS_TALENT_IDS.MAGE
  local owned = { [ids[1][2]] = 2, [ids[3][1]] = 5 }
  local nodes = {}
  for def, r in pairs(owned) do nodes[#nodes + 1] = { def = def, r = r } end
  env.C_ClassTalents = { GetActiveConfigID = function() return 7 end }
  env.C_Traits = { GetConfigInfo = function() return { treeIDs = { 1 } } end,
    GetTreeNodes = function() local o = {}; for i in ipairs(nodes) do o[i] = i end; return o end,
    GetNodeInfo = function(_, i) return { currentRank = nodes[i].r, activeEntry = { entryID = i } } end,
    GetEntryInfo = function(_, i) return { definitionID = nodes[i].def } end }
  env.GetProfessions = function() return 1, nil end
  env.GetProfessionInfo = function() return "Sastreria", 0, 300, 300, 0, 0, 197 end
  local txt, nb, pend = n.SimExport()
  check(nb == 1 and pend == 1, "solo los equipables verdes o mejores de las bolsas (" .. nb .. "), y avisa de los no cargados")
  check(string.find(txt, '"bagItems":[{"id":111}]', 1, true) ~= nil, "bagItems con el objeto bueno")
  check(string.find(txt, '"class":"mage"', 1, true) and string.find(txt, '"flavor":"forever"', 1, true) and string.find(txt, '"race":"Undead"', 1, true), "clase, version y raza como WowSimsExporter")
  check(string.find(txt, '"talents":"02--5"', 1, true) ~= nil and string.find(txt, '"spec":"frost"', 1, true) ~= nil, "talentos y especializacion")
  check(string.find(txt, '"gear":{"items":[{"enchant":2588,"id":16914},{},', 1, true) ~= nil, "casco con encantamiento y huecos vacios como {}")
  check(string.find(txt, '{"id":19356,"random_suffix":12}', 1, true) ~= nil, "sufijo aleatorio (en positivo)")
  -- en Forever el sufijo va en la lista de bonus IDs: Bufas poderosas de poder = 12733 (lo que da la armeria)
  local sp = n.SimItemSpec("|cnIQ2:|Hitem:10153::::::::60::::1:12733|h[Bufas poderosas de poder]|h|r")
  check(sp and sp.id == 10153 and sp.random_suffix == 12733 and sp.enchant == nil, "sufijo desde los bonus IDs (Bufas de poder = 12733)")
  sp = n.SimItemSpec("|Hitem:10153:1888:::::::60::::1:12733|h[x]|h")
  check(sp and sp.enchant == 1888 and sp.random_suffix == 12733, "con encantamiento tambien")
  sp = n.SimItemSpec("|Hitem:16914:2588:::::::60:::::|h[Corona]|h")
  check(sp and sp.random_suffix == nil, "sin sufijo no se pone el campo")
  local _, cnt = string.gsub(string.match(txt, '"items":(%b[])'), "%b{}", "")
  check(cnt == 17, "17 huecos en el orden del simulador (" .. cnt .. ")")
  check(string.find(txt, '"professions":[{"level":300,"name":"Tailoring"}]', 1, true) ~= nil, "profesiones en ingles")
  check(string.find(txt, '"pet"', 1, true) == nil, "un mago no manda mascota")
  local oUE, oUCF = env.UnitExists, env.UnitCreatureFamily
  env.UnitClass = function() return "Cazador", "HUNTER" end
  env.UnitExists = function(u) return u == "pet" end
  env.UnitCreatureFamily = function(u) return u == "pet" and "Raptor" or nil end
  txt = n.SimExport()
  check(string.find(txt, '"pet":"Raptor"', 1, true) ~= nil, "un cazador con la mascota fuera manda su familia")
  env.UnitExists = function() return false end
  txt = n.SimExport()
  check(string.find(txt, '"pet"', 1, true) == nil, "sin mascota fuera no se manda")
  env.UnitExists, env.UnitCreatureFamily = oUE, oUCF
  env.UnitClass = function() return "Mago", "MAGE" end
  check(pcall(env.SlashCmdList["MASCOTAGUILD"], "sim"), "/mascota sim abre la ventana para copiar")
  -- en Forever UnitFullName/UnitName dan el apellido como si fuera el reino
  local oUN, oUFN, oGRN, oGNRN = env.UnitName, env.UnitFullName, env.GetRealmName, env.GetNormalizedRealmName
  env.UnitName = function(u) if u == "player" then return "Ministro", "Transporte" end return oUN(u) end
  env.UnitFullName = function(u) if u == "player" then return "Ministro", "Transporte" end return oUFN(u) end
  env.GetRealmName = function() return "EU-Forever" end
  env.GetNormalizedRealmName = function() return "EU-Forever" end
  txt = n.SimExport()
  check(string.find(txt, '"name":"Ministro Transporte"', 1, true) ~= nil, "el nombre lleva el apellido")
  check(string.find(txt, '"realm":"EU-Forever"', 1, true) ~= nil, "y el reino es el del servidor, no el apellido")
  -- Forever puede dar el reino vacio: se busca en otro sitio y si no, "<region>-Forever"; nunca vacio ni el apellido
  local oGPI, oGCR = env.GetPlayerInfoByGUID, env.GetCurrentRegionName
  env.GetRealmName = function() return "" end
  env.GetNormalizedRealmName = function() return "Transporte" end
  env.GetPlayerInfoByGUID = function() return "Mage", "MAGE", "Gnome", "Gnome", 3, "Ministro", "" end
  env.GetCurrentRegionName = function() return "EU" end
  txt = n.SimExport()
  check(string.find(txt, '"realm":"EU-Forever"', 1, true) ~= nil, "sin reino del juego sale EU-Forever")
  env.GetPlayerInfoByGUID = function() return "Mage", "MAGE", "Gnome", "Gnome", 3, "Ministro", "Reino Raro" end
  txt = n.SimExport()
  check(string.find(txt, '"realm":"Reino Raro"', 1, true) ~= nil, "o el reino que da el GUID")
  env.GetPlayerInfoByGUID, env.GetCurrentRegionName = oGPI, oGCR
  env.UnitName, env.UnitFullName, env.GetRealmName, env.GetNormalizedRealmName = oUN, oUFN, oGRN, oGNRN
  check(pcall(function() n.UI.OpenTab("ajustes"); n.UI.RefreshWindow() end), "Tu > Simulador se pinta")
  for _, k in ipairs(keys) do env[k] = saved[k] end
end)()

-- 116: tiradas con estilo moderno (iconos, como en retail)
local _ = (function()
  print("116. tiradas con estilo moderno")
  local n, env = eva.ns, eva.env
  local saved = { env.GetLootRollItemLink, env.UnitExists, env.UnitName, env.UnitClass }
  local link = "|cffa335ee|Hitem:5555::::::::60:::::|h[Espada epica]|h|r"
  env.GetLootRollItemLink = function() return link end
  env.UnitExists = function(u) return u == "party1" or u == "party2" end
  env.UnitName = function(u) return ({ player = "Eva Luz", party1 = "Ana Ruiz", party2 = "Beto Sol" })[u] end
  env.UnitClass = function(u) return "x", ({ player = "MAGE", party1 = "PRIEST", party2 = "WARRIOR" })[u] end
  local G = _G
  G.LOOT_ROLL_NEED = "%s ha seleccionado Necesidad para: %s"
  G.LOOT_ROLL_ROLLED_NEED = "Tirada de Necesidad: %d para %s por %s"
  G.LOOT_ROLL_WON = "%s gana: %s"
  n.RollsResetPatterns()
  n.db.rollsOn = true
  n.UI.RollsSetModern(true)
  check(n.UI.RollsModern(), "se activa el estilo moderno")
  check(n.RollsClassOf("Ana Ruiz") == "PRIEST", "clase de cada uno para su color")
  n.RollsStart(50, 60000)
  n.RollsOnLoot("Ana Ruiz ha seleccionado Necesidad para: " .. link)
  local cards, rows = n.UI.RollsCardsForTests()
  local card
  for _, c in ipairs(cards) do if c:IsShown() and c.name:GetText() == link then card = c end end
  check(card ~= nil, "una tarjeta con el objeto")
  local shown, pending, ana = 0, 0, nil
  for _, w in ipairs(rows) do
    if w:IsShown() then
      shown = shown + 1
      if w.num:GetText() == "|cff606060...|r" then pending = pending + 1 end
      if w.name:GetText() == "Ana Ruiz" then ana = w end
    end
  end
  check(ana and string.find(ana.num:GetText(), "Necesidad", 1, true), "Ana con su eleccion")
  check(pending >= 2, "los que faltan, atenuados con ...")
  n.RollsOnLoot("Tirada de Necesidad: 93 para " .. link .. " por Ana Ruiz")
  n.RollsOnLoot("Ana Ruiz gana: " .. link)
  local num
  for _, w in ipairs(rows) do if w:IsShown() and w.name:GetText() == "Ana Ruiz" then num = w.num:GetText() end end
  check(num and string.find(num, "93", 1, true) ~= nil, "su numero en la fila")
  check(card and string.find(card.status:GetText(), "Ana Ruiz", 1, true) ~= nil, "y quien gana en la tarjeta")
  check(string.find(n.UI.RollsPanelForTests().txt:GetText(), "gana Ana Ruiz", 1, true) ~= nil, "el texto de /mascota tiradas sigue igual")
  n.UI.RollsSetModern(false)
  local anyCard = false
  for _, c in ipairs(cards) do if c:IsShown() then anyCard = true end end
  check(not anyCard and not n.UI.RollsModern(), "volver al clasico quita las tarjetas")
  check(pcall(function() n.UI.OpenTab("ajustes"); n.UI.RefreshWindow() end), "Ajustes con el estilo se pinta")
  n.db.rollsOn = false
  G.LOOT_ROLL_NEED, G.LOOT_ROLL_ROLLED_NEED, G.LOOT_ROLL_WON = nil, nil, nil
  n.RollsResetPatterns()
  env.GetLootRollItemLink, env.UnitExists, env.UnitName, env.UnitClass = saved[1], saved[2], saved[3], saved[4]
end)()

-- 117: Tu > Funcionalidades (tiradas, BiS al entrar, trinkets, simulador) y el boton del estilo de tiradas
local _ = (function()
  print("117. Tu > Funcionalidades")
  local n = eva.ns
  local function rows()
    local out = {}
    n.UITabs.tabFunciones(n.S, out)
    return out
  end
  local function find(out, txt)
    for _, r in ipairs(out) do if string.find(r.text or "", txt, 1, true) then return r end end
  end
  n.db.rollsOn = true
  n.UI.RollsSetModern(false)
  local out = rows()
  check(find(out, "Tiradas de bot") and find(out, "BiS que cae") and find(out, "Barra de trinkets") and find(out, "simulador"), "las cuatro funcionalidades estan")
  local st = find(out, "Estilo de las tiradas")
  check(st and string.find(st.text, "clásico", 1, true) and string.find(st.text, "moderno", 1, true), "el texto del estilo dice las dos opciones")
  check(st and st.btn == "Clásico", "el boton muestra el estilo puesto")
  st.fn()
  st = find(rows(), "Estilo de las tiradas")
  check(n.UI.RollsModern() and st.btn == "Moderno", "y al pulsarlo cambia al otro")
  st.fn()
  local aj = {}
  n.UITabs.tabAjustes(n.S, aj)
  check(not find(aj, "Tiradas de bot") and not find(aj, "Barra de trinkets"), "ya no estan en Ajustes")
  local okT = pcall(function() n.UI.OpenTab("funciones"); n.UI.RefreshWindow() end)
  check(okT, "la pestana se abre")
  n.db.rollsOn = false
end)()

-- 118: tooltip del objeto en la ventana de tiradas
local _ = (function()
  print("118. tooltip en las tiradas")
  local n, env = eva.ns, eva.env
  local saved = env.GameTooltip
  local got
  env.GameTooltip = { SetOwner = function() end, Show = function() end, Hide = function() end,
    SetHyperlink = function(_, l) got = l end }
  n.UI.RollsItemTipForTests(UIParent or {}, "|cffa335ee|Hitem:5555::::::::60:::::|h[Espada epica]|h|r")
  check(got == "item:5555::::::::60:::::", "al pasar el raton sale el tooltip del objeto (" .. tostring(got) .. ")")
  got = nil
  n.UI.RollsItemTipForTests(UIParent or {}, "texto sin enlace")
  check(got == nil, "sin enlace no hace nada")
  env.GameTooltip = saved
end)()

-- 119: el estilo moderno de las tiradas viene de serie
local _ = (function()
  print("119. estilo moderno de serie")
  local n = eva.ns
  local was = n.db.ui.rollsStyle
  n.db.ui.rollsStyle = nil
  check(n.UI.RollsModern(), "sin tocar nada, estilo moderno")
  n.UI.RollsSetModern(false)
  check(not n.UI.RollsModern() and n.db.ui.rollsStyle == "clasico", "se puede poner el clasico y se guarda")
  n.UI.RollsSetModern(true)
  check(n.UI.RollsModern(), "y volver al moderno")
  n.db.ui.rollsStyle = was
end)()

-- 120: menu de trinkets: se vuelve a abrir despues de cerrarse solo, hacia arriba o abajo, y atajos de teclado
local _ = (function()
  print("120. menu de trinkets y atajos")
  local n, env = eva.ns, eva.env
  local saved = { env.MouseIsOver, env.C_Container }
  env.C_Container = { GetContainerNumSlots = function() return 0 end }
  env.MouseIsOver = nil -- (como si el cliente no lo tuviera)
  n.UI.TrinketInit(true)
  local bar = n.UI.TrinketFrame()
  check(bar ~= nil, "hay barra")
  n.UI.TrinketToggleMenu(13)
  local m = n.UI.TrinketMenuFrame()
  check(m and m:IsShown(), "clic derecho abre el menu")
  -- raton fuera: el marco dice que no esta encima; a los 2 s se cierra
  m.IsMouseOver = function() return false end
  bar.IsMouseOver = function() return false end
  local upd = m:GetScript("OnUpdate")
  upd(m, 1); upd(m, 1.5)
  check(not m:IsShown(), "se cierra solo con el raton lejos")
  n.UI.TrinketToggleMenu(13)
  local onShow = m:GetScript("OnShow"); if onShow then onShow(m) end
  upd(m, 0.1)
  check(m:IsShown(), "y se vuelve a abrir con otro clic derecho (no se cierra al momento)")
  local anchor
  m.SetPoint = function(_, p) anchor = p end
  n.UI.TrinketSetMenuUp(true)
  n.UI.TrinketToggleMenu(14)
  check(anchor == "BOTTOMLEFT" and n.UI.TrinketMenuUp(), "hacia arriba de la barra")
  n.UI.TrinketSetMenuUp(false)
  n.UI.TrinketToggleMenu(14)
  check(anchor == "TOPLEFT", "o hacia abajo")
  m.SetPoint, m.IsMouseOver, bar.IsMouseOver = nil, nil, nil
  check(env.BINDING_NAME_MASCOTAGUILD_TRINKETMENU1 ~= nil or _G.BINDING_NAME_MASCOTAGUILD_TRINKETMENU1 ~= nil, "nombres de los atajos")
  m:Hide()
  check(pcall(env.SlashCmdList["MASCOTAGUILD"], "trinkets menu 2") and n.UI.TrinketMenuFrame():IsShown(), "el atajo abre el menu del trinket 2")
  local f = io.open("../Bindings.xml"); local xml = f and f:read("*a") or ""; if f then f:close() end
  check(string.find(xml, "CLICK MascotaGuildTrinket13:LeftButton", 1, true) and string.find(xml, "trinkets menu 1", 1, true), "Bindings.xml con usar y cambiar")
  local out = {}
  n.UITabs.tabFunciones(n.S, out)
  local row
  for _, r in ipairs(out) do if string.find(r.text or "", "Lista para cambiar", 1, true) then row = r end end
  check(row and row.btn == "Hacia abajo", "opcion de la direccion en Funcionalidades")
  n.UI.TrinketInit(false)
  env.MouseIsOver, env.C_Container = saved[1], saved[2]
end)()

-- 121: importar del simulador (BiS, consumibles, encantamientos) y editar Preparacion a mano
local _ = (function()
  print("121. importar del simulador")
  local n, env = eva.ns, eva.env
  local d, e = n.JsonDecode('{"a":[1,2,{"b":"x\\"y"}],"c":true,"d":null,"e":-3.5}')
  check(d and d.a[3].b == 'x"y' and d.c == true and d.e == -3.5, "lee JSON")
  check(n.JsonDecode("{roto") == nil, "y rechaza JSON roto")
  local cls = n.MyClassLevel()
  local saved = { env.GetInventoryItemLink }
  -- clase que no es la tuya: no se importa
  local other = (cls == "MAGE") and "warrior" or "mage"
  local ok, lines = n.SimImport('{"class":"' .. other .. '","spec":1,"bis":{"head":111}}')
  check(not ok and string.find(lines[1], "otra clase", 1, true), "texto de otra clase: no se importa")
  ok, lines = n.SimImport("esto no es json")
  check(not ok, "texto roto: avisa")
  -- equipo en el orden de WoWSims (con encantamientos) + mapa bis con alternativas + consumibles de WoWSims
  local items = {}
  for i = 1, 17 do items[i] = "{}" end
  items[1] = '{"id":16914,"enchant":2588}'; items[15] = '{"id":19356,"enchant":2504}'; items[11] = '{"id":19403}'
  local txt = '{"class":"' .. string.lower(cls) .. '","spec":2,"gear":{"items":[' .. table.concat(items, ",") .. ']},' ..
    '"bis":{"neck":[18814,19885,1111]},' ..
    '"consumables":{"flaskId":13512,"foodId":13931,"elixirIds":[13454,9155],"mhImbueId":20749,"offensivePotId":13444,"potions":[13444,5634]}}'
  ok, lines = n.SimImport(txt)
  check(ok, "importa (" .. table.concat(lines or {}, " / ") .. ")")
  H.Settle(5)
  local me = n.Me()
  check(n.BisItem(n.S, me, cls, 2, 1) == 16914 and n.BisItem(n.S, me, cls, 2, 16) == 19356 and n.BisItem(n.S, me, cls, 2, 11) == 19403, "BiS de la spec 2 desde el equipo del simulador")
  check(n.BisItem(n.S, me, cls, 2, 2) == 18814 and #n.SimBisAlts(2, 2) == 2, "el primero del mapa es el BiS y el resto alternativas")
  check(n.BisItem(ana.ns.S, me, cls, 2, 1) == 16914, "y la guild ve tu BiS")
  local rows, custom = n.PrepRowsFor(cls, 2, "caster", true)
  local kinds = {}
  for _, r in ipairs(rows) do kinds[#kinds + 1] = r.kind end
  check(custom and table.concat(kinds, ",") == "flask,elixir,elixir,food,oil,potion,potion", "consumibles de WoWSims (" .. table.concat(kinds, ",") .. ")")
  local ench = n.PrepEnchFor(cls, 2)
  check(ench.head and ench.head.enchant == 2588 and ench.weapon and ench.weapon.enchant == 2504, "encantamientos sacados del equipo")
  -- formato propio: lista de consumibles y mapa de encantamientos; sin spec = la que se diga por defecto
  ok = n.SimImport('{"consumables":[{"kind":"flask","ids":[13510],"label":"Frasco titanes"},{"kind":"rara","ids":[1,2],"optional":true}],"enchants":{"wrist":{"enchant":1886,"name":"Brazales"},"legs":2543}}', 3)
  rows = n.PrepRowsFor(cls, 3, "caster", true)
  check(ok and #rows == 2 and rows[1].label == "Frasco titanes" and rows[2].kind == "other" and rows[2].opt and #rows[2].ids == 2, "lista de consumibles propia")
  ench = n.PrepEnchFor(cls, 3)
  check(ench.wrist.enchant == 1886 and ench.legs.enchant == 2543 and ench.head == nil, "mapa de encantamientos")
  -- encantamiento exacto: el que llevas puesto
  env.GetInventoryItemLink = function(_, slot) if slot == 9 then return "|cff1eff00|Hitem:999:1886::::::::60|h[Brazales]|h|r" elseif slot == 7 then return "|cff1eff00|Hitem:998:15::::::::60|h[Piernas]|h|r" end end
  check(n.PrepSlotEnchantId(9) == 1886 and n.PrepSlotEnchantId(7) == 15 and n.PrepSlotEnchantId(1) == nil, "lee el encantamiento puesto")
  -- exportar y volver a importar da lo mismo
  local plan = n.SimExportPlan(3)
  local pd = n.JsonDecode(plan)
  check(pd and pd.spec == 3 and #pd.consumables == 2 and pd.enchants.wrist.enchant == 1886, "exporta la lista")
  n.PrepCustomReset(3)
  check(n.PrepCustom(3) == nil, "volver a la recomendada")
  ok = n.SimImport(plan)
  check(ok and #n.PrepRowsFor(cls, 3, "caster", true) == 2 and n.PrepEnchFor(cls, 3).wrist.enchant == 1886, "y se vuelve a importar igual")
  -- editar a mano: partir de la recomendada
  n.PrepCustomReset(1)
  local cur = n.PrepCustomEnsure(cls, 1, n.PrepRole(cls, 1))
  local nRec = #n.PrepRows(cls, 1, n.PrepRole(cls, 1))
  check(cur and #cur.cons == nRec and not cur.ench, "editar solo copia los consumibles")
  table.remove(cur.cons, 1)
  check(#n.PrepRowsFor(cls, 1, "x", true) == nRec - 1, "y se puede quitar una fila")
  -- pantallas
  local okUI = pcall(function()
    n.UI.OpenTab("prep"); n.UI.RefreshWindow()
    n.UI.OpenTab("bis"); n.UI.RefreshWindow()
  end)
  check(okUI, "Preparación y BiS con lo importado se pintan")
  local o1, o2 = {}, {}
  n.UI.prepRole, n.UI.prepSel = nil, { t = "ench", k = "head" }
  local okP = pcall(n.UI.TabPrep, n.S, o1, o2)
  local hasImport = false
  for _, r in ipairs(o1) do if r.btn == "Importar" then hasImport = true end end
  local box
  for _, f2 in ipairs(o2) do if f2.label and string.find(f2.label, "Encantamiento para el hueco", 1, true) then box = f2 end end
  check(okP and hasImport and box, "Preparación: importar y caja para el hueco elegido")
  check(box and box.fn("2588") and n.PrepEnchFor(cls, n.MySpec()).head.enchant == 2588, "poner un encantamiento a mano")
  n.UI.prepSel = nil
  check(pcall(function() n.UI.ShowInput("t", "h", function() return true, { "hecho" } end) end) and n.UI.InputFrameForTests():IsShown(), "ventana para pegar el texto")
  n.UI.InputFrameForTests():Hide()
  check(pcall(env.SlashCmdList["MASCOTAGUILD"], "importar"), "/mascota importar")
  env.GetInventoryItemLink = saved[1]
  for sp = 1, 4 do n.PrepCustomReset(sp) end
end)()

-- 122: la ultima spec elegida en Guild > BiS y en Guild > Preparacion se recuerda
local _ = (function()
  print("122. recordar la spec en BiS y Preparacion")
  local n = eva.ns
  local function specRow(out)
    for _, r in ipairs(out) do
      if r.text == "Spec:" then
        for _, k in ipairs({ "", "2", "3" }) do if r["kind" .. k] == "primary" then return r["btn" .. k], r end end
        return nil, r
      end
    end
  end
  local function render(fn)
    local out, inp = {}, {}
    fn(n.S, out, inp)
    return out
  end
  -- Preparacion: pulsar una spec la guarda y se ve al volver
  n.cdb.prepSpec, n.cdb.prepRole, n.UI.prepRole = nil, nil, nil
  local _, row = specRow(render(n.UI.TabPrep))
  check(row ~= nil, "Preparación tiene botones de spec")
  row.fn2() -- la del medio = spec 2
  check(n.cdb.prepSpec == 2, "se guarda la spec elegida en Preparación")
  local names = n.SPEC_NAMES[n.MyClassLevel()]
  local sel = specRow(render(n.UI.TabPrep))
  check(sel == names[2], "y al volver sigue elegida (" .. tostring(sel) .. ")")
  local out = render(n.UI.TabPrep)
  local hasRole = false
  for _, r in ipairs(out) do if r.text == "Rol:" then hasRole = true end end
  check(not hasRole, "ya no hay botones de rol: la lista va por spec")
  n.cdb.prepSpec, n.cdb.prepRole, n.UI.prepRole = nil, nil, nil
  -- BiS: tu spec elegida
  n.UI.bisChar, n.UI.bisSpec, n.cdb.bisSpec = nil, nil, nil
  _, row = specRow(render(n.UI.TabBis))
  check(row ~= nil, "BiS tiene botones de spec")
  row.fn3() -- la de la izquierda = spec 1
  check(n.cdb.bisSpec == 1, "se guarda la spec elegida en BiS")
  n.UI.bisSpec = nil -- como al volver a abrir el juego
  sel = specRow(render(n.UI.TabBis))
  check(sel == names[1], "y al volver sigue elegida (" .. tostring(sel) .. ")")
  n.cdb.bisSpec, n.UI.bisSpec = nil, nil
end)()

-- 123: la tecla asignada sale encima de cada trinket; los atajos llevan el nombre del addon
local _ = (function()
  print("123. tecla encima de los trinkets")
  local n, env = eva.ns, eva.env
  local saved = { env.GetBindingKey, env.GetBindingText, env.C_Container }
  env.C_Container = { GetContainerNumSlots = function() return 0 end }
  env.GetBindingKey = function(cmd) if cmd == "CLICK MascotaGuildTrinket13:LeftButton" then return "SHIFT-1" end end
  env.GetBindingText = nil
  check(n.TrinketHotkey(13) == "s-1" and n.TrinketHotkey(14) == nil, "abrevia la tecla como en las barras de accion")
  n.UI.TrinketInit(true)
  local bar = n.UI.TrinketFrame()
  n.UI.TrinketRefresh()
  check(bar.slots[1].hotkey:GetText() == "s-1" and bar.slots[2].hotkey:GetText() == "", "se ve encima del trinket")
  local name = env["BINDING_NAME_CLICK MascotaGuildTrinket13:LeftButton"] or _G["BINDING_NAME_CLICK MascotaGuildTrinket13:LeftButton"]
  check(name and string.find(name, "^Guild Helper: ") ~= nil, "el atajo lleva el nombre del addon")
  n.UI.TrinketInit(false)
  env.GetBindingKey, env.GetBindingText, env.C_Container = saved[1], saved[2], saved[3]
end)()

-- 124: revision: clic derecho de los trinkets solo al soltar (el boton recibe bajar y subir) y tiradas que nunca se cierran
local _ = (function()
  print("124. revision: trinkets al soltar y tiradas sin final")
  local n, env = eva.ns, eva.env
  local saved = { env.C_Container, env.GetLootRollItemLink }
  env.C_Container = { GetContainerNumSlots = function() return 0 end }
  n.UI.TrinketInit(true)
  local b = n.UI.TrinketFrame().slots[1]
  local m = n.UI.TrinketMenuFrame()
  if m then m:Hide() end
  local post = b:GetScript("PostClick")
  post(b, "RightButton", true)
  m = n.UI.TrinketMenuFrame()
  check(not (m and m:IsShown()), "al bajar el boton derecho no hace nada")
  post(b, "RightButton", false)
  m = n.UI.TrinketMenuFrame()
  check(m and m:IsShown(), "al soltarlo abre el menu (y no se abre y cierra en el mismo clic)")
  m:Hide()
  n.UI.TrinketInit(false)
  -- tirada de la que el juego no avisa del final
  n.db.rollsOn = true
  local link = "|cff1eff00|Hitem:4242::::::::60:::::|h[Sin final]|h|r"
  env.GetLootRollItemLink = function() return link end
  n.RollsStart(77, 2000)
  local r
  for _, x in ipairs(n.RollsActive()) do if x.id == 77 then r = x end end
  check(r and not r.done, "la tirada empieza")
  H.Settle(20)
  check(r.done, "y se da por terminada sola al pasar su tiempo")
  n.db.rollsOn = false
  env.C_Container, env.GetLootRollItemLink = saved[1], saved[2]
end)()

-- 125: Preparacion por spec y la de otro personaje (como en Guild > BiS)
local _ = (function()
  print("125. preparacion por spec y de otros")
  local n = eva.ns
  local mg = n.PrepRows("MAGE", 1)
  check(mg[1].kind == "flask" and mg[1].ids[1] == 13512 and #mg >= 8, "lista propia del mago arcano")
  check(#n.PrepRows("WARLOCK", 3) > 0 and n.PrepRows("SHAMAN", 2)[1].ids[1] == 13512, "brujo y chaman mejora con su lista")
  -- ver la de otro personaje
  local other
  for c2, e2 in pairs(n.S.roster or {}) do if c2 ~= n.Me() and e2.class then other = c2 end end
  if other then
    n.UI.prepChar = other
    local out, inp = {}, {}
    local ok = pcall(n.UI.TabPrep, n.S, out, inp)
    local hasBack, hasImport = false, false
    for _, r in ipairs(out) do
      if r.btn == "Volver a la mía" then hasBack = true end
      if r.btn == "Importar" then hasImport = true end
    end
    check(ok and hasBack and not hasImport, "la de otro: su lista, sin importar ni editar, y botón para volver")
    n.UI.prepChar = nil
  end
  local out, inp = {}, {}
  check(pcall(n.UI.TabPrep, n.S, out, inp) and inp[1] and inp[1].kind == "picker", "selector para ver la de otro personaje")
end)()

-- 126: cambio de trinket en combate: se apunta, se ve en pequeno y se hace al salir de combate
local _ = (function()
  print("126. cambio de trinket en cola")
  local n, env = eva.ns, eva.env
  local saved = { env.C_Container, env.InCombatLockdown, env.GetInventoryItemID, env.PickupInventoryItem, env.CursorHasItem }
  local equipped = { [13] = 1001, [14] = 1002 }
  local bagItems = { { id = 2002, icon = "icono2002", link = "|cff0070dd|Hitem:2002::::::::60|h[Otro]|h|r" } }
  env.C_Container = { GetContainerNumSlots = function(b) return b == 0 and #bagItems or 0 end,
    GetContainerItemInfo = function(b, s) local it = bagItems[s]; return it and { itemID = it.id, iconFileID = it.icon, hyperlink = it.link } end,
    PickupContainerItem = function(b, s) env.__cursor = bagItems[s].id end }
  env.PickupInventoryItem = function(slot) local old = equipped[slot]; equipped[slot] = env.__cursor; env.__cursor = nil; bagItems[1].id = old end
  env.CursorHasItem = function() return env.__cursor ~= nil end
  env.GetInventoryItemID = function(_, slot) return equipped[slot] end
  local origLoc = env.C_Item
  env.C_Item = setmetatable({ GetItemInfoInstant = function() return nil, nil, nil, "INVTYPE_TRINKET" end }, { __index = origLoc })
  local combat = false
  env.InCombatLockdown = function() return combat end
  n.UI.TrinketInit(true)
  local bar = n.UI.TrinketFrame()
  combat = true
  check(n.TrinketQueueOn(), "viene activado")
  n.TrinketQueue(13, { id = 2002, icon = "icono2002", name = "Otro" })
  n.UI.TrinketRefresh()
  check(bar.slots[1].queued:IsShown() and not bar.slots[2].queued:IsShown(), "se ve en pequeño en el trinket que va a cambiar")
  check(n.TrinketFlushQueue() == false and equipped[13] == 1001, "en combate no cambia nada")
  combat = false
  n.TrinketFlushQueue()
  check(equipped[13] == 2002 and n.TrinketQueued(13) == nil, "al salir de combate se pone y sale de la cola")
  n.UI.TrinketRefresh()
  check(not bar.slots[1].queued:IsShown(), "y el aviso pequeño desaparece")
  n.UI.TrinketInit(false)
  env.C_Container, env.InCombatLockdown, env.GetInventoryItemID, env.PickupInventoryItem, env.CursorHasItem = saved[1], saved[2], saved[3], saved[4], saved[5]
  env.C_Item = origLoc
end)()

-- 127: en el tooltip, de quien de la guild es BiS o sub-BiS un objeto (opcion apagada de serie)
local _ = (function()
  print("127. tooltip: de quien es BiS")
  local n, St = eva.ns, S(eva)
  check(not n.BisWhoOn() and n.BisWhoLines(12345) == nil, "viene apagado")
  n.db.ui.bisWho = true
  local saved = St.roster[caro.guid]
  local base = n.BIS_BASE.WARRIOR
  n.BIS_BASE.WARRIOR = { [1] = { [5] = 55501 }, [2] = { [5] = 55501 }, [3] = { [5] = 55503 } }
  local alt = n.BIS_ALT.WARRIOR
  n.BIS_ALT.WARRIOR = { [1] = { [5] = { 55501, 55502 } } }
  St.roster[caro.guid] = { class = "WARRIOR", role = "dps", main = true, lvl = 60, t = 0 }
  local bis = n.BisWho(55501)
  check(bis and string.find(table.concat(bis, "|"), n.Short(caro.guid) .. " (", 1, true), "sale el nombre de quien lo tiene de BiS")
  local _, sub = n.BisWho(55502)
  check(sub and string.find(table.concat(sub, "|"), n.Short(caro.guid), 1, true), "y el de quien lo tiene de sub-BiS")
  local b3 = n.BisWho(55503)
  check(not (b3 and string.find(table.concat(b3, "|"), n.Short(caro.guid), 1, true)), "el BiS de la spec de tanque no cuenta para un DPS")
  local ls = n.BisWhoLines(55501)
  check(ls and string.find(ls[1], "BiS de:", 1, true), "linea del tooltip")
  check(n.BisWho(55509) == nil, "un objeto que no es de nadie no sale")
  St.roster[caro.guid] = saved
  n.BIS_BASE.WARRIOR, n.BIS_ALT.WARRIOR = base, alt
  n.db.ui.bisWho = nil
end)()

-- 128: cooldowns de profesion: nombre del juego distinto al de la lista (Sastreria/Tailoring = Costura) y tela lunar sin abrir la profesion
local _ = (function()
  print("128. cooldowns de profesion: tela lunar y nombres")
  local n, env = eva.ns, eva.env
  local oIPS, oCS = env.IsPlayerSpell, env.C_Spell
  env.IsPlayerSpell = function() return false end
  n.TodoData().pcd = {}
  n.TodoData().pcd["Sastrería:Tela lunar"] = { prof = "Sastrería", name = "Tela lunar", exp = env.GetServerTime() + 3600 }
  n.TodoData().pcd["Tailoring:Mooncloth"] = { prof = "Tailoring", name = "Mooncloth", exp = env.GetServerTime() + 3600 }
  local l = n.TodoProfCooldowns({ { name = "Costura" } })
  check(#l == 2 and l[1].prof == "Costura", "el cooldown guardado con el nombre del juego sale con la profesion de la lista")
  n.TodoData().pcd = {}
  env.IsPlayerSpell = function(id) return id == 18560 or id == 17187 or id == 11479 end
  env.C_Spell = { GetSpellCooldown = function(id) if id == 18560 then return { startTime = env.GetTime() - 10, duration = 3600 } end return { startTime = 0, duration = 0 } end,
    GetSpellName = function(id) return id == 18560 and "Tela lunar" or "Transmutar: Arcanita" end }
  l = n.TodoProfCooldowns({ { name = "Costura" }, { name = "Alquimia" } })
  local byName = {}
  for _, e in ipairs(l) do byName[e.name] = e end
  check(byName["Tela lunar"] and byName["Tela lunar"].left > 3000, "la tela lunar sale sin abrir la profesion, con lo que falta")
  check(byName["Transmutación"] and byName["Transmutación"].left == 0 and #l == 2, "las transmutaciones salen en una sola linea, listas")
  local ready = n.TodoReadyList()
  local hasT = false
  for _, r in ipairs(ready) do if string.find(r, "Transmutaci", 1, true) then hasT = true end end
  check(hasT, "y entran en el aviso de cooldowns listos")
  env.IsPlayerSpell, env.C_Spell = oIPS, oCS
end)()

-- 129: el mismo objeto dos veces a la vez: cada tirada con lo suyo (por el numero del enlace o por el historial)
local _ = (function()
  print("129. dos tiradas del mismo objeto a la vez")
  local n, env = eva.ns, eva.env
  local G = _G
  local oNeed, oGreed, oWon = G.LOOT_ROLL_NEED, G.LOOT_ROLL_GREED, G.LOOT_ROLL_WON
  local saved = { env.GetLootRollItemLink, env.UnitExists, env.UnitName, env.C_LootHistory }
  G.LOOT_ROLL_NEED = "|HlootHistory:%d|h[Botin]|h: %s ha seleccionado Necesidad para: %s"
  G.LOOT_ROLL_GREED = "|HlootHistory:%d|h[Botin]|h: %s ha seleccionado Codicia para: %s"
  G.LOOT_ROLL_WON = "|HlootHistory:%d|h[Botin]|h: %s gana: %s"
  n.RollsResetPatterns()
  local link = "|cff0070dd|Hitem:4242::::::::60:::::|h[Capa doble]|h|r"
  env.GetLootRollItemLink = function() return link end
  env.UnitExists = function(u) return u == "party1" or u == "party2" end
  env.UnitName = function(u) return ({ player = "Eva Luz", party1 = "Ana Ruiz", party2 = "Beto Sol" })[u] end
  env.C_LootHistory = nil
  local oOn = n.db.rollsOn
  n.db.rollsOn = true
  local function pref(id) return "|HlootHistory:" .. id .. "|h[Botin]|h: " end
  -- con el numero en el enlace: va exacto aunque se elija primero en la segunda
  n.RollsStart(201, 60000); n.RollsStart(202, 60000)
  local a, b
  for _, x in ipairs(n.RollsActive()) do if x.id == 201 then a = x elseif x.id == 202 then b = x end end
  check(a and b and not a.done and not b.done, "las dos tiradas abiertas a la vez")
  n.RollsOnLoot(pref(202) .. "Ana Ruiz ha seleccionado Codicia para: " .. link)
  n.RollsOnLoot(pref(201) .. "Ana Ruiz ha seleccionado Necesidad para: " .. link)
  n.RollsOnLoot(pref(202) .. "Beto Sol gana: " .. link)
  check(a.players["Ana Ruiz"].c == "need" and b.players["Ana Ruiz"].c == "greed", "cada eleccion en su tirada")
  check(b.winner == "Beto Sol" and b.done and not a.winner and not a.done, "el ganador en la suya, y la otra sigue abierta")
  n.RollsOnLoot(pref(201) .. "Ana Ruiz gana: " .. link)
  check(a.winner == "Ana Ruiz" and a.done, "la primera tambien termina con su ganador")
  -- sin numero util en el chat: el historial (un drop por objeto) deja cada tirada como su drop
  n.RollsStart(301, 60000); n.RollsStart(302, 60000)
  local c3, d3
  for _, x in ipairs(n.RollsActive()) do if x.id == 301 then c3 = x elseif x.id == 302 then d3 = x end end
  n.RollsOnLoot(pref(9) .. "Ana Ruiz ha seleccionado Necesidad para: " .. link) -- va a la primera libre
  n.RollsOnLoot(pref(9) .. "Ana Ruiz ha seleccionado Codicia para: " .. link) -- y esta a la otra
  n.RollsOnLoot(pref(9) .. "Beto Sol gana: " .. link) -- el chat no sabe de cual: cierra la primera
  local drops = {
    { lootListID = 77, itemHyperlink = link, rollInfos = { { playerName = "Ana Ruiz", state = 3 } } },
    { lootListID = 78, itemHyperlink = link, winner = { playerName = "Beto Sol" }, rollInfos = {
      { playerName = "Ana Ruiz", state = 0, roll = 50 }, { playerName = "Beto Sol", state = 0, roll = 90, isWinner = true } } },
  }
  env.C_LootHistory = { GetAllEncounterInfos = function() return { { encounterID = 3 } } end,
    GetSortedDropsForEncounter = function() return drops end }
  n.RollsFromHistory()
  local function winnerOf(r) return r.winner end
  local won, open = (winnerOf(c3) and c3 or d3), (winnerOf(c3) and d3 or c3)
  check(won.players["Ana Ruiz"].c == "need" and won.players["Ana Ruiz"].n == 50 and won.players["Beto Sol"].n == 90, "la tirada con ganador tiene lo de su drop")
  check(open.players["Ana Ruiz"].c == "greed" and not open.players["Beto Sol"] and not open.winner and not open.done, "la otra sigue abierta con lo suyo")
  check(won ~= open and won.drop ~= open.drop, "cada una con un drop distinto")
  n.db.rollsOn = oOn
  G.LOOT_ROLL_NEED, G.LOOT_ROLL_GREED, G.LOOT_ROLL_WON = oNeed, oGreed, oWon
  n.RollsResetPatterns()
  env.GetLootRollItemLink, env.UnitExists, env.UnitName, env.C_LootHistory = saved[1], saved[2], saved[3], saved[4]
end)()

-- 130: lo que falta por mazmorra, para cualquier spec y personaje
local _ = (function()
  print("130. BiS que falta por mazmorra, cualquier spec")
  local n = eva.ns
  local base, src = n.BIS_BASE.WARRIOR, n.BIS_SRC
  n.BIS_BASE.WARRIOR = { [1] = { [5] = 66601 }, [3] = { [5] = 66603, [1] = 66604 } }
  n.BIS_SRC = setmetatable({ [66601] = "D|Deadmines|Van Cleef", [66603] = "D|Scholomance|Gandling", [66604] = "Q|Una mision" }, { __index = src })
  local by = n.BisMissingByDungeon(3, caro.guid, "WARRIOR")
  check(by["Scholomance"] and by["Scholomance"][1].id == 66603 and by["Scholomance"][1].boss == "Gandling" and not by["The Deadmines"],
    "sale la mazmorra de la spec elegida, no la de otra")
  by = n.BisMissingByDungeon(1, caro.guid, "WARRIOR")
  check(by["The Deadmines"] and by["The Deadmines"][1].id == 66601, "y cambia al cambiar de spec")
  n.BIS_BASE.WARRIOR, n.BIS_SRC = base, src
end)()

-- 131: susurros a desconectados: el "no se ha encontrado al jugador" del addon se oculta y no se le vuelve a susurrar
local _ = (function()
  print("131. susurros a jugadores desconectados")
  local C = eva.ns.Comm
  local tpl = _G.ERR_CHAT_PLAYER_NOT_FOUND_S or "No player named '%s' is currently playing."
  local before = eva.sent or 0
  C.Send("K;1", "WHISPER", "Ido Lejos")
  C.Send("K;2", "WHISPER", "Ido Lejos")
  C.Pump()
  local after = eva.sent or 0
  check(after > before, "el primer susurro sale")
  check(C.OnNotFound(string.format(tpl, "Ido Lejos")) == true, "el aviso justo despues de un susurro del addon se oculta")
  check(C.IsGone("Ido Lejos"), "y se le da por desconectado unos minutos")
  C.Send("K;3", "WHISPER", "Ido Lejos")
  C.Pump()
  check((eva.sent or 0) == after, "ya no se le susurra mas")
  check(C.OnNotFound(string.format(tpl, "Otro Mas")) == false, "el aviso de un susurro tuyo normal sigue saliendo")
  check(C.OnNotFound("Mensaje del sistema cualquiera") == false, "otros mensajes no se tocan")
end)()

-- 132: un oficial edita el roster de otros (RX): quitar a quien se fue, cambiar rol o main, apuntar
local _ = (function()
  print("132. roster editado por un oficial")
  for _, cl in ipairs({ beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(20)
  caro.class = "PRIEST"
  caro.ns.SetRoster("heal")
  H.Settle(10)
  check(S(eva).roster[caro.guid] ~= nil, "Caro esta apuntada")
  local okE = eva.ns.OfficerSetRoster(caro.guid, nil)
  check(not okE, "un miembro normal no puede tocar el roster de otro")
  check(beto.ns.AmOfficer(), "Beto es oficial")
  check(beto.ns.OfficerSetRoster(caro.guid, "dps", false), "el oficial le cambia el rol y la pone de alter")
  H.Settle(10)
  local e = S(eva).roster[caro.guid]
  check(e and e.role == "dps" and not e.main and e.class == "PRIEST", "llega a todos (" .. tostring(e and e.role) .. ")")
  check(not beto.ns.OfficerSetRoster(caro.guid, "tank"), "un sacerdote no puede ser tanque tampoco asi")
  check(beto.ns.OfficerSetRoster(caro.guid, nil), "y la quita del roster")
  H.Settle(10)
  check(S(eva).roster[caro.guid] == nil and S(caro).roster[caro.guid] == nil, "quitada para todos")
  -- el registro de alguien que no es oficial no cuenta aunque lo mande a mano
  local st = eva.ns.Sim.NewState(1000)
  st = eva.ns.Sim.Run(st, { eva.ns.Sim.Parse("Player-Z#1", "RX;1001;Player-1-ABC;tank;1;WARRIOR;60;r5") }, 1002) or st
  check(st.roster["Player-1-ABC"] == nil, "un RX sin rango de oficial no cuenta")
  local st2 = eva.ns.Sim.NewState(1000)
  st2 = eva.ns.Sim.Run(st2, { eva.ns.Sim.Parse("Player-Z#1", "RX;1001;Player-1-ABC;tank;1;WARRIOR;60;r1") }, 1002) or st2
  check(st2.roster["Player-1-ABC"] and st2.roster["Player-1-ABC"].role == "tank", "con rango de oficial apunta a quien falte")
  beto.ns.UI.OpenTab("roster")
  beto.ns.UI.state = beto.ns.UI.state or {}
  check(pcall(function() beto.ns.UIK.state.rosterEdit = true; beto.ns.UI.RefreshWindow() end), "la vista de editar del oficial se pinta")
  beto.ns.UIK.state.rosterEdit = nil
  caro.ns.SetRoster("heal"); H.Settle(10)
  check(allEqual(H.Hashes({ beto, caro, eva })), "y todos siguen coincidiendo")
end)()

-- 133: quien se ha ido de la guild no cuenta en roster, rankings, selectores ni tooltip
local _ = (function()
  print("133. quien se fue de la guild no cuenta")
  local n = eva.ns
  local oInfo = n.rosterInfo
  n.rosterInfo = {}
  check(n.CharInGuild("Player-9-NOPE") and n.PlayerInGuild("Player-9-NOPE"), "sin lista de la guild cargada, todos cuentan")
  n.rosterInfo = { [eva.guid] = { name = "Eva" }, [beto.guid] = { name = "Beto" } }
  check(n.CharInGuild(beto.guid) and not n.CharInGuild(caro.guid), "con la lista, quien no sale en ella no cuenta")
  check(n.PlayerInGuild(n.PlayerOf(beto.guid)) and not n.PlayerInGuild(n.PlayerOf(caro.guid)), "y lo mismo por jugador")
  check(n.CharInGuild(eva.guid), "tu siempre cuentas")
  n.rosterInfo = oInfo
end)()

-- 134: botin de banda: reservas (SR, doble), bloqueo, tiradas ordenadas, adjudicar, +1, deshacer, poner a cero
local _ = (function()
  print("134. botin de banda con SR y +1")
  for _, cl in ipairs({ beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(20)
  local INST = 5000
  local week = eva.ns.LootWeek()
  eva.ns.AddOwn("LS;" .. eva.ns.Num(eva.env.GetServerTime()) .. ";" .. INST .. ";Cumbre Hyjal;111,222")
  H.Settle(10)
  check(#beto.ns.LootItems(INST) == 2 and beto.ns.LootRaidName(INST) == "Cumbre Hyjal", "el botin visto en la banda llega a todos")
  check(eva.ns.SetReserves(INST, 111, 111), "Eva reserva el mismo objeto dos veces")
  check(caro.ns.AddReserve(INST, 111) and caro.ns.AddReserve(INST, 222), "Caro reserva dos objetos")
  local ok3, e3 = caro.ns.AddReserve(INST, 333)
  check(not ok3 and e3, "no se puede una tercera")
  H.Settle(10)
  local rb = beto.ns.ReservedBy(111, INST)
  check(#rb == 2 and rb[1].ch == eva.guid and rb[1].n == 2, "la reserva doble va primero")
  local tl = beto.ns.ReserveTooltipLines(111)
  check(tl and string.find(tl[1], "x2", 1, true), "el tooltip dice quien lo ha reservado")
  check(not eva.ns.LockReserves(INST, true), "solo un oficial bloquea")
  check(beto.ns.LockReserves(INST, true), "el oficial bloquea las reservas")
  H.Settle(10)
  check(eva.ns.ReservesLocked(INST), "bloqueadas para todos")
  local okL = caro.ns.RemoveReserve(INST, 1)
  check(not okL, "con el bloqueo ya no se pueden cambiar")
  -- una reserva de otra semana no cuenta
  local st = eva.ns.Sim.NewState(1000)
  local T = eva.env.GetServerTime()
  st = eva.ns.Sim.Run(st, { eva.ns.Sim.Parse("Player-Q#1", "SR;" .. T .. ";" .. INST .. ";" .. (week - 1) .. ";111;0") }, T + 1) or st
  check(next(st.sr) == nil or not st.sr[INST .. ":" .. (week - 1)], "una reserva de otra semana no cuenta")
  -- tiradas: Beto reparte
  local env = beto.env
  local saved = { env.IsInRaid, env.GetNumGroupMembers, env.UnitExists, env.UnitName, env.UnitGUID }
  local units = { raid1 = { "Beto Gil", beto.guid }, raid2 = { "Caro Paz", caro.guid }, raid3 = { "Eva Luz", eva.guid } }
  env.IsInRaid = function() return true end
  local oIIG = env.IsInGroup
  env.IsInGroup = function() return true end
  env.GetNumGroupMembers = function() return 3 end
  env.UnitExists = function(u) return units[u] ~= nil or u == "player" end
  env.UnitName = function(u) return units[u] and units[u][1] or saved[4](u) end
  env.UnitGUID = function(u) return units[u] and units[u][2] or saved[5](u) end
  local tpl = _G.RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
  local n = beto.ns
  n.LootStartRoll(INST, 111, "[Objeto 111]", nil)
  n.LootOnSystem(string.format(tpl, "Caro Paz", 95, 1, 100))
  n.LootOnSystem(string.format(tpl, "Eva Luz", 3, 1, 100))
  n.LootOnSystem(string.format(tpl, "Eva Luz", 97, 1, 100))
  n.LootOnSystem(string.format(tpl, "Beto Gil", 99, 1, 100))
  n.LootOnSystem(string.format(tpl, "Caro Paz", 100, 1, 100))
  check(n.LootPanelShown(), "al oficial que reparte le sale la ventanita de reparto")
  local rs = n.LootSortedRolls()
  check(#rs == 3 and rs[1].guid == eva.guid and rs[1].kind == "sr2" and rs[2].guid == caro.guid and rs[2].kind == "sr", "el 97 de Eva supera el 95 de Caro y ambos SR superan el 99 de principal")
  check(rs[2].again, "la segunda tirada de Caro sale marcada y no cuenta")
  check(n.LootGive(eva.guid, "sr2"), "se le da a Eva")
  H.Settle(10)
  local S = eva.ns.S
  check(#S.awards >= 1 and S.awards[#S.awards].who == eva.guid and S.awards[#S.awards].kind == "sr" and (S.plus[eva.guid] or 0) == 0, "ganar con reserva no suma +1")
  n.LootStartRoll(INST, 222, "[Objeto 222]", nil)
  n.LootOnSystem(string.format(tpl, "Eva Luz", 90, 1, 99))
  n.LootOnSystem(string.format(tpl, "Beto Gil", 10, 1, 100))
  rs = n.LootSortedRolls()
  check(rs[1].guid == beto.guid and rs[1].kind == "ms" and rs[2].kind == "os", "principal antes que secundaria")
  n.LootGive(beto.guid, "ms")
  H.Settle(10)
  check(eva.ns.PlusOf(beto.guid) == 1, "ganar en principal suma +1")
  n.LootStartRoll(INST, 333, "[Objeto 333]", nil)
  n.LootOnSystem(string.format(tpl, "Beto Gil", 90, 1, 100))
  n.LootOnSystem(string.format(tpl, "Eva Luz", 20, 1, 100))
  rs = n.LootSortedRolls()
  check(rs[1].guid == eva.guid, "con un +1, Beto va detras aunque saque mas")
  n.LootCancelRoll()
  check(not n.LootPanelShown(), "sin tirada ni cuerpo abierto la ventanita se cierra")
  local last = eva.ns.S.awards[#eva.ns.S.awards]
  check(beto.ns.UndoAward(last.id), "deshacer la ultima adjudicacion")
  H.Settle(10)
  check(eva.ns.PlusOf(beto.guid) == 0, "y se le quita el +1")
  n.LootStartRoll(INST, 222, "[Objeto 222]", nil)
  n.LootOnSystem(string.format(tpl, "Beto Gil", 10, 1, 100))
  n.LootGive(beto.guid, "ms")
  H.Settle(10)
  check(eva.ns.PlusOf(beto.guid) == 1, "otra vez +1")
  check(beto.ns.ResetPlusOnes(INST), "poner los +1 a cero")
  H.Settle(10)
  check(eva.ns.PlusOf(beto.guid) == 0, "a cero para todos")
  -- ventanita para tirar (la recibe toda la banda del grupo de la guild)
  check(n.IsGuildGroup(), "es un grupo de la guild")
  local rolled
  env.RandomRoll = function(lo, hi) rolled = hi end
  n.OnLootMsg("Beto Gil", { "L", "r", "111", "30", "4242", tostring(INST) })
  check(n.RollPopupShown(), "sale la ventanita para tirar")
  n.DoRoll(99)
  check(rolled == 99, "el boton de secundaria tira /roll 99")
  n.OnLootMsg("Beto Gil", { "L", "e", "4242" })
  check(not n.RollPopupShown(), "y se cierra cuando se reparte")
  local oUIG = env.UnitIsInMyGuild
  env.UnitIsInMyGuild = function(u) return u == "raid1" end
  check(not n.IsGuildGroup(), "con mayoria de fuera no es grupo de la guild")
  n.OnLootMsg("Beto Gil", { "L", "r", "111", "30", "4243", tostring(INST) })
  check(not n.RollPopupShown(), "y no sale la ventanita")
  env.UnitIsInMyGuild = oUIG
  -- verdes automaticos
  local gave = {}
  env.GetNumLootItems = function() return 2 end
  env.GetLootSlotLink = function(s) return s == 1 and "|cff1eff00|Hitem:5555::|h[Verde]|h|r" or "|cffa335ee|Hitem:6666::|h[Morado]|h|r" end
  env.GetLootSlotInfo = function(s) return nil, nil, 1, nil, s == 1 and 2 or 4 end
  env.GetMasterLootCandidate = function(s, i) return ({ "Beto Gil", "Caro Paz" })[i] end
  env.GiveMasterLoot = function(s, i) gave[#gave + 1] = s .. ":" .. i end
  env.GetLootMethod = function() return "master", 0, 1 end
  env.UnitIsUnit = function(a, b) return a == "raid1" and b == "player" end
  check(n.LootGiveGreens() == 0, "apagado no da nada")
  n.db.ui.lootGreens, n.db.ui.lootGreensTo = true, "Caro Paz"
  check(n.LootGiveGreens() == 1 and gave[1] == "1:2", "encendido da el verde a quien se eligio y no toca el morado")
  n.db.ui.lootGreens, n.db.ui.lootGreensTo = nil, nil
  env.IsInGroup = oIIG
  env.IsInRaid, env.GetNumGroupMembers, env.UnitExists, env.UnitName, env.UnitGUID = saved[1], saved[2], saved[3], saved[4], saved[5]
  check(pcall(function() eva.ns.UI.OpenTab("botin"); eva.ns.UI.RefreshWindow() end), "la pestana Botin se pinta")
  check(pcall(function() beto.ns.UI.OpenTab("botin"); beto.ns.UI.RefreshWindow() end), "y la del oficial tambien")
  check(allEqual(H.Hashes({ beto, caro, eva })), "y todos siguen coincidiendo")
end)()

-- 135: nombres de Forever (con espacio, con guion, con o sin reino)
local _ = (function()
  print("135. nombres de Forever")
  local n = eva.ns
  check(n.StripRealm("Cline Gloomhaunt-Forever") == "Cline Gloomhaunt", "quita el reino tras el espacio")
  check(n.StripRealm("Cline-Gloomhaunt-ClassicBetaPvP2") == "Cline Gloomhaunt", "con guiones y reino")
  check(n.StripRealm("Cline-Gloomhaunt") == "Cline Gloomhaunt", "con guion y sin reino ya no se queda en el nombre")
  check(n.StripRealm("Ana") == "Ana", "un nombre suelto no cambia")
  check(n.TellName("Cline Gloomhaunt-Forever") == "Cline-Gloomhaunt", "para susurrar o invitar, con guion")
  check(n.NameKey("Cline-Gloomhaunt-ClassicBetaPvP2") == n.NameKey("Cline Gloomhaunt"), "y se reconocen como el mismo")
end)()

-- 136: dos personas con el mismo nombre de pila en el grupo (UnitName da el apellido aparte)
local _ = (function()
  print("136. mismo nombre de pila")
  local n, env = eva.ns, eva.env
  local saved = { env.UnitName, env.UnitExists, env.IsInRaid, env.UnitClass }
  local units = { player = { "Eva", "Luz" }, party1 = { "Juan", "Lopez" }, party2 = { "Juan", "Perez" } }
  env.UnitName = function(u) local x = units[u]; if x then return x[1], x[2] end end
  env.UnitExists = function(u) return units[u] ~= nil end
  env.IsInRaid = function() return false end
  local g = n.RollsGroup()
  local has = {}
  for _, x in ipairs(g) do has[x] = true end
  check(has["Juan Lopez"] and has["Juan Perez"], "salen las dos personas (" .. table.concat(g, ", ") .. ")")
  check(n.RollsCanonName("Juan-Perez") == "Juan Perez" and n.RollsCanonName("Juan-Lopez-Forever") == "Juan Lopez", "y el chat va a cada una")
  check(n.UnitFullName("party1") == "Juan Lopez", "nombre completo de una unidad")
  check(n.RollsCanonName("Eva") == "Eva Luz", "solo con el nombre de pila y una sola Eva, es ella")
  check(n.RollsCanonName("Juan") ~= "Juan Lopez" and n.RollsCanonName("Juan") ~= "Juan Perez", "con dos Juan no se adivina")
  env.UnitClass = function(u) return "Mago", u == "party2" and "MAGE" or "PRIEST" end
  check(n.RollsClassOf("Juan Perez") == "MAGE", "el color de clase va con el nombre completo")
  env.UnitName, env.UnitExists, env.IsInRaid, env.UnitClass = saved[1], saved[2], saved[3], saved[4]
end)()

-- 137: el reparto del botin con dos personas del mismo nombre de pila
local _ = (function()
  print("137. reparto con el mismo nombre de pila")
  local n = eva.ns
  local members = {
    { name = "Juan Lopez", guid = "Player-1-AAA", key = "juanlopez" },
    { name = "Juan Perez", guid = "Player-1-BBB", key = "juanperez" },
    { name = "Ana Ruiz", guid = "Player-1-CCC", key = "anaruiz" },
  }
  local m = n.LootMatchMember("Juan-Perez", members)
  check(m and m.guid == "Player-1-BBB", "con el nombre completo va a la persona correcta")
  m = n.LootMatchMember("Juan Lopez-Forever", members)
  check(m and m.guid == "Player-1-AAA", "tambien con el reino detras")
  local m2, amb = n.LootMatchMember("Juan", members)
  check(m2 == nil and amb, "solo con el nombre de pila y dos Juan, no adivina")
  m = n.LootMatchMember("Ana", members)
  check(m and m.guid == "Player-1-CCC", "con el nombre de pila y una sola Ana, si")
end)()


-- 138: un registro anterior a la copia compactada no se usa, pero se guarda para reenviarlo: si no, a quien le faltara
-- se quedaba en "Sincronizando" para siempre (nadie podia darselo)
local _ = (function()
  print("138. registros anteriores a la copia compactada: se pueden reenviar")
  local n = eva.ns
  local g = n.G()
  local savedSnap = g.snap
  g.snap = g.snap or { day = 0, count = 0, hash = 0, seqAt = {} }
  local day = n.env and n.env.GetServerTime and n.env.GetServerTime() or eva.env.GetServerTime()
  local oldDay = g.snap.day
  g.snap.day = day
  local id = "Player-9-OLDREC#1"
  local payload = "I;" .. n.Num(day - 3600) .. ";Viejo Registro;acc1"
  check(n.StoreRecord(id, payload, true) == false, "no se usa (es anterior a la copia)")
  check(n.RawPayload(g, id) == payload, "pero se puede reenviar a quien lo pida")
  check((g.contig["Player-9-OLDREC"] or 0) >= 1, "y no deja hueco")
  g.old[id] = nil; g.oldN = (g.oldN or 1) - 1; if not next(g.old) then g.old, g.oldN = nil, nil end
  if g.skip then g.skip[id] = nil end
  g.contig["Player-9-OLDREC"], g.maxSeq["Player-9-OLDREC"] = nil, nil
  g.snap.day = oldDay
  if not savedSnap then g.snap = nil end
end)()

-- 139: bandas conocidas de antemano (BotinData.lua): salen sin haber entrado, con su botin por jefe, y la instancia
-- real del juego se asocia sola por el botin que se ve
local _ = (function()
  print("139. botin de las bandas de Forever conocido de antemano")
  local n = eva.ns
  local names = {}
  for _, r in ipairs(n.LootRaids()) do names[r.inst] = r.name end
  check(names[16871] and names[16597] and names[249], "salen Barrow Deeps, Hyjal y Onyxia sin haber entrado")
  local items = n.LootItems(16871)
  check(#items >= 33 and n.LootBossOf(items[1]) == "Chillhowl", "Barrow Deeps con su botin, por jefes en orden")
  check(n.LootBossOf(280213) == "The Wild King", "se sabe que jefe suelta cada objeto")
  check(n.LootCanon(9999, "Cumbre algo", { 278208 }) == 16597, "la instancia real se asocia por el botin que se ve")
  check(n.LootCanon(9999) == 16597, "y se recuerda")
  check(n.LootCanon(8888, "Barrow Deeps") == 16871, "o por el nombre (en ingles)")
  check(n.LootCanon(7777, "Otra banda", { 12345 }) == 7777, "una banda que no esta en la lista sigue con su numero")
  local ok = n.AddReserve(16597, 278208)
  check(ok and n.MyReserves(16597)[1] == 278208, "se puede reservar sin haber entrado")
  n.db.raidAlias[9999], n.db.raidAlias[8888] = nil, nil
  -- la pestana enseña la banda elegida: reservas, botin por jefe y reservas de la guild
  local out, inp = {}, {}
  n.UIK.state.lootInst = nil
  n.UITabs.tabBotin(n.S, out, inp)
  local txt = {}
  for _, r in ipairs(out) do txt[#txt + 1] = tostring(r.text) end
  txt = table.concat(txt, "\n")
  check(n.UIK.state.lootInst ~= nil and #inp >= 1 and txt:find("Chillhowl", 1, true) and txt:upper():find("TUS RESERVAS", 1, true),
    "la pestana Botin enseña la banda elegida con su botin por jefe")
  -- quien ve botin apunta la instancia real con un objeto: los demas la asocian sin haber visto nada
  n.AddOwn("LS;" .. n.Num(eva.env.GetServerTime()) .. ";6000;Cumbre Hyjal;278208")
  H.Settle(10)
  check(beto.ns.LootCanon(6000, "Cumbre Hyjal") == 16597, "los demas asocian la instancia real a la banda")
  local seen = 0
  for _, r in ipairs(beto.ns.LootRaids()) do if r.inst == 6000 or r.inst == 16597 then seen = seen + 1 end end
  check(seen == 1, "y no sale repetida en la lista")
end)()

-- 140: registros anteriores a la copia compactada que ya no tiene nadie (el autor los borro al recibir la copia):
-- quien los cuenta avisa con "X" y quien tiene la misma copia deja de esperarlos; y al compactar ya no se borran los
-- que la copia no incluye
local _ = (function()
  print("140. registros viejos perdidos: dejan de esperarse")
  local n, g = eva.ns, eva.ns.G()
  local A = "Player-9-ELEEZ"
  local savedSnap = g.snap
  g.snap = { day = 1000, count = 0, hash = 0, seqAt = {}, state = savedSnap and savedSnap.state }
  -- quien ayuda: los cuenta (saltados) pero no tiene el texto
  local h = beto.ns.G()
  local hSnap = h.snap
  h.snap = { day = 1000, count = 0, hash = 0, seqAt = {}, state = hSnap and hSnap.state }
  h.skip = h.skip or {}
  for i = 1, 30 do h.skip[A .. "#" .. i] = true end
  h.maxSeq[A] = 30
  beto.ns.UpdateContig(h, A)
  local sentMsgs = {}
  local oSend = beto.ns.Comm.Send
  beto.ns.Comm.Send = function(text) sentMsgs[#sentMsgs + 1] = text end
  beto.ns.Comm.SendSkips(h, {}, 1000, "GUILD", nil)
  beto.ns.Comm.Send = oSend
  local msg
  for _, t in ipairs(sentMsgs) do if t:find(A, 1, true) then msg = t end end
  check(msg == "X;1000;" .. A .. ";1-30", "quien los cuenta sin tenerlos avisa (" .. tostring(msg) .. ")")
  n.Comm.OnMessage(msg, "GUILD", "Beto")
  check((g.contig[A] or 0) == 30, "y quien tiene la misma copia deja de esperarlos")
  -- con otra copia no se hace caso
  n.Comm.OnMessage("X;999;Player-9-OTRO;1-5", "GUILD", "Beto")
  check((g.contig["Player-9-OTRO"] or 0) == 0, "con otra copia compactada no se hace caso")
  -- al compactar, lo que la copia no incluye se guarda para reenviarlo
  g.recs[A .. "#31"] = "I;" .. n.Num(500) .. ";Elee Forever;acc9"
  g.snap.seqAt[A] = 30
  local done = false
  n.PruneBefore(g, 1000, function() done = true end)
  H.Settle(2)
  check(done and g.recs[A .. "#31"] == nil and n.RawPayload(g, A .. "#31") ~= nil, "al compactar no se pierde lo que la copia no incluye")
  -- limpiar
  for i = 1, 31 do g.skip[A .. "#" .. i] = nil; h.skip[A .. "#" .. i] = nil end
  if g.old then g.old[A .. "#31"] = nil; g.oldN = (g.oldN or 1) - 1; if not next(g.old) then g.old, g.oldN = nil, nil end end
  g.contig[A], g.maxSeq[A], h.contig[A], h.maxSeq[A] = nil, nil, nil, nil
  g.snap, h.snap = savedSnap, hSnap
end)()

-- 141: dentro de una banda de verdad el addon sabe en que banda esta (GetInstanceInfo da el id en el 8o valor: antes
-- se perdia y no salia la ventanita de reparto)
local _ = (function()
  print("141. en una banda: se reconoce la banda (id de instancia en el 8o valor)")
  local n, env = eva.ns, eva.env
  local oII, oGII = env.IsInInstance, env.GetInstanceInfo
  env.IsInInstance = function() return true, "raid" end
  env.GetInstanceInfo = function() return "Cavernas del Tumulo", "raid", 14, "10 jugadores", 10, 0, false, 2950 end
  local inst = n.LootCurrentRaid({ 278555 })
  check(inst == 16871, "dentro de Barrow Deeps se reconoce la banda (" .. tostring(inst) .. ")")
  local diag = n.LootDiag()
  check(#diag == 6 and diag[3]:find("id=2950", 1, true) ~= nil, "/mascota botin explica lo que mira el addon")
  n.db.raidAlias[2950] = nil
  env.IsInInstance, env.GetInstanceInfo = oII, oGII
end)()

-- 142: la tarjeta para tirar va por su propio prefijo (el limite de envio del juego va por prefijo y la sincronizacion
-- lo gastaba): llega por los dos, sale una vez, y si llega tarde sale con el tiempo que le queda o no sale
local _ = (function()
  print("142. tiradas de botin por su propio prefijo")
  local n, env = beto.ns, beto.env
  local shown = {}
  local oShow, oGG = n.RollPopupShow, n.IsGuildGroup
  n.RollPopupShow = function(info) shown[#shown + 1] = info end
  n.IsGuildGroup = function() return true end
  local now_ = env.GetServerTime()
  -- El mensaje con 20 s de retraso debe ser mas reciente que el activo.
  local msg = "L;r;278208;60;424242;16597;" .. (now_ - 35)
  H.Fire(beto, "CHAT_MSG_ADDON", n.PREFIX_LOOT, msg, "RAID", "Ana-Forever")
  H.Fire(beto, "CHAT_MSG_ADDON", n.PREFIX, msg, "RAID", "Ana-Forever")
  check(#shown == 1 and shown[1].token == 424242, "llega por su prefijo y por el de siempre, pero sale una vez")
  n.Comm.OnMessage("L;r;278208;60;414141;16597;" .. (now_ - 40), "RAID", "Ana-Forever")
  check(#shown == 1 and n.LootRoll.token == 424242, "un reintento anterior no sustituye la tirada activa")
  n.Comm.OnMessage("L;r;278208;60;515151;16597;" .. (now_ - 58), "RAID", "Beto-Forever")
  check(#shown == 1, "si llega cuando ya casi se ha acabado, no sale")
  n.Comm.OnMessage("L;r;278208;60;616161;16597;" .. (now_ - 20), "RAID", "Ana-Forever")
  check(#shown == 2 and shown[2].secs == 40 and n.LootRoll.token == 616161, "si llega algo tarde, con el tiempo que le queda")
  n.Comm.OnMessage("L;e;717171", "RAID", "Ana-Forever")
  n.Comm.OnMessage("L;r;278208;60;717171;16597;" .. now_, "RAID", "Ana-Forever")
  check(#shown == 2, "si ya se acabo, no se abre")
  n.RollPopupShow, n.IsGuildGroup = oShow, oGG
end)()

-- 143: la ventana de tiradas es publica: quien no reparte ve las /roll ordenadas con reservas y +1, sin boton Dar
local _ = (function()
  print("143. ventana de tiradas publica")
  local n = beto.ns
  local oGG, oShow = n.IsGuildGroup, n.RollPopupShow
  n.IsGuildGroup = function() return true end
  n.RollPopupShow = function() end
  n.LootRoll = nil
  n.Comm.OnMessage("L;r;278208;60;818181;16597;" .. beto.env.GetServerTime(), "RAID", "Ana-Forever")
  check(n.LootRoll and n.LootRoll.watch and n.LootRoll.token == 818181, "a quien no reparte se le abre la ventana de tiradas")
  local ok, why = n.LootGive("x", "ms")
  check(not ok, "pero no puede dar el objeto")
  n.Comm.OnMessage("L;e;818181", "RAID", "Ana-Forever")
  check(n.LootRoll == nil or n.LootRoll.ended, "al acabar se marca cerrada")
  n.LootRoll = nil
  n.IsGuildGroup, n.RollPopupShow = oGG, oShow
end)()

-- 154: dos listas de BiS: la de banda (BisT1.lua, "BiS", de serie) y la pre-raid (BiS.lua, "Pre-BiS")
local _ = (function()
  print("154. BiS de banda y Pre-BiS")
  local n = eva.ns
  local old = n.db.ui.bisPhase
  n.db.ui.bisPhase = nil
  check(n.BisPhase() == "t1", "de serie, la lista de banda")
  check(n.BisItem(nil, nil, "MAGE", 2, 1) == 280455 and n.BisItem(nil, nil, "MAGE", 2, 9) == 279047, "mago fuego: BiS de banda")
  local k, src = n.BisSource(279047)
  check(k == "A" and src and src:find("Onyxia", 1, true), "el origen de un objeto de banda sale de su banda y jefe (" .. tostring(src) .. ")")
  local opts = n.BisOptions("MAGE", 2, 1)
  check(#opts >= 5 and opts[1].id == 280455 and opts[1].bis, "el selector usa las alternativas de banda")
  n.SetBisPhase("pre")
  check(n.BisPhase() == "pre" and n.BisItem(nil, nil, "MAGE", 2, 1) == n.BIS_BASE.MAGE[2][1], "y se puede volver a la Pre-BiS")
  n.db.ui.bisPhase = old
end)()

print("== 155. Anuncio de reclutamiento en mazmorra ==")
do
  local ns0 = eva.ns
  local cfg = ns0.RecruitCfg()
  local pop0 = ns0.UI.RecruitPopup()
  if pop0 then pop0:Hide() end
  local on0, last0, inst0, dg0 = cfg.on, cfg.last, eva.inInstance, cfg.inDungeon
  local IsI = eva.env.IsInInstance
  cfg.on = true; cfg.last = 1; cfg.inDungeon = nil
  eva.inInstance = true
  eva.env.IsInInstance = function() return true, "party" end
  ns0.UI.RecruitTick()
  local pop = ns0.UI.RecruitPopup()
  check(not (pop and pop:IsShown()), "en mazmorra, de serie, no avisa")
  pcall(function() ns0.UI.OpenTab("reclutar"); ns0.UI.RefreshWindow() end)
  local b
  for _, r in ipairs(ns0.UI._rows) do if r._shown and r.btn._shown and r.btn.label._text == "Avisar también en mazmorra" then b = r.btn end end
  check(b ~= nil, "hay botón para avisar también en mazmorra")
  if b then b.fn() end
  check(cfg.inDungeon == true, "se activa")
  ns0.UI.RecruitTick()
  pop = ns0.UI.RecruitPopup()
  check(pop and pop:IsShown(), "con la opción, en mazmorra sí avisa")
  if pop then pop:Hide() end
  eva.env.IsInInstance = function() return true, "raid" end
  ns0.UI.RecruitTick()
  pop = ns0.UI.RecruitPopup()
  check(not (pop and pop:IsShown()), "en banda sigue sin avisar")
  eva.env.IsInInstance = IsI
  cfg.on, cfg.last, eva.inInstance, cfg.inDungeon = on0, last0, inst0, dg0
end

print("== 156. Zona, terreno y trinkets por jefe ==")
do
  local ns0, env = eva.ns, eva.env
  local keys = { "IsInInstance", "GetInstanceInfo", "GetRealZoneText", "GetSubZoneText", "UnitExists", "UnitIsPlayer", "UnitIsDead",
    "UnitName", "UnitClassification", "UnitLevel", "UnitGUID", "UnitCreatureType", "C_TooltipInfo", "InCombatLockdown" }
  local sv = {}
  for _, k in ipairs(keys) do sv[k] = env[k] end
  local fns = { TrinketEquipped = ns0.TrinketEquipped, TrinketBagList = ns0.TrinketBagList, TrinketEquip = ns0.TrinketEquip }
  -- trinkets: puestos 100 y 101; en la mochila el Sello del Alba (13209) y uno de bosque (500)
  local eq = { [13] = 100, [14] = 101 }
  local bag = { { bag = 0, slot = 1, id = 13209, name = "Sello" }, { bag = 0, slot = 2, id = 500, name = "Runa" } }
  local tips = { [1] = { "Equipado: +14 de poder de ataque. Triplicado en zonas de bosque y pradera." }, [2] = { "Sin nada especial" } }
  ns0.TrinketEquipped = function(s) return eq[s] and { id = eq[s], slot = s } or nil end
  ns0.TrinketBagList = function()
    local out = {}
    for _, e in ipairs(bag) do local hit = false; for _, v in pairs(eq) do if v == e.id then hit = true end end; if not hit then out[#out + 1] = e end end
    return out
  end
  ns0.TrinketEquip = function(e, slot) eq[slot] = e.id; return true end
  env.C_TooltipInfo = { GetBagItem = function(b, s) local t = { lines = { { leftText = "nombre" } } }
    for _, l in ipairs((s == 2 and tips[1]) or tips[2]) do t.lines[#t.lines + 1] = { leftText = l } end; return t end }
  env.InCombatLockdown = function() return false end
  -- descripcion -> terrenos (el nombre "Heart of the Mountain" no cuenta)
  local b = ns0.BiomesInText({ "Use: +29 Frost damage. Doubled in snowy areas." })
  check(b and b.snow and not b.mountain, "lee el terreno de la descripción (nevado)")
  check(ns0.BiomesInText({ "Heart of the Mountain" }) == nil, "sin hablar de zonas no marca terreno")
  -- zona de banda con terreno
  env.IsInInstance = function() return true, "raid" end
  env.GetInstanceInfo = function() return "Onyxia's Lair", "raid", 0, "", 40, 0, false, 249 end
  env.GetRealZoneText = function() return "Onyxia's Lair" end
  env.GetSubZoneText = function() return "Guarida" end
  local zt = ns0.RaidZoneText()
  check(zt and zt:find("Guarida", 1, true) and zt:find("Caverna", 1, true), "en banda: zona, subzona y terreno (" .. tostring(zt) .. ")")
  env.GetInstanceInfo = function() return "Hyjal Summit", "raid", 0, "", 20, 0, false, 9999 end
  env.GetRealZoneText = function() return "Hyjal Summit" end
  check(ns0.RaidZoneText():find("terreno desconocido", 1, true), "sin datos: terreno desconocido")
  -- jefe no-muerto: recomienda el Sello del Alba
  env.UnitExists = function(u) return u == "target" end
  env.UnitIsPlayer = function() return false end
  env.UnitIsDead = function() return false end
  env.UnitName = function(u) if u == "target" then return "Kathris the Haunted" end return eva.name end
  env.UnitClassification = function() return "elite" end
  env.UnitLevel = function() return 62 end
  env.UnitGUID = function(u) if u == "target" then return "Creature-0-1-2-3-123456-0000" end return eva.guid end
  env.UnitCreatureType = function() return "No-muerto" end
  local key, nm2 = ns0.BossOf("target")
  check(key == "n123456" and nm2 == "Kathris the Haunted", "reconoce al jefe por la lista de la banda")
  ns0.BossTrinketCheck()
  local P = ns0.BossTrinketPopup()
  check(P and P:IsShown() and P.rec and P.rec.ids[1] == 13209, "jefe no-muerto: recomienda el Sello del Alba de la mochila")
  P.put.fn()
  check(eq[13] == 13209 or eq[14] == 13209, "Ponerlos lo equipa")
  -- guardar los que llevo y que la proxima vez los recomiende
  ns0.BossTrinketSave(key, nm2)
  local rec = ns0.BossTrinketRec(key, "No-muerto")
  check(rec and rec.why == "guardado", "lo guardado manda")
  check(not ns0.BossTrinketMissing(rec), "y si ya lo llevas no hay nada que poner")
  ns0.BossTrinketForget(key)
  -- terreno: en un bosque recomienda el trinket de bosque
  env.IsInInstance = function() return true, "party" end
  env.GetInstanceInfo = function() return "Dire Maul", "party", 0, "", 5, 0, false, 429 end
  env.UnitCreatureType = function() return "Bestia" end
  local here = ns0.BiomeTrinketsHere()
  check(#here == 1 and here[1].id == 500, "en La Masacre (bosque) ve el trinket de bosque de la mochila")
  local r2 = ns0.BossTrinketRec("nX", "Bestia")
  check(r2 and r2.why == "terreno" and r2.ids[1] == 500, "y lo recomienda para el jefe")
  local said = #(eva.chat or {})
  check(not ns0.RaidZoneOn(), "lo del terreno viene apagado de serie")
  ns0.BiomeNotice()
  check(#(eva.chat or {}) == said, "apagado: no avisa del terreno")
  eva.ns.db.ui.raidZone = true
  ns0.BiomeNotice()
  check(#(eva.chat or {}) > said, "aviso en el chat al entrar")
  eva.ns.db.ui.raidZone = nil
  -- Warcraft Logs: un picaro sutileza contra Kathris lleva el Sello del Alba (13209) segun los registros
  check(ns0.BossLogsList("Bandalar", "ROGUE", 3) ~= nil, "los datos de logs valen con el nombre corto del jefe")
  local svUC, svSpec = env.UnitClass, ns0.MySpec
  env.UnitClass = function() return "Pícaro", "ROGUE" end
  ns0.MySpec = function() return 3 end
  ns0.BossTrinketForget("n123456")
  eq[13], eq[14] = 100, 101
  local r3 = ns0.BossTrinketRec("n123456", "No-muerto", "Kathris the Haunted")
  check(r3 and r3.why == "logs" and r3.ids[1] == 13209 and r3.info[1][2] >= 50, "Kathris: los logs recomiendan el Sello del Alba (" .. tostring(r3 and r3.why) .. ")")
  env.UnitClass, ns0.MySpec = svUC, svSpec
  -- terreno del jefe y del ala de la banda
  local bb = ns0.BossBiomes("Anara Chillwind")
  check(bb and bb.snow, "Anara Chillwind: ala nevada")
  check(ns0.BossBiomes("Bandalar, Summit Guardian").forest, "Bandalar: bosque (también con el título)")
  env.IsInInstance = function() return true, "raid" end
  env.GetInstanceInfo = function() return "Hyjal Summit", "raid", 0, "", 20, 0, false, 9999 end
  env.GetSubZoneText = function() return "Southern Peaks" end
  check(ns0.CurrentBiomes() and ns0.CurrentBiomes().snow, "en Southern Peaks el terreno es nevado")
  local svLCR = ns0.LootCurrentRaid
  env.GetSubZoneText = function() return "Prision" end
  ns0.LootCurrentRaid = function() return 16871, "Barrow Deeps" end
  check(ns0.CurrentBiomes() and ns0.CurrentBiomes().cavern, "Barrow Deeps: caverna")
  ns0.LootCurrentRaid = svLCR
  -- opcion apagada
  eva.ns.db.ui.bossTrinket = false
  P:Hide(); ns0.BossTrinketCheck()
  check(not P:IsShown(), "apagado: no sale")
  eva.ns.db.ui.bossTrinket = nil
  for _, k in ipairs(keys) do env[k] = sv[k] end
  for k, f in pairs(fns) do ns0[k] = f end
  P:Hide()
end

print("== 157. Ventanas de Necesidad / Codicia / Pasar ==")
do
  local ns0, env = eva.ns, eva.env
  local sv = { GetLootRollItemInfo = env.GetLootRollItemInfo, GetLootRollItemLink = env.GetLootRollItemLink, RollOnLoot = env.RollOnLoot }
  local rolled = {}
  env.GetLootRollItemInfo = function(id) return 134400, "Objeto " .. id, 1, 4, id == 2, id ~= 3, true end
  env.GetLootRollItemLink = function(id) return "|cffa335ee|Hitem:" .. id .. "|h[Objeto]|h|r" end
  env.RollOnLoot = function(id, kind) rolled[#rolled + 1] = id .. ":" .. kind end
  for id = 1, 5 do ns0.GLAdd(id, 60000) end
  local st = ns0.GLState()
  local open = 0
  for _, c in ipairs(st) do if c.open then open = open + 1 end end
  check(#st == 5 and open == 3 and not st[4].open and not st[5].open, "5 objetos: 3 desplegados y 2 minimizados")
  ns0.GLToggle(4)
  check(ns0.GLState()[4].open, "+ despliega uno minimizado")
  ns0.GLToggle(4)
  check(not ns0.GLState()[4].open, "- lo vuelve a minimizar")
  ns0.GLRoll(1, 1)
  check(rolled[1] == "1:1", "Necesidad tira con RollOnLoot(id, 1)")
  st = ns0.GLState()
  check(#st == 4 and st[3].id == 4 and not st[3].open and st[4].open, "solo se abre la siguiente automatica")
  ns0.GLEnd(2); ns0.GLDismiss(3)
  st = ns0.GLState()
  check(#st == 2 and not st[1].open and st[2].open, "cerrar respeta el minimizado manual")
  ns0.GLRoll(4, 2); ns0.GLRoll(5, 0)
  check(rolled[2] == "4:2" and rolled[3] == "5:0" and #ns0.GLState() == 0, "Codicia (2) y Pasar (0)")
  for k, f in pairs(sv) do env[k] = f end
end

print("== 158. +1 a mano y repaso de la banda ==")
do
  local base = eva.ns.PlusOf(caro.guid)
  check(beto.ns.AdjustPlusOne(caro.guid, 1), "un oficial suma +1")
  check(beto.ns.AdjustPlusOne(caro.guid, 1), "y otro")
  H.Settle(10)
  check(eva.ns.PlusOf(caro.guid) == base + 2, "todos lo ven (" .. eva.ns.PlusOf(caro.guid) .. ")")
  check(beto.ns.AdjustPlusOne(caro.guid, -1), "un oficial quita uno")
  H.Settle(10)
  check(eva.ns.PlusOf(caro.guid) == base + 1, "baja uno")
  check(not eva.ns.AdjustPlusOne(caro.guid, 1), "un miembro normal no puede")
  while beto.ns.PlusOf(caro.guid) > 0 do beto.ns.AdjustPlusOne(caro.guid, -1); H.Settle(5) end
  check(not beto.ns.AdjustPlusOne(caro.guid, -1), "no baja de cero")
  -- repaso: la respuesta lleva lo de tu personaje y el oficial la apunta
  local st = eva.ns.RCMyStatus()
  check(type(st) == "table" and tonumber(st.dur) and st.flask, "cada uno calcula lo suyo")
  beto.ns.RC.token = 4242
  beto.ns.RC.answers = {}
  beto.ns.OnCheckMsg("Eva Luz", beto.ns.Split(eva.ns.RCAnswerPayload(4242), ";"))
  check(beto.ns.RC.answers[eva.guid] ~= nil, "el oficial apunta la respuesta")
  beto.ns.OnCheckMsg("Eva Luz", beto.ns.Split("C;a;1;" .. caro.guid .. ";1;1;0;0;-;0;0;100", ";"))
  check(beto.ns.RC.answers[caro.guid] == nil, "una respuesta de otro repaso no cuenta")
  beto.ns.OnCheckMsg("Caro Paz", beto.ns.Split("C;a;4242;" .. caro.guid .. ";0;1;0;2;-;3;2;20", ";"))
  local a = beto.ns.RC.answers[caro.guid]
  check(a and a.flask == "0" and a.elNeed == 2 and a.noEnch == 2 and a.dur == 20, "se leen todos los campos")
  check(type(beto.ns.RCAnnounceText()) == "string", "texto para avisar en banda")
  beto.ns.OnCheckMsg("x", { "C", "a" }); beto.ns.OnCheckMsg("x", { "C", "q" }); beto.ns.OnCheckMsg("x", {})
  check(true, "mensajes rotos no fallan")
end

print("== 159. Consumibles que no son los de la lista ==")
do
  local ns0, env = eva.ns, eva.env
  local svG, svC = env.GetItemSpell, env.C_Item
  env.GetItemSpell = function(id) return "Buff" .. id end
  env.C_Item = nil
  local rows = { { kind = "flask", ids = { 13512 } } }
  local o = ns0.PrepOthersActive(rows, { Buff13510 = true })
  check(#o == 1 and o[1].id == 13510 and o[1].kind == "flask", "lleva otro frasco que conoce el addon (Titanes)")
  check(#ns0.PrepOthersActive({ { kind = "flask", ids = { 13510 } } }, { Buff13510 = true }) == 0, "si es el de su lista no sale como otro")
  check(#ns0.PrepOthersActive(rows, {}) == 0, "sin buff no hay nada")
  -- la respuesta del repaso lleva los otros y el oficial los lee
  beto.ns.RC.token = 777; beto.ns.RC.answers = {}
  beto.ns.OnCheckMsg("Caro Paz", beto.ns.Split("C;a;777;" .. caro.guid .. ";o;1;2;2;-;1;0;90;13510,9187", ";"))
  local a = beto.ns.RC.answers[caro.guid]
  check(a and a.flask == "o" and a.others[1] == 13510 and a.others[2] == 9187, "repaso: frasco 'otro' y lista de otros consumibles")
  local bad = 0
  for _, r in ipairs(beto.ns.RCRows()) do if r.guid == caro.guid then bad = #r.bad end end
  check(bad == 0, "llevar otro frasco no cuenta como que le falta")
  env.GetItemSpell, env.C_Item = svG, svC
end

print("== 160. Bloqueo de reservas con la banda asociada despues ==")
do
  local REAL, SEED = 777001, 16871
  local wk = beto.ns.LootWeek()
  -- el oficial bloquea dentro de la banda antes de que se asocie (numero real) y luego se asocia a la conocida
  check(beto.ns.LockReserves(REAL, true), "bloquea con el numero real")
  H.Settle(10)
  check(beto.ns.ReservesLocked(REAL), "bloqueada con el numero real")
  beto.ns.db.raidAlias = beto.ns.db.raidAlias or {}
  beto.ns.db.raidAlias[REAL] = SEED
  check(beto.ns.ReservesLocked(SEED), "y se ve bloqueada en la banda conocida una vez asociada")
  check(beto.ns.LockReserves(SEED, false), "desbloquear desde la conocida")
  H.Settle(10)
  check(not beto.ns.ReservesLocked(SEED) and not beto.ns.ReservesLocked(REAL), "quita tambien el bloqueo del numero real")
  -- reservar con el numero real se guarda en la conocida
  beto.ns.SetReserves(REAL, 0, 0)
  H.Settle(10)
  check(beto.ns.S.sr[SEED .. ":" .. wk] ~= nil and beto.ns.S.sr[REAL .. ":" .. wk] == nil, "reservar con el numero real va a la conocida")
  beto.ns.db.raidAlias[REAL] = nil
end

print("== 161. Encantamientos en la ficha de personaje ==")
do
  local ns0 = eva.ns
  check(ns0.AddOwn("EE;" .. ns0.Num(eva.env.GetServerTime()) .. ";2504,0,1219580.-12.10153"), "manda encantamientos del equipo")
  H.Settle(10)
  local gx = beto.ns.S.gearX and beto.ns.S.gearX[eva.guid]
  check(gx and gx.s == "2504,0,1219580.-12.10153", "los demas lo reciben")
  local x = beto.ns.ParseGearExtra(gx and gx.s)
  check(x[1].e == 2504 and x[2].e == 0 and x[3].e == 1219580 and x[3].s == -12 and x[3].b == 10153, "se lee por hueco")
  check(beto.ns.GearLink(19019, x[1]) == "item:19019:2504::::::::::::", "enlace con encantamiento")
  check(beto.ns.GearLink(19019, x[3]) == "item:19019:1219580:::::-12::::::1:10153", "enlace con sufijo y bonus")
  check(beto.ns.GearLink(19019, x[2]) == "item:19019", "sin nada, enlace normal")
  check(not beto.ns.Sim.Parse("x#1", "EE;1;abc"), "un EE con basura no vale")
end

print("== 162. Buscador en la pestana Botin ==")
do
  local n = beto.ns
  local function render(filter)
    n.UIK.state.lootInst = 16871
    n.UIK.state.lootFilter = filter
    local out, inp = {}, {}
    n.UITabs.tabBotin(n.S, out, inp)
    local rows, txt = 0, {}
    for _, r in ipairs(out) do if r.item and r.btn == n.L("Reservar") then rows = rows + 1 end; txt[#txt + 1] = tostring(r.text) end
    return rows, table.concat(txt, "\n"), inp
  end
  local all, _, inp = render(nil)
  local hasSearch = false
  for _, d in ipairs(inp) do if d.onChange then hasSearch = true end end
  check(hasSearch, "hay buscador que filtra al escribir")
  local some, txt = render("chillhowl")
  check(all > 20 and some > 0 and some < all, "buscar por jefe deja solo su botin (" .. some .. " de " .. all .. ")")
  local none, txt2 = render("zzzz no existe")
  check(none == 0 and txt2:find(n.L("Ningún objeto coincide con la búsqueda."), 1, true), "sin coincidencias lo dice")
  n.UIK.state.lootFilter = nil
end

print("== 163. Tooltips cortos ==")
do
  local n = eva.ns
  local list = {}
  for i = 1, 12 do list[i] = "Nombre" .. i .. " Apellido" .. i end
  local t = n.TipList("|cfff48cbaReservado por:|r", list)
  local vis = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
  check(#vis <= n.TIP_MAX + 12 and t:find("...", 1, true) and t:find("(+", 1, true), "muchos nombres: se corta con ... y cuantos faltan (" .. vis .. ")")
  local t2 = n.TipList("BiS de:", { "Ana", "Beto" })
  check(t2 == "BiS de: Ana, Beto", "pocos nombres: salen todos")
  check(n.TipList("X:", { string.rep("a", 80) }):find("aaaa", 1, true), "al menos sale uno aunque sea largo")
end

print("== 164. Nada se queda tapando la pantalla ==")
do
  local ns0 = eva.ns
  check(not ns0.GLStale({ left = 10 }, 100), "tarjeta con tiempo: se queda")
  local c = { left = 0 }
  check(not ns0.GLStale(c, 100), "tiempo a cero: espera un poco al aviso del juego")
  check(ns0.GLStale(c, 104), "y a los 3 s sin aviso se quita sola")
  check(ns0.GLStale({ t0 = 0 }, 301), "sin saber el tiempo, a los 5 min se quita")
  local okPet = pcall(ns0.UI.SetCombat, true); pcall(ns0.UI.SetCombat, false)
  check(okPet, "la mascota deja pasar los clics en combate sin error")
end

print("== 165. El contenedor de tiradas del juego no tapa clics ==")
do
  local ns0 = eva.ns
  local mouse = true
  local box = { EnableMouse = function(_, v) mouse = v end, HookScript = function() end }
  local sv = _G.GroupLootContainer
  _G.GroupLootContainer = box -- (el addon lo busca en _G, como en el juego)
  ns0.GLHideBlizzard()
  check(mouse == false, "GroupLootContainer deja de coger el raton")
  _G.GroupLootContainer = sv
end

print("== 166. El anuncio de reclutamiento sale escrito en la caja para cambiarlo ==")
do
  local ns0 = eva.ns
  local cfg = ns0.RecruitCfg()
  cfg.msg = "Sons of Odyn recluta, susurra"
  pcall(function() ns0.UI.OpenTab("reclutar"); ns0.UI.RefreshWindow() end)
  local w = ns0.UI._inputs[1]
  check(w and w.box:GetText() == cfg.msg, "la caja empieza con el anuncio guardado")
  w.box:SetText("Sons of Odyn recluta, susurra a Ana")
  ns0.UI.RefreshWindow()
  check(w.box:GetText() == "Sons of Odyn recluta, susurra a Ana", "lo que escribes no se pisa al repintar")
  cfg.msg = ns0.RECRUIT_DEFAULT
  ns0.UI.RefreshWindow()
  check(w.box:GetText() == ns0.RECRUIT_DEFAULT, "al cambiar el anuncio guardado, la caja lo muestra")
  pcall(function() ns0.UI.OpenTab("perfil"); ns0.UI.RefreshWindow() end)
  check(ns0.UI._inputs[1].box:GetText() ~= ns0.RECRUIT_DEFAULT, "al salir de la pestaña la caja se vacía")
end
