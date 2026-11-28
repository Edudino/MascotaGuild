-- 01_mascota (sacado de run.lua en la 1.60.0)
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
e = S(beto).elec
names = {}
for _, p in ipairs(e.props) do names[#names + 1] = p.name end
check(#e.props == 4, "4 candidatos válidos (máx. 2 por persona, sin duplicados): " .. table.concat(names, ", "))
check(lastChat(caro, "Nombre no válido"), "rechaza nombres con números")

print("== 3. Eclosión ==")
quests(ana, 20); ana.ns.Flush()
H.Settle(10)
check(S(caro).stage == 1, "el huevo se abre en todos los clientes")
check(lastChat(caro, "huevo se ha abierto"), "aviso de eclosión en el chat de otro jugador")

print("== 4. Votación de 10 minutos y jugador nuevo que entra a mitad ==")
e0 = S(ana).elec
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
el = S(dani).elec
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
st = S(ana)
local sawSick, sawAgony = false, false
for _ = 1, 60 do
  H.Wait(3600, 3600)
  local s = S(ana)
  if s.status == "enferma" then sawSick = true end
  if s.rescue then sawAgony = true; break end
end
check(sawSick, "pasa por 'enferma'")
check(sawAgony, "entra en agonía con misión de rescate")
res = S(ana).rescue
def = ana.ns.RESCUES[res.idx]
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
s2 = S(ana)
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
g = ana.ns.G()
check(g.snap ~= nil and g.snap.day > 0, "Ana ha compactado los datos antiguos (snapshot)")
local bg = beto.ns.G()
check(bg.snap and bg.snap.hash == g.snap.hash, "Beto tiene el mismo snapshot")
nrec = 0; for _ in pairs(g.recs) do nrec = nrec + 1 end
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
died = false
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

