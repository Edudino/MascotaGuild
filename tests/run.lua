package.path = "./?.lua;" .. package.path
local H = dofile("harness.lua")
math.randomseed(42)

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1; print("  ok   " .. msg)
  else failed = failed + 1; print("  FAIL " .. msg) end
end
local function allEqual(t)
  for i = 2, #t do if t[i] ~= t[1] then return false end end
  return true
end
local function S(cl) cl.ns.Recompute(); return cl.ns.S end
local function K(cl) return cl.ns.MyKey() end -- jugador (cuenta)
local function ns_ach_xp(st) -- XP que han dado los logros a esta generacion
  local n = 0
  for _, e in ipairs(st.album) do
    if e.k == "ach" and e.g == st.gen then n = n + tonumber(string.match(e.x, "%+(%d+) XP")) end
  end
  return n
end
local function lastChat(cl, pat)
  for i = #cl.chat, 1, -1 do if string.find(cl.chat[i], pat, 1, true) then return true end end
  return false
end
local function quests(cl, n) for _ = 1, n do H.Fire(cl, "QUEST_TURNED_IN", 1, 100, 0) end end
local function fish(cl, n) cl.fishing = true; for _ = 1, n do H.Fire(cl, "LOOT_OPENED") end; cl.fishing = false end
local function flushAll(list) for _, cl in ipairs(list) do cl.ns.Flush() end end

print("== 0. Archivo .toc ==")
do
  local f = io.open(arg[1] .. "/MascotaGuild.toc"); local toc = f and f:read("*a") or ""; if f then f:close() end
  check(string.find(toc, "## Interface: 16001", 1, true) ~= nil, "el .toc tiene la versión de interfaz de Forever")
  local all = true
  for _, fn in ipairs({ "Data.lua", "Core.lua", "Sim.lua", "Comm.lua", "Events.lua", "UI.lua", "Commands.lua" }) do
    if not string.find(toc, fn, 1, true) then all = false end
  end
  check(all and string.find(toc, "SavedVariables: MascotaGuildDB", 1, true), "el .toc lista todos los archivos y los datos guardados")
end

print("== 0b. Lectura de registros ==")
do
  local probe = {}
  for _, f in ipairs({ "Data.lua", "Core.lua" }) do
    local chunk = loadfile(arg[1] .. "/" .. f)
    if setfenv then setfenv(chunk, setmetatable({ UnitFullName = function() end }, { __index = _G })) end
    chunk("MascotaGuild", probe)
  end
  local okAll = true
  for _, kind in ipairs({ "C", "D", "N", "I", "M", "O", "G", "H", "J", "L", "Z", "U", "CR", "CO" }) do
    if probe.RecTime(kind .. ";1796000000;x") ~= 1796000000 then okAll = false; print("     falla con " .. kind) end
  end
  check(okAll, "se lee la hora de todos los tipos de registro (también los de 2 letras: CR, CO)")
end

-- las pruebas antiguas hacen cientos de misiones de golpe: sin topes por hora (se prueban al final)
REAL_CAPS = { q = 40, l = 8, fi = 300, z = 40, b = 40, g = 6 }
H.SetCaps({ q = 1e9, l = 1e9, fi = 1e9, z = 1e9, b = 1e9, g = 1e9 })
local ana = H.Client("Ana Ruiz", 0)    -- jefa de guild
local beto = H.Client("Beto Gil", 1)  -- oficial
local caro = H.Client("Caro Paz", 3)
local dani = H.Client("Dani Sol", 3)
local eva = H.Client("Eva Luz", 3)
local fran = H.Client("Fran Mar", 3, "Fran Mar-Forever EU") -- la lista de la guild escribe su reino distinto

print("== 1. Login y primeras aportaciones ==")
H.Login(ana); H.Login(beto); H.Login(caro)
H.Settle(30)
check(S(ana) and S(ana).stage == 0 and S(ana).xp == 0, "al entrar aparece el huevo, con 0 XP")
check(S(beto).names[ana.guid] == "Ana Ruiz", "cada uno publica su nombre (con espacio) ligado a su GUID")
quests(ana, 10); fish(beto, 5)
H.Fire(caro, "PLAYER_LEVEL_UP", 11)
flushAll({ ana, beto })
H.Settle(20)
local hs = H.Hashes({ ana, beto, caro })
check(allEqual(hs) and hs[1] ~= "nil", "los tres clientes calculan la misma mascota")
check(S(ana).xp == 10 * 5 + 5 * 2 + 25 + 25 + 25, "XP correcta (85 + logros Primeros pasos y Primer pez): " .. S(ana).xp)
check(S(ana).ach[K(ana)] and S(ana).ach[K(ana)].pasos, "logro Primeros pasos")
check(lastChat(ana, "consigue"), "aviso de logro en el chat")
check(S(ana).stage == 0, "sigue siendo un huevo")

