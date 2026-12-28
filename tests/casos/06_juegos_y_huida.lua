-- 06_juegos_y_huida (sacado de run.lua en la 1.60.0)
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
  H.Settle(5)
  if eva.ns.Chips() < 50 then quests(eva,20); eva.ns.Flush(); H.Settle(5) end
  local function waitDeal()
    local n = eva.ns
    local id = n.Me() .. "#" .. n.G().maxSeq[n.Me()]
    n.Recompute()
    for _ = 1, 100 do
      local active, last = n.MyBJ(), n.LastBJ()
      if active and active.id == id then return active end
      if last and last.id == id and Sim.BJPlay(last.seed, "", false).done then return nil, last end
      H.Settle(.25,.05)
    end
  end
  H.Advance(2)
  local okB, errB = eva.ns.BJStart(20)
  check(okB and eva.ns.BJPending() and not eva.ns.BJStart(20),"no se puede repartir dos veces seguidas")
  local g, closed = waitDeal()
  check(okB and not eva.ns.BJPending(), "se reparte una mano " .. tostring(errB or ""))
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
    check(closed ~= nil, "la mano se cerró al repartir (blackjack)")
  end
  -- esperar a que el registro de la mano llegue a todos antes de comparar
  for _ = 1, 10 do if allEqual(H.Hashes({ ana, beto, caro, eva })) then break end H.Settle(30, 2) end
  check(allEqual(H.Hashes({ ana, beto, caro, eva })), "todos ven el mismo resultado del blackjack")
  -- si no juegas, a los 5 min te plantas solo
  local okB2,g2b,closed2
  for _=1,10 do
    H.Advance(2)
    okB2=eva.ns.BJStart(10)
    if not okB2 then break end
    g2b,closed2=waitDeal()
    if g2b or not closed2 then break end
    H.Settle(3)
  end
  check(okB2 and g2b~=nil,"se obtiene una mano abierta para probar el tiempo de espera")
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

