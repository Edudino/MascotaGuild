-- 05_calendario_y_guild (sacado de run.lua en la 1.60.0)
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
    H.Wait(86400, 6 * 3600)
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
  eva.ns.UpdateRoster() -- las clases del escenario cambian tras el login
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