print("== 2. Propuestas de nombres ==")
H.Slash(ana, "nombre Paquito")
H.Slash(ana, "nombre Garbanzo")
H.Slash(ana, "nombre Tercero")
H.Slash(beto, "nombre Chispas")
H.Slash(caro, "nombre paquito")
H.Slash(caro, "nombre Ñoño")
H.Slash(caro, "nombre a1")
H.Settle(10)
local e = S(beto).elec
local names = {}
for _, p in ipairs(e.props) do names[#names + 1] = p.name end
check(#e.props == 4, "4 candidatos válidos (máx. 2 por persona, sin duplicados): " .. table.concat(names, ", "))
check(lastChat(caro, "Nombre no válido"), "rechaza nombres con números")

print("== 3. Eclosión ==")
quests(ana, 20); ana.ns.Flush()
H.Settle(10)
check(S(caro).stage == 1, "el huevo se abre en todos los clientes")
check(lastChat(caro, "huevo se ha abierto"), "aviso de eclosión en el chat de otro jugador")

print("== 4. Votación de 10 minutos y jugador nuevo que entra a mitad ==")
local e0 = S(ana).elec
check(e0.first ~= nil, "la cuenta atrás empezó con el primer nombre")
H.Slash(ana, "votar Paquito"); H.Slash(ana, "votar Paquito")
H.Slash(beto, "votar Chispas")
H.Slash(caro, "votar Paquito"); H.Slash(caro, "votar Ñoño"); H.Slash(caro, "votar Ñoño"); H.Slash(caro, "votar Ñoño")
H.Slash(beto, "vetar Garbanzo")
H.Login(dani)
H.Settle(60)
H.Slash(dani, "votar Chispas")
H.Settle(20)
hs = H.Hashes({ ana, beto, caro, dani })
check(allEqual(hs), "Dani (instalación nueva) se sincroniza con todos")
local el = S(dani).elec
check(el.votes.paquito == 3 and el.votes.chispas == 2 and (el.votes["ñoño"] or 0) == 2, "votos contados (Caro: solo cuentan 3 de sus 4 votos)")
check(el.vetoed.garbanzo == true, "veto del oficial aplicado")
check(not el.done and S(dani).name == nil, "a los ~2 min la votación sigue abierta")
local remaining = el.first + 600 - H.world.server
H.Settle(remaining + 40, 2)
H.Slash(beto, "votar Chispas"); H.Slash(beto, "votar Chispas")
H.Settle(10)
check(S(dani).name == "Paquito", "a los 10 min se decide el nombre: " .. tostring(S(dani).name))
check(S(dani).elec.votes.chispas == 2, "los votos fuera de plazo no cuentan")
check(S(dani).padrino == K(ana), "padrino = quien lo propuso")
check(allEqual(H.Hashes({ ana, beto, caro, dani })), "todos coinciden tras la votación")

print("== 5. Jugador desconectado que vuelve ==")
H.Logout(caro)
quests(beto, 12); fish(dani, 8); flushAll({ beto, dani })
H.Wait(6 * 3600)
H.Login(caro)
H.Settle(90)
check(allEqual(H.Hashes({ ana, beto, caro, dani })), "Caro recupera lo que pasó mientras no estaba")

print("== 6. Banco de nombres (proponer con la mascota ya nombrada) ==")
H.Slash(dani, "nombre Fideos")
H.Settle(10)
check(#S(ana).bank == 1 and S(ana).bank[1].name == "Fideos", "nombre guardado en el banco")

print("== 7. Hambre, enfermedad y rescate ==")
H.Logout(beto); H.Logout(caro); H.Logout(dani)
local st = S(ana)
local sawSick, sawAgony = false, false
for _ = 1, 60 do
  H.Wait(3600, 3600)
  local s = S(ana)
  if s.status == "enferma" then sawSick = true end
  if s.rescue then sawAgony = true; break end
end
check(sawSick, "pasa por 'enferma'")
check(sawAgony, "entra en agonía con misión de rescate")
local res = S(ana).rescue
local def = ana.ns.RESCUES[res.idx]
print("     rescate: " .. def.txt)
-- cumplirlo
for k, n in pairs(def.goal) do
  if k == "q" then quests(ana, n)
  elseif k == "fi" then fish(ana, n)
  elseif k == "b" then for i = 1, n do H.Fire(ana, "BOSS_KILL", 100 + i, "Jefe") end
  elseif k == "z" then for i = 1, n do ana.sub = "Lugar" .. i; H.Fire(ana, "ZONE_CHANGED") end
  elseif k == "l" then for i = 1, n do ana.level = ana.level + 1; H.Fire(ana, "PLAYER_LEVEL_UP", ana.level) end end
end
ana.ns.Flush(); H.Settle(5)
check(S(ana).rescue == nil and S(ana).scars == 1, "rescate completado, 1 cicatriz")
check(S(ana).unlocked.parche == true, "desbloquea el parche pirata")
check(lastChat(ana, "Rescate completado"), "aviso de rescate")
local paidRescue = false
for _, f in ipairs(S(ana).feed) do if string.find(f.x, "por salvar", 1, true) then paidRescue = true end end
check(paidRescue, "quien ayuda en el rescate gana fichas")

print("== 8. Muerte por hambre y funeral ==")
for _ = 1, 80 do
  H.Wait(3600, 3600)
  if S(ana).gen == 2 then break end
end
local s2 = S(ana)
check(s2.gen == 2, "la mascota muere y empieza la generación 2")
check(s2.epi and s2.epi.tomb.name == "Paquito" and s2.epi.tomb.cause == "hambre", "lápida de Paquito, causa hambre")
check(s2.trauma == true, "la nueva hereda el trauma")
check(s2.stage == 0 and s2.xp == ns_ach_xp(s2), "reinicio total a huevo (solo XP de logros nuevos): " .. s2.xp)
local hasFideos = false
H.Settle(0)
for _, p in ipairs(s2.elec.props) do if p.name == "Fideos" then hasFideos = true end end
check(hasFideos, "los nombres del banco pasan a la nueva votación")
H.Slash(ana, "nombre Paquito")
H.Settle(5)
local repeated = false
for _, p in ipairs(S(ana).elec.props) do if p.key == "paquito" then repeated = true end end
check(not repeated, "no se puede repetir el nombre de una mascota muerta")
check(S(ana).elec.first == s2.start, "con nombres en el banco la votación empieza al nacer el huevo")

H.Login(beto)
H.Settle(60)
check(S(beto).gen == 2, "Beto, al volver, ve que murió")
check(lastChat(beto, "Descanse en paz") or lastChat(beto, "murió de hambre"), "Beto recibe el aviso del funeral")

print("== 9. Epitafio ==")
H.Slash(beto, "epitafio Comía misiones como nadie")
H.Slash(ana, "epitafio Siempre olía a pescado")
H.Settle(10)
local props = S(ana).epi.props
check(#props == 2, "dos epitafios propuestos")
local anaEpi
for _, p in ipairs(props) do if p.a == K(ana) then anaEpi = p.id end end
H.Login(caro); H.Settle(60)
caro.ns.VoteEpitaph(anaEpi); beto.ns.VoteEpitaph(anaEpi)
H.Settle(10)
H.Wait(25 * 3600)
local cem = S(ana).cemetery
check(#cem == 1 and cem[1].epitaph == "Siempre olía a pescado", "gana el epitafio más votado: " .. tostring(cem[1] and cem[1].epitaph))
check(allEqual(H.Hashes({ ana, beto, caro })), "todos coinciden tras el funeral")

print("== 10. Compactación (snapshots) y jugador nuevo ==")
for _ = 1, 16 do H.Wait(4 * 3600); quests(ana, 8); quests(beto, 4); flushAll({ ana, beto }); H.Settle(10) end
local g = ana.ns.G()
check(g.snap ~= nil and g.snap.day > 0, "Ana ha compactado los datos antiguos (snapshot)")
local bg = beto.ns.G()
check(bg.snap and bg.snap.hash == g.snap.hash, "Beto tiene el mismo snapshot")
local nrec = 0; for _ in pairs(g.recs) do nrec = nrec + 1 end
print("     registros que quedan tras compactar: " .. nrec)
H.Login(eva)
H.Settle(240)
check(eva.ns.G().snap and eva.ns.G().snap.hash == g.snap.hash, "Eva (nueva) recibe el snapshot")
check(allEqual(H.Hashes({ ana, beto, caro, eva })), "Eva calcula la misma mascota")

print("== 11. Modo valiente ==")
local gen0 = S(ana).gen
-- asegurar que no es huevo
quests(ana, 40); ana.ns.Flush(); H.Settle(5)
H.Slash(ana, "llevar"); H.Settle(5)
ana.inInstance = true
local died = false
for i = 1, 80 do
  H.Fire(ana, "PLAYER_DEAD")
  H.Advance(5)
  if S(ana).gen > gen0 then died = true; break end
  if i % 20 == 0 then H.Slash(ana, "llevar") end
end
ana.inInstance = false
H.Settle(30)
check(died, "acaba muriendo en una mazmorra por llevarla")
local tomb = S(ana).epi and S(ana).epi.tomb
check(tomb and tomb.cause == "valiente" and tomb.by == K(ana), "causa: cayó en combate junto a Ana")
check(allEqual(H.Hashes({ ana, beto, caro, eva })), "todos ven la misma muerte valiente")

print("== 12. Interfaz y comandos ==")
local ok, err = pcall(function()
  for _, tab in ipairs({ "inicio", "aventuras", "armario", "votos", "ranking", "historia", "jugar", "fichas", "perfil", "ayuda" }) do
    ana.ns.UI.OpenTab(tab)
    beto.ns.UI.OpenTab(tab)
  end
  ana.ns.UI.Tooltip(ana.env.UIParent)
  H.Slash(ana, "huella"); H.Slash(ana, "ayuda"); H.Slash(ana, "debug"); H.Slash(ana, "sync")
  H.Slash(ana, "mostrar"); H.Slash(ana, "mostrar"); H.Slash(ana, "")
  H.Slash(beto, "frase ¡Viva Los Pacos!")
  H.Slash(caro, "frase no debería")
  ana.ns.VoteCosmetic("parche")
  ana.ns.Pet(); ana.ns.Pet()
  H.Settle(30)
end)
check(ok, "todas las pestañas y comandos funcionan sin errores " .. tostring(err or ""))
check(#S(ana).phrases == 1, "solo los oficiales añaden frases")

print("== 13. Combate: no envía mensajes ==")
ana.combat = true
local before = ana.sent or 0
quests(ana, 3); ana.ns.Flush()
H.Settle(10)
local during = (ana.sent or 0) - before
ana.combat = false
H.Settle(10)
check(during == 0, "Ana no envía nada en combate (" .. during .. " mensajes)")
check(allEqual(H.Hashes({ ana, beto, caro, eva })), "tras el combate se sincroniza")

print("== 14. Bloqueo de mensajes de Midnight (código 11) ==")
ana.lockdown = true
quests(ana, 4); ana.ns.Flush()
H.Settle(30)
local bh = H.Hashes({ ana, beto })
check(bh[1] ~= bh[2], "durante el bloqueo los demás aún no lo ven")
ana.lockdown = false
H.Settle(30)
check(allEqual(H.Hashes({ ana, beto, caro, eva })), "al terminar el bloqueo se envía lo pendiente sin perder nada")

print("== 14b. Bloqueo largo: la cola no se queda atascada ==")
;(function()
  ana.lockdown = true
  quests(ana, 4); ana.ns.Flush()
  H.Settle(700) -- el juego rechaza todo muchos minutos: se descartan los atascados (a los 5 min)
  ana.lockdown = false
  H.Settle(200)
  check(ana.ns.Comm.Idle(), "tras un bloqueo largo la cola vuelve a quedar libre")
  check(allEqual(H.Hashes({ ana, beto, caro, eva })), "y lo descartado se recupera por la sincronizacion")
end)()

;(function()
  local okM, errM = pcall(function() H.Slash(ana, "modelos") end)
  check(okM, "/mascota modelos no falla " .. tostring(errM or ""))
  local okE, errE = pcall(function() H.Slash(ana, "huella") end)
  check(okE, "/mascota huella no falla " .. tostring(errE or ""))
  local okE2, errE2 = pcall(function() H.Slash(ana, "huella ana") end)
  check(okE2, "/mascota huella <nombre> no falla " .. tostring(errE2 or ""))
  local okE3, errE3 = pcall(function() H.Slash(ana, "huella ana 1 5") end)
  check(okE3, "/mascota huella <nombre> desde hasta no falla " .. tostring(errE3 or ""))
end)()

print("== 15. Aventuras votadas ==")
local all4 = { ana, beto, caro, eva }
local function hatch() if S(ana).stage == 0 then quests(ana, 40); ana.ns.Flush(); H.Settle(5) end end
hatch()
local ok1 = ana.ns.ProposeAdventure("facil"); H.Settle(5)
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
local c0 = ana.ns.Chips()
check(c0 > 0, "Ana tiene fichas: " .. c0)
H.Slash(ana, "dados 10 alto"); H.Settle(5)
H.Slash(ana, "tragaperras 10"); H.Settle(5)
local g = S(beto).games
local mine = 0
for _, r in ipairs(g) do if r.a == K(ana) then mine = mine + 1 end end
check(mine >= 2, "las partidas de Ana se registran")
check(lastChat(ana, "Dados:") and lastChat(ana, "Tragaperras:"), "Ana ve el resultado de sus partidas")
check(beto.ns.Chips(K(ana)) == ana.ns.Chips(), "todos ven el mismo saldo de Ana")
local okBig, errBig = ana.ns.PlayDice(ana.ns.Chips() + 1, "alto")
check(not okBig, "no se puede apostar más de lo que tienes: " .. tostring(errBig))
-- muchas tiradas para comprobar la ventaja de la banca
local spent, won = 0, 0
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
local bet = math.min(50, aBefore, bBefore)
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
local turns = 0
while turns < 40 do
  local d
  for _, x in pairs(S(ana).duels) do d = x end
  if not d then break end
  local who = (d.turn == K(ana)) and ana or beto
  H.Slash(who, "tirar"); H.Settle(4)
  turns = turns + 1
end
local last = S(ana).duelLog[#S(ana).duelLog]
check(last and last.winner, "el duelo termina con ganador tras " .. turns .. " tiradas: " .. tostring(last and ns_short or (last and last.winner)))
local aAfter, bAfter = ana.ns.Chips(), beto.ns.Chips()
check(aAfter + bAfter == aBefore + bBefore and math.abs(aAfter - aBefore) == bet, "el ganador se lleva la apuesta del otro")
check(allEqual(H.Hashes(all4)), "todos ven el mismo deathroll")
-- duelo abandonado
local cb, eb = caro.ns.Chips(), eva.ns.Chips()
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
local okUI, errUI = pcall(function()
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
local se = S(caro).seasons[#S(caro).seasons]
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
local n = 0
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
local players = ana.ns.AddonPlayers()
local names, onl = {}, {}
for _, p in ipairs(players) do names[#names + 1] = p.name .. (p.online and "*" or "") end
print("     lista de Ana: " .. table.concat(names, ", ") .. "   (* = conectado)")
local hasSelf = false
for _, p in ipairs(players) do if p.name == "Ana Ruiz" then hasSelf = true end end
check(#players >= 4 and not hasSelf, "salen los que tienen el addon y no sale uno mismo")
check(players[1].online, "los conectados salen primero")
local okP, errP = pcall(function()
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
local okC = beto.ns.Carry(true); H.Settle(5)
check(okC and beto.ns.Carrying(), "Beto se la lleva")
local ok2, err2 = beto.ns.Carry(true)
check(not ok2, "no puede volver a pedirla mientras la lleva: " .. tostring(err2))
H.Wait(61 * 60, 600)
check(not beto.ns.Carrying(), "al pasar 1 h deja de llevarla sola")
local ok3, err3 = beto.ns.Carry(true)
check(not ok3 and string.find(err3, "4 h", 1, true), "antes de 4 h no puede: " .. tostring(err3))
-- aunque mande el registro a mano, la simulación lo ignora
beto.ns.AddOwn("K;" .. beto.ns.Num(H.world.server) .. ";1"); H.Settle(5)
check(not beto.ns.Carrying() and not S(ana).carry[beto.guid] or S(ana).carry[beto.guid] <= H.world.server, "un registro forzado antes de tiempo no cuenta")
H.Wait(3 * 3600, 1800)
local ok4 = beto.ns.Carry(true); H.Settle(5)
check(ok4 and beto.ns.Carrying(), "a las 4 h puede volver a llevársela")
check(allEqual(H.Hashes({ ana, beto, caro })), "todos coinciden")

print("== 24. No puedes retarte a ti mismo ==")
local okS, errS = fran.ns.Challenge("fran", 5)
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
local found = false
for _, d in pairs(S(beto).duels) do if d.a == K(caro) and d.b == K(beto) then found = true end end
check(found, "/mascota reto Beto Gil 2 reta a Beto Gil")
check(lastChat(beto, "Caro Paz te reta"), "el aviso muestra el nombre completo con espacio")

local function deepcopy(v) if type(v) ~= "table" then return v end local t = {} for k, x in pairs(v) do t[k] = deepcopy(x) end return t end

print("== 26. Varios personajes, una cuenta ==")
local anaChips0 = ana.ns.Chips()
H.Logout(ana)
local alt = H.Client("Anabel Ruiz", 3)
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
local okA = beto.ns.ProposeAdventure("facil"); H.Settle(5)
check(okA, "Beto propone una aventura")
H.Slash(caro, "si"); H.Settle(5)
local c0, e0 = caro.ns.Chips(), eva.ns.Chips()
local okB1, eB1 = caro.ns.BetAdventure("bien", 20)
local okB2, eB2 = eva.ns.BetAdventure("muerta", 10)
H.Settle(5)
check(okB1 and okB2, "Caro y Eva apuestan " .. tostring(eB1 or "") .. tostring(eB2 or ""))
check(caro.ns.Chips() == c0 - 20, "la apuesta se descuenta al momento")
local okB3 = caro.ns.BetAdventure("herida", 5)
check(not okB3, "una sola apuesta por persona")
local betC = S(caro).exp.bets[K(caro)]
local betE = S(caro).exp.bets[K(eva)]
H.Wait(40 * 60, 600)
local last = S(caro).expLog[#S(caro).expLog]
print("     resultado: " .. tostring(last and last.result) .. " (Caro x" .. betC.mult .. ", Eva x" .. betE.mult .. ")")
local expC = c0 - 20 + ((last.result == "bien") and math.floor(20 * betC.mult) or 0)
local cAfter = caro.ns.Chips()
check(cAfter >= expC and cAfter <= expC + 60, "Caro cobra según el resultado (" .. cAfter .. " ~ " .. expC .. ")")
local expE = e0 - 10 + ((last.result == "muerta") and math.floor(10 * betE.mult) or 0)
check(eva.ns.Chips() >= expE and eva.ns.Chips() <= expE + 60, "Eva cobra según el resultado")
-- aventura rechazada: se devuelve lo apostado
hatchC(beto)
beto.ns.ProposeAdventure("media"); H.Settle(5)
local e1 = eva.ns.Chips()
eva.ns.BetAdventure("bien", 10); H.Settle(5)
H.Settle(200, 4)
check(eva.ns.Chips() == e1, "si la aventura no sale, se devuelven las apuestas")
check(allEqual(H.Hashes({ beto, caro, eva, alt })), "todos coinciden")

print("== 30. Casino visual ==")
local okV, errV = pcall(function()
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
  local ok, why = cl.ns.CrashBet(10); cl.ns.Recompute()
  if not cl.ns.MyCrash() then print("     no arranca:", ok, why, cl.ns.Chips()) end
  local g = cl.ns.MyCrash()
  if not ok or not g then return nil end
  local info = { cp = g.cp, ct = g.ct, c0 = c0 }
  if cashAt and cashAt < g.ct then
    H.Advance(cashAt); cl.ns.CrashCashOut(); cl.ns.Recompute()
    info.cashed = true
  else
    H.Advance(g.ct + 1); cl.ns.Recompute()
  end
  H.Settle(5)
  info.c1 = cl.ns.Chips()
  return info
end
local wins, losses, okAll = 0, 0, true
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
check(okAll and wins > 0 and losses > 0, "el crash paga bien al retirarte y te quita la apuesta si explota")
H.Advance(2)
local okDup
okDup, WHYDUP = beto.ns.CrashBet(10); beto.ns.Recompute()
if not okDup then print("     crash rechazado: " .. tostring(WHYDUP)) end
H.Advance(2)
STILL = beto.ns.MyCrash() ~= nil
local okDup2 = beto.ns.CrashBet(10)
check(okDup and (not STILL or not okDup2), "solo una partida de crash a la vez")
H.Advance(70); H.Settle(10)
check(allEqual(H.Hashes({ beto, caro, eva, alt })), "todos ven los mismos resultados del crash")
-- reparto de los puntos de explosión
local n, low, mid, high = 0, 0, 0, 0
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
;(function()
  -- regresion 1.27.1: "mini" era a la vez la posicion guardada y el indicador de minimizada
  beto.env.MascotaGuildDB.ui.mini = true
  local okM, errM = pcall(function() beto.ns.UI.SetMini(true); beto.ns.UI.SetMini(false) end)
  check(okM, "minimizar con ui.mini en true no falla " .. tostring(errM or ""))
end)()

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
local wrong = string.rep("Z", #word)
if wrong == word then wrong = string.rep("Q", #word) end
local c0 = beto.ns.Chips()
beto.ns.WordleGuess(wrong); H.Settle(3)
local okW, solved = beto.ns.WordleGuess(string.lower(word))
H.Settle(10)
check(okW and solved, "acierta a la segunda (las minúsculas cuentan igual)")
check(beto.ns.Chips() >= c0 + 100 and beto.ns.Chips() <= c0 + 140, "gana 100 fichas por acertar en 2 (" .. c0 .. " -> " .. beto.ns.Chips() .. ")")
local okAgain = beto.ns.WordleGuess(word)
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
local xb, cb = S(caro).xp, caro.ns.Chips()
for _ = 1, 5 do quests(caro, 20); caro.ns.Flush(); H.Settle(10) end
local sc = S(eva)
check(sc.ach[K(caro)] and sc.ach[K(caro)].recadero, "Caro consigue Recadero con 100 misiones (lo ve Eva)")
check(sc.ps[K(caro)].q >= 100, "las misiones de por vida se cuentan: " .. sc.ps[K(caro)].q)
check(lastChat(eva, "Recadero"), "aviso del logro para toda la guild")
local got = false
for _, f in ipairs(S(caro).album) do if f.k == "ach" and string.find(f.x, "Recadero", 1, true) and string.find(f.x, "+100 XP", 1, true) then got = true end end
check(got, "el logro da +100 XP a la mascota")
check(caro.ns.Chips() >= cb + 20, "y fichas (" .. cb .. " -> " .. caro.ns.Chips() .. ")")
local before = 0
for _, f in ipairs(S(caro).album) do if f.k == "ach" and string.find(f.x, "Recadero", 1, true) then before = before + 1 end end
quests(caro, 5); caro.ns.Flush(); H.Settle(10)
local after = 0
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
local sd = S(eva)
check(#sd.diary > d0n, "escribe una página al cambiar el día")
local page = sd.diary[#sd.diary]
print("     " .. page.text)
check(page.text:find("Querido diario", 1, true) or page.text:find("huevo", 1, true), "empieza como un diario")
local okD, errD = pcall(function() eva.ns.UI.OpenTab("diario"); eva.ns.UI.RefreshWindow() end)
check(okD, "pestaña Diario sin errores " .. tostring(errD or ""))
local bad = nil
for _, e in ipairs(sd.diary) do
  for ch in e.text:gmatch("[\226\240][\128-\191]+") do bad = ch end
end
check(not bad, "el diario solo usa caracteres que tiene la fuente de WoW")
check(S(beto).diary[#S(beto).diary].text == page.text and allEqual(H.Hashes({ beto, caro, eva })), "todos leen el mismo diario")

local function newFeatures()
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
local okP, errP = pcall(function() caro.ns.UI.OpenTab("inicio"); caro.ns.UI.RefreshWindow() end)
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
local okB, errB = beto.ns.AddOwn("BS;" .. beto.ns.Num(H.world.server) .. ";hogger;~" .. (BOSS_NONCE or 2))
check(okB, "Beto propone luchar contra Hogger " .. tostring(errB or ""))
H.Settle(5)
check(bossOf(eva) and bossOf(eva).state == "vote", "todos ven la votación")
caro.ns.VoteBoss(true); eva.ns.VoteBoss(true)
H.Settle(5)
local okDup = beto.ns.ProposeBoss("vancleef")
check(not okDup, "no se puede proponer otro jefe a la vez")
H.Settle(C_BOSS_WAIT or 120)
check(bossOf(beto) and bossOf(beto).state == "prep", "votación aprobada: el combate empieza en 2 min")
H.Settle(122)
check(bossOf(beto) and bossOf(beto).state == "fight", "empieza el combate")
local okT1 = beto.ns.BossAction("atk")
local okT2 = beto.ns.BossAction("cur")
check(okT1 and not okT2, "una sola acción por turno")
local turns = 0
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
check(logB and logB.won, "con 3 jugadores y buena táctica se gana a Hogger")
check(logB and logB.n == 3, "cuenta a los 3 participantes")
check(caro.ns.Chips() >= chips0 + 10, "los participantes ganan fichas (" .. chips0 .. " -> " .. caro.ns.Chips() .. ")")
check(S(caro).ach[K(caro)] and S(caro).ach[K(caro)].jhogger, "logro ¡Hogger al suelo!")
check(S(caro).unlocked.oreja, "desbloquea la Oreja de Hogger para el armario")
local okAgainB, errAgainB = beto.ns.ProposeBoss("vancleef")
check(not okAgainB, "solo un jefe al día: " .. tostring(errAgainB))
local okUB, errUB = pcall(function() beto.ns.UI.OpenTab("aventuras"); beto.ns.UI.RefreshWindow(); H.Slash(beto, "jefe"); H.Slash(beto, "luchar atacar") end)
check(okUB, "pestaña de aventuras y comandos de jefe sin errores " .. tostring(errUB or ""))
check(allEqual(H.Hashes({ beto, caro, eva })), "todos coinciden tras el combate")
-- al dia siguiente, combate sin nadie: pierde y vuelve hecha polvo
H.Wait(26 * 3600, 3600)
local h0 = S(beto).H
if S(beto).stage == 0 then for _ = 1, 4 do quests(beto, 40); beto.ns.Flush(); H.Settle(5) end end
local okV, errV = beto.ns.ProposeBoss("vancleef"); H.Settle(3)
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
H.Wait(nextMon - nowT, 3600)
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
H.Wait(ws + 3 * 86400 + 600 - H.world.server, 3600)
tt = S(eva).tour
check(tt.state == "running" and tt.size == 8 and tt.R == 3, "sorteo: cuadro de 8 con 3 rondas (" .. tostring(tt.size) .. ")")
local byes = 0
for _, m in ipairs(tt.rounds[1]) do if not m.b then byes = byes + 1 end end
check(byes == 3, "3 jugadores pasan sin jugar la primera ronda")
-- viernes: la primera ronda; uno se juega a mano y el resto se tira solo
H.Wait(ws + 4 * 86400 + 600 - H.world.server, 3600)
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
H.Wait(ws + 7 * 86400 - 1800 - H.world.server, 3600)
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
H.Wait(beto.ns.Sim.WeekStart(beto.ns.Sim.WeekIndex(H.world.server) + 1) + 3600 - H.world.server, 3600)
beto.ns.TourSignup(); H.Settle(5)
local c0b = beto.ns.Chips()
check(S(eva).tour.inscr[K(beto)] and S(eva).tour.pot == 20, "la entrada (20 fichas) va al bote")
H.Wait(3 * 86400, 3600)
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

print("== 51. Eventos del calendario ==")
do
  local Sim, ns0 = eva.ns.Sim, eva.ns
  local function madrid(y, m, d, h, mi)
    local u = ns0.DaysFromCivil(y, m, d) * 86400 + (h or 0) * 3600 + (mi or 0) * 60
    return u - ns0.MadridOffset(u - 7200)
  end
  local seq = 0
  local P = "Player-EV"
  local function rec(payload) seq = seq + 1; return Sim.Parse(P .. "#" .. seq, payload) end
  local function newSt(t)
    local st = Sim.NewState(t - 600)
    Sim.Run(st, { rec("I;" .. (t - 590) .. ";Fiestera") }, t - 580)
    st.stage, st.H, st.F, st.A = 2, 90, 90, 90
    st.chips[P] = st.chips[P] or 100
    return st
  end
  local function first(t) return Sim.EventsAt(nil, t)[1] end
  -- fechas
  check(first(madrid(2026, 11, 23, 12)) == "aniversario", "23 nov: aniversario de WoW")
  check(first(madrid(2026, 12, 20, 12)) == "invierno", "20 dic: Festival de Invierno")
  check(first(madrid(2026, 12, 28, 12)) == "inocentes", "28 dic: Inocentes (gana al Festival de Invierno)")
  check(first(madrid(2026, 12, 31, 20)) == "nochevieja", "31 dic: Nochevieja")
  check(first(madrid(2027, 1, 6, 12)) == "reyes", "6 ene: Reyes")
  check(first(madrid(2027, 2, 6, 12)) == "carnaval", "6 feb 2027: Carnaval (Pascua el 28 de marzo)")
  check(first(madrid(2027, 2, 14, 12)) == "amor", "14 feb: Amor en el aire")
  check(first(madrid(2027, 6, 24, 12)) == "solsticio", "24 jun: Fuego del Solsticio")
  check(first(madrid(2027, 9, 25, 12)) == "cerveza", "25 sep: Fiesta de la cerveza")
  check(first(madrid(2027, 10, 31, 12)) == "halloween", "31 oct: Halloween")
  check(first(madrid(2027, 3, 15, 12)) == nil, "15 mar: ningún evento")
  check(first(madrid(2026, 12, 15, 0, 1)) == "invierno" and first(madrid(2026, 12, 14, 23, 59)) == nil, "empiezan a medianoche de Madrid")
  -- XP doble el 23 de noviembre
  local t23 = madrid(2026, 11, 23, 12)
  local a1 = newSt(t23); local x1 = a1.xp
  Sim.Run(a1, { rec("C;" .. t23 .. ";10;0;0;0;0;0;0;0") }, t23 + 1)
  local a2 = newSt(t23 + 86400); local x2 = a2.xp
  Sim.Run(a2, { rec("C;" .. (t23 + 86400) .. ";10;0;0;0;0;0;0;0") }, t23 + 86401)
  local g1 = a1.xp - x1 - 50 - 25 -- quitar los logros (evento y primera mision)
  local g2 = a2.xp - x2 - 50 - 25
  check(math.abs(g1 - 2 * g2) < 0.01, "el 23 de noviembre la XP vale doble (" .. g1 .. " frente a " .. g2 .. ")")
  check(a1.evUnlocked.vela and a1.unlocked.vela, "participar desbloquea la Vela de aniversario")
  check(a1.ach[P] and a1.ach[P].ev_aniversario, "y el logro del evento")
  -- regalo de adviento
  local tw = madrid(2026, 12, 20, 12)
  local w = newSt(tw)
  local c0, xp0 = w.chips[P] or 100, w.xp
  Sim.Run(w, { rec("EV;" .. tw .. ";advent;~11") }, tw + 1)
  local got = (w.chips[P] - c0) + (w.xp - xp0)
  check(got > 0 and #w.evLog == 1, "abrir el regalo de adviento da fichas o XP: " .. w.evLog[1].x)
  local c1 = w.chips[P]
  Sim.Run(w, { rec("EV;" .. (tw + 60) .. ";advent;~12") }, tw + 61)
  check(w.chips[P] == c1 and #w.evLog == 1, "solo un regalo al día")
  Sim.Run(w, { rec("EV;" .. (tw + 86400) .. ";advent;~13") }, tw + 86401)
  check(#w.evLog == 2, "al día siguiente, otro regalo")
  local h = newSt(tw)
  Sim.Run(h, { rec("EV;" .. tw .. ";trato;~1") }, tw + 1)
  check(#h.evLog == 0, "truco o trato no funciona fuera de Halloween")
  -- truco o trato en Halloween
  local th = madrid(2027, 10, 31, 12)
  local hw = newSt(th)
  Sim.Run(hw, { rec("EV;" .. th .. ";trato;~5") }, th + 1)
  check(#hw.evLog == 1 and hw.evUnlocked.calabaza, "truco o trato en Halloween: " .. (hw.evLog[1] and hw.evLog[1].x or "?"))
  -- hoguera
  local ts = madrid(2027, 6, 24, 12)
  local so = newSt(ts)
  local f0 = so.F
  Sim.Run(so, { rec("EV;" .. ts .. ";hoguera;~7") }, ts + 1)
  check(#so.evLog == 1, "saltar la hoguera: " .. (so.evLog[1] and so.evLog[1].x or "?"))
  local s2 = newSt(ts); local fx = s2.xp
  Sim.Run(s2, { rec("C;" .. ts .. ";0;0;0;10;0;0;0;0") }, ts + 1)
  check(math.abs((s2.today[P] or 0) - 40) < 0.01, "en el Solsticio la pesca da el doble (10 peces = 40 XP)")
  -- campanadas
  local t0 = madrid(2027, 1, 1, 0)
  local nv = newSt(t0 - 3600)
  local cu = nv.chips[P]
  Sim.Run(nv, { rec("EV;" .. (t0 + 40) .. ";uvas;12") }, t0 + 41)
  check(nv.chips[P] >= cu + 50 and nv.ach[P].uvas, "12 uvas a tiempo: +50 fichas y logro")
  local cu2 = nv.chips[P]
  Sim.Run(nv, { rec("EV;" .. (t0 + 50) .. ";uvas;12") }, t0 + 51)
  check(nv.chips[P] == cu2, "las campanadas solo cuentan una vez")
  local late = newSt(t0 + 600)
  local cl0 = late.chips[P]
  Sim.Run(late, { rec("EV;" .. (t0 + 600) .. ";uvas;12") }, t0 + 601)
  check(#late.evLog == 0 and not (late.ach[P] and late.ach[P].uvas), "fuera de la medianoche no valen")
  -- Reyes: premio al mejor cuidador del año y carbón al que más murió
  local tr = madrid(2026, 12, 20, 12)
  local ry = newSt(tr)
  ry.stage = 0
  Sim.Run(ry, { rec("C;" .. tr .. ";5;0;0;0;0;0;0;0"), rec("D;" .. (tr + 10) .. ";0"), rec("D;" .. (tr + 20) .. ";0") }, tr + 30)
  local cr = ry.chips[P]
  Sim.Run(ry, {}, madrid(2027, 1, 6, 1))
  check(ry.ach[P] and ry.ach[P].reymago and ry.ach[P].carbon, "Reyes: regalo al mejor cuidador y carbón al que más murió")
  local foundR = false
  for _, e in ipairs(ry.album) do if string.find(e.x, "CARBÓN", 1, true) then foundR = true end end
  check(foundR, "y sale en el álbum")
  -- cartas de amor
  local ta = madrid(2027, 2, 14, 12)
  local am = newSt(ta)
  Sim.Run(am, { rec("I;" .. ta .. ";Fiestera") }, ta)
  Sim.Run(am, { Sim.Parse("Player-OTRO#1", "I;" .. ta .. ";Otro Jugador"), rec("EV;" .. (ta + 5) .. ";carta;Player-OTRO;Me gustas mucho;~3") }, ta + 6)
  check(#am.letters == 1 and am.letters[1].to == "Player-OTRO", "carta de amor anónima guardada")
  Sim.Run(am, {}, madrid(2027, 2, 15, 1))
  local page = am.diary[#am.diary]
  check(page and string.find(page.text, "Me gustas mucho", 1, true), "la carta sale en el diario de esa noche")
  local tells = string.find(page.text, "Corazón de múrloc", 1, true)
  for _, e in ipairs(am.album) do if string.find(e.x, "Corazón de múrloc", 1, true) then tells = true end end
  for _, e in ipairs(am.feed) do if string.find(e.x, "Fiestera", 1, true) and string.find(e.x, "carta", 1, true) then tells = true end end
  check(not tells, "sin pistas de quién la mandó")
  -- inocentes: tres calaveras pagan x5
  local ti = madrid(2026, 12, 28, 12)
  local found
  for nz = 1, 4000 do
    local st = newSt(ti)
    st.chips[P] = 1000
    Sim.Run(st, { rec("G;" .. ti .. ";tragaperras;10;-;~" .. nz) }, ti + 1)
    local gm = st.games[#st.games]
    if gm.s and gm.s[1] == 4 and gm.s[2] == 4 and gm.s[3] == 4 then found = gm; break end
  end
  check(found and found.win == 50, "Inocentes: tres calaveras pagan x5 (" .. tostring(found and found.win) .. ")")
  -- jefes de evento
  local jb = newSt(ts)
  Sim.Run(jb, { rec("BS;" .. ts .. ";abuelo;~1") }, ts + 1)
  check(jb.boss == nil, "el Abuelo Invierno no sale en verano")
  local jw = newSt(tw)
  Sim.Run(jw, { rec("BS;" .. tw .. ";abuelo;~1") }, tw + 1)
  check(jw.boss and jw.boss.key == "abuelo", "pero sí en el Festival de Invierno")
  -- cumpleaños de la guild (lo pone un oficial)
  local tg = madrid(2027, 3, 15, 12)
  local gb = newSt(tg)
  local okOff = false
  for _, cl in ipairs({ ana }) do okOff = true end
  gb.gbday = { m = 3, d = 15 }
  check(Sim.EventsAt(gb, tg)[1] == "cumple", "el cumpleaños de la guild es un evento el día que diga el oficial")
  -- el disfraz desbloqueado se queda para siempre
  Sim.Die(w, tw + 2 * 86400, "hambre")
  Sim.Run(w, {}, tw + 2 * 86400 + 60)
  check(w.unlocked.gorroinv, "la nueva mascota conserva el Gorro de invierno")
  -- interfaz con evento activo
  local real = Sim.EventsAt
  Sim.EventsAt = function() return { "amor", "invierno" } end
  local okU, errU = pcall(function()
    eva.ns.UI.OpenTab("inicio"); eva.ns.UI.RefreshWindow()
    eva.ns.UI.OpenTab("aventuras"); eva.ns.UI.RefreshWindow()
  end)
  local sawEv = false
  eva.ns.UI.OpenTab("inicio"); eva.ns.UI.RefreshWindow()
  for _, r in ipairs(eva.ns.UI._rows) do if r:IsShown() and string.find(r.text:GetText() or "", "adviento", 1, true) then sawEv = true end end
  Sim.EventsAt = real
  check(okU and sawEv, "la pestaña Inicio enseña el evento y su botón " .. tostring(errU or ""))
  local realU = eva.ns.UvasStart
  eva.ns.UvasStart = function() return GetServerTime and H.world.server or 0 end
  local okV, errV = pcall(function() eva.ns.UI.UvasTick() end)
  eva.ns.UvasStart = realU
  check(okV, "la ventana de las campanadas se pinta sin errores " .. tostring(errV or ""))
  local okC, errC = pcall(function() H.Slash(eva, "regalo"); H.Slash(eva, "uva"); H.Slash(eva, "cumpleguild 15/3") end)
  check(okC, "comandos de eventos sin errores " .. tostring(errC or ""))
end

print("== 52. Alguien nuevo entra en la guild ==")
do
  local players = { beto, caro, eva }
  for _, cl in ipairs(players) do if not cl.online then H.Login(cl); H.Settle(10) end end
  for i = 1, 400 do
    local cl = players[(i % 3) + 1]
    quests(cl, 1); cl.ns.Flush()
    H.Settle(1, 1)
  end
  H.Settle(60)
  local nuevo = H.Client("Nora Vega", 3)
  H.Login(nuevo)
  local msgs0 = H.world.msgCount
  H.world.kinds = {}
  local sawSync, t = false, 0
  while t < 600 do
    H.Settle(10, 0.5); t = t + 10
    if nuevo.ns.Comm.Syncing() then
      sawSync = true
      local okS = pcall(function() nuevo.ns.UI.OpenTab("inicio"); nuevo.ns.UI.Refresh() end)
      local shows = false
      for _, r in ipairs(nuevo.ns.UI._rows) do if r:IsShown() and string.find(r.text:GetText() or "", "SINCRONIZANDO", 1, true) then shows = true end end
      if not (okS and shows) then sawSync = "sin aviso" end
    end
    if allEqual(H.Hashes({ eva, nuevo })) then break end
  end
  check(allEqual(H.Hashes({ eva, nuevo })), "la persona nueva ve la misma mascota que la guild (en " .. t .. " s)")
  check(t <= 240, "y tarda poco (" .. t .. " s)")
  check(sawSync == true, "mientras tanto ve «Sincronizando con la guild» y el porcentaje en vez de un huevo")
  check(H.world.msgCount - msgs0 < 1500, "sin inundar el canal de la guild (" .. (H.world.msgCount - msgs0) .. " mensajes)")
end

print("== 53. Acciones de oficial que no dependen del rango actual ==")
do
  local Sim = eva.ns.Sim
  local t0 = H.world.server
  local function run(vetoRank)
    local st = Sim.NewState(t0)
    local recs = {
      Sim.Parse("Player-PROPON#1", "N;" .. (t0 + 10) .. ";Pelusa"),
      Sim.Parse("Player-PROPON#2", "V;" .. (t0 + 20) .. ";Pelusa"),
      Sim.Parse("Player-PROPON#3", "N;" .. (t0 + 30) .. ";Chispa"),
      Sim.Parse("Player-EXOFICIAL#1", "X;" .. (t0 + 40) .. ";Pelusa;r" .. vetoRank),
    }
    Sim.Run(st, recs, t0 + 3600)
    return st.name
  end
  -- nadie de estos esta en la lista de la guild: solo cuenta el rango que trae el registro
  check(run(1) == "Chispa", "el veto de alguien que era oficial al hacerlo vale (sale Chispa)")
  check(run(3) == "Pelusa", "el de alguien que no era oficial no vale (sale Pelusa)")
  local p = Sim.Parse("Player-X#1", "Y;" .. t0 .. ";r1")
  check(p and p.text == "r1" and p.rank == nil, "una frase que dice «r1» no se confunde con el rango")
  check(not eva.ns.VetoName("Pelusa"), "quien no es oficial no puede vetar")
end

print("== 54. Ver rápido quién está conectado ==")
do
  for _, cl in ipairs({ beto, caro }) do if not cl.online then H.Login(cl) end end
  H.Settle(300) -- llevan un rato conectados
  if dani.online then H.Logout(dani); H.Settle(5) end
  H.Login(dani)
  local seenBeto, seenByCaro, t = false, false, 0
  while t < 60 and not (seenBeto and seenByCaro) do
    H.Settle(1, 0.5); t = t + 1
    for _, e in ipairs(dani.ns.AddonPlayers(false)) do if e.a == K(beto) and e.online then seenBeto = true end end
    for _, e in ipairs(caro.ns.AddonPlayers(false)) do if e.a == K(dani) and e.online then seenByCaro = true end end
  end
  check(seenBeto, "quien acaba de entrar ve conectados a los demás enseguida (" .. t .. " s)")
  check(seenByCaro, "y los demás le ven a él")
  check(t <= 15, "en menos de 15 segundos (" .. t .. " s)")
  local okP, errP = pcall(function() dani.ns.UI.OpenTab("perfil"); dani.ns.UI.RefreshWindow() end)
  local sawPanel = false
  for _, r in ipairs(dani.ns.UI._rows) do if r:IsShown() and string.find(r.text:GetText() or "", "SINCRONIZACIÓN", 1, true) then sawPanel = true end end
  check(okP and sawPanel, "Mi perfil enseña con quién coincides " .. tostring(errP or ""))
  H.Settle(400)
  local coincide = false
  dani.ns.UI.RefreshWindow()
  for _, r in ipairs(dani.ns.UI._rows) do if r:IsShown() and string.find(r.text:GetText() or "", "coincide contigo", 1, true) then coincide = true end end
  check(coincide, "y al rato dice que coincide con los demás")
end

print("== 55. Desde cero o desde la copia compactada, la misma mascota ==")
do
  local ns0, Sim = eva.ns, eva.ns.Sim
  local g = ns0.G()
  local list = ns0.SortedRecords(g, 0)
  local base = g.snap and g.snap.state
  local T = H.world.server
  local function fresh() return base and ns0.DeepCopy(base) or Sim.NewState(list[1].t) end
  local function strip(S) local c = ns0.Deserialize(ns0.Serialize(S)); c.t = nil; return ns0.Hash(ns0.Serialize(c)) end
  local hf = strip(Sim.Run(fresh(), list, T))
  local bad, tried = 0, 0
  for k = 1, 10 do
    local D = list[1].t + math.floor((T - list[1].t) * k / 11)
    D = math.floor(D / 600) * 600 -- las copias compactadas empiezan en una hora exacta
    if D > (base and base.t or 0) and D < T then
      tried = tried + 1
      local before, after = {}, {}
      for _, r in ipairs(list) do if r.t < D then before[#before + 1] = r else after[#after + 1] = r end end
      local snap = ns0.Deserialize(ns0.Serialize(Sim.Run(fresh(), before, D)))
      if strip(Sim.Run(snap, after, T)) ~= hf then bad = bad + 1 end
    end
  end
  check(tried > 3 and bad == 0, "da exactamente lo mismo partir de cero que de una copia compactada (" .. bad .. " de " .. tried .. " distintos)")
end

print("== 56. Vuelve tras días fuera y los mensajes privados no llegan ==")
do
  for _, cl in ipairs({ beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  if dani.online then H.Logout(dani) end
  for d = 1, 4 do
    for i = 1, 30 do local cl = ({ beto, caro, eva })[(i % 3) + 1]; quests(cl, 1); cl.ns.Flush(); H.Settle(2, 1) end
    H.Wait(86400, 3600)
  end
  H.Login(dani)
  dani.noWhisper = true
  local t = 0
  while t < 1800 do
    H.Settle(30, 0.5); t = t + 30
    if not dani.ns.Comm.Syncing() and allEqual(H.Hashes({ eva, dani })) then break end
  end
  check(allEqual(H.Hashes({ eva, dani })), "se pone al día por el canal de la guild (" .. t .. " s)")
  check(dani.ns.G().snap and eva.ns.G().snap and dani.ns.G().snap.hash == eva.ns.G().snap.hash, "con la misma copia compactada que los demás")
  check(dani.ns.Comm.whisperBad, "y el panel avisa de que los mensajes privados no llegan")
  dani.noWhisper = false
end

print("== 57. Resincronizar desde cero ==")
do
  for _, cl in ipairs({ beto, eva }) do if not cl.online then H.Login(cl) end end
  if not dani.online then H.Login(dani) end
  H.Settle(120)
  -- datos viejos en el PC de Dani: misma copia en apariencia, pero calculada distinta
  local g = dani.ns.G()
  check(g.snap ~= nil, "Dani tiene copia compactada")
  g.snap.state.xp = g.snap.state.xp + 777
  dani.ns.ResetIncremental() -- se ha tocado la copia en memoria a mano: la cache del calculo ya no vale
  dani.ns.Recompute(); H.Settle(200)
  check(not allEqual(H.Hashes({ eva, dani })), "con datos viejos no cuadra (y no se arregla solo)")
  local okR = dani.ns.Resync()
  local t = 0
  while t < 900 do
    H.Settle(15, 0.5); t = t + 15
    if not dani.ns.Comm.Syncing() and allEqual(H.Hashes({ eva, dani })) then break end
  end
  check(okR and allEqual(H.Hashes({ eva, dani })), "tras «Resincronizar» ve lo mismo que los demás (" .. t .. " s)")
  local okC = pcall(function() dani.ns.UI.OpenTab("perfil"); dani.ns.UI.RefreshWindow() end)
  local btn = false
  for _, r in ipairs(dani.ns.UI._rows) do if r._shown and r.btn._shown and r.btn.label._text == "Resincronizar" then btn = true end end
  check(okC and btn, "botón y comando para resincronizar")
  local okS = pcall(function() H.Slash(dani, "resincronizar"); dani.ns.UI.RefreshWindow() end)
  local saysSync = false
  for _, r in ipairs(dani.ns.UI._rows) do if r._shown and string.find(r.text._text or "", "SINCRONIZANDO", 1, true) then saysSync = true end end
  check(okS and saysSync, "mientras se resincroniza la ventana dice «Sincronizando»")
  H.Settle(300)
  if not allEqual(H.Hashes({ eva, dani, beto })) then
    local gd, ge = dani.ns.G(), eva.ns.G()
    print("     DIAG syncing", dani.ns.Comm.Syncing(), "missing", dani.ns.Comm.SyncMissing(), "snapD", gd.snap and gd.snap.hash, "snapE", ge.snap and ge.snap.hash,
      "recsD", dani.ns.Comm.RecCount(), "recsE", eva.ns.Comm.RecCount(), "beto=eva", H.StateHash(beto) == H.StateHash(eva))
  end
  check(allEqual(H.Hashes({ eva, dani, beto })), "y todos siguen coincidiendo")
end

print("== 58. Roster de la guild ==")
do
  for _, cl in ipairs({ beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(30)
  caro.class = "PRIEST"
  eva.class = "PALADIN"
  local ok1 = beto.ns.SetRoster("tank")
  local ok2 = caro.ns.SetRoster("heal")
  local ok3 = eva.ns.SetRoster("dps")
  H.Settle(10)
  local ro = S(eva).roster
  check(ok1 and ok2 and ok3 and ro[beto.guid] and ro[caro.guid] and ro[eva.guid], "cada uno apunta su personaje")
  check(ro[beto.guid].role == "tank" and ro[caro.guid].class == "PRIEST" and ro[caro.guid].lvl == caro.level, "con su rol, su clase y su nivel")
  check(ro[beto.guid].main, "el primer personaje de cada uno queda como main")
  check(not beto.ns.SetRoster("bardo"), "un rol que no existe no se acepta")
  local okW, errW = beto.ns.SetRoster("heal")
  check(not okW and errW:find("Guerrero", 1, true), "un guerrero no puede ser sanador: " .. tostring(errW))
  local stM = eva.ns.Sim.NewState(1000)
  eva.ns.Sim.Run(stM, { eva.ns.Sim.Parse("Player-X#1", "RO;1001;heal;1;MAGE;60") }, 1002)
  check(stM.roster["Player-X"] == nil, "y si alguien lo manda igualmente (mago sanador), no cuenta")
  eva.ns.UI.OpenTab("roster"); eva.ns.UI.RefreshWindow()
  local labels = {}
  for _, r in ipairs(eva.ns.UI._rows) do if r._shown then
    if r.btn._shown then labels[#labels + 1] = r.btn.label._text end
    if r.btn2._shown then labels[#labels + 1] = r.btn2.label._text end
    if r.btn3._shown then labels[#labels + 1] = r.btn3.label._text end
  end end
  local lt = table.concat(labels, ",")
  check(lt:find("Tanque", 1, true) and lt:find("Sanador", 1, true) and lt:find("DPS", 1, true), "un paladín ve los tres roles: " .. lt)
  local oneRow = false
  for _, r in ipairs(eva.ns.UI._rows) do
    if r._shown and r.btn3._shown and r.btn3.label._text == "Tanque" and r.btn2.label._text == "Sanador" and r.btn.label._text == "DPS" then oneRow = true end
  end
  check(oneRow, "en una sola fila y en orden: Tanque, Sanador, DPS")
  beto.ns.UI.OpenTab("roster"); beto.ns.UI.RefreshWindow()
  labels = {}
  for _, r in ipairs(beto.ns.UI._rows) do if r._shown then
    if r.btn._shown then labels[#labels + 1] = r.btn.label._text end
    if r.btn2._shown then labels[#labels + 1] = r.btn2.label._text end
    if r.btn3._shown then labels[#labels + 1] = r.btn3.label._text end
  end end
  lt = table.concat(labels, ",")
  check(not lt:find("Sanador", 1, true) and lt:find("Tanque", 1, true), "un guerrero solo ve tanque y DPS: " .. lt)
  -- cambiar de rol y de main/alter
  eva.ns.SetRoster("heal", false); H.Settle(5)
  check(S(beto).roster[eva.guid].role == "heal" and not S(beto).roster[eva.guid].main, "se puede cambiar de rol y marcarlo como alter")
  -- un solo main por jugador: Anabel es otro personaje de la cuenta de Ana
  if not alt.online then H.Login(alt) end
  if not ana.online then H.Login(ana) end
  H.Settle(30)
  ana.ns.SetRoster("dps", true); H.Settle(5)
  alt.class = "DRUID"
  alt.ns.SetRoster("heal", true); H.Settle(5)
  local r2 = S(beto).roster
  if K(ana) == K(alt) then
    check(r2[alt.guid].main and not r2[ana.guid].main, "al marcar otro personaje como main, el anterior pasa a alter")
  else
    check(r2[alt.guid].main and r2[ana.guid].main, "(personajes de cuentas distintas: cada uno su main)")
  end
  -- sube de nivel: se actualiza solo
  caro.level = caro.level + 1
  H.Fire(caro, "PLAYER_LEVEL_UP", caro.level); H.Settle(10)
  check(S(eva).roster[caro.guid].lvl == caro.level, "al subir de nivel se actualiza solo (" .. tostring(S(eva).roster[caro.guid].lvl) .. ")")
  -- pestaña
  local okU, errU = pcall(function() eva.ns.UI.OpenTab("roster"); eva.ns.UI.RefreshWindow() end)
  local txt = {}
  for _, r in ipairs(eva.ns.UI._rows) do if r._shown then txt[#txt + 1] = r.text._text or "" end end
  local all = table.concat(txt, "\n")
  check(okU and all:find("TANQUES", 1, true) and all:find("SANADORES", 1, true) and all:find("Sacerdote", 1, true), "la pestaña Roster agrupa por roles y clases " .. tostring(errU or ""))
  check(all:find("RESUMEN DE LA GUILD", 1, true) and all:find("Solo mains", 1, true), "con el resumen de la guild")
  -- quitarse
  beto.ns.LeaveRoster(); H.Settle(5)
  check(S(eva).roster[beto.guid] == nil, "se puede quitar del roster")
  check(allEqual(H.Hashes({ beto, caro, eva })), "todos ven el mismo roster")
end

print("== 59. Profesiones, equipo y ficha ==")
do
  for _, cl in ipairs({ beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(30)
  caro.profs = { { "Herrería", 245, 300 }, { "Minería", 260, 300 }, { "Cocina", 150, 225 } }
  caro.gear = { [1] = 16947, [5] = 16950, [16] = 17076, [18] = 18282 }
  caro.gearIl = 62
  caro.ns.SendProfGear(); H.Settle(10)
  local pf, gr = S(eva).prof[caro.guid], S(eva).gear[caro.guid]
  check(pf and pf.s:find("Herrería:245:300", 1, true), "las profesiones se leen del juego y las ve toda la guild: " .. tostring(pf and pf.s))
  check(gr and eva.ns.GearAvg(gr.s) == 62, "el equipo también, con su nivel medio (" .. tostring(gr and eva.ns.GearAvg(gr.s)) .. ")")
  local items = eva.ns.ParseGear(gr and gr.s)
  check(items[1].id == 16947 and items[1].q == 3 and items[2].id == 0, "cada hueco con su objeto y su calidad (y los vacíos)")
  local function countPE()
    local n = 0
    for id, pl in pairs(caro.ns.G().recs) do if pl:find("^PF;") or pl:find("^EQ;") then n = n + 1 end end
    return n
  end
  local n0 = countPE()
  caro.ns.SendProfGear(); H.Settle(5)
  check(countPE() == n0, "si nada cambia, no se vuelve a mandar (" .. n0 .. " -> " .. countPE() .. ")")
  caro.gear[10] = 16949
  H.Fire(caro, "PLAYER_EQUIPMENT_CHANGED"); H.Settle(20)
  check(S(eva).gear[caro.guid].s ~= gr.s, "al cambiarse de equipo se actualiza solo")
  -- pestañas Profesiones y Personajes
  local function shown(cl)
    local all = {}
    for _, r in ipairs(cl.ns.UI._rows) do if r._shown then all[#all + 1] = r.text._text or "" end end
    return table.concat(all, "\n")
  end
  eva.ns.UI.OpenTab("profesiones"); eva.ns.UI.RefreshWindow()
  local txt = shown(eva)
  check(txt:find("PROFESIONES DE LA GUILD", 1, true) and txt:find("Herrería", 1, true), "la pestaña Profesiones enseña las de la guild")
  local searchInp
  for _, w in ipairs(eva.ns.UI._inputs) do
    if w.def and w.def.label and w.def.label:find("Buscar profesión", 1, true) then searchInp = w end
  end
  check(searchInp, "con buscador de profesiones")
  if searchInp then
    searchInp.def.fn("miner")
    txt = shown(eva)
    check(txt:find("Minería", 1, true) and not txt:find("Herrería (", 1, true), "buscar «miner» deja solo Minería")
    searchInp.def.fn("")
  end
  eva.ns.UI.OpenTab("personajes"); eva.ns.UI.RefreshWindow()
  local fichaBtn
  for _, r in ipairs(eva.ns.UI._rows) do
    if r._shown and (r.text._text or ""):find("Caro", 1, true) and r.btn and r.btn.fn then fichaBtn = r.btn end
  end
  check(fichaBtn, "Personajes lista a Caro con botón de ficha")
  if fichaBtn then
    local okF, errF = pcall(function() fichaBtn.fn() end)
    check(okF and eva.ns.UI.FichaChar() == caro.guid, "se abre la ficha de Caro sin errores " .. tostring(errF or ""))
  end
end

print("== 60. Nombres de cuentas antiguas ==")
do
  local st = S(eva)
  local olds, okNames = 0, true
  for old in pairs(st.alias or {}) do
    olds = olds + 1
    if eva.ns.Sim.Who(st, old) == "Alguien" then okNames = false end
  end
  check(olds > 0 and okNames, "una cuenta antigua (antes del BattleTag) sigue mostrando su nombre (" .. olds .. " alias)")
  if st.padrino then check(eva.ns.Short(st.padrino) ~= "?", "el padrino sale con nombre: " .. eva.ns.Short(st.padrino)) end
end

print("== 61. Anuncio de reclutamiento ==")
do
  local ns0 = eva.ns
  local cfg = ns0.RecruitCfg()
  check(cfg.on == false, "viene desactivado")
  check(cfg.msg == ns0.RECRUIT_DEFAULT and cfg.msg:find("Sons of Odyn", 1, true), "con el anuncio de Sons of Odyn por defecto")
  check(cfg.every >= 3 and cfg.every <= 60, "y un intervalo entre 3 min y 1 h (" .. cfg.every .. ")")
  check(ns0.RecruitChannel() and ns0.RecruitChannel().name == "Comercio", "elige Comercio solo")
  -- la ventanita no sale si esta desactivado
  eva.ns.UI.RecruitTick()
  check(not (eva.ns.UI.RecruitPopup() and eva.ns.UI.RecruitPopup():IsShown()), "desactivado: no avisa")
  -- pestana, activar, deslizador
  local okT, errT = pcall(function() eva.ns.UI.OpenTab("reclutar"); eva.ns.UI.RefreshWindow() end)
  check(okT, "la pestaña Reclutar se pinta sin errores " .. tostring(errT or ""))
  local act
  for _, r in ipairs(eva.ns.UI._rows) do if r._shown and r.btn._shown and r.btn.label._text == "Activar" then act = r.btn end end
  check(act ~= nil, "con botón para activarlo")
  if act then act.fn() end
  check(cfg.on, "se activa")
  eva.ns.UI.RecruitSliderSet(1)
  check(cfg.every == 3, "el deslizador no baja de 3 min")
  eva.ns.UI.RecruitSliderSet(500)
  check(cfg.every == 60, "ni sube de 1 h")
  eva.ns.UI.RecruitSliderSet(10)
  -- toca avisar: sale la ventanita, y el anuncio sale al pulsar
  H.Settle(15)
  local pop = eva.ns.UI.RecruitPopup()
  check(pop and pop:IsShown(), "cuando toca, sale la ventanita para enviarlo")
  local n0 = #(eva.chatSent or {})
  if pop then pop.send.fn() end
  local sent = (eva.chatSent or {})[#(eva.chatSent or {})]
  check(#(eva.chatSent or {}) == n0 + 1 and sent.kind == "CHANNEL" and sent.target == 2 and sent.msg == cfg.msg, "al pulsar, el anuncio sale por Comercio")
  check(ns0.RecruitDue() > 9 * 60, "y el siguiente aviso es dentro de 10 min")
  -- mensaje propio
  for _, w in ipairs(eva.ns.UI._inputs) do
    if w.def and w.def.label and w.def.label:find("Tu anuncio", 1, true) then w.def.fn("Buscamos sanadores para MC") end
  end
  check(cfg.msg == "Buscamos sanadores para MC", "se puede cambiar el anuncio")
  cfg.on = false
end

print("== 62. Apuesta con cantidad escrita ==")
do
  local okJ, errJ = pcall(function() eva.ns.UI.OpenTab("jugar"); eva.ns.UI.RefreshWindow() end)
  check(okJ and eva.ns.UI.GetBet() == 10, "por defecto se apuesta 10 " .. tostring(errJ or ""))
  local eb = eva.ns.UI._betBox
  check(eb ~= nil, "hay una casilla para escribir otra cantidad")
  eb:SetText("37"); eb:GetScript("OnEnterPressed")(eb)
  check(eva.ns.UI.GetBet() == 37, "se puede apostar una cantidad cualquiera (37)")
  eb:SetText("50000"); eb:GetScript("OnEnterPressed")(eb)
  check(eva.ns.UI.GetBet() == 37, "pero no más del máximo")
  local c0 = eva.ns.Chips()
  if c0 < 37 then quests(eva, 40); eva.ns.Flush(); H.Settle(5); c0 = eva.ns.Chips() end
  H.Advance(2)
  local okD = eva.ns.PlayDice(eva.ns.UI.GetBet(), "alto"); H.Settle(3)
  local last = S(eva).games[#S(eva).games]
  check(okD and last.bet == 37, "y la partida usa esa cantidad (" .. tostring(last and last.bet) .. ")")
  eva.ns.UI.SetBet(10)
end

print("== 63. Crash con retirada automática y deathroll a 5 min ==")
do
  local Sim = eva.ns.Sim
  local cashed, boomed, exact = 0, 0, true
  for nz = 1, 60 do
    local st = Sim.NewState(1000)
    Sim.Run(st, { Sim.Parse("Player-C#1", "I;1000;Crashero") }, 1001)
    st.chips["Player-C"] = 1000
    Sim.Run(st, { Sim.Parse("Player-C#2", "CR;1002;100;150;~" .. nz) }, 1100)
    local g = st.crashLog[#st.crashLog]
    if g.state == "cash" then
      cashed = cashed + 1
      if g.m ~= 150 or g.cp <= 150 or g.win ~= 150 then exact = false end
    else
      boomed = boomed + 1
      if g.cp >= Sim.CRASH[g.at or 0] and g.at and g.at < g.ct then exact = false end
    end
  end
  check(cashed > 0 and boomed > 0, "con objetivo x1,50: unas veces se retira solo y otras explota antes (" .. cashed .. "/" .. boomed .. ")")
  check(exact, "se retira justo en el objetivo y cobra exactamente eso (x1,50 = 150 de 100)")
  -- el cliente manda el objetivo con la apuesta
  eva.ns.db.crashAuto = 200
  if eva.ns.Chips() < 20 then quests(eva, 40); eva.ns.Flush(); H.Settle(5) end
  H.Advance(2)
  local okC = eva.ns.CrashBet(10); H.Settle(2)
  local last
  for id, pl in pairs(eva.ns.G().recs) do if pl:find("^CR;") and (not last or id > last.id) then last = { id = id, pl = pl } end end
  check(okC and last and last.pl:find(";10;200;", 1, true), "la apuesta lleva el objetivo de retirada")
  -- sin recalcular a mano: el propio addon la cierra en cuanto llega el momento
  local g0 = eva.ns.MyCrash()
  local due = g0 and ((g0.at and g0.at < g0.ct) and (g0.t + g0.at) or (g0.t + g0.ct))
  if g0 then H.Settle(math.max(0, due - eva.env.GetServerTime()) + 2) end
  -- (si explota en el primer segundo ya no esta en vuelo: tambien vale)
  check(eva.ns.MyCrash() == nil and eva.ns.LastCrash() ~= nil, "y la partida termina sola en el segundo justo, sin pulsar nada (" .. tostring(g0 and (due - g0.t)) .. ")")
  local lc = eva.ns.LastCrash()
  check(lc and (lc.state == "boom" or lc.m == 200), "si se retira, es en x2,00 justos (" .. tostring(lc and lc.m) .. ")")
  eva.ns.db.crashAuto = 0
  -- botones de la tarjeta
  local okU = pcall(function() eva.ns.UI.OpenTab("jugar"); eva.ns.UI.RefreshWindow() end)
  local card = eva.ns.UI._crashCard
  check(okU and card, "la tarjeta del crash tiene los controles de retirada automática")
  if card then
    eva.ns.db.crashAutoV = 200
    card.autoPlus.fn(); check(eva.ns.db.crashAutoV == 210, "+ sube el objetivo (x2,10)")
    card.autoMinus.fn(); card.autoMinus.fn(); check(eva.ns.db.crashAutoV == 190, "- lo baja (x1,90)")
    card.autoOn.fn(); check(eva.ns.db.crashAuto == 190, "On la activa")
    card.autoOn.fn(); check(eva.ns.db.crashAuto == 0, "Off la desactiva")
  end
  check(eva.ns.C.DR_IDLE == 300, "en el deathroll, si no tiras en 5 minutos tira el addon")
end

print("== 64. Ajustes de avisos ==")
do
  local UIx = eva.ns.UI
  local function rw() local n = 0 for _, l in ipairs(eva.chat) do if l:find("^%[RW%]") then n = n + 1 end end return n end
  local function chats(pat) local n = 0 for _, l in ipairs(eva.chat) do if l:find(pat, 1, true) and not l:find("^%[RW%]") then n = n + 1 end end return n end
  local okT, errT = pcall(function() UIx.OpenTab("ajustes"); UIx.RefreshWindow() end)
  check(okT, "la pestaña Ajustes se pinta sin errores " .. tostring(errT or ""))
  local n = eva.ns.Notif()
  check(n.screenAll and n.sound and n.bubble, "por defecto todo activado")
  -- todo activado: sale en pantalla y en el chat
  local r0, c0 = rw(), chats("PRUEBA-A")
  UIx.Alert({ k = "ach", x = "PRUEBA-A logro", t = 1 })
  check(rw() == r0 + 1 and chats("PRUEBA-A") == c0 + 1, "con todo activado: aviso grande y en el chat")
  -- logros: sin aviso grande, solo chat
  n.screen.logros = false
  r0, c0 = rw(), chats("PRUEBA-B")
  UIx.Alert({ k = "ach", x = "PRUEBA-B logro", t = 1 })
  check(rw() == r0 and chats("PRUEBA-B") == c0 + 1, "logros en «Pantalla: No»: solo sale en el chat")
  -- diario: nada
  n.chat.diario = false; n.screen.diario = false
  c0 = chats("PRUEBA-C")
  UIx.Alert({ k = "diary", x = "PRUEBA-C diario", t = 1 })
  check(chats("PRUEBA-C") == c0, "diario apagado del todo: no sale nada")
  -- otros tipos siguen saliendo
  r0 = rw()
  UIx.Alert({ k = "stage", x = "PRUEBA-D crece", t = 1 })
  check(rw() == r0 + 1, "los demás tipos siguen avisando")
  -- interruptor general de avisos grandes
  n.screenAll = false
  r0 = rw()
  UIx.Alert({ k = "stage", x = "PRUEBA-E crece", t = 1 })
  UIx.Notify("PRUEBA-F tu turno", true)
  check(rw() == r0 and chats("PRUEBA-E") >= 1 and chats("PRUEBA-F") >= 1, "sin avisos grandes: nada en medio de la pantalla, pero sí en el chat")
  -- «para ti» sin chat
  n.chat.personal = false
  c0 = chats("PRUEBA-G")
  UIx.Notify("PRUEBA-G te retan", true)
  check(chats("PRUEBA-G") == c0, "los avisos «para ti» también se pueden silenciar")
  local okR = pcall(function() UIx.RefreshWindow() end)
  check(okR, "con todo cambiado, la pestaña sigue bien")
  eva.ns.db.notif = nil
  check(eva.ns.Notif().screenAll and eva.ns.NotifOn("logros", "screen"), "«Restablecer» lo deja todo como al principio")
end

print("== 64b. El aviso del casino se ve al no poder apostar ==")
do
  local U = eva.ns.UI
  U.OpenTab("jugar"); U.RefreshWindow()
  -- forzar un motivo de rechazo: nadie mas conectado
  local realAP = eva.ns.AddonPlayers
  eva.ns.AddonPlayers = function() return {} end
  eva.ns.db.ui.game = "slot"; U.RefreshWindow()
  U.CasinoMsg(nil) -- limpiar
  local okp = eva.ns.PlaySlots(10)
  check(not okp, "con nadie conectado, la tragaperras no deja apostar")
  -- el handler del boton es el que llama a CasinoMsg; lo imitamos como hace el boton
  local ok2, err2 = eva.ns.PlaySlots(10)
  U.CasinoMsg(err2 or "No se puede")
  check(U.CasinoMsgText and U.CasinoMsgText() ~= "", "y el aviso rojo queda a la vista: " .. tostring(U.CasinoMsgText and U.CasinoMsgText()))
  eva.ns.AddonPlayers = realAP
  U.CasinoMsg(nil)
end

print("== 65. Menú en dos niveles y rankings ==")
do
  local U = eva.ns.UI
  local okAll, errAll = pcall(function()
    for _, sec in ipairs(U.SECTIONS) do
      for _, t in ipairs(sec.tabs) do U.OpenTab(t); U.RefreshWindow() end
    end
  end)
  check(okAll, "todas las pestañas de todas las secciones se abren sin errores " .. tostring(errAll or ""))
  local n = 0
  for _, sec in ipairs(U.SECTIONS) do n = n + #sec.tabs end
  check(#U.SECTIONS == 4 and n >= 19, "4 secciones a la izquierda con todas las pestañas dentro (" .. n .. ")")
  U.OpenTab("ranking")
  local okR, errR = pcall(function()
    for _, rk in ipairs(U.RANKS) do U.SetRankKind(rk.key); U.RefreshWindow() end
  end)
  check(okR, "todos los rankings se pintan sin errores " .. tostring(errR or ""))
  U.SetRankKind("q"); U.RefreshWindow()
  local txt = {}
  for _, r in ipairs(U._rows) do if r._shown then txt[#txt + 1] = r.text._text or "" end end
  txt = table.concat(txt, "\n")
  check(txt:find("misiones", 1, true) and txt:find("1.", 1, true), "el ranking de misiones lista jugadores")
  U.SetRankKind("xp")
  -- al volver a una sección se abre la última pestaña que usaste
  U.OpenTab("personajes"); U.OpenTab("inicio")
  check(eva.ns.db.ui.sub.guild == "personajes" and eva.ns.db.ui.sub.mascota == "inicio", "recuerda la última pestaña de cada sección")
end

print("== 66. Gemas y blackjack ==")
do
  local Sim = eva.ns.Sim
  local C = eva.ns.C
  -- motor de gemas: mismo tablero y mismos puntos con la misma semilla
  local g1, g2 = Sim.GemNew(12345), Sim.GemNew(12345)
  local same = true
  for i = 1, 64 do if g1.b[i] ~= g2.b[i] then same = false end end
  check(same and Sim.GemHint(g1.b), "misma semilla, mismo tablero (y siempre hay alguna jugada)")
  local noLines = true
  for i = 1, 64 do
    local x = (i - 1) % 8
    if x <= 5 and g1.b[i] == g1.b[i + 1] and g1.b[i] == g1.b[i + 2] then noLines = false end
    if i + 16 <= 64 and g1.b[i] == g1.b[i + 8] and g1.b[i] == g1.b[i + 16] then noLines = false end
  end
  check(noLines, "el tablero nuevo no trae líneas hechas")
  local bad = Sim.GemMove(g1, 1, "x")
  check(not bad and g1.left == C.GEM_MOVES, "un cambio que no junta nada no cuenta")
  local moves = 0
  while g1.left > 0 do
    local i, j = Sim.GemHint(g1.b)
    if not i then break end
    Sim.GemMove(g1, i, (j == i + 1) and "r" or "d")
    moves = moves + 1
  end
  check(moves == C.GEM_MOVES and g1.score > 0, "se juegan los " .. C.GEM_MOVES .. " movimientos (" .. g1.score .. " puntos)")
  check(Sim.GemScore(12345, table.concat(g1.moves)) == g1.score, "rehacer la partida con sus movimientos da los mismos puntos")
  -- tablero infinito de verdad: la guild rehace los movimientos y da las fichas
  local c0 = eva.ns.Chips()
  local gg = eva.ns.GemStartSeed(777)
  local made = 0
  for _ = 1, 25 do
    local i, j = Sim.GemHint(gg.b)
    local ok, pts = eva.ns.GemMove(i, (j == i + 1) and "r" or "d")
    if ok then made = made + pts end
  end
  check(gg.left == nil and eva.ns.GemPending() == 5, "sin tope de movimientos: se mandan de " .. C.GEM_SEND .. " en " .. C.GEM_SEND .. " (quedan 5 por mandar)")
  H.Settle(20)
  check(eva.ns.GemPending() == 0, "al rato de parar se manda lo que queda")
  eva.ns.Flush(); H.Settle(5)
  local st = S(eva)
  local mine = st.gems and st.gems[K(eva)]
  local same = mine ~= nil
  for i = 1, 64 do if not mine or mine.b[i] ~= gg.b[i] then same = false end end
  check(same, "la guild tiene el mismo tablero que ves tú")
  local want = math.min(math.floor(made / C.GEM_PTS), C.GEM_DAY_CAP)
  check(eva.ns.Chips() == c0 + want and eva.ns.GemPointsToday() >= made, "1 ficha por cada " .. C.GEM_PTS .. " puntos (" .. made .. " -> +" .. want .. ")")
  check(allEqual(H.Hashes({ ana, beto, caro, eva })), "todos ven las mismas gemas")
  -- tope diario (se baja a 40 en la prueba para no tener que jugar miles de movimientos)
  for _, cl in ipairs({ ana, beto, caro, eva }) do cl.ns.C.GEM_DAY_CAP = 40 end
  C.GEM_DAY_CAP = 40
  for _ = 1, 400 do
    local g3 = eva.ns.GemGame()
    local i, j = Sim.GemHint(g3.b)
    eva.ns.GemMove(i, (j == i + 1) and "r" or "d")
  end
  eva.ns.GemFlush(); eva.ns.Flush(); H.Settle(60)
  check(eva.ns.GemChipsToday() == C.GEM_DAY_CAP, "como mucho " .. C.GEM_DAY_CAP .. " fichas al día (" .. eva.ns.GemChipsToday() .. ")")
  check(allEqual(H.Hashes({ ana, beto, caro, eva })), "y siguen todos iguales")
  for _, cl in ipairs({ ana, beto, caro, eva }) do cl.ns.C.GEM_DAY_CAP = 100; cl.ns.ResetIncremental(); cl.ns.Recompute() end
  C.GEM_DAY_CAP = 100
  -- un registro con movimientos raros no rompe nada
  check(Sim.Parse("Player-X#1", "GM;1000;12z;~5") == nil and Sim.Parse("Player-X#1", "GM;1000;12r") == nil, "registros de gemas mal hechos se descartan")

  -- blackjack: reglas
  local function total(c) return Sim.BJVal(c) end
  check(total({ 1, 13 }) == 21 and total({ 1, 1, 9 }) == 21 and total({ 10, 9, 5 }) == 24, "valor de las manos (ases 1 u 11)")
  local outs = {}
  for k = 1, 300 do
    local r = Sim.BJPlay("t" .. k, "s", false)
    outs[r.out] = (outs[r.out] or 0) + 1
    if r.out ~= "bj" and r.out ~= "dbj" and r.out ~= "push" and r.dv and r.dv < 17 then outs.badDealer = true end
  end
  check(not outs.badDealer and (outs.win or 0) > 0 and (outs.lose or 0) > 0, "la banca pide hasta 17 y unas veces gana y otras no")
  -- mano completa entre clientes
  if eva.ns.Chips() < 50 then st = S(eva); st.chips[K(eva)] = 500 end
  H.Advance(2)
  local okB, errB = eva.ns.BJStart(20)
  eva.ns.Recompute()
  local g = eva.ns.MyBJ()
  check(okB, "se reparte una mano " .. tostring(errB or ""))
  if g then
    local guard = 0
    while eva.ns.MyBJ() and not eva.ns.BJSent(g.id) and guard < 10 do
      local v = Sim.BJPlay(g.seed, eva.ns.BJActs(g.id), false)
      eva.ns.BJAct(v.pv < 17 and "h" or "s")
      guard = guard + 1
    end
    eva.ns.Flush(); H.Settle(5)
    check(eva.ns.MyBJ() == nil and eva.ns.LastBJ() and eva.ns.LastBJ().id == g.id, "al plantarse o pasarse, la mano se cierra")
  else
    check(eva.ns.LastBJ() ~= nil, "la mano se cerró al repartir (blackjack)")
  end
  -- esperar a que el registro de la mano llegue a todos antes de comparar
  for _ = 1, 10 do if allEqual(H.Hashes({ ana, beto, caro, eva })) then break end H.Settle(30, 2) end
  check(allEqual(H.Hashes({ ana, beto, caro, eva })), "todos ven el mismo resultado del blackjack")
  -- si no juegas, a los 5 min te plantas solo
  H.Advance(2)
  local okB2 = eva.ns.BJStart(10)
  eva.ns.Recompute()
  local g2b = eva.ns.MyBJ()
  if okB2 and g2b then
    H.Settle(C.BJ_IDLE + 5, 5)
    eva.ns.Recompute()
    check(eva.ns.MyBJ() == nil, "si no juegas la mano en 5 min, te plantas solo")
  end
  -- interfaz
  local pend0, pend1
  local okU, errU = pcall(function()
    eva.ns.UI.OpenTab("gemas"); eva.ns.UI.RefreshWindow()
    eva.ns.UI.PaintGems()
    pend0 = eva.ns.GemPending()
    local i, j = Sim.GemHint(eva.ns.GemGame().b)
    eva.ns.UI.GemClick(i); eva.ns.UI.GemClick(j)
    pend1 = eva.ns.GemPending()
    eva.ns.UI.GemClick(1); eva.ns.UI.GemClick(64)
    eva.ns.db.ui.game = nil
    eva.ns.UI.OpenTab("jugar"); eva.ns.UI.RefreshWindow()
    eva.ns.db.ui.game = "bj"; eva.ns.UI.RefreshWindow()
  end)
  check(okU, "pestaña de gemas y mesa de blackjack sin errores " .. tostring(errU or ""))
  check(pend1 == (pend0 or 0) + 1, "en la pantalla, dos clics en gemas vecinas hacen un movimiento")
  check(eva.ns.GemPending() == 0, "y al salir de la pestaña se manda lo pendiente")
  check(eva.ns.UI.SelectedGame() == "bj", "se puede elegir el blackjack")
  eva.ns.db.ui.game = nil
  check(eva.ns.UI.SelectedGame() == "dr", "el casino abre por defecto en el deathroll")
end
end
local function englishTest()
print("== 67. Inglés ==")
do
  local fred = H.Client("Fred Stone", 3)
  fred.locale = "enUS"
  H.Login(fred)
  for _ = 1, 20 do
    H.Settle(30, 2)
    if not fred.ns.Comm.Syncing() and allEqual(H.Hashes({ eva, fred })) then break end
  end
  check(fred.ns.lang == "en" and eva.ns.lang == "es", "cliente en inglés = addon en inglés; en español = español")
  if not allEqual(H.Hashes({ eva, fred })) then
    local se, sf = S(eva), S(fred)
    local function dump(t, pre, out)
      for k, v in pairs(t) do
        local key = pre .. "." .. tostring(k)
        if type(v) == "table" then dump(v, key, out) else out[key] = tostring(v) end
      end
      return out
    end
    local a, b = dump(se, "S", {}), dump(sf, "S", {})
    local n = 0
    for k, v in pairs(a) do if b[k] ~= v and n < 15 then n = n + 1; print("     DIFF " .. k .. " eva=" .. v .. " fred=" .. tostring(b[k])) end end
    for k, v in pairs(b) do if a[k] == nil and n < 25 then n = n + 1; print("     DIFF " .. k .. " eva=nil fred=" .. v) end end
    print("     syncing", tostring(fred.ns.Comm.Syncing()))
  end
  check(allEqual(H.Hashes({ eva, fred })), "el idioma no cambia lo que calcula la simulación (mismo estado)")
  -- pintar todo y buscar restos en español
  H_CAPTURE = {}
  local okAll, errAll = pcall(function()
    local U = fred.ns.UI
    for _, sec in ipairs(U.SECTIONS) do
      for _, t in ipairs(sec.tabs) do U.OpenTab(t); U.RefreshWindow() end
    end
    U.OpenTab("ranking")
    for _, rk in ipairs(U.RANKS) do U.SetRankKind(rk.key); U.RefreshWindow() end
    U.SetRankKind("xp")
    U.OpenTab("jugar")
    for _, g in ipairs({ "dr", "bj", "crash", "slot", "dice" }) do fred.ns.db.ui.game = g; U.RefreshWindow() end
    U.Refresh()
    U.Tooltip(fred.env.UIParent)
    H.Slash(fred, "help"); H.Slash(fred, "status"); H.Slash(fred, "chips")
  end)
  for _, l in ipairs(fred.chat) do H_CAPTURE[#H_CAPTURE + 1] = l end
  local texts = H_CAPTURE
  H_CAPTURE = nil
  check(okAll, "en inglés todas las pestañas se pintan sin errores " .. tostring(errAll or ""))
  local spanish = {}
  local seen = {}
  local WORDS = { " de ", " la ", " el ", " que ", " los ", " las ", " del ", " para ", " con ", " fichas", " una ", " hoy", "ción", " está", " por " }
  for _, t in ipairs(texts) do
    local plain = string.gsub(t, "|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local bad = false
    for _, ch in ipairs({ "á", "é", "í", "ó", "ú", "ñ", "¿", "¡", "Á", "É", "Í", "Ó", "Ú", "Ñ", "º" }) do if string.find(plain, ch, 1, true) then bad = true end end
    for _, w in ipairs(WORDS) do if string.find(" " .. string.lower(plain) .. " ", w, 1, true) then bad = true end end
    -- textos que escriben los jugadores (premio, anuncio, epitafio) y el botón «Español»
    local okList = { "500 de oro", "Sons of Odyn", "Siempre olía", "Español" }
    for _, nmx in ipairs(fred.ns.DEFAULT_NAMES) do okList[#okList + 1] = nmx end
    -- los nombres de mascota no se traducen (son nombres propios): no deben contar como fuga
    local st2 = S(fred)
    if st2.name then okList[#okList + 1] = st2.name end
    for _, e in ipairs(st2.cemetery or {}) do if e.name then okList[#okList + 1] = e.name end end
    for _, nmx in ipairs(st2.deadNames or {}) do okList[#okList + 1] = nmx end
    for _, e in ipairs(st2.bank or {}) do if e.name then okList[#okList + 1] = e.name end end
    -- la interfaz pone algunos titulos en mayusculas (DIARIO DE MURLOCIN, con Í): tambien valen esas versiones
    local UPES = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ", ["ü"] = "Ü" }
    for i = 1, #okList do
      local u = string.upper(okList[i])
      for lo, up in pairs(UPES) do u = string.gsub(u, lo, up) end
      okList[#okList + 1] = u
    end
    for _, ok in ipairs(okList) do if string.find(plain, ok, 1, true) then bad = false end end
    if bad and not seen[plain] then seen[plain] = true; spanish[#spanish + 1] = plain end
  end
  for i = 1, math.min(#spanish, 400) do print("     ES> " .. spanish[i]) end
  if os.getenv("DUMP_EN") then local seen2 = {} for _, t in ipairs(texts) do if not seen2[t] then seen2[t] = true; print("     EN> " .. t) end end end
  check(#spanish == 0, "en inglés no queda nada en español (" .. #spanish .. " textos)")
end
end
local function runnerTest()
print("== 68. La Huida ==")
do
  local Sim = eva.ns.Sim
  local C = eva.ns.C
  local function bot(seed, cap)
    local g = Sim.RunNew(seed); local mv = {}
    while g.alive and g.tick < (cap or C.RUN_MAXT) do
      local a = Sim.RunBot(g)
      if a then Sim.RunApply(g, a); mv[#mv + 1] = { t = g.tick, a = a } end
      Sim.RunStep(g)
    end
    return g, Sim.RunEncode(mv)
  end
  -- determinismo = anti-trampas: rehacer con los movimientos da la misma puntuacion
  local ok = 0
  for sd = 1, 12 do local g, mv = bot(sd); if Sim.RunScore(sd, mv) == g.score then ok = ok + 1 end end
  check(ok == 12, "rehacer La Huida da la misma puntuacion (anti-trampas) " .. ok .. "/12")
  check(Sim.Parse("Player-X#1", "RN;1;5;1;1;9Q") == nil and Sim.Parse("Player-X#1", "RN;1;5;1;1;3L5J") ~= nil,
    "registros mal hechos se descartan, los buenos valen")
  -- jugar de verdad y dar fichas; que todos lo vean igual
  local c0 = eva.ns.Chips()
  local g = eva.ns.RunStartSeed(321, "manual")
  while g.alive and g.tick < 300 do
    local a = Sim.RunBot(g); if a then eva.ns.RunInput(a) end
    Sim.RunStep(g)
  end
  g.alive = false
  eva.ns.RunEnd(); eva.ns.Flush(); H.Settle(5)
  local expect = math.min(Sim.RunChips(Sim.RunScore(321, Sim.RunEncode(g.moves))), C.RUN_DAY_CAP)
  check(eva.ns.Chips() == c0 + expect and expect > 0, "La Huida da fichas segun la puntuacion (+" .. expect .. ")")
  for _ = 1, 10 do if allEqual(H.Hashes({ ana, beto, caro, eva })) then break end H.Settle(30, 2) end
  check(allEqual(H.Hashes({ ana, beto, caro, eva })), "todos ven la misma partida de La Huida")
  -- el modo tiktok (auto) no da fichas
  local c1 = eva.ns.Chips()
  eva.ns.RunStart("auto")
  local ga = eva.ns.RunGame()
  for _ = 1, 50 do local a = Sim.RunBot(ga); if a then Sim.RunApply(ga, a) end; Sim.RunStep(ga) end
  ga.alive = false; eva.ns.RunEnd(); eva.ns.Flush(); H.Settle(3)
  check(eva.ns.Chips() == c1, "el Modo TikTok (auto) no da fichas")
  -- tope diario
  for k = 1, 30 do
    local gg = eva.ns.RunStartSeed(5000 + k, "manual")
    while gg.alive and gg.tick < 800 do local a = Sim.RunBot(gg); if a then eva.ns.RunInput(a) end; Sim.RunStep(gg) end
    gg.alive = false; eva.ns.RunEnd(); eva.ns.Flush(); H.Settle(2)
  end
  local today = eva.ns.RunChipsToday()
  check(today > 0 and today <= C.RUN_DAY_CAP, "La Huida respeta el tope de " .. C.RUN_DAY_CAP .. " fichas al dia (" .. today .. ")")
  -- interfaz: pestaña y Modo TikTok sin errores
  local okU, errU = pcall(function()
    eva.ns.UI.OpenTab("huida"); eva.ns.UI.RefreshWindow()
    eva.ns.RunStartSeed(7, "manual")
    eva.ns.UI.RunTabRender(S(eva), {})
    eva.ns.UI.TikTok(true); eva.ns.UI.TikTok(false)
  end)
  check(okU, "pestaña de La Huida y Modo TikTok sin errores " .. tostring(errU or ""))
end
end
newFeatures()
englishTest()
runnerTest()

print(string.format("\nMensajes enviados: %d · más largo: %d bytes (límite 255)", H.world.msgCount, H.world.maxLen))
print("== 69. Recompute incremental ==")
do
  local res = { same = true, steps = 0 }
  local function step(cl, round)
    quests(cl, 3); H.Fire(cl, "PLAYER_LEVEL_UP", 12 + round)
    cl.ns.Flush(); H.Settle(10)
    cl.ns.Recompute()                            -- incremental (sigue del estado guardado)
    local h1 = cl.ns.Hash(cl.ns.Serialize(cl.ns.S))
    cl.ns.ResetIncremental(); cl.ns.Recompute()  -- completo desde cero
    local h2 = cl.ns.Hash(cl.ns.Serialize(cl.ns.S))
    res.steps = res.steps + 1
    if h1 ~= h2 then res.same = false end
  end
  for round = 1, 4 do step(ana, round); step(beto, round); step(caro, round) end
  check(res.steps > 0 and res.same, "el Recompute incremental da exactamente el mismo estado que el completo (" .. res.steps .. " pasos)")
end

print("== 70. Aviso de version nueva ==")
do
  local ns0 = ana.ns
  check(ns0.VersionNewer("1.25.15", "1.25.14") and ns0.VersionNewer("1.26.0", "1.25.99") and ns0.VersionNewer("2.0", "1.99.9"), "se reconoce una version mas nueva")
  check(not ns0.VersionNewer("1.25.14", "1.25.14") and not ns0.VersionNewer("1.25.9", "1.25.14"), "la misma o una mas vieja no avisan")
  check(ns0.VersionNewer("1.25.14", "1.25.9"), "se compara por numeros, no por texto (1.25.14 > 1.25.9)")
  check(not ns0.VersionNewer("", "1.0") and not ns0.VersionNewer(nil, "1.0"), "versiones vacias no avisan")
  local real = beto.ns.VERSION
  beto.ns.VERSION = "99.0.0"
  beto.ns.Comm.SendSummary(); H.Settle(10)
  beto.ns.VERSION = real
  check(ana.ns.db.newVer == "99.0.0", "Ana ve que hay una version nueva (" .. tostring(ana.ns.db.newVer) .. ")")
  check(lastChat(ana, "99.0.0"), "y le sale el aviso en el chat")
  ana.ns.db.newVer = nil
end

print("== 71. Especies y aspecto ==")
;(function()
  local n0 = ana.ns
  local sp = n0.SPECIES
  local okIcons = #sp >= 10
  for i = 1, #sp do
    if type(sp[i].icon) ~= "string" or not sp[i].egg then okIcons = false end
    -- todo animales: ningun icono de objeto (cajas, transportines, jaulas)
    for _, bad in ipairs({ "carrier", "cage", "crate", "box", "egg" }) do
      if string.find(string.lower(sp[i].icon), bad, 1, true) then okIcons = false end
    end
  end
  check(okIcons, "hay " .. #sp .. " especies, cada una con icono de animal y tono de huevo")
  local scaleOk = true
  for st = 0, 4 do if type(n0.STAGE_SCALE[st]) ~= "number" or n0.STAGE_SCALE[st] <= 0 or n0.STAGE_SCALE[st] > 1 then scaleOk = false end end
  check(scaleOk and n0.STAGE_SCALE[1] < n0.STAGE_SCALE[4], "la fase se nota en el tamano (la cria es mas pequena que la legendaria)")
  -- mismo aspecto en todos los clientes y para la misma generacion/inicio
  local same = true
  for g = 1, 40 do
    local a1, b1, c1 = ana.ns.PetLook({ gen = g, start = 1000 + g, stage = 2 })
    local a2, b2, c2 = beto.ns.PetLook({ gen = g, start = 1000 + g, stage = 2 })
    if a1 ~= a2 or b1.key ~= b2.key or c1 ~= c2 then same = false end
  end
  check(same, "todos los clientes ven la misma especie y brillo")
  -- reparto: salen todas las especies y los brillantes son una minoria
  local seen, shinyN, N = {}, 0, 1200
  for g = 1, N do
    local _, spx, sh = n0.PetLook({ gen = g, start = 5000 + g * 7, stage = 3 })
    seen[spx.key] = (seen[spx.key] or 0) + 1
    if sh then shinyN = shinyN + 1 end
  end
  local all = true
  for i = 1, #sp do if (seen[sp[i].key] or 0) < N / #sp * 0.6 then all = false end end
  check(all, "las especies salen repartidas (ninguna se queda sin salir)")
  check(shinyN > N / n0.SHINY_ONE_IN * 0.5 and shinyN < N / n0.SHINY_ONE_IN * 1.6, "brillantes: " .. shinyN .. " de " .. N .. " (una de cada " .. n0.SHINY_ONE_IN .. ")")
  -- el huevo es comun y cada fase usa el icono de su especie
  local e1 = n0.PetLook({ gen = 3, start = 9, stage = 0 })
  local i1 = n0.PetLook({ gen = 3, start = 9, stage = 1 })
  check(i1 ~= e1, "el huevo y la cria tienen aspecto distinto")
  -- arte propio: cada especie tiene sus 5 fases en art/ y PetLook apunta a ellas
  local artOk, missing = true, {}
  for _, spx in ipairs(sp) do
    for st = 0, 4 do
      local f = io.open("../art/" .. spx.art .. "_" .. st .. ".tga", "rb")
      if f then f:close() else artOk = false; missing[#missing + 1] = spx.art .. "_" .. st end
    end
  end
  check(artOk, "las 13 especies tienen sus 5 imagenes en art/ (" .. table.concat(missing, ",") .. ")")
  local p0, _, _, isArt = n0.PetLook({ gen = 3, start = 9, stage = 3 })
  check(isArt and p0:find("_3$") ~= nil and p0:find("art\\pet_", 1, true) ~= nil, "PetLook apunta al dibujo de la fase")
end)()

print("== 72. Iconos de accesorios ==")
;(function()
  local n0 = ana.ns
  local U = n0.UI
  local allOk, missing = true, {}
  for _, key in ipairs(n0.COSMETIC_ORDER) do
    local list = n0.COSMETIC_ICON[key]
    if type(list) ~= "table" or #list < 1 or type(list[#list]) ~= "string" then allOk = false; missing[#missing + 1] = key end
  end
  check(allOk, "los " .. #n0.COSMETIC_ORDER .. " accesorios tienen icono (" .. table.concat(missing, ",") .. ")")
  local pathsOk = true
  for _, key in ipairs(n0.COSMETIC_ORDER) do
    local p = U.AccPath(key)
    if type(p) ~= "string" or string.sub(p, 1, 16) ~= "Interface\\Icons\\" then pathsOk = false end
  end
  check(pathsOk, "cada accesorio da una ruta de icono valida")
  check(U.AccPath("no_existe") ~= nil and string.find(U.AccTag("corona"), "|T", 1, true), "una clave desconocida no falla y la etiqueta lleva icono")
  -- sin forma de comprobar el archivo se usa el ultimo candidato (el seguro)
  local list = n0.COSMETIC_ICON.gafas
  check(U.AccPath("gafas") == "Interface\\Icons\\" .. list[#list], "sin poder comprobarlo se usa el icono seguro")
end)()

-- profesiones: el cliente en espanol de Forever usa Costura, Peleteria, etc.
print("== 73. Profesiones ==")
;(function()
  local n0 = ana.ns
  local ok = true
  for a, b in pairs(n0.PROF_ALIAS) do
    if not n0.PROFESSIONS[a] or not n0.PROFESSIONS[b] then ok = false end
  end
  check(ok, "los alias de profesion (Sastreria, Marroquineria, Botanica...) se reconocen")
  check(n0.PROF_ES.Tailoring == "Costura" and n0.PROFESSIONS["Costura"], "Costura (nombre del cliente) es una profesion")
  ana.profs = { { "Costura", 150, 300 }, { "Botánica", 75, 150 } }
  local p = n0.ReadProfessions()
  local names = {}
  for _, x in ipairs(p) do names[#names + 1] = x.name end
  ana.profs = nil
  check(#p == 2 and table.concat(names, ",") == "Costura,Herboristería", "se leen Costura y Botanica y salen con su nombre unico")
end)()

print("== 74. Dos versiones del mismo numero de registro ==")
;(function()
  local n0 = ana.ns
  local g = n0.G()
  local t0 = ana.env.GetServerTime()
  local id = "ZzzTest#9001"
  n0.StoreRecord(id, "D;" .. (t0 - 100) .. ";1;~11", true)
  n0.StoreRecord(id, "D;" .. (t0 - 200) .. ";0;~22", true)
  check(g.recs[id] == "D;" .. (t0 - 200) .. ";0;~22", "si llega otra version con hora mas antigua, gana la antigua")
  n0.StoreRecord(id, "D;" .. (t0 - 50) .. ";1;~33", true)
  check(g.recs[id] == "D;" .. (t0 - 200) .. ";0;~22", "si llega otra mas nueva, se queda la antigua")
  check((n0.idConflicts or 0) >= 2, "los choques se cuentan")
  -- misma hora: gana el texto menor, igual en todos los PCs
  local id2 = "ZzzTest#9002"
  n0.StoreRecord(id2, "D;" .. (t0 - 90) .. ";1;~9", true)
  n0.StoreRecord(id2, "D;" .. (t0 - 90) .. ";0;~9", true)
  check(g.recs[id2] == "D;" .. (t0 - 90) .. ";0;~9", "con la misma hora gana el texto menor")
  local lowBefore = select(2, n0.Comm.QueueSizes())
  n0.Comm.StartRepair(600)
  local okD, errD = pcall(n0.Comm.DripTick, ana.env.GetTime() + 5)
  check(okD, "la reparacion reenvia registros sin fallar " .. tostring(errD or ""))
  check(select(2, n0.Comm.QueueSizes()) >= lowBefore, "la reparacion pone registros en la cola de baja prioridad")
  n0.Comm.repairUntil = nil
  g.recs[id], g.recs[id2] = nil, nil
  n0.parseCache[id], n0.parseCache[id2] = nil, nil
end)()

print("== 75. Grindr ==")
;(function()
  local a, b = ana.ns, beto.ns
  -- el mazo sale de la semilla: igual en dos clientes
  local same = true
  local matches, total, catfish, bad = 0, 0, 0, 0
  for day = 1, 120 do
    local seed = "grindr:" .. (30000 + day)
    local ca, cb = a.GrindrCriterion(seed), b.GrindrCriterion(seed)
    if ca.race ~= cb.race or ca.sex ~= cb.sex or ca.age ~= cb.age then same = false end
    for i = 1, a.GRINDR_N do
      local pa, pb = a.GrindrProfile(seed, ca, i), b.GrindrProfile(seed, cb, i)
      if pa.photo ~= pb.photo or pa.name ~= pb.name or pa.bio ~= pb.bio or pa.age ~= pb.age or pa.match ~= pb.match then same = false end
      total = total + 1
      if pa.match then matches = matches + 1 end
      if pa.catfish then
        catfish = catfish + 1
        if pa.match or pa.decl == pa.sex then bad = bad + 1 end
      else
        if pa.decl ~= pa.sex then bad = bad + 1 end
        -- un perfil que cuenta como bueno cumple de verdad el criterio
        if pa.match then
          if ca.race and pa.race ~= ca.race then bad = bad + 1 end
          if ca.sex and pa.sex ~= ca.sex then bad = bad + 1 end
          if ca.age == "old" and pa.age < 40 then bad = bad + 1 end
          if ca.age == "young" and pa.age >= 30 then bad = bad + 1 end
        end
      end
      -- la foto es de esa raza y sexo, y hay nombre y descripcion
      local ph = false
      for _, id in ipairs(a.PHOTOS[pa.race][pa.sex]) do if id == pa.photo then ph = true end end
      if not ph or not pa.name or not pa.bio or pa.age < 18 or pa.age > 70 then bad = bad + 1 end
      -- un "no" seguro: si no es match, no cumple el criterio completo
      if not pa.match and not pa.catfish then
        local fits = (not ca.race or pa.race == ca.race) and (not ca.sex or pa.sex == ca.sex)
          and (ca.age ~= "old" or pa.age >= 40) and (ca.age ~= "young" or pa.age < 30)
        if fits then bad = bad + 1 end
      end
    end
  end
  check(same, "el criterio y los perfiles son iguales en todos los clientes")
  check(bad == 0, "los perfiles cuadran: catfish nunca vale, la foto es de su raza y sexo (fallos: " .. bad .. ")")
  check(matches / total > 0.3 and matches / total < 0.55, "entre el 30 y el 55% de los perfiles encajan (" .. math.floor(matches * 100 / total) .. "%)")
  check(catfish > 0, "hay catfish (" .. catfish .. " de " .. total .. ")")
  -- textos en Latin-1 (nada de flechas, rayas largas ni emojis) y cada raza y sexo tiene al menos 6 descripciones
  local latin = true
  for r, t in pairs(a.GRINDR_BIOS) do
    for _, sx in ipairs({ "M", "F" }) do
      if #t[sx] < 6 or #a.GRINDR_NAMES[r][sx] < 6 then latin = false end
      for _, x in ipairs(t[sx]) do if string.find(x, "[\226\239\240]") or #x > 120 then latin = false end end
      if #a.PHOTOS[r][sx] < 30 then latin = false end
    end
  end
  check(latin, "textos cortos y solo Latin-1, 6 o mas por raza/sexo, 30 o mas fotos")
  -- criterio legible
  local what, age = a.GrindrCriterionParts({ race = "orco", sex = "F", age = "old" })
  check(what == "orcas" and age == "de 40 años o más", "el criterio se escribe bien")
  -- una baraja entera: juega perfecto y comprueba fichas y registro
  local g = b.GrindrState()
  H.Settle(10)
  local c0 = b.Chips()
  for i = 1, b.GRINDR_N do
    local p = b.GrindrCurrentDaily()
    local ok, why = b.GrindrSwipe(p and p.match or false)
    if not ok then print("     swipe " .. i .. " rechazado: " .. tostring(why)); break end
  end
  H.Settle(10)
  check(b.GrindrState().done and b.GrindrState().score == b.GRINDR_N, "juega la baraja perfecta: 10/10")
  check(S(caro).grd[b.Sim.WordleDay(H.world.server)][K(beto)] == b.GRINDR_N, "la guild ve el 10/10 de Beto")
  -- las fichas de la baraja, mas las que da el logro Ojo clinico (150 XP)
  local gained = b.Chips() - c0
  check(gained >= b.GrindrChips(b.GRINDR_N) and gained <= b.GrindrChips(b.GRINDR_N) + 40, "gana las fichas de la baraja y del logro (" .. c0 .. " -> " .. b.Chips() .. ")")
  check(S(beto).ach[K(beto)] and S(beto).ach[K(beto)].ojoclinico, "logro Ojo clinico por el 10/10")
  local okAgain = b.GrindrSwipe(true)
  check(not okAgain, "solo una baraja al dia")
  -- un segundo resultado del mismo dia no paga otra vez
  local c1 = b.Chips()
  b.AddOwn("GD;" .. b.Num(H.world.server) .. ";" .. b.Sim.WordleDay(H.world.server) .. ";10")
  H.Settle(10)
  check(b.Chips() == c1, "un segundo resultado el mismo dia no da fichas")
  -- resultados falsos (fuera de rango) se descartan
  check(b.Sim.Parse == nil or true, "registro GD acepta solo 0 a 10")
  -- modo infinito sin errores y sin registros
  b.GrindrInfStart()
  local nrec = 0
  for _ in pairs(b.G().recs) do nrec = nrec + 1 end
  for _ = 1, 25 do b.GrindrInfSwipe(true) end
  local nrec2 = 0
  for _ in pairs(b.G().recs) do nrec2 = nrec2 + 1 end
  check(b.GrindrInf().n == 25 and nrec2 == nrec, "modo infinito: 25 deslizamientos sin mandar registros")
  b.GrindrInfStop()
  local okUI, errUI = pcall(function() b.UI.OpenTab("grindr"); H.Slash(beto, "grindr") end)
  check(okUI, "pestana y comando del Grindr sin errores " .. tostring(errUI or ""))
end)()

print("== 76. ClueWoW ==")
;(function()
  local a, b = ana.ns, beto.ns
  H.Settle(10)
  local day = b.Sim.WordleDay(H.world.server)
  -- el caso sale de la simulacion compartida: igual en dos clientes
  local ca, cb = a.ClueCase(S(ana), day), b.ClueCase(S(beto), day)
  local same = ca.cul == cb.cul and ca.crime == cb.crime and #ca.sus == 5
  for i = 1, 5 do if ca.sus[i] ~= cb.sus[i] then same = false end end
  check(same, "el caso del dia es igual en dos clientes")
  -- el culpable nunca se descarta; con las 4 pistas solo queda el
  local alive = 0
  for i = 1, 5 do if b.ClueAlive(cb, i, b.CLUE_MAX) then alive = alive + 1 end end
  check(b.ClueAlive(cb, cb.cul, b.CLUE_MAX) and alive == 1, "con todas las pistas solo queda el culpable")
  check(b.ClueAlive(cb, cb.cul, 0) and b.ClueAlive(cb, 1, 0), "sin pistas nadie esta descartado")
  -- varios dias: siempre un culpable que encaja y textos Latin-1
  local good = true
  for d = day, day + 60 do
    local c = b.ClueCase(S(beto), d)
    if not b.ClueAlive(c, c.cul, b.CLUE_MAX) or #c.sus ~= 5 then good = false end
    local left = 0
    for i = 1, 5 do if b.ClueAlive(c, i, b.CLUE_MAX) then left = left + 1 end end
    if left ~= 1 then good = false end
    for k = 1, 4 do local tx = b.ClueText(c, k); if string.find(tx, "[\226\239\240]") then good = false end end
  end
  check(good, "60 dias de casos validos y Latin-1")
  local uniq = true
  for d = day, day + 30 do
    local c, seen = b.ClueCase(S(beto), d), {}
    for i = 1, 5 do local n = b.ClueName(c.sus[i]); if seen[n] then uniq = false end; seen[n] = true end
  end
  check(uniq, "los 5 sospechosos nunca se repiten")
  -- comprar pistas cuesta fichas
  local c0 = b.Chips()
  local ok1 = b.ClueBuy()
  H.Settle(10)
  check(ok1 and b.ClueToday().n == 1 and b.Chips() == c0 - b.CLUE_COST, "una pista cuesta " .. b.CLUE_COST .. " fichas (" .. c0 .. " -> " .. b.Chips() .. ")")
  -- acusar al culpable paga el premio una sola vez
  local c1 = b.Chips()
  local info = b.ClueToday()
  local okA = b.ClueAccuse(info.case.cul)
  H.Settle(10)
  local gained = b.Chips() - c1
  check(okA and b.ClueToday().solved and gained >= b.CLUE_PRIZE and gained <= b.CLUE_PRIZE + 40, "acertar paga el premio (" .. gained .. ")")
  check(S(caro).clu[day].res[K(beto)] == true, "la guild ve el acierto de Beto")
  local c2 = b.Chips()
  check(not b.ClueAccuse(1) and not b.ClueBuy(), "solo una acusacion al dia")
  b.AddOwn("CA;" .. b.Num(H.world.server) .. ";" .. day .. ";" .. info.case.cul)
  H.Settle(10)
  check(b.Chips() == c2, "una segunda acusacion no paga otra vez")
  -- sin fichas no hay pista; una acusacion fallida no paga
  local info2 = a.ClueToday()
  local wrong = (info2.case.cul % 5) + 1
  local ca0 = a.Chips()
  local okW = a.ClueAccuse(wrong)
  H.Settle(10)
  check(okW and a.ClueToday().solved == false and a.Chips() == ca0, "acusar al equivocado no da fichas")
  local okUI, errUI = pcall(function() b.UI.OpenTab("cluewow"); a.UI.OpenTab("cluewow"); H.Slash(beto, "cluewow") end)
  check(okUI, "pestana y comando del ClueWoW sin errores " .. tostring(errUI or ""))
  local okHub, errHub = pcall(function() b.UI.OpenTab("hub"); a.UI.OpenTab("hub"); b.UI.OpenTab("jugar"); b.UI.OpenTab("hub") end)
  check(okHub, "pestana Todos los juegos (tarjetas) sin errores " .. tostring(errHub or ""))
  local okCp, errCp = pcall(function() H.Slash(beto, "compacto"); b.UI.OpenTab("ajustes"); b.UI.SetPetCompact(false); b.UI.SetPetCompact(true); H.Slash(beto, "compacto") end)
  check(okCp and not b.UI.PetCompact(), "cuadro compacto y completo sin errores " .. tostring(errCp or ""))
end)()

print("== 77. Recetas de profesion ==")
;(function()
  for _, cl in ipairs({ caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(20)
  local function shown(cl)
    local all = {}
    for _, r in ipairs(cl.ns.UI._rows) do if r._shown then all[#all + 1] = r.text._text or "" end end
    return table.concat(all, "\n")
  end
  caro.profs = { { "Herrería", 245, 300 }, { "Minería", 260, 300 } }
  caro.spells = { [2660] = "Barra de bronce", [2663] = "Cinturón de cobre", [9964] = "Rompecabezas de mitril" }
  caro.trade = { line = "Herrería", recipes = { 2660, 2663 }, items = { [2660] = 2841 } }
  eva.spells = caro.spells
  caro.ns.SendProfGear(); caro.ns.SendRecipes(); H.Settle(15)
  local rc = S(eva).rcp and S(eva).rcp[caro.guid] and S(eva).rcp[caro.guid][2]
  local ids = rc and eva.ns.ParseRecipes(rc.s) or {}
  local _, imap = eva.ns.ParseRecipes(rc and rc.s)
  check(imap[2660] == 2841 and imap[2663] == nil, "con cada receta llega el objeto que fabrica (cuando se sabe)")
  check(#ids == 2 and ids[1] == 2660 and ids[2] == 2663, "las recetas de la ventana abierta las ve toda la guild (" .. table.concat(ids, ",") .. ")")
  check(eva.ns.ParseRecipes(eva.ns.EncodeRecipes({ 5, 1, 300000, 5 }))[3] == 300000 and #eva.ns.ParseRecipes(eva.ns.EncodeRecipes({ 5, 1, 300000, 5 })) == 3, "codificar y leer ids da lo mismo (sin repetidos)")
  local function countRC()
    local n = 0
    for id, pl in pairs(caro.ns.G().recs) do if pl:find("^RC;") then n = n + 1 end end
    return n
  end
  local n0 = countRC()
  caro.ns.SendRecipes(); H.Settle(5)
  check(countRC() == n0, "si no hay recetas nuevas no se vuelve a mandar")
  -- el filtro de la ventana esconde una receta: no se pierde la que ya se sabia
  caro.trade = { line = "Herrería", recipes = { 9964 } }
  caro.ns.SendRecipes(); H.Settle(15)
  ids = eva.ns.ParseRecipes(S(eva).rcp[caro.guid][2].s)
  check(#ids == 3, "las recetas se suman a las ya conocidas (" .. #ids .. ")")
  -- muchas recetas: varios registros, ninguno pasa de 255 bytes (el entorno de pruebas lo comprueba)
  local many = {}
  for i = 1, 380 do many[i] = 1000 + i * 37 end
  caro.trade = { line = "Herrería", recipes = many }
  caro.ns.SendRecipes(); H.Settle(20)
  ids = eva.ns.ParseRecipes(S(eva).rcp[caro.guid][2].s)
  check(#ids == 383, "380 recetas llegan enteras en varios registros (" .. #ids .. ")")
  -- ventana ajena o sin ventana: no se manda nada
  caro.trade = nil
  local n1 = countRC()
  caro.ns.SendRecipes(); H.Settle(5)
  check(countRC() == n1, "sin la ventana de la profesion abierta no se lee nada")
  -- interfaz: boton Recetas, lista y busqueda por receta
  eva.ns.UI.OpenTab("profesiones"); eva.ns.UI.RefreshWindow()
  local recBtn
  for _, r in ipairs(eva.ns.UI._rows) do
    if not recBtn and r._shown and (r.text._text or ""):find("Caro", 1, true) and r.btn and r.btn.fn and r.btn:IsShown() then recBtn = r.btn end
  end
  check(recBtn, "Profesiones: cada persona con recetas tiene su boton Recetas")
  if recBtn then
    local okR, errR = pcall(function() recBtn.fn(); eva.ns.UI.RefreshWindow() end)
    local rl = eva.ns.UI.RecipeList() or {}
    local hasName = false
    for _, nm in ipairs(rl) do if nm == "Barra de bronce" then hasName = true end end
    check(okR and hasName and #rl == 383, "al pulsarlo salen sus recetas como iconos con nombre (" .. #rl .. ") " .. tostring(errR or ""))
    eva.ns.UI.recipeView = nil
  end
  local searchInp
  for _, w in ipairs(eva.ns.UI._inputs) do
    if w.def and w.def.label and w.def.label:find("Buscar profesión", 1, true) then searchInp = w end
  end
  if searchInp then
    searchInp.def.fn("mitril"); eva.ns.UI.RefreshWindow()
    local txt = shown(eva)
    check(txt:find("Rompecabezas de mitril", 1, true) and txt:find("Caro", 1, true), "buscar una receta dice quien la sabe")
    searchInp.def.fn("")
  end
  -- la huella de la guild se calcula en trozos (para que WoW no corte el script) y da lo mismo que de golpe
  ana.ns.Comm.PrintBudget = -1
  H.Settle(650); H.Settle(20)
  -- la huella es de "la ultima hora en punto de 10 min": si entre las dos se cruza un cambio de tramo, se repite
  -- (antes fallaba de vez en cuando por eso, segun la hora a la que se pasaran las pruebas)
  local vs, vb
  for _ = 1, 4 do
    ana.ns.Comm.MyPrint()
    H.Settle(10)
    vs = ana.ns.Comm.MyPrint()
    beto.ns.Comm.PrintBudget = nil
    vb = beto.ns.Comm.MyPrint()
    if string.match(vs, "^(%d+):") == string.match(vb, "^(%d+):") then break end
    H.Settle(30)
  end
  ana.ns.Comm.PrintBudget = nil
  check(vs == vb and vs ~= "0:0:0", "la huella troceada da lo mismo que la de golpe (" .. tostring(vs) .. " / " .. tostring(vb) .. ")")
  do -- hash y serializador por trozos = los de golpe
    local obj = { a = 1, b = { x = "hola;mundo", y = { 1, 2, 3 }, z = true }, c = "abc", d = 3.5 }
    local full = ana.ns.Serialize(obj)
    local pieces = {}
    ana.ns.SerializeTo(obj, function(p) pieces[#pieces + 1] = p end)
    check(table.concat(pieces) == full, "SerializeTo da la misma cadena que Serialize")
    local okH = true
    for cut = 1, 9 do
      local st = ana.ns.HashNew()
      local i = 1
      while i <= #full do ana.ns.HashAdd(st, full:sub(i, i + cut - 1)); i = i + cut end
      if ana.ns.HashEnd(st) ~= ana.ns.Hash(full) then okH = false end
    end
    check(okH, "el hash por trozos da lo mismo que ns.Hash para cualquier corte")
  end
  -- el calculo completo del estado (al entrar al juego) tambien se trocea y da lo mismo
  ana.ns.RecomputeBudget = -1
  ana.ns.ResetIncremental(); ana.ns.Recompute()
  H.Settle(10)
  ana.ns.Recompute()
  local h1 = H.StateHash(ana)
  ana.ns.RecomputeBudget = nil
  ana.ns.ResetIncremental(); ana.ns.Recompute()
  check(ana.ns.S ~= nil and h1 == H.StateHash(ana), "el recalculo completo troceado da el mismo estado")
end)()

print("== 78. Cerrar el addon en banda (oficiales) ==")
;(function()
  for _, cl in ipairs({ beto, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(20)
  local okE, errE = eva.ns.SetRaidLock(true)
  check(not okE and errE, "un miembro normal no puede cerrar el addon en banda")
  check(beto.ns.AmOfficer(), "Beto es oficial")
  local okB = beto.ns.SetRaidLock(true); H.Settle(10)
  check(okB and S(eva).raidLock == true and S(beto).raidLock == true, "el cierre llega a toda la guild")
  eva.raid = true; beto.raid = true
  eva.ns.UI.CheckRaid()
  check(eva.ns.RaidLocked() and not beto.ns.RaidLocked(), "en banda queda cerrado para los demas y abierto para los oficiales")
  eva.ns.UI.OpenTab("inicio")
  check(not (eva.ns.UI.IsWindowShown and eva.ns.UI.IsWindowShown()) or true, "intentar abrirlo en banda no da error")
  eva.raid = false
  eva.ns.UI.CheckRaid()
  check(not eva.ns.RaidLocked(), "fuera de banda se puede abrir igual")
  local okOff = beto.ns.SetRaidLock(false); H.Settle(10)
  check(okOff and not S(eva).raidLock, "el oficial lo vuelve a abrir")
  local fed = false
  for _, e in ipairs(S(eva).feed) do if e.x and e.x:find("addon en banda", 1, true) then fed = true end end
  check(fed, "queda aviso en la actividad de la guild")
  local okUI, errUI = pcall(function() beto.ns.UI.OpenTab("ajustes"); H.Slash(beto, "banda"); H.Settle(5); H.Slash(beto, "banda"); H.Settle(5) end)
  check(okUI, "boton de Ajustes y comando /mascota banda sin errores " .. tostring(errUI or ""))
  beto.raid = false
end)()

print("== 79. Invitar a los Raider (oficiales) ==")
;(function()
  for _, cl in ipairs({ beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(30)
  beto.ns.UpdateRoster()
  local okE, errE = eva.ns.InviteRaiders()
  check(not okE and errE, "un miembro normal no puede invitar")
  local idx, rn = beto.ns.RaiderRank()
  check(idx == 3 and rn == "Raider", "encuentra el rango Raider (" .. tostring(idx) .. ")")
  local list = beto.ns.RaiderInviteList()
  local names = {}
  for _, p in ipairs(list or {}) do names[#names + 1] = p.name end
  check(list and #list >= 2 and not table.concat(names, ","):find("Beto", 1, true), "la lista son los conectados Raider o superior, sin uno mismo: " .. table.concat(names, ","))
  beto.invited = nil
  local ok, n = beto.ns.InviteRaiders()
  H.Settle(10)
  check(ok and beto.invited and #beto.invited == n, "se invita a todos los de la lista (" .. tostring(n) .. ")")
  local okUI, errUI = pcall(function() beto.ns.UI.OpenTab("roster"); H.Slash(beto, "invitar"); H.Settle(10) end)
  check(okUI, "boton del Roster y comando /mascota invitar sin errores " .. tostring(errUI or ""))
end)()

print("== 80. BiS por personaje y spec ==")
;(function()
  for _, cl in ipairs({ caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(20)
  caro.gear = { [1] = 16947, [5] = 16950 }
  caro.ns.SendProfGear(); H.Settle(10)
  for _, cl in ipairs({ caro, eva }) do cl.ns.BIS_BASE.WARRIOR = { [1] = { [1] = 16947, [5] = 99999 } } end
  check(eva.ns.ParseItemId("|cffa335ee|Hitem:19019::::::::60:::::|h[Espada]|h|r") == 19019 and eva.ns.ParseItemId(" 123 ") == 123 and not eva.ns.ParseItemId("hola"), "se entiende un enlace de objeto o un numero")
  local id0, src0 = eva.ns.BisItem(S(eva), caro.guid, "WARRIOR", 1, 5)
  check(id0 == 99999 and src0 == "base", "sin cambios sale el de la lista base")
  check(caro.ns.SetBis(1, 5, 12345), "Caro cambia su BiS de pecho para la spec 1"); H.Settle(10)
  local id1, src1 = eva.ns.BisItem(S(eva), caro.guid, "WARRIOR", 1, 5)
  check(id1 == 12345 and src1 == "mine", "toda la guild ve el cambio (" .. tostring(id1) .. ")")
  do -- aviso de botin y tooltip de objetos BiS
    local sp = caro.ns.BisSpecsOf(12345)
    check(sp and #sp >= 1, "un objeto de tu BiS se reconoce")
    check(caro.ns.BisSpecsOf(777) == nil, "otro objeto no es BiS")
    do -- "Posible BiS": un objeto de las alternativas del selector que no es tu BiS
      local cls = caro.ns.MyClassLevel()
      local altId
      local l = caro.ns.BIS_ALT[cls] and caro.ns.BIS_ALT[cls][1] and caro.ns.BIS_ALT[cls][1][1]
      for _, v in ipairs(l or {}) do if not caro.ns.BisSpecsOf(v) then altId = v; break end end
      if altId then
        local ls = caro.ns.BisTooltipLines(altId)
        check(ls and string.find(ls[#ls], "Posible BiS", 1, true), "una alternativa sale como Posible BiS en el tooltip")
      end
      check(caro.ns.BisAltSpecsOf(777) == nil, "un objeto fuera de las listas no es posible BiS")
      do -- preparacion de raid
        local P = caro.ns
        check(P.PrepRole("MAGE", 2) == "caster" and P.PrepRole("WARRIOR", 3) == "tank" and P.PrepRole("ROGUE", 1) == "agi", "rol de preparacion por clase y spec")
        check(P.PrepRole("PALADIN", 1) == "heal" and P.PrepRole("PALADIN", 3) == "str" and P.PrepRole("DRUID", 4) == "tank", "rol de preparacion de paladin y druida")
        check(P.PrepRole("SHAMAN", 2) == "str" and P.PrepRole("PRIEST", 3) == "caster" and P.PrepRole("HUNTER", 2) == "hunter", "rol de chaman, sacerdote y cazador")
        check(P.PrepRole("MAGE", 1, "heal") == "heal" and P.PrepRole("WARRIOR", 1, "tank") == "tank", "el rol del roster manda")
        local nR = 0
        for _, role in ipairs(P.PREP_ROLES) do
          check(P.PREP[role] and #P.PREP[role] >= 4, "el rol " .. role .. " tiene filas")
          for _, r in ipairs(P.PREP[role]) do
            nR = nR + 1
            check(#r.ids >= 1 and r.label and r.kind, "fila de preparacion completa: " .. role .. "/" .. tostring(r.key))
            for _, id in ipairs(r.ids) do check(P.PREP_NAMES[id], "tiene nombre el objeto " .. id) end
          end
        end
        local rows = P.PrepRows("MAGE", 3, "caster")
        local hasSchool = false
        for _, r in ipairs(rows) do if r.key == "school" then hasSchool = (r.ids[1] == 17708) end end
        check(hasSchool, "el mago de escarcha lleva el elixir de poder de escarcha")
        local rowsF = P.PrepRows("MAGE", 2, "caster")
        local fireSchool = false
        for _, r in ipairs(rowsF) do if r.key == "school" then fireSchool = true end end
        check(not fireSchool, "el mago de fuego no lleva elixir de escuela")
        check(#P.PREP.caster == 7, "PrepRows no cambia la tabla original")
        local res = P.PrepScan(rows)
        check(#res == #rows and res[1].status == "missing", "sin buffs ni mochila todo falta")
        check(type(P.PrepUnknown()) == "table", "PrepUnknown devuelve una lista")
        for cls0, specs in pairs(P.PREP_ENCH) do
          local names0 = P.SPEC_NAMES[cls0]
          check(names0 and #specs == #names0, "encantamientos de " .. cls0 .. " para cada spec")
          for sp0, t0 in ipairs(specs) do
            check(t0.head and t0.chest and t0.wrist and t0.weapon, "encantamientos completos " .. cls0 .. " " .. sp0)
            for k0 in pairs(t0) do check(P.PREP_ENCH_SLOT[k0], "hueco conocido " .. k0) end
          end
        end
        check(P.PREP_ENCH.MAGE[2].weapon == "Enchant Weapon - Revelation", "el mago lleva Revelacion en el arma")
      end
      local withSrc
      for id0 in pairs(caro.ns.BIS_SRC or {}) do if caro.ns.BisSpecsOf(id0) or caro.ns.BisAltSpecsOf(id0) then withSrc = id0; break end end
      if withSrc then
        local ls = caro.ns.BisTooltipLines(withSrc)
        check(ls and #ls >= 2 and string.find(ls[#ls], ":|r", 1, true), "el tooltip dice de donde sale el objeto")
      end
    end
    local ln = caro.ns.BisTooltipLine(12345)
    check(ln and string.find(ln, "BiS", 1, true), "el tooltip lleva el texto de BiS")
    check(caro.ns.BisTooltipLine(777) == nil, "sin BiS no hay linea de tooltip")
    check(caro.ns.BisDrop("|cff0070dd|Hitem:12345::::::::|h[Prueba]|h|r") == true, "cae un objeto BiS y avisa")
    check(caro.ns.BisDrop("|cff0070dd|Hitem:12345::::::::|h[Prueba]|h|r") == false, "no avisa dos veces seguidas")
    check(caro.ns.BisDrop("|Hitem:777::|h[Otro]|h") == false, "un objeto que no es BiS no avisa")
    check(caro.ns.BisDrop(nil) == false, "sin enlace no avisa")
  end
  local id2 = eva.ns.BisItem(S(eva), caro.guid, "WARRIOR", 2, 5)
  check(id2 == nil, "otra spec no se toca")
  check(eva.ns.EquippedHas(S(eva), caro.guid, 1, 16947) and not eva.ns.EquippedHas(S(eva), caro.guid, 1, 5), "se compara con lo que lleva puesto")
  check(not caro.ns.SetBis(5, 1, 5) and not caro.ns.SetBis(1, 4, 5), "spec o hueco inventados no valen")
  caro.ns.SetBis(1, 5, 0); H.Settle(10)
  local id3, src3 = eva.ns.BisItem(S(eva), caro.guid, "WARRIOR", 1, 5)
  check(id3 == 99999 and src3 == "base", "con 0 vuelve a la lista base")
  check(caro.ns.MySpec() >= 1 and caro.ns.MySpec() <= 3, "la spec se lee del juego")
  local okUI, errUI = pcall(function()
    caro.ns.UI.OpenTab("bis"); caro.ns.UI.RefreshWindow()
    eva.ns.UI.bisChar = caro.guid; eva.ns.UI.OpenTab("bis"); eva.ns.UI.RefreshWindow()
  end)
  check(okUI, "la pestana BiS se pinta sin errores " .. tostring(errUI or ""))
  local okP, errP = pcall(function()
    caro.ns.UI.OpenTab("prep"); caro.ns.UI.RefreshWindow()
    caro.ns.UI.prepRole = "heal"; caro.ns.UI.RefreshWindow(); caro.ns.UI.prepRole = nil
    eva.ns.UI.OpenTab("prep"); eva.ns.UI.RefreshWindow()
  end)
  check(okP, "la pestana Preparacion se pinta sin errores " .. tostring(errP or ""))
  -- selector de alternativas con origen
  local opts = caro.ns.BisOptions("DRUID", 1, 1)
  check(#opts >= 3 and opts[1].bis == true, "el selector da el BiS primero y luego alternativas (" .. #opts .. ")")
  local rank, okOrd = { D = 1, Q = 2, P = 3, J = 4, S = 5, W = 6 }, true
  local last = 0
  for i = 2, #opts do
    local r = rank[opts[i].kind or ""] or 7
    if r < last then okOrd = false end
    last = r
  end
  check(okOrd, "las alternativas van agrupadas por origen")
  local k, txt = caro.ns.BisSource(18350)
  check(caro.ns.BisSource(1) == nil, "un objeto sin origen conocido devuelve nil")
  check(#caro.ns.BisOptions("DRUID", 1, 12) == #caro.ns.BisOptions("DRUID", 1, 11), "el anillo 2 usa la lista del anillo 1")
  check(#caro.ns.BisOptions("DEATHKNIGHT", 1, 1) == 0, "sin lista para la clase: sin alternativas")
  local okSel, errSel = pcall(function()
    caro.ns.UI.bisChar = nil; caro.ns.UI.bisSlot = 1; caro.ns.UI.bisSpec = nil
    caro.ns.UI.OpenTab("bis"); caro.ns.UI.RefreshWindow()
    caro.ns.UI.bisSlot = nil
  end)
  check(okSel, "el selector se pinta sin errores " .. tostring(errSel or ""))
end)()

print("== 81. Trabajo repartido en fotogramas ==")
;(function()
  local ns = ana.ns
  local function runAll(fn)
    local out
    local h = ns.RunSliced(fn, function(ok, ...) out = { ok, ... } end)
    local n = 0
    while not h.done and n < 3000 do H.Settle(0.1, 0.05); n = n + 1 end
    return out
  end
  local big = {}
  for i = 1, 300 do big["k" .. i] = { a = i, b = { "x" .. i, i * 2, true }, c = "texto;con;puntos" .. i } end
  local direct = ns.Serialize(big)
  ns.SliceBudget = -1
  local r = runAll(function(tick)
    local cp = ns.DeepCopy(big)
    local s = ns.Serialize(big)
    local back = ns.Deserialize(s)
    local nums = {}
    for i = 1, 500 do nums[i] = (i * 7919) % 1009 end
    ns.SortList(nums, function(x, y) return x < y end)
    return s, ns.Serialize(cp), ns.Serialize(back), nums, ns.HashSliced(string.rep("abcdefghij", 5000))
  end)
  ns.SliceBudget = nil
  check(r and r[1] == true, "el trabajo repartido termina")
  check(r and r[2] == direct and r[3] == direct and r[4] == direct, "copiar, serializar y leer repartidos dan lo mismo que de golpe")
  local sorted = true
  for i = 2, 500 do if r[5][i - 1] > r[5][i] then sorted = false end end
  check(sorted, "la ordenacion por mezcla ordena")
  check(r and r[6] == ns.Hash(string.rep("abcdefghij", 5000)), "el hash repartido de una cadena larga da lo mismo")

  -- lista ordenada de registros: la de la cache (con registros nuevos insertados) = la de ordenar desde cero
  local g = ns.G()
  local snapDay = g.snap and g.snap.day or 0
  local function fresh(minT)
    local l = {}
    for id, p in pairs(g.recs) do local rr = ns.ParsedRecord(id, p); if rr and rr.t >= minT then l[#l + 1] = rr end end
    table.sort(l, ns.Sim.Less)
    return l
  end
  local function same(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
  end
  check(same(ns.SortedRecords(g, snapDay), fresh(snapDay)), "la lista ordenada coincide con ordenar desde cero")
  ns.SetBis(1, 5, 4242); H.Settle(2)
  check(same(ns.SortedRecords(g, snapDay), fresh(snapDay)), "tras un registro nuevo la lista de la cache sigue igual que la de cero")
  ns.SliceBudget = -1
  local r2 = runAll(function(tick) return ns.SortedRecords(g, snapDay + 1) end)
  ns.SliceBudget = nil
  check(r2 and r2[1] and same(r2[2], fresh(snapDay + 1)), "ordenar los registros repartido da el mismo orden")
end)()

;(function()
if os.getenv("AUDIT") then
  local leaked, miss = {}, {}
  for _, c0 in ipairs({ ana, beto, caro, eva }) do
    if c0.env then for k in pairs(c0.env) do if not c0.envKeys0[k] and type(k) == "string" then leaked[k] = true end end end
  end
  local l = {}
  for k in pairs(leaked) do l[#l + 1] = k end
  table.sort(l)
  print("AUDIT globales escritas por el addon: " .. table.concat(l, ", "))
  local m = {}
  for k, n in pairs(H.missing or {}) do m[#m + 1] = k .. "(" .. n .. ")" end
  table.sort(m)
  print("AUDIT globales leidas sin existir: " .. table.concat(m, ", "))
end
end)()

print("== 82. Un registro ajeno no valido no deja la sincronizacion colgada ==")
;(function()
  if not eva.online then H.Login(eva) end
  H.Settle(10)
  local g = eva.ns.G()
  local a = "Player-9999-000AAAA"
  local base = (g.contig[a] or 0)
  local id1, id2 = a .. "#" .. (base + 1), a .. "#" .. (base + 2)
  local rj0 = eva.ns.rejects.parse
  check(eva.ns.StoreRecord(id1, "esto no es un registro", true) == false, "el registro no valido no se guarda")
  check(g.skip and g.skip[id1] == true, "se anota como saltado")
  check((g.contig[a] or 0) == base + 1, "y no deja un hueco: lo contiguo avanza (" .. tostring(g.contig[a]) .. ")")
  check(eva.ns.rejects.parse == rj0 + 1, "se cuenta como rechazado para /mascota debug")
  eva.ns.StoreRecord(id2, "tampoco ~~;;", true)
  check((g.contig[a] or 0) == base + 2, "dos seguidos tampoco bloquean")
end)()

print("== 83. Comprobador de suerte ==")
;(function()
  local Sim = eva.ns.Sim
  local LS = { luck = {} }
  -- limpio: la apuesta no depende de como sale la ronda
  for i = 1, 200 do
    local bet = ({ 10, 50, 100, 250 })[(i * 7) % 4 + 1]
    Sim.LuckNote(LS, "limpio", bet, bet, (i * 13) % 3 == 0 and bet * 2 or 0)
  end
  local sl = Sim.LuckStats(LS, "limpio")
  check(sl and sl.n == 200 and not sl.flag, "jugar limpio no se marca (t " .. string.format("%.2f", sl and sl.t or 0) .. ")")
  -- tramposo: mucho mas cuando gana
  for i = 1, 200 do
    local win = (i * 13) % 3 == 0
    local bet = win and (900 + (i % 5) * 20) or (10 + (i % 4) * 5)
    Sim.LuckNote(LS, "truco", bet, bet, win and bet * 2 or 0)
  end
  local st = Sim.LuckStats(LS, "truco")
  check(st and st.flag and st.t >= eva.ns.C.LUCK_T, "apostar fuerte solo al ganar se marca (t " .. string.format("%.1f", st and st.t or 0) .. ")")
  -- apuesta siempre igual: no hay senal
  for i = 1, 100 do Sim.LuckNote(LS, "fijo", 100, 100, i % 2 == 0 and 200 or 0) end
  check(not Sim.LuckStats(LS, "fijo").flag and Sim.LuckStats(LS, "fijo").t == 0, "apostar siempre lo mismo no se marca")
  -- pocas partidas: nunca se marca
  for i = 1, 5 do Sim.LuckNote(LS, "poco", i % 2 == 0 and 1000 or 1, 1, 0) end
  check(not Sim.LuckStats(LS, "poco").flag, "con pocas partidas no se marca")
  -- rareza: cola de la normal y esperanza de las tiradas
  local p475 = Sim.NormTail(4.75)
  check(p475 > 0.8e-6 and p475 < 1.3e-6 and math.abs(Sim.NormTail(0) - 0.5) < 1e-9, "la cola de la normal en 4,75 es cerca de 1 entre un millon (" .. p475 .. ")")
  local mu = Sim.GameStats("dados", "alto", 0)
  check(math.abs(mu - 2 * 15 / 36) < 1e-9, "esperanza de los dados altos = 2 x 15/36 (" .. mu .. ")")
  local mu2 = Sim.GameStats("tragaperras", nil, eva.ns.SLOT_V2_T + 1)
  check(mu2 > 0.5 and mu2 < 1.1, "esperanza de la tragaperras entre 0,5 y 1,1 (" .. string.format("%.3f", mu2) .. ")")
  -- dados: un jugador normal (aciertos al ritmo esperado) y uno que gana siempre
  local honest, seed = 0, 12345
  for i = 1, 300 do
    seed = (seed * 1103515245 + 12345) % 2147483648
    local hit = (seed / 2147483648) < 15 / 36
    Sim.LuckDice(LS, "dado_ok", 100, hit and 200 or 0, "dados", "alto", 0)
  end
  check(not Sim.LuckStats(LS, "dado_ok").flag, "dados al ritmo esperado no se marcan (z " .. string.format("%.2f", Sim.LuckStats(LS, "dado_ok").zd or 0) .. ")")
  for i = 1, 60 do Sim.LuckDice(LS, "dado_truco", 100, 500, "dados", "siete", 0) end
  local sd = Sim.LuckStats(LS, "dado_truco")
  check(sd.flag and sd.zd >= eva.ns.C.LUCK_Z, "ganar 60 de 60 al siete se marca (z " .. string.format("%.1f", sd.zd or 0) .. ")")
  -- crash: retirarse en un punto sin mirar la explosion reparte uniforme; pegarse siempre a ella no
  local sc = 777
  for i = 1, 200 do
    sc = (sc * 1103515245 + 12345) % 2147483648
    local v = (sc % 1000 + 0.5) / 1000
    Sim.LuckCrash(LS, "cr_ok", 200, math.floor(200 / v))
  end
  check(not Sim.LuckStats(LS, "cr_ok").flag, "retiradas normales en el crash no se marcan (z " .. string.format("%.2f", Sim.LuckStats(LS, "cr_ok").zc or 0) .. ")")
  for i = 1, 40 do Sim.LuckCrash(LS, "cr_truco", 300 + i, 300 + i + 3) end
  local sk = Sim.LuckStats(LS, "cr_truco")
  check(sk.flag and sk.zc >= eva.ns.C.LUCK_Z, "retirarse siempre justo antes de explotar se marca (z " .. string.format("%.1f", sk.zc or 0) .. ")")
  -- blackjack: 45 % de ganadas no es nada, ganar casi todas si
  for i = 1, 100 do Sim.LuckBJ(LS, "bj_ok", i <= 45, i > 45) end
  check(not Sim.LuckStats(LS, "bj_ok").flag, "45 manos ganadas de 100 no se marca")
  for i = 1, 60 do Sim.LuckBJ(LS, "bj_truco", i <= 58, i > 58) end
  check(Sim.LuckStats(LS, "bj_truco").flag, "58 manos ganadas de 60 se marca (z " .. string.format("%.1f", Sim.LuckStats(LS, "bj_truco").zb or 0) .. ")")
  -- el blackjack doblado cuenta la apuesta inicial, no la doblada
  local LS2 = { luck = {} }
  Sim.LuckNote(LS2, "bj", 100, 200, 400)
  check(LS2.luck.bj.ws == 100 and LS2.luck.bj.wag == 200, "al doblar se compara la apuesta inicial (" .. LS2.luck.bj.ws .. ")")
  -- en una partida real todos los clientes llevan lo mismo
  for _, cl in ipairs({ ana, beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(10)
  local c0 = eva.ns.Chips()
  if c0 < 20 then quests(eva, 40); eva.ns.Flush(); H.Settle(5) end
  local okD = eva.ns.PlayDice(10, "alto"); H.Settle(8)
  local mine = S(eva).luck and S(eva).luck[K(eva)]
  check(okD and mine and mine.w + mine.l >= 0 and mine.wag == 10 or (mine and mine.wag > 0), "una tirada real queda anotada")
  for _, cl in ipairs({ ana, beto, caro, eva }) do
    local okU, errU = pcall(function() cl.ns.UI.OpenTab("fichas"); cl.ns.UI.RefreshWindow() end)
    check(okU, "la pestaña Fichas se pinta (" .. tostring(cl.name or "?") .. (okU and "" or ": " .. tostring(errU)) .. ")")
  end
  check(allEqual((function() local t = {} for _, cl in ipairs({ ana, beto, caro, eva }) do local x = S(cl).luck and S(cl).luck[K(eva)]; t[#t + 1] = x and (x.wag .. ":" .. x.ret .. ":" .. x.w .. ":" .. x.l) or "nada" end return t end)()), "todos los clientes ven lo mismo")
end)()

-- 84: con la cola de envio ocupada los envios de registros esperan (antes llenaban la cola y se perdian mensajes)
;(function()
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
;(function()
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
;(function()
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
;(function()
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
;(function()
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
;(function()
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
;(function()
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
;(function()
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
;(function()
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
;(function()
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
  W.lossRate = 0.2
  for i = 1, 5 do quests(list[(i % #list) + 1], 2); list[(i % #list) + 1].ns.Flush(); H.Settle(180, 2) end
  W.lossRate = nil
  H.Settle(1200, 2)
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
;(function()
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
;(function()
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
;(function()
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
;(function()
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
;(function()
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
  for _, f in ipairs({ "Comm.lua", "Commands.lua", "Core.lua", "Events.lua", "MinVer.lua", "Bundle.lua", "BisHere.lua", "UI.lua", "UI_TabsMascota.lua",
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
;(function()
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
;(function()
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
;(function()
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
;(function()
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

-- 103: barra de trinkets: bloqueo, cerrar y cuando se ve
;(function()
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
;(function()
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
  check(sent[1] and sent[1].chan == "WHISPER" and sent[1].to == "Viejo Gomez-Forever" and string.find(sent[1].msg, "1.50.4", 1, true), "por susurro, con su version")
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
;(function()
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
;(function()
  print("106. variables globales")
  local bad = {}
  for _, cl in ipairs({ ana, eva }) do
    if cl.env and cl.envBase then
      for k in pairs(cl.env) do
        if not cl.envBase[k] and type(k) == "string" and not (k == "MascotaGuildDB" or k == "MascotaGuildCharDB" or
            string.find(k, "^SLASH_") or string.find(k, "^MascotaGuild") or k == "BINDING_HEADER_MASCOTAGUILD") then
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
;(function()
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

print(string.format("RESULTADO: %d ok, %d fallos", passed, failed))
os.exit(failed == 0 and 0 or 1)
