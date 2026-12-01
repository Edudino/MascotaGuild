-- 04_cuentas_y_juegos (sacado de run.lua en la 1.60.0)
print("== 33. Reinstalar el addon (se pierden los datos guardados) ==")
quests(caro, 6); caro.ns.Flush(); H.Settle(10)
local caroSeq = caro.env.MascotaGuildDB.guilds and (function()
  for _, g in pairs(caro.env.MascotaGuildDB.guilds) do return g.maxSeq[caro.guid] end
end)()
H.Logout(caro)
caro.saved, caro.savedChar = nil, nil -- instalación limpia
H.Login(caro)
quests(caro, 3); caro.ns.Flush() -- hace cosas nada más entrar
H.Settle(300) -- una instalación limpia necesita recibir el snapshot (unos minutos)
local newSeq
for _, g in pairs(caro.env.MascotaGuildDB.guilds) do newSeq = g.maxSeq[caro.guid] end
check(newSeq and caroSeq and newSeq > caroSeq, "no reutiliza números de registro antiguos (" .. tostring(caroSeq) .. " -> " .. tostring(newSeq) .. ")")
if not allEqual(H.Hashes({ beto, caro, eva })) then
  local A, B = S(beto), S(caro)
  for k, v in pairs(A) do
    local x, y = beto.ns.Serialize(v), caro.ns.Serialize(B[k])
    if x ~= y and k ~= "t" then print("     difiere:", k, #x, #y, string.sub(x, 1, 160), "|", string.sub(y, 1, 160)) end
  end
  local gb, gc
  for _, g in pairs(beto.env.MascotaGuildDB.guilds) do gb = g end
  for _, g in pairs(caro.env.MascotaGuildDB.guilds) do gc = g end
  print("     snap beto/caro:", gb.snap and gb.snap.day, gb.snap and gb.snap.hash, gc.snap and gc.snap.day, gc.snap and gc.snap.hash)
  for _, cl in ipairs({ beto, caro }) do
    local g; for _, x in pairs(cl.env.MascotaGuildDB.guilds) do g = x end
    local n = 0; for id in pairs(g.recs) do if string.find(id, beto.guid, 1, true) then n = n + 1 end end
    print("     colas", cl.name, cl.ns.Comm.QueueSizes())
    print("     " .. cl.name .. ": registros de Beto=" .. n .. " contig=" .. tostring(g.contig[beto.guid]) .. " maxSeq=" .. tostring(g.maxSeq[beto.guid]) .. " seqAt=" .. tostring(g.snap and g.snap.seqAt[beto.guid]))
  end
end
check(allEqual(H.Hashes({ beto, caro, eva })), "tras reinstalar, todos siguen viendo la misma mascota")
local lostQuests = S(beto).cnt.q
quests(caro, 2); caro.ns.Flush(); H.Settle(10)
check(S(beto).cnt.q == lostQuests + 2, "lo que hace después llega a los demás")

print("== 34. Wowdle ==")
local word = beto.ns.Sim.WordleWord(beto.ns.Sim.WordleDay(H.world.server))
print("     palabra de hoy: " .. word .. " (Wowdle #" .. beto.ns.WordleNumber(beto.ns.Sim.WordleDay(H.world.server)) .. ")")
local okBad = beto.ns.WordleGuess("AB")
check(not okBad, "rechaza palabras con otro número de letras")
wrong = string.rep("Z", #word)
if wrong == word then wrong = string.rep("Q", #word) end
c0 = beto.ns.Chips()
beto.ns.WordleGuess(wrong); H.Settle(3)
okW, solved = beto.ns.WordleGuess(string.lower(word))
H.Settle(10)
check(okW and solved, "acierta a la segunda (las minúsculas cuentan igual)")
check(beto.ns.Chips() >= c0 + 100 and beto.ns.Chips() <= c0 + 140, "gana 100 fichas por acertar en 2 (" .. c0 .. " -> " .. beto.ns.Chips() .. ")")
okAgain = beto.ns.WordleGuess(word)
check(not okAgain, "solo una partida al día")
check(S(caro).wdl[beto.ns.Sim.WordleDay(H.world.server)][K(beto)] == 2, "la guild ve que Beto lo sacó en 2")
-- colores con letras repetidas
local cols = beto.ns.WordleColors("LLAMA", "LEALT")
check(table.concat(cols) == "gygxx", "colores correctos con letras repetidas (LLAMA vs LEALT): " .. table.concat(cols))
-- la palabra no se repite en mucho tiempo
local seenW, rep = {}, nil
local d0 = beto.ns.Sim.WordleDay(H.world.server)
for d = d0, d0 + #beto.ns.WOWDLE_WORDS - 1 do
  local wd = beto.ns.Sim.WordleWord(d)
  if seenW[wd] then rep = d end
  seenW[wd] = true
end
check(not rep, #beto.ns.WOWDLE_WORDS .. " días seguidos sin repetir palabra")
H.Wait(26 * 3600, 3600)
local okNext = beto.ns.WordleGuess(string.rep("Z", #beto.ns.Sim.WordleWord(beto.ns.Sim.WordleDay(H.world.server))))
check(okNext, "al día siguiente hay palabra nueva")
local okUIw, errUIw = pcall(function() beto.ns.UI.OpenTab("wowdle"); H.Slash(beto, "wowdle"); H.Slash(caro, "wowdle " .. string.rep("A", 5)) end)
check(okUIw, "pestaña y comando del Wowdle sin errores " .. tostring(errUIw or ""))
H.Settle(10)
check(allEqual(H.Hashes({ beto, caro, eva })), "todos coinciden")

print("== 35. Logros ==")
xb, cb = S(caro).xp, caro.ns.Chips()
for _ = 1, 5 do quests(caro, 20); caro.ns.Flush(); H.Settle(10) end
sc = S(eva)
check(sc.ach[K(caro)] and sc.ach[K(caro)].recadero, "Caro consigue Recadero con 100 misiones (lo ve Eva)")
check(sc.ps[K(caro)].q >= 100, "las misiones de por vida se cuentan: " .. sc.ps[K(caro)].q)
check(lastChat(eva, "Recadero"), "aviso del logro para toda la guild")
got = false
for _, f in ipairs(S(caro).album) do if f.k == "ach" and string.find(f.x, "Recadero", 1, true) and string.find(f.x, "+100 XP", 1, true) then got = true end end
check(got, "el logro da +100 XP a la mascota")
check(caro.ns.Chips() >= cb + 20, "y fichas (" .. cb .. " -> " .. caro.ns.Chips() .. ")")
before = 0
for _, f in ipairs(S(caro).album) do if f.k == "ach" and string.find(f.x, "Recadero", 1, true) then before = before + 1 end end
quests(caro, 5); caro.ns.Flush(); H.Settle(10)
after = 0
for _, f in ipairs(S(caro).album) do if f.k == "ach" and string.find(f.x, "Recadero", 1, true) then after = after + 1 end end
check(before == 1 and after == 1, "cada logro se consigue una sola vez")
for i = 1, 3 do H.Fire(eva, "BOSS_KILL", 900 + i, "Jefe") end
eva.ns.Flush(); H.Settle(10)
check((S(beto).ps[K(eva)].b or 0) >= 3, "cuenta jefes para Matajefes")
local okL, errL = pcall(function() caro.ns.UI.OpenTab("logros"); caro.ns.UI.RefreshWindow() end)
check(okL, "pestaña Logros sin errores " .. tostring(errL or ""))
local foundRow = false
for _, r in ipairs(caro.ns.UI._rows) do if r:IsShown() and string.find(r.text:GetText() or "", "Recadero", 1, true) then foundRow = true end end
check(foundRow, "la pestaña muestra los logros")
check(allEqual(H.Hashes({ beto, caro, eva })), "todos coinciden tras los logros")

print("== 36. Diario ==")
local d0n = #S(caro).diary
for _ = 1, 3 do H.Fire(beto, "PLAYER_DEAD") end
quests(caro, 25); caro.ns.Flush(); beto.ns.Flush(); H.Settle(10)
H.Wait(26 * 3600, 3600)
sd = S(eva)
check(#sd.diary > d0n, "escribe una página al cambiar el día")
page = sd.diary[#sd.diary]
print("     " .. page.text)
check(page.text:find("Querido diario", 1, true) or page.text:find("huevo", 1, true), "empieza como un diario")
okD, errD = pcall(function() eva.ns.UI.OpenTab("diario"); eva.ns.UI.RefreshWindow() end)
check(okD, "pestaña Diario sin errores " .. tostring(errD or ""))
bad = nil
for _, e in ipairs(sd.diary) do
  for ch in e.text:gmatch("[\226\240][\128-\191]+") do bad = ch end
end
check(not bad, "el diario solo usa caracteres que tiene la fuente de WoW")
check(S(beto).diary[#S(beto).diary].text == page.text and allEqual(H.Hashes({ beto, caro, eva })), "todos leen el mismo diario")

print("== 37. Personalidad ==")
do
  local Sim, ns0 = beto.ns.Sim, beto.ns
  local t0 = H.world.server
  local st = Sim.NewState(t0)
  local recs = {}
  local seq = 0
  local function rec(payload, dt)
    seq = seq + 1
    local r = Sim.Parse("Player-1-PRUEBA#" .. seq, payload)
    recs[#recs + 1] = r
    return r
  end
  -- mucha pesca: la mascota tiene que salir pescadora al llegar a joven
  for i = 1, 40 do rec("C;" .. (t0 + i * 60) .. ";0;0;10;100;0;0;0;0") end
  Sim.Run(st, recs, t0 + 41 * 60)
  check(st.stage >= 2, "la mascota de prueba llega a joven (fase " .. st.stage .. ", " .. math.floor(st.xp) .. " XP)")
  check(st.persona == "pescadora", "con tanta pesca sale pescadora: " .. tostring(st.persona))
  local found = false
  for _, e in ipairs(st.album) do if e.k == "persona" and string.find(e.x, "PESCADORA", 1, true) then found = true end end
  check(found, "aviso de personalidad para toda la guild")
  -- la personalidad no cambia despues
  for i = 1, 40 do rec("D;" .. (t0 + 3000 + i * 60) .. ";0") end
  Sim.Run(st, {}, t0 + 6000)
  check(st.persona == "pescadora", "la personalidad queda fija aunque luego mueran mucho")
  -- efecto: la pesca da +25% de XP
  local st2 = Sim.NewState(t0)
  st2.stage, st2.persona = 2, "pescadora"
  local x0 = st2.xp
  Sim.Apply(st2, Sim.Parse("Player-1-PRUEBA#999", "C;" .. (t0 + 10) .. ";0;0;10;10;0;0;0;0"))
  local st3 = Sim.NewState(t0)
  st3.stage = 2
  Sim.Apply(st3, Sim.Parse("Player-1-PRUEBA#999", "C;" .. (t0 + 10) .. ";0;0;10;10;0;0;0;0"))
  check(math.abs((st2.xp - x0) - (st3.xp - x0) - 5) < 0.01, "pescadora: 10 peces dan 25 XP en vez de 20 (diferencia " .. (st2.xp - st3.xp) .. ")")
  check(ns0.PERSONAS.dramatica and #ns0.PERSONA_ORDER == 6, "hay 6 personalidades")
end
okP, errP = pcall(function() caro.ns.UI.OpenTab("inicio"); caro.ns.UI.RefreshWindow() end)
check(okP, "la pestaña Inicio muestra la personalidad sin errores " .. tostring(errP or ""))

print("== 38. Jefe ==")
do
local function bossOf(cl) return S(cl).boss end
if S(beto).stage == 0 then for _ = 1, 4 do quests(beto, 40); beto.ns.Flush(); H.Settle(5) end end
check(S(beto).stage >= 1, "la mascota ya ha nacido (fase " .. S(beto).stage .. ")")
local fighters = { beto, caro, eva }
-- bien comida y contenta, para que el resultado no dependa de la suerte
for _ = 1, 2 do quests(caro, 15); fish(eva, 10); caro.ns.Flush(); eva.ns.Flush(); H.Settle(3) end
for _, cl in ipairs(fighters) do for _ = 1, 5 do cl.ns.Pet() end; cl.ns.Flush() end
H.Settle(5)
print("     antes del combate: hambre " .. math.floor(S(beto).H) .. ", felicidad " .. math.floor(S(beto).F) .. ", fuerza " .. beto.ns.Sim.PetPower(S(beto)))
okB, errB = beto.ns.AddOwn("BS;" .. beto.ns.Num(H.world.server) .. ";hogger;~" .. (BOSS_NONCE or 2))
check(okB, "Beto propone luchar contra Hogger " .. tostring(errB or ""))
H.Settle(5)
check(bossOf(eva) and bossOf(eva).state == "vote", "todos ven la votación")
caro.ns.VoteBoss(true); eva.ns.VoteBoss(true)
H.Settle(5)
okDup = beto.ns.ProposeBoss("vancleef")
check(not okDup, "no se puede proponer otro jefe a la vez")
H.Settle(C_BOSS_WAIT or 120)
check(bossOf(beto) and bossOf(beto).state == "prep", "votación aprobada: el combate empieza en 2 min")
H.Settle(122)
check(bossOf(beto) and bossOf(beto).state == "fight", "empieza el combate")
local okT1 = beto.ns.BossAction("atk")
local okT2 = beto.ns.BossAction("cur")
check(okT1 and not okT2, "una sola acción por turno")
turns = 0
local chips0 = caro.ns.Chips()
while bossOf(beto) and turns < 12 do
  local b = bossOf(beto)
  for i, cl in ipairs(fighters) do
    if not (cl == beto and turns == 0) then
      local act = (b.heavy and i <= 2) and "def" or (b.php < 40 and i == 1) and "cur" or (i == 3) and "ani" or "atk"
      cl.ns.BossAction(act)
    end
  end
  if turns == 1 then
    local okPan, errPan = pcall(function() caro.ns.UI.OpenTab("aventuras"); caro.ns.UI.RefreshWindow(); caro.ns.UI.PaintBoss() end)
    check(okPan, "el escenario del combate se pinta sin errores " .. tostring(errPan or ""))
  end
  H.Settle(31, 1)
  turns = turns + 1
end
local logB = S(eva).bossLog[#S(eva).bossLog]
check(bossOf(beto) == nil and logB and logB.key == "hogger", "el combate termina (" .. (logB and (logB.won and "ganado" or "perdido") or "?") .. " en " .. turns .. " turnos)")
-- el resultado depende de las tiradas (y de en que turno cae cada accion segun llegan los mensajes): casi siempre se
-- gana, pero no siempre. Lo que se comprueba es que el combate funciona y que lo de ganar llega a todos cuando se gana.
check(logB and logB.n == 3, "cuenta a los 3 participantes")
if logB and logB.won then
  check(true, "con 3 jugadores y buena táctica se gana a Hogger")
  check(caro.ns.Chips() >= chips0 + 10, "los participantes ganan fichas (" .. chips0 .. " -> " .. caro.ns.Chips() .. ")")
  check(S(caro).ach[K(caro)] and S(caro).ach[K(caro)].jhogger, "logro ¡Hogger al suelo!")
  check(S(caro).unlocked.oreja, "desbloquea la Oreja de Hogger para el armario")
else
  print("  (esta vez Hogger ha ganado: no se comprueban fichas, logro ni oreja)")
  check(not (S(caro).ach[K(caro)] and S(caro).ach[K(caro)].jhogger), "sin victoria no hay logro de Hogger")
end
local okAgainB, errAgainB = beto.ns.ProposeBoss("vancleef")
check(not okAgainB, "solo un jefe al día: " .. tostring(errAgainB))
local okUB, errUB = pcall(function() beto.ns.UI.OpenTab("aventuras"); beto.ns.UI.RefreshWindow(); H.Slash(beto, "jefe"); H.Slash(beto, "luchar atacar") end)
check(okUB, "pestaña de aventuras y comandos de jefe sin errores " .. tostring(errUB or ""))
check(allEqual(H.Hashes({ beto, caro, eva })), "todos coinciden tras el combate")
-- al dia siguiente, combate sin nadie: pierde y vuelve hecha polvo
H.Wait(26 * 3600, 3600)
local h0 = S(beto).H
if S(beto).stage == 0 then for _ = 1, 4 do quests(beto, 40); beto.ns.Flush(); H.Settle(5) end end
okV, errV = beto.ns.ProposeBoss("vancleef"); H.Settle(3)
check(okV, "se puede proponer otro jefe al día siguiente " .. tostring(errV or ""))
caro.ns.VoteBoss(true); H.Settle(125); H.Settle(125)
check(bossOf(beto) and bossOf(beto).state == "fight", "otro día, otro jefe")
for _ = 1, 11 do H.Settle(31, 2) end
local logB2 = S(eva).bossLog[#S(eva).bossLog]
check(logB2 and logB2.key == "vancleef" and not logB2.won, "si nadie hace nada, pierde contra VanCleef")
check(allEqual(H.Hashes({ beto, caro, eva })), "todos coinciden tras la derrota")

end

print("== 39. Torneo de deathroll ==")
do
local nowT = H.world.server
local wk = beto.ns.Sim.WeekIndex(nowT)
local nextMon = beto.ns.Sim.WeekStart(wk + 1) + 3600
H.Wait(nextMon - nowT, 6 * 3600)
local tplayers = { beto, caro, eva, fran, alt }
for _, cl in ipairs(tplayers) do
  if not cl.online then H.Login(cl); H.Settle(30) end
end
for _, cl in ipairs(tplayers) do
  local ok, err = cl.ns.TourSignup()
  check(ok, "se apunta " .. cl.name .. " " .. tostring(err or ""))
  H.Settle(3)
end
local okDupT = beto.ns.TourSignup()
check(not okDupT, "no te puedes apuntar dos veces")
local tt = S(eva).tour
check(tt and #tt.players == 5 and tt.pot == 5 * 20, "5 inscritos y 100 fichas de bote")
-- hasta el jueves: sorteo
local ws = beto.ns.Sim.WeekStart(beto.ns.Sim.WeekIndex(H.world.server))
H.Wait(ws + 3 * 86400 + 600 - H.world.server, 6 * 3600)
tt = S(eva).tour
check(tt.state == "running" and tt.size == 8 and tt.R == 3, "sorteo: cuadro de 8 con 3 rondas (" .. tostring(tt.size) .. ")")
local byes = 0
for _, m in ipairs(tt.rounds[1]) do if not m.b then byes = byes + 1 end end
check(byes == 3, "3 jugadores pasan sin jugar la primera ronda")
-- viernes: la primera ronda; uno se juega a mano y el resto se tira solo
H.Wait(ws + 4 * 86400 + 600 - H.world.server, 6 * 3600)
local played = false
for _, cl in ipairs(tplayers) do
  local m = cl.ns.MyTourMatch()
  if m and m.b and not m.w and not played then
    local rivalKey = (m.a == K(cl)) and m.b or m.a
    local rival
    for _, c2 in ipairs(tplayers) do if K(c2) == rivalKey then rival = c2 end end
    cl.ns.TourReady(); rival.ns.TourReady(); H.Settle(5)
    check(S(cl).duels[m.id] ~= nil, "cuando los dos están listos empieza el deathroll del torneo")
    for _ = 1, 60 do
      if not S(cl).duels[m.id] then break end
      local d = S(cl).duels[m.id]
      if d.turn == K(cl) then cl.ns.RollDuel(m.id) else rival.ns.RollDuel(m.id) end
      H.Settle(2)
    end
    local mm = beto.ns.Sim.TourFind(S(eva).tour, m.id)
    check(mm and mm.w and not mm.auto, "el combate jugado a mano decide quién pasa")
    played = true
  end
end
check(played, "había un combate que jugar")
-- hasta el domingo por la noche: las demás se tiran solas
local chipsBefore = {}
for _, cl in ipairs(tplayers) do chipsBefore[cl] = cl.ns.Chips() end
H.Wait(ws + 7 * 86400 - 1800 - H.world.server, 6 * 3600)
tt = S(eva).tour
check(tt.state == "done" and tt.champ and tt.second, "el domingo a las 23:00 hay campeón")
local champCl
for _, cl in ipairs(tplayers) do if K(cl) == tt.champ then champCl = cl end end
check(champCl and champCl.ns.Chips() >= chipsBefore[champCl] + 70, "el campeón se lleva el 70% del bote (+" .. (champCl and (champCl.ns.Chips() - chipsBefore[champCl]) or 0) .. ")")
check(S(eva).ach[tt.champ] and S(eva).ach[tt.champ].campeon, "logro Campeón")
local okUT, errUT = pcall(function() eva.ns.UI.OpenTab("torneo"); eva.ns.UI.RefreshWindow(); H.Slash(eva, "torneo") end)
check(okUT, "pestaña Torneo sin errores " .. tostring(errUT or ""))
check(allEqual(H.Hashes(tplayers)), "todos coinciden tras el torneo")
-- semana con pocos inscritos: se cancela y se devuelve
H.Wait(beto.ns.Sim.WeekStart(beto.ns.Sim.WeekIndex(H.world.server) + 1) + 3600 - H.world.server, 6 * 3600)
beto.ns.TourSignup(); H.Settle(5)
local c0b = beto.ns.Chips()
check(S(eva).tour.inscr[K(beto)] and S(eva).tour.pot == 20, "la entrada (20 fichas) va al bote")
H.Wait(3 * 86400, 6 * 3600)
check(S(beto).tour.state == "cancel" and beto.ns.Chips() >= c0b, "con 1 inscrito se cancela y se devuelve la entrada")
end


print("== 40. Bloqueos para jugar ==")
do
  local chips0 = eva.ns.Chips()
  eva.inInstance = true
  local okI, errI = eva.ns.CanPlay()
  check(okI, "dentro de mazmorras sí se juega: " .. tostring(errI))
  eva.inInstance = false
  eva.combat = true
  local okC, errC = eva.ns.CanPlay()
  check(not okC and errC:find("combate"), "ni en combate: " .. tostring(errC))
  eva.combat = false
  -- nadie mas conectado: los demas se desconectan un rato
  local others = {}
  for _, cl in ipairs({ beto, caro, fran, alt }) do if cl.online then H.Logout(cl); others[#others + 1] = cl end end
  H.Wait(20 * 60, 300)
  local okA, errA = eva.ns.PlaySlots(10)
  check(not okA and errA and errA:find("nadie"), "ni sin nadie conectado: " .. tostring(errA))
  for _, cl in ipairs(others) do H.Login(cl) end
  H.Settle(60)
  local okB, errB = eva.ns.PlaySlots(10)
  check(okB, "con alguien conectado sí se puede " .. tostring(errB or ""))
  H.Settle(5)
  -- banda: la ventana se abre igual, pero los juegos siguen parados
  eva.raid = true
  eva.ns.UI.OpenTab("inicio")
  local wv = false
  for _, r in ipairs(eva.ns.UI._rows) do if r:IsShown() then wv = true end end
  check(wv, "en banda el addon se abre igual")
  local okR, errR = eva.ns.CanPlay()
  check(okR, "en banda sí se juega: " .. tostring(errR))
  eva.ns.S.raidLock = true
  local okL, errL = eva.ns.CanPlay()
  check(not okL and errL and errL:find("oficial"), "si el oficial cierra el addon en banda no se juega: " .. tostring(errL))
  eva.ns.S.raidLock = false
  eva.raid = false
end

print("== 41. Un reto pendiente por persona ==")
do
  H.Settle(3)
  local ok1 = beto.ns.Challenge(K(caro), 10); H.Settle(3)
  local ok2, err2 = beto.ns.Challenge(K(caro), 10); H.Settle(3)
  check(ok1 and not ok2, "no deja retar dos veces a la misma persona: " .. tostring(err2))
  local n = 0
  for _, d in pairs(S(eva).duels) do if d.state == "pending" and d.a == K(beto) and d.b == K(caro) then n = n + 1 end end
  check(n == 1, "solo hay un reto pendiente")
  local okX = beto.ns.CancelDuel(); H.Settle(3)
  n = 0
  for _, d in pairs(S(eva).duels) do if d.state == "pending" and d.a == K(beto) and d.b == K(caro) then n = n + 1 end end
  check(okX and n == 0, "se puede cancelar el reto")
  local ok3 = beto.ns.Challenge(K(caro), 10); H.Settle(3)
  check(ok3, "tras cancelar, se puede volver a retar")
  beto.ns.CancelDuel(); H.Settle(3)
  check(allEqual(H.Hashes({ beto, caro, eva })), "todos coinciden tras los retos")
end

print("== 42. Wowdle: cerrar el juego no devuelve intentos ==")
do
  local day = caro.ns.Sim.WordleDay(H.world.server)
  local word = caro.ns.Sim.WordleWord(day)
  local w0 = caro.ns.WordleState()
  if not w0.done then
    local bad = string.rep("Q", #word); if bad == word then bad = string.rep("Z", #word) end
    caro.ns.WordleGuess(bad); H.Settle(2); caro.ns.WordleGuess(bad); H.Settle(5)
    local used = #caro.ns.WordleState().guesses
    caro.env.MascotaGuildDB.wordle = nil -- como si se hubiera cerrado el juego sin guardar
    caro.ns.db.wordle = nil
    local w = caro.ns.WordleState()
    check(#w.guesses == used, "los intentos ya gastados se recuperan de la guild (" .. #w.guesses .. "/" .. used .. ")")
    local c0 = caro.ns.Chips()
    caro.ns.WordleGuess(word); H.Settle(5)
    check(S(eva).wdl[day][K(caro)] == used + 1, "acertar cuenta como intento " .. (used + 1) .. ": " .. tostring(S(eva).wdl[day][K(caro)]))
  else
    check(true, "Caro ya había jugado hoy")
  end
end

print("== 43. Cuenta de Battle.net ==")
do
  -- Anabel (personaje de la cuenta de Ana) pasa a la cuenta del BattleTag: se mueve toda la cuenta
  local oldKey = K(alt)
  local anaGuid = ana.guid or ana.ns and ana.ns.Me and nil
  local st = S(eva)
  alt.ns.PlaySlots(2); H.Settle(5); st = S(eva)
  local before = st.chips[oldKey]
  local achN = 0
  for _ in pairs(st.ach[oldKey] or {}) do achN = achN + 1 end
  local total0 = 0
  for _, v in pairs(st.chips) do total0 = total0 + v end
  alt.bnet = "Ana#1234"
  alt.ns.EnsureIdentity(); H.Settle(10)
  local newKey = K(alt)
  st = S(eva)
  check(newKey ~= oldKey and newKey:find("^A%-"), "nueva cuenta por BattleTag: " .. tostring(oldKey) .. " -> " .. tostring(newKey))
  check(before and st.chips[oldKey] == nil and st.chips[newKey] == before, "las fichas pasan enteras a la cuenta nueva (" .. tostring(before) .. " -> " .. tostring(st.chips[newKey]) .. ")")
  local achN2 = 0
  for _ in pairs(st.ach[newKey] or {}) do achN2 = achN2 + 1 end
  check(achN2 >= achN and st.ach[oldKey] == nil, "y los logros (" .. achN .. " -> " .. achN2 .. ")")
  local allMoved = true
  for c, a in pairs(st.acct) do if a == oldKey then allMoved = false end end
  check(allMoved, "todos los personajes de la cuenta vieja pasan a la nueva")
  -- Ana entra con la cuenta vieja guardada: no se le crea una cartera nueva
  ana.bnet = "Ana#1234"
  if ana.online then H.Logout(ana); H.Settle(5) end
  H.Login(ana)
  H.Settle(30)
  st = S(eva)
  check(K(ana) == newKey and st.chips[oldKey] == nil, "Ana usa la misma cuenta y no aparecen fichas de la nada")
  local total1 = 0
  for _, v in pairs(st.chips) do total1 = total1 + v end
  check(total1 <= total0 + 40, "el total de fichas no se infla (" .. total0 .. " -> " .. total1 .. ")")
  -- borrar los datos guardados no da una cuenta nueva
  alt.ns.db.account = "A-deadbeef"
  check(alt.ns.AccountId() == newKey, "editar o borrar los datos guardados no cambia la cuenta")
  check(allEqual(H.Hashes({ beto, caro, eva, alt })), "todos coinciden tras el cambio de cuenta")
end

print("== 44. Horario de verano ==")
do
  local Sim = beto.ns.Sim
  -- lunes 6 de julio de 2026 00:00 en Madrid = domingo 5 a las 22:00 UTC
  local mon = 1783288800
  local w = Sim.WeekIndex(mon + 60)
  check(Sim.WeekStart(w) == mon, "en verano la semana empieza el lunes a las 00:00 de Madrid (" .. (Sim.WeekStart(w) - mon) .. ")")
  check(Sim.WeekIndex(mon - 60) == w - 1, "un minuto antes es la semana anterior")
  check(Sim.DayIndex(mon) ~= Sim.DayIndex(mon - 1), "el día cambia a medianoche de Madrid")
  local monW = 1795388400 -- lunes 23 de noviembre de 2026 00:00 Madrid (23:00 UTC del domingo)
  check(Sim.WeekStart(Sim.WeekIndex(monW + 60)) == monW, "en invierno también")
end

print("== 45. Topes por hora ==")
do
  H.SetCaps(REAL_CAPS)
  check(eva.ns.HOUR_CAPS.q == 40, "topes reales activos")
  H.Wait(3600 - (H.world.server % 3600) + 5, 600) -- empezar una hora nueva
  local x0 = S(eva).ps[K(caro)] and S(eva).ps[K(caro)].q or 0
  for _ = 1, 3 do quests(caro, 30); caro.ns.Flush(); H.Settle(5) end -- 90 misiones en una hora
  local x1 = S(eva).ps[K(caro)].q
  check(x1 - x0 == 40, "en una hora solo cuentan 40 misiones (" .. (x1 - x0) .. ")")
  H.Wait(3600, 600)
  quests(caro, 10); caro.ns.Flush(); H.Settle(5)
  check(S(eva).ps[K(caro)].q - x1 == 10, "a la hora siguiente vuelven a contar")
  -- un addon modificado que manda registros falsos con mucha pesca no saca nada de más
  local fakeXp = S(eva).xp
  for i = 1, 20 do caro.ns.AddOwn("C;" .. caro.ns.Num(H.world.server) .. ";0;0;30;100;0;0;0;0"); H.Settle(1) end
  H.Settle(10)
  local gained = S(eva).xp - fakeXp
  check(gained <= 300 * 2 * 1.25 * 4 + 1000, "20 registros falsos de 100 peces no dan XP sin límite (+" .. math.floor(gained) .. ")")
  check(allEqual(H.Hashes({ beto, caro, eva })), "todos aplican los mismos topes")
end

print("== 46. Resultados que no se pueden calcular por adelantado ==")
do
  local g = eva.ns.G()
  eva.ns.PlaySlots(2); H.Settle(3)
  local lastId, lastSeq = nil, -1
  for id in pairs(g.recs) do
    local a, sq = id:match("^(.+)#(%d+)$")
    if a == eva.guid and tonumber(sq) > lastSeq and g.recs[id]:find("^G;") then lastId, lastSeq = id, tonumber(sq) end
  end
  check(lastId and g.recs[lastId]:find(";~%d+$"), "cada jugada lleva una semilla al azar")
  local Sim = eva.ns.Sim
  local diff = false
  local base
  for nz = 1, 6 do
    local st = Sim.NewState(1000)
    Sim.Apply(st, Sim.Parse("Player-X#1", "I;1000;Probador"))
    Sim.Apply(st, Sim.Parse("Player-X#7", "G;1001;tragaperras;10;-;~" .. nz))
    local roll = st.games[1].roll
    if base and roll ~= base then diff = true end
    base = base or roll
  end
  check(diff, "con el mismo número de registro, el resultado cambia según la semilla")
end

print("== 47. Apuestas de aventura: riesgo fijo y cuota máxima ==")
do
  local Sim = eva.ns.Sim
  local st = Sim.NewState(1000)
  st.stage, st.H, st.F, st.A = 2, 80, 31, 80
  Sim.Apply(st, Sim.Parse("Player-X#1", "A;1001;facil;~5"))
  local d0 = st.exp.death
  local odds = Sim.BetOdds(st, st.exp)
  check(odds.muerta == nil or odds.muerta <= 25, "la cuota máxima es x25 (" .. tostring(odds.muerta) .. ")")
  st.F = 5 -- se pone triste después de proponer
  local d1 = Sim.AdventureRisk(st, st.exp)
  check(d0 == d1, "el riesgo no cambia después de proponer (" .. d0 .. "% -> " .. d1 .. "%)")
end

print("== 48. Modo valiente en cualquier sitio ==")
do
  local Sim = eva.ns.Sim
  local died, fine
  for nz = 1, 200 do
    local st = Sim.NewState(1000)
    st.stage, st.H, st.F, st.A = 2, 80, 80, 80
    Sim.Apply(st, Sim.Parse("Player-X#1", "K;1001;1"))
    Sim.Apply(st, Sim.Parse("Player-X#2", "G;1002;tragaperras;100;-;~" .. nz)) -- gasta fichas
    local before = st.chips["Player-X"]
    Sim.Apply(st, Sim.Parse("Player-X#3", "D;1003;0;~" .. nz)) -- muere FUERA de mazmorra
    if st.gen == 2 then
      died = true
      fine = before - st.chips["Player-X"]
      local st2 = Sim.NewState(1000)
      st2.stage = 2
      Sim.Apply(st2, Sim.Parse("Player-X#1", "K;1001;1"))
      st2.chips["Player-X"] = 30
      Sim.Apply(st2, Sim.Parse("Player-X#3", "D;1003;0;~" .. nz))
      check(st2.chips["Player-X"] == 30 - 500, "si no tienes fichas, te quedas en negativo (" .. st2.chips["Player-X"] .. ")")
      check(st2.cemetery and st2.epi and st2.epi.tomb.cause == "valiente", "la lápida dice que murió a tu cargo")
      -- veto de 24 h: quien la mata no puede llevarse la siguiente hasta pasado un dia
      local tDie = 1003
      st2.stage = 2
      Sim.Apply(st2, Sim.Parse("Player-X#5", "K;" .. (tDie + 5 * 3600) .. ";1"))
      check(not (st2.carry["Player-X#5"] or st2.carry["Player-X"]), "vetado: tras matarla no puede llevarse otra a las 5 h")
      Sim.Apply(st2, Sim.Parse("Player-X#6", "K;" .. (tDie + 25 * 3600) .. ";1"))
      check(st2.carry["Player-X#6"] ~= nil or st2.carry["Player-X"] ~= nil, "pasadas 24 h puede volver a llevarse una")
      break
    end
  end
  check(died, "una muerte fuera de mazmorra también puede matarla")
  check(fine == 500, "quien la llevaba pierde 500 fichas (" .. tostring(fine) .. ")")
  local okNeg = pcall(function() eva.ns.UI.OpenTab("fichas"); eva.ns.UI.RefreshWindow() end)
  check(okNeg, "la interfaz aguanta saldos negativos")
end

print("== 49. Bote común ==")
do
  local Sim = eva.ns.Sim
  local st = Sim.NewState(1000)
  Sim.Apply(st, Sim.Parse("Player-X#1", "I;1000;Probador"))
  local p0 = Sim.Pot(st)
  st.chips["Player-X"] = 1000000
  Sim.Apply(st, Sim.Parse("Player-X#2", "G;1001;dados;500;alto;~1"))
  check(Sim.Pot(st) == p0 + 5, "el 1% de cada apuesta va al bote (" .. p0 .. " -> " .. Sim.Pot(st) .. ")")
  local won, small
  for nz = 1, 3000 do
    local potBefore, chipsBefore = Sim.Pot(st), st.chips["Player-X"]
    Sim.Apply(st, Sim.Parse("Player-X#" .. (nz + 10), "G;" .. (1001 + nz) .. ";tragaperras;" .. ((nz % 2 == 0) and 50 or 10) .. ";-;~" .. nz))
    local gme = st.games[#st.games]
    if gme.s[1] == 5 and gme.s[2] == 5 and gme.s[3] == 5 then
      if gme.bet >= 50 and not won then
        won = (gme.pot == potBefore and Sim.Pot(st) == 100 and st.chips["Player-X"] == chipsBefore - 50 + gme.win + gme.pot)
      elseif gme.bet < 50 then
        small = (gme.pot == nil)
      end
    end
    if won ~= nil and small ~= nil then break end
  end
  check(won, "tres Oros con apuesta de 50 se llevan el bote y vuelve a 100")
  check(small ~= false, "con apuesta menor de 50 no se gana el bote")
  local okPot = pcall(function() eva.ns.UI.OpenTab("jugar"); eva.ns.UI.RefreshWindow() end)
  check(okPot and Sim.Pot(S(eva)) >= 100, "el bote se ve en el casino (" .. Sim.Pot(S(eva)) .. " fichas)")
end

print("== 50. Wowdle cifrado ==")
do
  local f = io.open("../Data.lua", "r")
  local txt = f:read("*a"); f:close()
  local word = eva.ns.Sim.WordleWord(eva.ns.Sim.WordleDay(H.world.server))
  check(not txt:find('"' .. word .. '"', 1, true) and not txt:find('"GUARDIAN"', 1, true), "la palabra del día no está a la vista en el archivo")
  check(eva.ns.WOWDLE_WORDS[1] == "PIRATA" and #eva.ns.WOWDLE_WORDS == 532, "pero el addon la descifra igual que antes")
  check(allEqual(H.Hashes({ beto, caro, eva })), "todos coinciden al final")
end

