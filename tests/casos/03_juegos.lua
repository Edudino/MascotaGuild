-- 03_juegos (sacado de run.lua en la 1.60.0)
print("== 15. Aventuras votadas ==")
local all4 = { ana, beto, caro, eva }
local function hatch() if S(ana).stage == 0 then quests(ana, 40); ana.ns.Flush(); H.Settle(5) end end
hatch()
ok1 = ana.ns.ProposeAdventure("facil"); H.Settle(5)
check(ok1 and S(beto).exp and S(beto).exp.state == "vote", "propuesta de aventura visible para todos")
check(lastChat(beto, "propone mandar"), "aviso de votación a los demás")
H.Slash(beto, "si"); H.Slash(caro, "no"); H.Settle(5)
check(S(eva).exp.yes == 2 and S(eva).exp.no == 1, "votos de la aventura: 2 sí, 1 no")
H.Settle(200, 2)
check(S(eva).exp and S(eva).exp.state == "away", "aprobada: la mascota se va")
check(S(eva).status == "aventura", "estado 'de aventura'")
H.Wait(31 * 60, 600)
local log = S(eva).expLog
check(#log >= 1 and S(eva).exp == nil, "vuelve (o no) al acabar: " .. tostring(log[#log] and log[#log].result))
check(allEqual(H.Hashes(all4)), "todos ven el mismo resultado de la aventura")
hatch()
ana.ns.ProposeAdventure("media"); H.Settle(200, 2)
check(S(ana).exp == nil and lastChat(ana, "decide que"), "sin apoyos suficientes la aventura se rechaza")
-- muchas aventuras peligrosas para comprobar que se puede morir
local deaths, results = 0, { bien = 0, herida = 0, muerta = 0 }
for _ = 1, 25 do
  hatch()
  local g0 = S(ana).gen
  if ana.ns.ProposeAdventure("peligrosa") then
    H.Settle(3); H.Slash(beto, "si"); H.Settle(200, 4)
    H.Wait(2 * 3600 + 120, 1800)
    local l = S(ana).expLog
    local last = l[#l]
    if last then results[last.result] = results[last.result] + 1 end
    if S(ana).gen > g0 then deaths = deaths + 1 end
    quests(ana, 10); quests(beto, 10); flushAll({ ana, beto }); H.Settle(5)
  end
end
print(string.format("     25 aventuras peligrosas: %d bien, %d heridas, %d muertes", results.bien, results.herida, results.muerta))
check(deaths >= 1 and results.bien >= 1, "en las peligrosas a veces vuelve y a veces muere")
local foundAdvTomb = false
for _, tb in ipairs(S(ana).cemetery) do if tb.cause == "aventura" then foundAdvTomb = true end end
if S(ana).epi and S(ana).epi.tomb.cause == "aventura" then foundAdvTomb = true end
check(foundAdvTomb, "lápida con causa 'no volvió de una aventura'")
check(allEqual(H.Hashes(all4)), "todos coinciden tras muchas aventuras")

print("== 16. Casino ==")
c0 = ana.ns.Chips()
check(c0 > 0, "Ana tiene fichas: " .. c0)
H.Slash(ana, "dados 10 alto"); H.Settle(5)
H.Slash(ana, "tragaperras 10"); H.Settle(5)
g = S(beto).games
mine = 0
for _, r in ipairs(g) do if r.a == K(ana) then mine = mine + 1 end end
check(mine >= 2, "las partidas de Ana se registran")
check(lastChat(ana, "Dados:") and lastChat(ana, "Tragaperras:"), "Ana ve el resultado de sus partidas")
check(beto.ns.Chips(K(ana)) == ana.ns.Chips(), "todos ven el mismo saldo de Ana")
local okBig, errBig = ana.ns.PlayDice(ana.ns.Chips() + 1, "alto")
check(not okBig, "no se puede apostar más de lo que tienes: " .. tostring(errBig))
-- muchas tiradas para comprobar la ventaja de la banca
spent, won = 0, 0
for i = 1, 200 do
  local before = ana.ns.Chips()
  if before < 6 then break end
  ana.ns.PlaySlots(6); H.Advance(1); ana.ns.Recompute()
  spent = spent + 6; won = won + (ana.ns.Chips() - before + 6)
end
print(string.format("     200 tiradas de tragaperras: apostado %d, devuelto %d (%.0f%%)", spent, won, won / spent * 100))
H.Settle(30)
check(allEqual(H.Hashes(all4)), "saldos iguales en todos tras 200 tiradas")
local pairOk, pairs7, tripOk = true, 0, true
for _, g in ipairs(S(ana).games) do
  if g.game == "tragaperras" and g.s and not g.rejected then
    local x, y, z = g.s[1], g.s[2], g.s[3]
    if x == y and y == z then
      if g.win ~= g.bet * ana.ns.SLOT_TRIPLE[x] then tripOk = false end
    elseif x == y or y == z or x == z then
      pairs7 = pairs7 + 1
      if g.win ~= math.floor(g.bet * 1.5) then pairOk = false end
    elseif g.win ~= 0 then pairOk = false end
  end
end
check(pairs7 > 0 and pairOk and tripOk, "tabla nueva: dos iguales pagan x1,5 y tres iguales según la tabla (" .. pairs7 .. " parejas)")

print("== 17. Deathroll ==")
quests(beto, 30); beto.ns.Flush(); H.Settle(5)
local aBefore, bBefore = ana.ns.Chips(), beto.ns.Chips()
bet = math.min(50, aBefore, bBefore)
H.Slash(ana, "reto Beto " .. bet); H.Settle(5)
check(lastChat(beto, "te reta a un deathroll"), "Beto recibe el reto")
check(lastChat(beto, "[RW] Casino:"), "y le sale en grande en el centro de la pantalla")
check(not lastChat(ana, "te reta a un deathroll"), "a quien reta no le sale el aviso de 'te reta'")
beto.env.MascotaGuildDB.ui.game = "dr"
beto.ns.UI.OpenTab("jugar")
local hasAccept = false
for _, r in ipairs(beto.ns.UI._rows) do
  if r._shown and r.btn._shown and r.btn.label._text == "Aceptar" then hasAccept = true end
end
check(hasAccept, "a Beto le sale el botón Aceptar en el Casino")
H.Slash(beto, "aceptar"); H.Settle(5)
check(lastChat(ana, "Te toca tirar"), "Ana recibe el aviso de que le toca")
turns = 0
while turns < 40 do
  local d
  for _, x in pairs(S(ana).duels) do d = x end
  if not d then break end
  local who = (d.turn == K(ana)) and ana or beto
  H.Slash(who, "tirar"); H.Settle(4)
  turns = turns + 1
end
last = S(ana).duelLog[#S(ana).duelLog]
check(last and last.winner, "el duelo termina con ganador tras " .. turns .. " tiradas: " .. tostring(last and ns_short or (last and last.winner)))
local aAfter, bAfter = ana.ns.Chips(), beto.ns.Chips()
check(aAfter + bAfter == aBefore + bBefore and math.abs(aAfter - aBefore) == bet, "el ganador se lleva la apuesta del otro")
check(allEqual(H.Hashes(all4)), "todos ven el mismo deathroll")
-- duelo abandonado
cb, eb = caro.ns.Chips(), eva.ns.Chips()
H.Settle(3); H.Slash(caro, "reto Eva 5"); H.Settle(5); H.Slash(eva, "aceptar"); H.Settle(5)
local pd
for _, x in pairs(S(caro).duels) do if x.a == K(caro) and x.b == K(eva) and (not pd or x.t > pd.t) then pd = x end end
if not pd then
  for i = math.max(1, #caro.chat - 4), #caro.chat do print("     CHAT caro:", caro.chat[i]) end
  local hq, lq = caro.ns.Comm.QueueSizes()
  print("     cola caro: alta " .. tostring(hq) .. " baja " .. tostring(lq) .. " Idle " .. tostring(caro.ns.Comm.Idle()) .. " " .. _VERSION)
end
print("     duelo Caro-Eva:", pd and pd.state, cb, caro.ns.Chips(), eb, eva.ns.Chips())
local paid = caro.ns.Chips() - (cb - 5)
if not (pd and pd.state == "playing" and (paid == 0 or paid == 20)) then for _, f in ipairs(S(caro).feed) do if f.t >= H.world.server - 20 then print("     FEED", f.x) end end end
check(pd and pd.state == "playing" and (paid == 0 or paid == 20), "al aceptar se reservan las fichas (paga diaria aparte)")
H.Wait(11 * 60, 120)
local pd2 = S(eva).duels[pd.id]
check((pd2 and #pd2.rolls >= 1 and pd2.rolls[1].auto) or (not pd2), "si nadie tira en 5 min, el addon tira solo")
H.Wait(6 * 3600, 600)
local endD
for _, x in ipairs(S(eva).duelLog) do if x.id == pd.id then endD = x end end
check(endD and endD.winner and endD.reason == "auto", "el duelo abandonado acaba con ganador (tiradas automáticas)")
check(caro.ns.Chips() + eva.ns.Chips() >= cb + eb - 10, "y nadie recupera la apuesta gratis")

print("== 18. Interfaz nueva ==")
okUI, errUI = pcall(function()
  for _, tab in ipairs({ "inicio", "aventuras", "armario", "votos", "ranking", "historia", "jugar", "fichas", "perfil", "ayuda" }) do
    for _, cl in ipairs(all4) do cl.ns.UI.OpenTab(tab) end
  end
  ana.ns.UI.Tooltip(ana.env.UIParent)
  H.Slash(ana, "ayuda"); H.Slash(ana, "fichas"); H.Slash(ana, "aventura imposible")
end)
check(okUI, "todas las pestañas nuevas se pintan sin errores " .. tostring(errUI or ""))

print("== 19. Premio semanal del casino ==")
H.Slash(beto, "premio 500 de oro y una montura"); H.Settle(5)
H.Slash(caro, "premio trampas"); H.Settle(5)
check(S(eva).prize == "500 de oro y una montura", "solo el oficial pone el premio: " .. tostring(S(eva).prize))
check(lastChat(eva, "Premio del casino de esta semana"), "todos reciben el aviso del premio")
-- quien va primero
local function leader(cl)
  local best, who = -1, nil
  for a, v in pairs(S(cl).chips) do if v > best or (v == best and a < who) then best, who = v, a end end
  return who, best
end
local week0 = S(ana).casinoWeek
local endT = ana.ns.Sim.WeekStart(week0 + 1)
H.Wait(endT - H.world.server - 3600, 3 * 3600)
local lw, lb = leader(ana)
check(lastChat(caro, "Último día del casino"), "aviso de último día")
H.Wait(2 * 3600, 1800)
se = S(caro).seasons[#S(caro).seasons]
check(se and se.week == week0, "se cierra la semana")
check(se and se.winners[1] == lw and se.chips == lb, "gana quien más fichas tenía: " .. tostring(se and se.winners[1]) .. " con " .. tostring(se and se.chips))
check(se and se.prize == "500 de oro y una montura", "la semana guarda el premio")
check(lastChat(ana, "Fin de la semana del casino"), "aviso del ganador a todos")
restOk = true
for k, v in pairs(S(ana).chips) do if not (S(ana).ach[k] and S(ana).ach[k].magnate and v == 160) then restOk = false end end
check(restOk and (ana.ns.Chips() == 100 or ana.ns.Chips() == 160), "todos vuelven a empezar con 100 fichas (el ganador, +60 por el logro Magnate)")
H.Slash(caro, "entregado"); H.Settle(5)
check(not S(ana).seasons[#S(ana).seasons].delivered, "un no-oficial no puede marcar entregado")
H.Slash(beto, "entregado"); H.Settle(5)
check(S(ana).seasons[#S(ana).seasons].delivered, "el oficial lo marca como entregado")
H.Slash(ana, "fichas")
check(lastChat(ana, "esta semana"), "/mascota fichas muestra tu puesto")
local okUI2, errUI2 = pcall(function() ana.ns.UI.OpenTab("fichas"); beto.ns.UI.OpenTab("fichas"); ana.ns.UI.OpenTab("jugar"); beto.ns.UI.Tooltip(beto.env.UIParent) end)
check(okUI2, "pestaña casino con premio y ganadores " .. tostring(errUI2 or ""))
check(S(ana).prize == nil and S(eva).prize == nil, "el premio se borra al empezar la semana nueva")
H.Slash(beto, "premio una montura nueva"); H.Settle(5)
check(S(eva).prize == "una montura nueva", "se puede poner un premio nuevo")
H.Slash(caro, "premio quitar"); H.Settle(5)
check(S(eva).prize == "una montura nueva", "un no-oficial no puede quitar el premio")
H.Slash(beto, "premio quitar"); H.Settle(5)
check(S(eva).prize == nil and S(ana).prize == nil, "un oficial puede quitar el premio a mano")
check(lastChat(eva, "lo ha retirado"), "todos reciben el aviso de que se retira")
check(allEqual(H.Hashes(all4)), "todos coinciden tras quitar el premio")

print("== 20. Tamaño de la ventana y de la mascota ==")
local okSz, errSz = pcall(function()
  H.Slash(ana, "tamaño ventana 130"); H.Slash(ana, "tamaño mascota 80"); H.Slash(ana, "tamaño cosa 3")
  ana.ns.UI.UpdateWidths(); ana.ns.UI.OpenTab("casino")
  H.Slash(ana, "reset")
end)
check(okSz, "cambiar tamaño y restablecer funciona " .. tostring(errSz or ""))
check(ana.env.MascotaGuildDB.ui.winScale == nil, "reset borra la escala guardada")
H.Slash(ana, "tamaño ventana 500")
check(ana.env.MascotaGuildDB.ui.winScale == 1.6, "la escala se limita a 160%")

print("== 21. Reto a alguien cuyo reino aparece distinto en la lista ==")
for _, cl in ipairs({ ana }) do H.Fire(cl, "GUILD_ROSTER_UPDATE") end
H.Login(fran); H.Settle(60)
H.Slash(ana, "reto fran 5"); H.Settle(5)
check(lastChat(fran, "te reta a un deathroll"), "Fran recibe el aviso del reto")
H.Slash(fran, "aceptar"); H.Settle(5)
local fd
for _, x in pairs(S(fran).duels) do fd = x end
check(fd and fd.state == "playing" and fd.b == K(fran), "Fran puede aceptar y el duelo empieza")
n = 0
while n < 40 do
  local d; for _, x in pairs(S(ana).duels) do d = x end
  if not d then break end
  H.Slash(d.turn == K(ana) and ana or fran, "tirar"); H.Settle(4); n = n + 1
end
check(next(S(ana).duels) == nil and S(ana).duelLog[#S(ana).duelLog].winner, "el duelo termina con ganador")
-- aviso al entrar si te retaron estando desconectado
H.Logout(fran)
H.Slash(ana, "reto fran 3"); H.Settle(5)
H.Login(fran); H.Settle(60)
check(lastChat(fran, "te reta a un deathroll"), "al entrar ves el reto que te hicieron")
H.Settle(240)
check(allEqual(H.Hashes({ ana, beto, fran })), "todos coinciden (tras sincronizar a Fran, que es nuevo)")

print("== 22. Desplegable de rivales ==")
players = ana.ns.AddonPlayers()
names, onl = {}, {}
for _, p in ipairs(players) do names[#names + 1] = p.name .. (p.online and "*" or "") end
print("     lista de Ana: " .. table.concat(names, ", ") .. "   (* = conectado)")
local hasSelf = false
for _, p in ipairs(players) do if p.name == "Ana Ruiz" then hasSelf = true end end
check(#players >= 4 and not hasSelf, "salen los que tienen el addon y no sale uno mismo")
check(players[1].online, "los conectados salen primero")
okP, errP = pcall(function()
  ana.env.MascotaGuildDB.ui.game = "dr"
  ana.ns.UI.OpenTab("jugar")
  local w = ana.ns.UI._inputs[1]
  assert(w.def and w.def.kind == "picker", "no es desplegable")
  w.dd.fn() -- abre la lista
  local opts = w.def.options()
  local target
  for _, o in ipairs(opts) do if o.text == "Beto Gil" then target = o end end
  w.value = target
  w.btn.fn() -- pulsa Retar
end)
check(okP, "el desplegable se abre y reta a quien eliges " .. tostring(errP or ""))
H.Settle(5)
local viaDD = false
for _, d in pairs(S(beto).duels) do if d.a == K(ana) and d.b == K(beto) and d.state == "pending" then viaDD = true end end
check(viaDD, "el reto hecho desde el desplegable existe (Ana -> Beto)")
check(not lastChat(ana, "no encuentro"), "sin el error 'no encuentro a A-...'")

print("== 23. Modo valiente: 1 h y una vez cada 4 h ==")
if S(beto).stage == 0 then quests(beto, 40); beto.ns.Flush(); H.Settle(5) end
okC = beto.ns.Carry(true); H.Settle(5)
check(okC and beto.ns.Carrying(), "Beto se la lleva")
ok2, err2 = beto.ns.Carry(true)
check(not ok2, "no puede volver a pedirla mientras la lleva: " .. tostring(err2))
H.Wait(61 * 60, 600)
check(not beto.ns.Carrying(), "al pasar 1 h deja de llevarla sola")
ok3, err3 = beto.ns.Carry(true)
check(not ok3 and string.find(err3, "4 h", 1, true), "antes de 4 h no puede: " .. tostring(err3))
-- aunque mande el registro a mano, la simulación lo ignora
beto.ns.AddOwn("K;" .. beto.ns.Num(H.world.server) .. ";1"); H.Settle(5)
check(not beto.ns.Carrying() and not S(ana).carry[beto.guid] or S(ana).carry[beto.guid] <= H.world.server, "un registro forzado antes de tiempo no cuenta")
H.Wait(3 * 3600, 1800)
local ok4 = beto.ns.Carry(true); H.Settle(5)
check(ok4 and beto.ns.Carrying(), "a las 4 h puede volver a llevársela")
check(allEqual(H.Hashes({ ana, beto, caro })), "todos coinciden")

print("== 24. No puedes retarte a ti mismo ==")
okS, errS = fran.ns.Challenge("fran", 5)
check(not okS, "por nombre: " .. tostring(errS))
local okS2 = fran.ns.Challenge(fran.guid, 5)
check(not okS2, "ni con el reino escrito distinto")
local nd0 = 0; for _ in pairs(S(ana).duels) do nd0 = nd0 + 1 end
fran.ns.AddOwn("H;" .. fran.ns.Num(H.world.server) .. ";" .. fran.ns.Esc(fran.guid) .. ";5"); H.Settle(5)
local nd1 = 0; for _ in pairs(S(ana).duels) do nd1 = nd1 + 1 end
check(nd1 == nd0, "un reto a sí mismo forzado a mano se ignora")
local inList = false
for _, p in ipairs(fran.ns.AddonPlayers()) do if p.name == "Fran Mar" then inList = true end end
check(not inList, "no sales en tu propio desplegable")

print("== 25. Nombres de Forever con espacio ==")
H.Slash(caro, "reto Beto Gil 2"); H.Settle(5)
found = false
for _, d in pairs(S(beto).duels) do if d.a == K(caro) and d.b == K(beto) then found = true end end
check(found, "/mascota reto Beto Gil 2 reta a Beto Gil")
check(lastChat(beto, "Caro Paz te reta"), "el aviso muestra el nombre completo con espacio")

local function deepcopy(v) if type(v) ~= "table" then return v end local t = {} for k, x in pairs(v) do t[k] = deepcopy(x) end return t end

print("== 26. Varios personajes, una cuenta ==")
local anaChips0 = ana.ns.Chips()
H.Logout(ana)
alt = H.Client("Anabel Ruiz", 3)
alt.saved = deepcopy(ana.saved) -- mismos datos de cuenta (mismo MascotaGuildDB)
H.Login(alt); H.Settle(30)
check(S(alt).acct[alt.guid] == S(alt).acct[ana.guid] and S(alt).acct[alt.guid] ~= nil, "el personaje nuevo se une a la cuenta de Ana")
check(alt.ns.Chips() >= anaChips0 and alt.ns.Chips() <= anaChips0 + 20, "comparte las fichas de Ana (" .. anaChips0 .. " -> " .. alt.ns.Chips() .. ")")
quests(alt, 5); alt.ns.Flush(); H.Settle(10)
check(beto.ns.Chips(K(alt)) == alt.ns.Chips(), "los demás ven un solo saldo para la cuenta")
local entries = 0
for _, p in ipairs(beto.ns.AddonPlayers()) do if p.a == K(alt) then entries = entries + 1 end end
local dupA = 0
for _, p in ipairs(beto.ns.AddonPlayers()) do if p.a == ana.guid or p.a == alt.guid then dupA = dupA + 1 end end
check(entries == 1 and dupA == 0, "en el desplegable de Beto la cuenta sale una sola vez")
local okSelf = alt.ns.Challenge(K(alt), 5)
check(not okSelf, "con el otro personaje tampoco te puedes retar a ti mismo")
local chars = alt.ns.MyChars()
check(#chars == 2, "en Mi perfil salen tus 2 personajes")

print("== 27. Apodo ==")
local okN = alt.ns.SetNick("Anita"); H.Settle(5)
check(okN and beto.ns.Short(K(alt)) == "Anita", "los demás te ven con tu apodo")
local okN2, errN2 = alt.ns.SetNick("Otra")
check(not okN2, "solo un cambio al día: " .. tostring(errN2))
local okN3, errN3 = beto.ns.SetNick("anita")
check(not okN3, "no se puede repetir un apodo: " .. tostring(errN3))

print("== 28. Fichas por capricho ==")
local function doCap(cl, def)
  if def.k == "q" then quests(cl, def.n) elseif def.k == "fi" then fish(cl, def.n)
  elseif def.k == "b" then for i = 1, def.n do H.Fire(cl, "BOSS_KILL", 900 + i + math.random(1000), "Jefe") end
  elseif def.k == "z" then for i = 1, def.n do cl.sub = "Rincon" .. math.random(100000); H.Fire(cl, "ZONE_CHANGED") end
  elseif def.k == "l" then for i = 1, def.n do cl.level = cl.level + 1; H.Fire(cl, "PLAYER_LEVEL_UP", cl.level) end
  else return false end
  return true
end
if S(caro).stage == 0 then quests(caro, 40); caro.ns.Flush(); H.Settle(5) end
local gotCap = false
for _ = 1, 8 do
  local cap = S(caro).cap
  local def = cap and ns_cap_def or nil
  def = cap and caro.ns.CAPRICHOS[cap.idx]
  if cap and not cap.done and def and def.k ~= "g" and def.k ~= "p" then
    local before = caro.ns.Chips()
    doCap(caro, def); caro.ns.Flush(); H.Settle(10)
    local after = caro.ns.Chips()
    check(S(caro).cap.done and after - before >= caro.ns.C.CAP_CHIPS, "capricho cumplido: Caro gana sus fichas (" .. before .. " -> " .. after .. ")")
    gotCap = true
    break
  end
  H.Wait(12 * 3600, 3600); quests(caro, 5); quests(beto, 5); flushAll({ caro, beto }); H.Settle(5)
end
check(gotCap, "se ha podido probar un capricho")

print("== 29. Apuestas a la aventura ==")
local function hatchC(cl) if S(cl).stage == 0 then quests(cl, 40); cl.ns.Flush(); H.Settle(5) end end
hatchC(beto)
for _ = 1, 3 do quests(beto, 10); quests(caro, 10); flushAll({ beto, caro }); H.Settle(3) end
okA = beto.ns.ProposeAdventure("facil"); H.Settle(5)
check(okA, "Beto propone una aventura")
H.Slash(caro, "si"); H.Settle(5)
c0, e0 = caro.ns.Chips(), eva.ns.Chips()
local okB1, eB1 = caro.ns.BetAdventure("bien", 20)
okB2, eB2 = eva.ns.BetAdventure("muerta", 10)
H.Settle(5)
check(okB1 and okB2, "Caro y Eva apuestan " .. tostring(eB1 or "") .. tostring(eB2 or ""))
check(caro.ns.Chips() == c0 - 20, "la apuesta se descuenta al momento")
local okB3 = caro.ns.BetAdventure("herida", 5)
check(not okB3, "una sola apuesta por persona")
local betC = S(caro).exp.bets[K(caro)]
local betE = S(caro).exp.bets[K(eva)]
H.Wait(40 * 60, 600)
last = S(caro).expLog[#S(caro).expLog]
print("     resultado: " .. tostring(last and last.result) .. " (Caro x" .. betC.mult .. ", Eva x" .. betE.mult .. ")")
local expC = c0 - 20 + ((last.result == "bien") and math.floor(20 * betC.mult) or 0)
local cAfter = caro.ns.Chips()
check(cAfter >= expC and cAfter <= expC + 60, "Caro cobra según el resultado (" .. cAfter .. " ~ " .. expC .. ")")
local expE = e0 - 10 + ((last.result == "muerta") and math.floor(10 * betE.mult) or 0)
check(eva.ns.Chips() >= expE and eva.ns.Chips() <= expE + 60, "Eva cobra según el resultado")
-- aventura rechazada: se devuelve lo apostado
hatchC(beto)
beto.ns.ProposeAdventure("media"); H.Settle(5)
e1 = eva.ns.Chips()
eva.ns.BetAdventure("bien", 10); H.Settle(5)
H.Settle(200, 4)
check(eva.ns.Chips() == e1, "si la aventura no sale, se devuelven las apuestas")
check(allEqual(H.Hashes({ beto, caro, eva, alt })), "todos coinciden")

print("== 30. Casino visual ==")
okV, errV = pcall(function()
  beto.ns.UI.OpenTab("jugar")
  beto.ns.PlaySlots(10); beto.ns.Recompute()
  beto.ns.PlayDice(10, "siete"); beto.ns.Recompute()
  beto.ns.UI.OpenTab("perfil"); beto.ns.UI.OpenTab("fichas"); beto.ns.UI.OpenTab("aventuras"); beto.ns.UI.OpenTab("ayuda")
end)
check(okV, "pestañas nuevas y casino visual sin errores " .. tostring(errV or ""))

print("== 31. Crash ==")
local function crashOnce(cl, cashAt)
  H.Advance(2) -- el casino no deja jugar más de una vez cada 1,2 s
  local c0 = cl.ns.Chips()
  local n=cl.ns
  if not n.CrashBet(10) then return nil end
  local id=n.Me().."#"..n.G().maxSeq[n.Me()]
  n.Recompute()
  local g
  for _=1,100 do
    g=n.MyCrash() or n.LastCrash()
    if g and g.id==id then break end
    H.Settle(.05,.05)
  end
  if not g or g.id~=id then return nil end
  local elapsed=cl.env.GetServerTime()-g.t
  local info = { cp = g.cp, ct = g.ct, c0 = c0 }
  if cashAt and cashAt < g.ct and elapsed<=cashAt then
    H.Advance(cashAt-elapsed); cl.ns.CrashCashOut(); cl.ns.Recompute()
    info.cashed = true
  else
    H.Advance(g.ct + 1); cl.ns.Recompute()
  end
  H.Settle(5)
  if not n.LastCrash() or n.LastCrash().id~=id then return nil end
  info.c1 = cl.ns.Chips()
  return info
end
wins, losses, okAll = 0, 0, true
for i = 1, 30 do
  local inf = crashOnce(beto, 3)
  if inf then
    local m = beto.ns.Sim.CrashMult(3)
    if inf.cashed then
      wins = wins + 1
      if inf.c1 - inf.c0 ~= math.floor(10 * m / 100) - 10 then okAll = false; print("     mal pago", inf.c0, inf.c1) end
    else
      losses = losses + 1
      if inf.c1 - inf.c0 ~= -10 then okAll = false; print("     mala perdida", inf.c0, inf.c1, inf.ct) end
    end
  end
  if beto.ns.Chips() < 20 then quests(beto, 20); beto.ns.Flush(); H.Settle(3) end
end
print("     30 partidas retirándose a los 3 s (x" .. string.format("%.2f", beto.ns.Sim.CrashMult(3) / 100) .. "): " .. wins .. " ganadas, " .. losses .. " explotaron antes")
check(okAll and wins+losses==30 and wins > 0 and losses > 0, "el crash paga bien al retirarte y te quita la apuesta si explota")
H.Advance(2)
okDup = nil
okDup, WHYDUP = beto.ns.CrashBet(10); beto.ns.Recompute()
if not okDup then print("     crash rechazado: " .. tostring(WHYDUP)) end
H.Advance(2)
STILL = beto.ns.MyCrash() ~= nil
local okDup2 = beto.ns.CrashBet(10)
check(okDup and (not STILL or not okDup2), "solo una partida de crash a la vez")
H.Advance(70); H.Settle(10)
check(allEqual(H.Hashes({ beto, caro, eva, alt })), "todos ven los mismos resultados del crash")
-- reparto de los puntos de explosión
n, low, mid, high = 0, 0, 0, 0
for i = 1, 4000 do
  local u = beto.ns.Rand("crash" .. "x#" .. i, 10000) - 1
  local cp = math.floor(96 * 10000 / (10000 - u))
  n = n + 1
  if cp < 150 then low = low + 1 elseif cp < 300 then mid = mid + 1 else high = high + 1 end
end
print(string.format("     explota antes de x1.5: %d%%  ·  entre x1.5 y x3: %d%%  ·  después de x3: %d%%", math.floor(low * 100 / n), math.floor(mid * 100 / n), math.floor(high * 100 / n)))

H.Advance(2)
local okR1 = beto.ns.PlaySlots(5)
local okR2, errR2 = beto.ns.PlaySlots(5)
check(okR1 and not okR2, "no se puede jugar más de una vez cada 1,2 s (" .. tostring(errR2) .. ")")

print("== 32. Interfaz: juegos y minimizar ==")
local okG, errG = pcall(function()
  for _, gk in ipairs({ "slot", "dice", "crash", "dr" }) do
    beto.env.MascotaGuildDB.ui.game = gk
    beto.ns.UI.OpenTab("jugar")
  end
  beto.ns.UI.SetMini(true); beto.ns.UI.SetMini(false)
  H.Slash(beto, "minimizar"); H.Slash(beto, "desplegar"); H.Slash(beto, "crash 10"); H.Slash(beto, "crash")
end)
check(okG, "las cuatro pantallas de juego y el minimizar funcionan " .. tostring(errG or ""))
check(beto.env.MascotaGuildDB.ui.mini == nil, "al desplegar se recuerda que está desplegada")
local _ = (function()
  -- regresion 1.27.1: "mini" era a la vez la posicion guardada y el indicador de minimizada
  beto.env.MascotaGuildDB.ui.mini = true
  local okM, errM = pcall(function() beto.ns.UI.SetMini(true); beto.ns.UI.SetMini(false) end)
  check(okM, "minimizar con ui.mini en true no falla " .. tostring(errM or ""))
end)()

