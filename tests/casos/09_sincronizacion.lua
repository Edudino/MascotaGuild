-- 09_sincronizacion (sacado de run.lua en la 1.60.0)
-- 84: con la cola de envio ocupada los envios de registros esperan (antes llenaban la cola y se perdian mensajes)
local _ = (function()
  print("84. cola de envio ocupada")
  local C = eva.ns.Comm
  for _, cl in ipairs({ ana, beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(10)
  local g = eva.ns.G()
  local me = eva.ns.Me()
  local top = (g.contig[me] or 0)
  check(top >= 3, "eva tiene registros propios para mandar (" .. top .. ")")
  H.Settle(30)
  check(not C.QueueBusy(), "al principio la cola no esta ocupada")
  local _, _, p0 = C.QueueSizes()
  for i = 1, 300 do C.Send("X;" .. i, "GUILD", nil, true) end
  check(C.QueueBusy(), "con 300 mensajes de baja prioridad la cola esta ocupada")
  C.SchedulePushRange(g, me, 1, top, 0)
  local _, _, p1 = C.QueueSizes()
  check(p1 == p0, "con la cola ocupada no se programan envios (" .. p0 .. " -> " .. p1 .. ")")
  local full0 = C.oversize.full or 0
  for i = 1, 400 do C.Send("X;" .. i, "GUILD", nil, true) end
  check((C.oversize.full or 0) > full0, "los mensajes que no caben en la cola se cuentan")
  -- con mucho envio en segundo plano los juegos no se quedan bloqueados ("espera un momento")
  local idleN, lowStill = 0, 0
  for i = 1, 12 do
    H.Settle(1.3)
    local _, lq = C.QueueSizes()
    if lq > 0 then lowStill = lowStill + 1 end
    if C.Idle() then idleN = idleN + 1 end
  end
  check(lowStill >= 10, "durante la prueba sigue habiendo envio de fondo (" .. lowStill .. "/12)")
  -- antes de reservar un token para lo urgente daba 0/12; los que faltan son un mensaje urgente recien encolado
  -- (p. ej. un resumen) que sale en el siguiente bombeo, menos de 1 segundo
  check(idleN >= 9, "con envio de fondo casi siempre se puede jugar: Idle " .. idleN .. "/12")
end)()

-- 85: un cliente con otra version que no manda sus ultimos registros no deja "Sincronizando" a los demas
local _ = (function()
  print("85. sincronizando y versiones")
  local C = eva.ns.Comm
  for _, cl in ipairs({ ana, beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(10)
  local g = eva.ns.G()
  local A = "Player-9999-FALSO001"
  local base = g.contig[A] or 0
  local function claim(guid, ver, n)
    C.peers[guid] = { ver = ver, proto = eva.ns.PROTO, t = eva.env.GetTime() }
    C.peerSeq[guid] = { [A] = n }
    if n > (C.remoteSeq[A] or 0) then C.remoteSeq[A] = n end
  end
  claim("Player-9999-VIEJO001", "1.0.0", base + 5)
  local sy, ms = C.Syncing(true)
  check(sy and ms >= 5, "estricto: faltan 5 (" .. tostring(ms) .. ")")
  check(not C.Syncing(), "5 registros que solo tiene alguien con otra version no dejan 'Sincronizando'")
  claim("Player-9999-VIEJO001", "1.0.0", base + eva.ns.C.CATCHUP_MIN + 10)
  check(C.Syncing(), "si la diferencia es grande (puesta al dia de verdad) si se muestra")
  claim("Player-9999-VIEJO001", "1.0.0", base + 5)
  claim("Player-9999-AL-DIA01", eva.ns.VERSION, base + 5)
  check(C.Syncing(), "si falta algo a alguien con mi version si se muestra")
  C.peers["Player-9999-AL-DIA01"].t = eva.env.GetTime() - 10000
  check(not C.Syncing(), "y si ese ya se ha ido, deja de contar")
  check(C.Syncing(true), "pero para la copia compactada sigue contando todo (estricto)")
  C.peers["Player-9999-VIEJO001"], C.peerSeq["Player-9999-VIEJO001"] = nil, nil
  C.peers["Player-9999-AL-DIA01"], C.peerSeq["Player-9999-AL-DIA01"] = nil, nil
  C.remoteSeq[A] = nil
  local okU, errU = pcall(function() eva.ns.UI.OpenTab("tu"); eva.ns.UI.RefreshWindow() end)
  check(okU, "la pestaña Tú se pinta" .. (okU and "" or ": " .. tostring(errU)))
end)()

-- 86: los encantamientos, kits y arcanos recomendados llevan id para ensenar su tooltip
local _ = (function()
  print("86. encantamientos con tooltip")
  local n = eva.ns
  local seen, total, missing = {}, 0, {}
  for cls, specs in pairs(n.PREP_ENCH) do
    for _, set in pairs(specs) do
      for _, name in pairs(set) do
        if not seen[name] then
          seen[name] = true; total = total + 1
          local d = n.PREP_ENCH_IDS[name]
          if not (d and (tonumber(d.i) or tonumber(d.s))) then missing[#missing + 1] = name end
        end
      end
    end
  end
  check(total >= 25, "hay encantamientos distintos recomendados (" .. total .. ")")
  check(#missing == 0, "todos tienen id" .. (#missing > 0 and (": faltan " .. table.concat(missing, ", ")) or ""))
  local kit = n.PrepEnchInfo("Mystic Rugged Armor Kit")
  check(kit and kit.item == 252487 and not kit.ench, "un kit de armadura se ensena como objeto")
  local en = n.PrepEnchInfo("Enchant Bracer - Superior Strength")
  check(en and en.ench == 20010 and not en.item and type(en.name) == "string", "un encantamiento se ensena como hechizo")
  local vor = n.PrepEnchInfo("Lesser Arcanum of Voracity")
  check(vor and vor.item == 11645 and vor.note, "el arcano de voracidad avisa de que hay 5 variantes")
  check(n.PrepEnchInfo("Algo que no existe") == nil, "un nombre desconocido no da info")
  -- la pestana de preparacion pinta las filas con objeto o hechizo para el tooltip
  local oC, oS = n.MyClassLevel, n.MySpec
  n.MyClassLevel = function() return "WARRIOR", 60 end
  n.MySpec = function() return 1 end
  local out = {}
  local okT, errT = pcall(n.UI.TabPrep, n.S, out, {})
  n.MyClassLevel, n.MySpec = oC, oS
  check(okT, "TabPrep no falla con un guerrero Armas" .. (okT and "" or ": " .. tostring(errT)))
  local withItem, withEnch, withNote = 0, 0, 0
  for _, row in ipairs(out) do
    if row.ench then withEnch = withEnch + 1 end
    if row.item and row.text and string.find(row.text, "Kit", 1, true) or (row.item == 11645) then withItem = withItem + 1 end
    if row.note then withNote = withNote + 1 end
  end
  check(withEnch >= 3, "las filas de encantamiento llevan hechizo para el tooltip (" .. withEnch .. ")")
  check(withNote >= 1, "el arcano de voracidad lleva su aviso (" .. withNote .. ")")
end)()

-- 87: pestana Tareas (diarias y semanales)
local _ = (function()
  print("87. pestana Tareas")
  local n, env = eva.ns, eva.env
  n.cdb.todo = nil
  local resetIn = 7200
  env.GetQuestResetTime = function() return resetIn end
  check(not n.TodoDone("writ"), "al principio la writ esta pendiente")
  n.TodoOnQuest(123)
  n.TodoOnFaction("Reputación con Autoridad Comercial de Azeroth aumentada en 75.")
  check(n.TodoDone("writ"), "al entregar y ganar reputacion de comercio se marca la writ")
  check(n.TodoLeft("writ") > 7000 and n.TodoLeft("writ") <= 7200, "caduca en el proximo reset diario que da el cliente")
  n.TodoToggle("writ", "d")
  check(not n.TodoDone("writ"), "se puede desmarcar a mano")
  n.TodoOnFaction("Reputación con Orgrimmar aumentada en 10.")
  check(not n.TodoDone("writ"), "otra reputacion no la marca")
  n.TodoToggle("writ", "d")
  local realST = env.GetServerTime
  env.GetServerTime = function() return realST() + 7300 end
  check(not n.TodoDone("writ"), "pasado el reset vuelve a estar pendiente")
  env.GetServerTime = realST
  env.C_DateAndTime = nil
  n.TodoToggle("foh", "w")
  check(n.TodoDone("foh") and n.TodoData().wkApprox, "sin funcion de reset semanal se aproxima y se avisa")
  env.C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 100000 end }
  n.TodoData().wkApprox = nil
  n.TodoToggle("indemand", "w")
  check(n.TodoLeft("indemand") > 99000 and not n.TodoData().wkApprox, "con la funcion del cliente usa el reset real")
  -- estudio dedicado: solo si se tiene la perk
  env.IsPlayerSpell = function() return false end
  check(n.TodoDedicatedStudy() == nil, "sin la perk no sale")
  env.IsPlayerSpell = function(id) return id == n.DS_SPELL end
  env.C_Spell = { GetSpellCooldown = function() return { startTime = 0, duration = 0 } end }
  check(n.TodoDedicatedStudy() == 0, "con la perk y sin cooldown esta disponible")
  env.C_Spell = { GetSpellCooldown = function() return { startTime = env.GetTime() - 100, duration = 82800 } end }
  local left = n.TodoDedicatedStudy()
  check(left and left > 82000 and left < 82800, "con cooldown da lo que falta (" .. tostring(left) .. ")")
  -- cooldowns de profesion guardados
  n.TodoData().pcd["Alquimia:Transmutar"] = { prof = "Alquimia", name = "Transmutar", exp = env.GetServerTime() + 3600 }
  local pcs = n.TodoProfCooldowns({ { name = "Alquimia" } })
  check(#pcs == 1 and pcs[1].left > 3500, "el cooldown de una profesion que tienes se lista")
  check(#n.TodoProfCooldowns({ { name = "Herrería" } }) == 0, "el de una profesion que no tienes no sale")
  -- aviso al entrar
  local printed, raid = {}, {}
  local oPrint, oRN, oRWF = n.Print, env.RaidNotice_AddMessage, env.RaidWarningFrame
  n.Print = function(m) printed[#printed + 1] = m end
  env.RaidNotice_AddMessage = function(_, m) raid[#raid + 1] = m end
  env.RaidWarningFrame = {}
  env.C_Spell = { GetSpellCooldown = function() return { startTime = 0, duration = 0 } end }
  n.TodoSet("writ", true, "d"); n.TodoSet("indemand", true, "w"); n.TodoSet("foh", true, "w")
  check(n.TodoLoginReminder() == true and #printed == 1 and #raid == 1, "al entrar avisa por chat y por aviso de raid si hay cooldowns listos")
  printed, raid = {}, {}
  n.TodoSet("writ", false); n.TodoSet("foh", false)
  local oUL = env.UnitLevel; env.UnitLevel = function() return 60 end
  n.TodoLoginReminder()
  check(#printed == 3 and #raid == 3 and string.find(printed[2], "Diaria", 1, true) and string.find(printed[3], "Campo de honor", 1, true), "tambien avisa de la diaria y la semanal pendientes (" .. #printed .. ")")
  env.UnitLevel = function() return 45 end
  printed, raid = {}, {}
  n.TodoLoginReminder()
  check(#printed == 2, "por debajo de 60 no avisa de semanales")
  env.UnitLevel = oUL
  printed, raid = {}, {}
  n.TodoSet("writ", true, "d"); n.TodoSet("foh", true, "w")
  n.TodoLoginReminder()
  check(string.find(printed[1], "Cooldowns", 1, true) and #n.TodoReadyList() == 1, "lista lo listo (Estudio dedicado; la transmutacion aun tiene cooldown)")
  n.Notif().chat.tareas, n.Notif().screen.tareas = false, false
  printed, raid = {}, {}
  n.TodoLoginReminder()
  check(#printed == 0 and #raid == 0, "se puede silenciar en Ajustes (chat y pantalla)")
  n.db.notif = nil
  n.Print, env.RaidNotice_AddMessage, env.RaidWarningFrame = oPrint, oRN, oRWF
  env.C_Spell = { GetSpellCooldown = function() return { startTime = env.GetTime() - 100, duration = 82800 } end }
  n.TodoData().pcd["Alquimia:Transmutar"].exp = env.GetServerTime() - 10
  check(#n.TodoReadyList() == 1, "sin la perk lista solo el cooldown de profesion ya cumplido")
  -- semanales detectadas sin depender del idioma: por id de quest, por nombre del NPC y por la marca del juego
  local oUL2 = env.UnitLevel; env.UnitLevel = function() return 60 end
  n.TodoSet("indemand", false); n.TodoSet("foh", false)
  n.TodoOnQuest(96076, nil)
  check(n.TodoDone("indemand"), "la quest 96076 marca In Demand aunque el titulo este en otro idioma")
  n.TodoSet("indemand", false)
  n.TodoOnQuest(1, "Pix Xizzix")
  check(n.TodoDone("indemand") and not n.TodoDone("foh"), "entregarla a Pix Xizzix marca In Demand")
  n.TodoOnQuest(2, "Wizzik Dustfizz")
  check(n.TodoDone("foh"), "entregarla a Wizzik marca Field of Honor")
  n.TodoSet("indemand", false)
  env.C_QuestLog = { IsQuestFlaggedCompleted = function(id) return id == 96076 end }
  n.TodoSyncFlags()
  check(n.TodoDone("indemand"), "al entrar se marca si el juego dice que ya esta completada")
  env.C_QuestLog = nil
  env.UnitLevel = function() return 45 end
  n.TodoSet("foh", false)
  n.TodoOnQuest(2, "Wizzik Dustfizz")
  check(not n.TodoDone("foh"), "por debajo de 60 no se marca nada")
  env.UnitLevel = oUL2
  n.TodoSet("indemand", true, "w"); n.TodoSet("foh", true, "w")
  -- las semanales son solo de nivel 60
  local realUL = env.UnitLevel
  env.UnitLevel = function() return 45 end
  local out45 = {}
  pcall(n.UI.TabTareas, n.S, out45, {})
  local hasPix = false
  for _, r in ipairs(out45) do if r.text and string.find(r.text, "Pix Xizzix", 1, true) then hasPix = true end end
  check(not hasPix and not n.TodoAvailable(n.TODO_ITEMS[2]), "por debajo de 60 no salen las semanales")
  env.UnitLevel = function() return 60 end
  check(n.TodoAvailable(n.TODO_ITEMS[2]), "a nivel 60 si")
  local out = {}
  local okT, errT = pcall(n.UI.TabTareas, n.S, out, {})
  check(okT and #out >= 6, "TabTareas se pinta" .. (okT and "" or ": " .. tostring(errT)))
  local okW = pcall(function() n.UI.OpenTab("tareas"); n.UI.RefreshWindow() end)
  check(okW, "la pestana Tareas se abre en la ventana")
  env.IsPlayerSpell, env.C_Spell, env.C_DateAndTime, env.GetQuestResetTime = nil, nil, nil, nil
  env.UnitLevel = realUL
  n.cdb.todo = nil
end)()

-- 88: los resumenes viejos sin enviar se sustituyen (la cola urgente llegaba a 450 mensajes)
local _ = (function()
  print("88. resumenes en cola")
  local n = eva.ns
  local C = n.Comm
  C.SendSummary()
  local h1 = C.QueueSizes()
  for i = 1, 8 do C.SendSummary() end
  local h2 = C.QueueSizes()
  check(h2 == h1, "pedir 9 resumenes seguidos deja en cola solo el ultimo (" .. h1 .. " -> " .. h2 .. ")")
  C.Send("R;x;1;aa", "GUILD")
  C.SendSummary()
  local th = C.QueueTypes()
  check(string.find(th, "R=1", 1, true), "los registros propios en cola no se pierden al reemplazar el resumen (" .. th .. ")")
end)()

-- 89: barra de trinkets
local _ = (function()
  print("89. barra de trinkets")
  local n, env = eva.ns, eva.env
  local picked = {}
  local bags = { [0] = { [1] = { id = 100, name = "Zeta" }, [2] = { id = 200, name = "Anillo" }, [3] = { id = 300, name = "Alfa" } } }
  local inv = { [13] = 900, [14] = nil }
  env.C_Container = {
    GetContainerNumSlots = function(b) return b == 0 and 4 or 0 end,
    GetContainerItemInfo = function(b, s) local it = bags[b] and bags[b][s]; if it then return { itemID = it.id, iconFileID = it.id * 10, hyperlink = "|cff0070dd|Hitem:" .. it.id .. "|h[" .. it.name .. "]|h|r" } end end,
    GetContainerItemCooldown = function(b, s) return 5, 60 end,
    PickupContainerItem = function(b, s) picked[#picked + 1] = "bag" .. b .. ":" .. s; env._cursor = true end,
  }
  env.C_Item = { GetItemInfoInstant = function(id) return id, "x", "y", (id == 200) and "INVTYPE_FINGER" or "INVTYPE_TRINKET" end }
  env.GetInventoryItemID = function(_, slot) return inv[slot] end
  env.GetInventoryItemLink = function(_, slot) return inv[slot] and ("|Hitem:" .. inv[slot] .. "|h[Equipado]|h") end
  env.GetInventoryItemTexture = function(_, slot) return inv[slot] and 777 end
  env.GetInventoryItemCooldown = function() return 1, 120, 1 end
  env.CursorHasItem = function() return env._cursor end
  env.ClearCursor = function() env._cursor = nil end
  env.PickupInventoryItem = function(slot) picked[#picked + 1] = "slot" .. slot; env._cursor = nil end
  local list = n.TrinketBagList()
  check(#list == 2 and list[1].name == "Alfa" and list[2].name == "Zeta", "solo salen los trinkets de la mochila, por nombre (" .. #list .. ")")
  check(n.TrinketEquipped(13).id == 900 and n.TrinketEquipped(14) == nil, "lee lo equipado en 13 y 14")
  local s, d = n.TrinketBagCooldown(list[1])
  check(s == 5 and d == 60, "cooldown de un trinket de la mochila")
  local ok = n.TrinketEquip(list[1], 14)
  check(ok == true and picked[1] == "bag0:3" and picked[2] == "slot14", "cambiar coge de la mochila y lo pone en el hueco")
  env._cursor = true
  local ok2 = n.TrinketEquip(list[1], 13)
  check(ok2 == false, "con algo en el cursor no cambia")
  env._cursor = nil
  check(select(1, n.TrinketEquip(list[1], 5)) == false, "solo valen los huecos 13 y 14")
  local okI, errI = pcall(n.UI.TrinketInit, true)
  check(okI and n.UI.TrinketShown(), "la barra se enciende" .. (okI and "" or ": " .. tostring(errI)))
  check(pcall(n.UI.TrinketRefresh) and pcall(n.UI.TrinketToggleMenu, 13) and pcall(n.UI.TrinketMenuFill), "refresco y menu sin errores")
  n.db.ui.trinketPos = { "TOPLEFT", "TOPLEFT", 10, -10 }
  check(pcall(n.UI.TrinketResetPos) and n.db.ui.trinketPos == nil, "reset deja la barra en su sitio")
  pcall(n.UI.TrinketInit, false)
  check(not n.UI.TrinketShown(), "la barra se apaga")
  env.C_Container, env.C_Item, env.GetInventoryItemID, env.GetInventoryItemLink, env.GetInventoryItemTexture = nil, nil, nil, nil, nil
  env.GetInventoryItemCooldown, env.CursorHasItem, env.ClearCursor, env.PickupInventoryItem, env._cursor = nil, nil, nil, nil, nil
  n.db.ui.trinkets = nil
end)()

-- 90: peticion de huecos pequenos (N)
local _ = (function()
  print("90. peticion de huecos")
  local n = eva.ns
  local C = n.Comm
  check(pcall(C.RequestGaps), "RequestGaps no falla")
  check(pcall(C.OnMessage, "N;nadie;1;5", "WHISPER", "Zed-Realm"), "N de un autor desconocido no falla")
  check(pcall(C.OnMessage, "N;nadie;1;500", "WHISPER", "Zed2-Realm"), "N con rango enorme se ignora")
  check(pcall(C.OnMessage, "N;;x;y", "WHISPER", "Zed3-Realm"), "N mal formado no falla")
  C.OnMessage("N;" .. tostring(n.Me()) .. ";1;5", "GUILD", "Zed4-Realm")
end)()

-- 91: un empuje que otro ya ha mandado no se vuelve a mandar
local _ = (function()
  print("91. empujes repetidos")
  local n = eva.ns
  local C, g = n.Comm, n.G()
  local id, payload
  local ids = {}
  for k in pairs(g.recs) do ids[#ids + 1] = k end
  table.sort(ids)
  for _, k in ipairs(ids) do
    local p = g.recs[k]
    if not string.find(p, ",", 1, true) and #p < 150 then id, payload = k, p; break end
  end
  check(id ~= nil, "hay un registro para probar")
  if not id then return end
  local before = C.skippedDup or 0
  C.curSrc = "empuje"; C.SendPacked({ id }, "GUILD", nil, true); C.curSrc = nil
  local a, s = string.match(id, "^(.+)#(%d+)$")
  C.OnMessage("B;" .. a .. ";" .. s .. "=" .. payload, "GUILD", "Otro-Reino")
  -- la cola de fondo de Eva puede llevar cientos de mensajes (1 por segundo): se deja vaciar
  for _ = 1, 40 do
    if select(2, C.QueueSizes()) == 0 then break end
    H.Settle(30, 1)
  end
  check((C.skippedDup or 0) > before, "el empuje que ya ha hecho otro no gasta envio (" .. before .. " -> " .. tostring(C.skippedDup) .. ")")
end)()

-- 92: version minima y solo lectura
local _ = (function()
  print("92. version minima")
  local en, an, cn = eva.ns, ana.ns, caro.ns
  local realVer = en.VERSION
  check(not cn.SetMinVer(cn.VERSION), "alguien que no es oficial no puede fijarla")
  check(not an.SetMinVer("99.0.0"), "no se puede pedir una version mas nueva que la propia")
  en.VERSION = "1.0.0"
  check(an.SetMinVer(an.VERSION), "la jefa fija la version minima")
  H.Settle(20)
  check(en.MinVerActive() == an.VERSION, "a Eva le llega la version minima (" .. tostring(en.MinVerActive()) .. ")")
  check(en.ReadOnly(), "Eva, con una version vieja, queda en solo lectura")
  check(not cn.ReadOnly(), "Caro, al dia, no")
  local ok = en.CanPlay()
  check(not ok, "en solo lectura no se juega")
  local g = en.G()
  local me = en.Me()
  local seq0 = g.maxSeq[me] or 0
  en.AddOwn("M;" .. en.Num(GetServerTime and GetServerTime() or eva.env.GetServerTime()) .. ";hola")
  check((g.maxSeq[me] or 0) == seq0 and g.pendOwn and #g.pendOwn == 1, "lo que aporta se guarda en su PC, no se manda")
  -- un V de alguien que no es oficial no cuenta
  en.OnMinVer("X-Forever", { "V", "0", tostring(eva.env.GetServerTime() + 1), caro.guid })
  check(en.ReadOnly(), "un V falso (de quien no es oficial) no la quita")
  check(an.SetMinVer(nil), "la jefa la quita")
  H.Settle(20)
  check(not en.ReadOnly(), "Eva sale de solo lectura")
  en.FlushPendingOwn()
  check((g.maxSeq[me] or 0) == seq0 + 1 and not g.pendOwn, "al salir se manda lo guardado")
  en.VERSION = realVer
  H.Settle(20)
end)()

-- 93: resumen corto (D), mensajes perdidos y red con perdidas
local _ = (function()
  print("93. resumen corto y perdidas")
  local W = H.world
  local list = {}
  for _, cl in pairs(W.clients) do if cl.online then list[#list + 1] = cl end end
  table.sort(list, function(a, b) return a.name < b.name end)
  check(#list >= 3, "hay al menos 3 conectados (" .. #list .. ")")
  if #list < 3 then return end
  local A, B = list[1], list[2]
  H.Settle(60)
  local k0 = {}
  for k, v in pairs(W.kinds or {}) do k0[k] = v end
  H.Settle(1200, 2) -- 20 min tranquilos
  local dS = (W.kinds["S/G"] or 0) - (k0["S/G"] or 0)
  local dD = (W.kinds["D/G"] or 0) - (k0["D/G"] or 0)
  print("   en 20 min: S=" .. dS .. " D=" .. dD)
  check(dD > 0, "con todos en la version nueva se mandan resumenes cortos (D=" .. dD .. ")")
  check(dS < #list * 7 * 2, "y pocos resumenes completos (S=" .. dS .. ")")
  -- B pierde los mensajes en los que A cuenta lo que hace
  B.dropIn = 6
  quests(A, 4); A.ns.Flush()
  H.Settle(30)
  local ga, gb = A.ns.G(), B.ns.G()
  local me = A.ns.Me()
  local lost = (gb.contig[me] or 0) < (ga.contig[me] or 0)
  print("   B perdio registros de A: " .. tostring(lost) .. " (" .. tostring(gb.contig[me]) .. " / " .. tostring(ga.contig[me]) .. ")")
  H.Settle(600, 1)
  check((gb.contig[me] or 0) == (ga.contig[me] or 0), "lo que se perdio llega solo (" .. tostring(gb.contig[me]) .. " / " .. tostring(ga.contig[me]) .. ")")
  -- red con un 20% de perdidas durante 15 min con actividad, y luego normal
  local pk0 = (W.kinds["B/G"] or 0) + (W.kinds["R/G"] or 0)
  W.lossRate = 0.2
  for i = 1, 5 do quests(list[(i % #list) + 1], 2); list[(i % #list) + 1].ns.Flush(); H.Settle(180, 2) end
  W.lossRate = nil
  H.Settle(1200, 2)
  print("   registros por la guild en esta parte: " .. ((W.kinds["B/G"] or 0) + (W.kinds["R/G"] or 0) - pk0))
  check(allEqual(H.Hashes(list)), "con un 20% de mensajes perdidos todos acaban viendo la misma mascota")
  local same = true
  for _, cl in ipairs(list) do if cl.ns.Comm.ContigDigest(true) ~= A.ns.Comm.ContigDigest(true) then same = false end end
  if not same then
    for _, cl in ipairs(list) do
      local g = cl.ns.G()
      local out = {}
      for a, c in pairs(A.ns.G().contig) do if (g.contig[a] or 0) ~= c then out[#out + 1] = string.sub(a, -4) .. ":" .. tostring(g.contig[a]) .. "/" .. c end end
      for a, c in pairs(g.contig) do if A.ns.G().contig[a] == nil then out[#out + 1] = string.sub(a, -4) .. ":" .. c .. "/nil" end end
      print("   ", cl.name, cl.ns.Comm.ContigDigest(true), table.concat(out, " "), "faltan", (cl.ns.Comm.SyncMissing()))
      for a, c in pairs(g.contig) do if A.ns.G().contig[a] == nil then
        for s = 1, c do print("      ", a .. "#" .. s, tostring(g.recs[a .. "#" .. s]), tostring(g.skip and g.skip[a .. "#" .. s])) end
      end end
    end
  end
  check(same, "y todos tienen los mismos registros")
end)()

-- 94: compresion (LibDeflate): ida y vuelta y cuanto ahorra
local _ = (function()
  print("94. compresion")
  local n = eva.ns
  local LD = n.LibDeflate
  check(LD ~= nil, "LibDeflate cargada en el addon")
  if not LD then return end
  local g = n.G()
  local ids = {}
  for id in pairs(g.recs) do ids[#ids + 1] = id end
  table.sort(ids)
  local parts = {}
  for i = 1, math.min(300, #ids) do parts[#parts + 1] = ids[i] .. "=" .. g.recs[ids[i]] end
  local raw = table.concat(parts, "\n")
  local z = LD:EncodeForWoWAddonChannel(LD:CompressDeflate(raw, { level = 9 }))
  print("   " .. #parts .. " registros: " .. #raw .. " -> " .. #z .. " bytes")
  check(LD:DecompressDeflate(LD:DecodeForWoWAddonChannel(z)) == raw, "ida y vuelta sin cambios")
  if g.snap then
    local s = n.Serialize({ day = g.snap.day, count = g.snap.count, seqAt = g.snap.seqAt, state = g.snap.state })
    local zs = LD:EncodeForWoWAddonChannel(LD:CompressDeflate(s, { level = 9 }))
    print("   snapshot: " .. #s .. " -> " .. #zs .. " bytes")
  end
end)()

-- 95: las puestas al dia por susurro van comprimidas
local _ = (function()
  print("95. paquetes comprimidos")
  local W = H.world
  check((W.kinds["Z/W"] or 0) > 0, "se han usado paquetes comprimidos (Z por susurro: " .. tostring(W.kinds["Z/W"]) .. ")")
  -- alguien que vuelve tras perder sus datos se pone al dia (copia + registros) por paquetes comprimidos
  local z0 = W.kinds["Z/W"] or 0
  H.Logout(dani)
  dani.saved, dani.savedChar = nil, nil
  H.Login(dani)
  H.Settle(400)
  print("   Z nuevos: " .. ((W.kinds["Z/W"] or 0) - z0))
  check((W.kinds["Z/W"] or 0) > z0, "la puesta al dia de una instalacion limpia va comprimida")
  check(allEqual(H.Hashes({ ana, dani })), "y acaba viendo la misma mascota")
  check(dani.ns.Comm.ContigDigest(true) == ana.ns.Comm.ContigDigest(true), "con los mismos registros")
end)()

-- 96: registros guardados sin entender se recuperan al actualizar
local _ = (function()
  print("96. registros sin entender")
  local n = eva.ns
  local g = n.G()
  local ids = {}
  for id in pairs(g.recs) do ids[#ids + 1] = id end
  table.sort(ids)
  local id = ids[#ids]
  local p = g.recs[id]
  g.recs[id] = nil; n.parseCache[id] = nil
  g.skip = g.skip or {}; g.skip[id] = true
  g.unk = g.unk or {}; g.unk[id] = { p = p, t = eva.env.GetServerTime() }; g.unkN = (g.unkN or 0) + 1
  check(n.RawPayload(g, id) == p, "se puede reenviar aunque no se use")
  n.RetryUnknown()
  check(g.recs[id] == p and not (g.skip and g.skip[id]) and not (g.unk and g.unk[id]), "al entenderlo se guarda como uno normal")
  g.unk = g.unk or {}; g.unk["Player-1-X#1"] = { p = "basura", t = eva.env.GetServerTime() - 5 * 86400 }; g.unkN = (g.unkN or 0) + 1
  n.RetryUnknown()
  check(not (g.unk and g.unk["Player-1-X#1"]), "los de hace mas de 4 dias se olvidan")
end)()

-- 97: recalcular desde un punto de control da lo mismo que desde el principio
local _ = (function()
  print("97. puntos de control")
  local n = eva.ns
  local g = n.G()
  -- se compara el estado tras aplicar los registros (sin avanzar hasta "ahora", que depende de la hora)
  local function stateHash()
    n.Recompute(); H.Settle(3); n.Recompute(); H.Settle(3)
    return n.IncBaseHash()
  end
  n.CpEvery = 40
  local list = n.SortedRecords(g, g.snap and g.snap.day or 0)
  check(#list >= 120, "hay registros suficientes (" .. #list .. ")")
  local r
  for i = math.floor(#list * 0.75), #list do
    local pl = g.recs[list[i].id] or ""
    if not string.find(pl, "^RN;") then r = list[i]; break end
  end
  local id, p = r.id, g.recs[r.id]
  g.recs[id] = nil; n.parseCache[id] = nil
  n.DropSortCache(); n.ResetIncremental()
  stateHash()
  local npts = n.CheckpointInfo()
  check(npts >= 2, "se guardan puntos de control (" .. npts .. ")")
  local okS = n.StoreRecord(id, p, true)
  n.Recompute(); H.Settle(3)
  local _, how1 = n.CheckpointInfo()
  local h1 = n.IncBaseHash()
  check(string.find(tostring(how1), "punto de control", 1, true) ~= nil, "un registro antiguo que llega tarde sigue desde un punto de control (" .. tostring(how1) .. ")")
  n.DropSortCache(); n.ResetIncremental()
  local h2 = stateHash()
  check(h1 == h2, "y da exactamente lo mismo que recalcular todo")
  n.CpEvery = nil
end)()

-- 98: todo texto de la interfaz (L("...")) tiene su traduccion al ingles
local _ = (function()
  print("98. traducciones completas")
  local root = arg and arg[1] or ".."
  local keys = {}
  for _, f in ipairs({ "Locale_en.lua", "Locale_data_en.lua" }) do
    local fh = io.open(root .. "/" .. f, "r")
    if fh then
      local s = fh:read("*a"); fh:close()
      for k in string.gmatch(s, 'E%[%s*"([^"]*)"%s*%]') do keys[k] = true end
    end
  end
  local missing = {}
  for _, f in ipairs({ "Comm.lua", "Commands.lua", "Core.lua", "Events.lua", "Equipo.lua", "MinVer.lua", "Bundle.lua", "BisHere.lua", "Rolls.lua", "SimExport.lua", "SimImport.lua", "UI.lua", "UI_TabsMascota.lua",
      "UI_TabsJuegos.lua", "UI_TabsGuild.lua", "UI_TabsTu.lua", "Prep.lua", "Tareas.lua",
      "Trinkets.lua", "Grindr.lua", "ClueWoW.lua", "BiS.lua" }) do
    local fh = io.open(root .. "/" .. f, "r")
    if fh then
      local s = fh:read("*a"); fh:close()
      for k in string.gmatch(s, '%f[%w_]L%(%s*"([^"]*)"%s*%)') do
        if not keys[k] and string.find(k, "%a") then missing[#missing + 1] = f .. ": " .. k end
      end
    end
  end
  for i = 1, math.min(10, #missing) do print("     sin traducir: " .. missing[i]) end
  check(#missing == 0, "todos los textos tienen traduccion (" .. #missing .. " sin traducir)")
end)()

-- 99: convivir con una version vieja (no entiende D, N, Z ni V, no pide comprimido)
local _ = (function()
  print("99. version vieja en la guild")
  local W = H.world
  local gus = H.Client("Gus Paz", 3)
  H.Login(gus)
  local gn = gus.ns
  gn.VERSION = "1.54.1"
  gn.CanZip = function() return false end
  gn.Comm.PeriodicSummary = gn.Comm.SendSummary
  gus.oldProto = { D = true, N = true, Z = true, V = true }
  H.Settle(400)
  local list = {}
  for _, cl in pairs(W.clients) do if cl.online then list[#list + 1] = cl end end
  table.sort(list, function(a, b) return a.name < b.name end)
  quests(gus, 3); gn.Flush()
  quests(ana, 3); ana.ns.Flush()
  local s0 = W.kinds["S/G"] or 0
  H.Settle(900, 2)
  check((W.kinds["S/G"] or 0) - s0 > #list, "con una version vieja conectada se siguen mandando resumenes completos")
  check(allEqual(H.Hashes(list)), "y todos, tambien la version vieja, ven la misma mascota")
  local same = true
  for _, cl in ipairs(list) do if cl.ns.Comm.ContigDigest(true) ~= ana.ns.Comm.ContigDigest(true) then same = false end end
  check(same, "con los mismos registros")
  H.Logout(gus)
end)()

-- 100: pestanas en ficheros aparte: el estado de la ventana se comparte bien
local _ = (function()
  print("100. pestanas en ficheros aparte")
  local n = eva.ns
  local US = n.UIK.state
  local old = US.casinoBet
  US.casinoBet = 37
  check(US.casinoBet == 37, "la apuesta elegida se lee y se escribe desde las pestanas")
  local ok = pcall(function() n.UI.OpenTab("aventuras"); n.UI.RefreshWindow() end)
  check(ok, "la pestana de aventuras se pinta con la apuesta nueva")
  US.casinoBet = old
  for _, k in ipairs({ "tabEstado", "tabAventuras", "tabJugar", "tabTorneo", "tabFichas", "tabRoster", "tabAjustes", "tabPerfil", "tabAyuda", "tabHistoria" }) do
    check(type(n.UITabs[k]) == "function", "pestana " .. k .. " registrada")
  end
end)()

-- 101: /mascota debug sale tambien en una ventana para copiar
local _ = (function()
  print("101. debug para copiar")
  local n = eva.ns
  local shown
  local real = n.UI.ShowCopy
  n.UI.ShowCopy = function(title, text) shown = text; return real(title, text) end
  local p0 = n.Print
  H.Slash(eva, "debug"); H.Slash(eva, "debug")
  n.UI.ShowCopy = real
  check(n.Print == p0, "el chat vuelve a la normalidad despues")
  check(type(shown) == "string" and string.find(shown, "sync: faltan", 1, true) ~= nil, "la ventana lleva todo el texto del debug")
end)()

-- 102: un registro reenviado no pone "conectado" a su autor
local _ = (function()
  print("102. conectado")
  local n = eva.ns
  local ghost = "Player-4184-0BADC0DE"
  n.seen[ghost] = nil
  n.Comm.OnMessage("R;" .. ghost .. ";1;M;" .. eva.env.GetServerTime() .. ";hola", "GUILD", "Ana Ruiz-Forever")
  check(n.seen[ghost] == nil, "el autor de un registro reenviado por otro no sale conectado")
  -- Tareas en espanol
  local found = false
  for _, it in ipairs(n.TODO_ITEMS) do if string.find(it.label, "Libranza del artesano", 1, true) then found = true end end
  check(found and n.TODO_WEEKLY_QUEST[96088] == "indemand" and n.TODO_WEEKLY_QUEST[96912] == "foh", "Tareas en espanol y con los numeros de mision")
end)()

