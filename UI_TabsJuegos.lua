-- Guild Helper - pestanas de Juegos (jugar, torneo, fichas) (sacadas de UI.lua; usan las piezas comunes de ns.UIK)
local ADDON, ns = ...
local K = ns.UIK
local function tr(es,en) return ns.lang=="en" and en or es end
local US = K.state -- estado de la ventana que cambia (apuesta elegida, ficha abierta...)
ns.UITabs = ns.UITabs or {}
local C, DAYNAME, L, UI, add, c, floor = K.C, K.DAYNAME, K.L, K.UI, K.add, K.c, K.floor
local gap, header, intro, max, min, mult, nm = K.gap, K.header, K.intro, K.max, K.min, K.mult, K.nm

local function duelRows(S, out, me)
  local any = false
  local ids = {}
  for id in pairs(S.duels) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local d = S.duels[id]
    any = true
    if d.state == "pending" then
      local txt = c("white", nm(d.a)) .. L(" reta a ") .. c("white", nm(d.b)) .. L(" por ") .. c("accent", d.bet .. L(" fichas")) ..
        c("muted", L("   (caduca en ") .. ns.FmtTime(d.t + C.DR_ACCEPT - GetServerTime()) .. ")")
      if d.b == me and d.a ~= me then
        add(out, c("accent", L("¡TE RETAN!  ")) .. txt, L("Aceptar"), function() local ok, e = ns.AcceptDuel(id); if not ok then ns.Print(e) end end, "success")
      elseif d.a == me then
        add(out, txt, L("Cancelar"), function() local ok, e = ns.CancelDuel(id); if not ok then ns.Print(e) end end, "ghost")
      else add(out, txt) end
    else
      local last = d.rolls[#d.rolls]
      local txt = c("white", nm(d.a)) .. " vs " .. c("white", nm(d.b)) .. c("muted", "  ·  " .. (d.tour and "torneo" or (d.bet * 2 .. L(" en juego"))) .. "  ·  ") ..
        (last and (nm(last.a) .. L(" sacó ") .. c("accent", last.v) .. "  ·  ") or "") .. L("tira ") .. c("accent", nm(d.turn)) .. c("muted", " (1-" .. d.cur .. ")")
      if d.turn == me then add(out, c("green", L("¡TU TURNO!  ")) .. txt, L("¡TIRAR!"), function() ns.RollDuel(id) end, "primary")
      else add(out, txt) end
    end
  end
  if not any then add(out, c("muted", L("Sin duelos ahora. Elige a alguien arriba y pulsa Retar."))) end
end

local function tabTorneo(S, out)
  local me, now = ns.MyKey(), GetServerTime()
  local w = ns.Sim.WeekIndex(now)
  local ws = ns.Sim.WeekStart(w)
  local t = S.tour
  if t and t.week ~= w then t = nil end
  intro(out,tr("Lun–mié · Inscripción ","Mon–Wed · Entry ")..C.TOUR_FEE..L(" fichas")..tr(" · Sorteo el jueves · Final el domingo"," · Draw Thursday · Final Sunday"))
  add(out,c("muted",tr("Los duelos pendientes se resuelven a medianoche.","Unplayed duels resolve at midnight.")))
  header(out, L("Torneo de esta semana"))
  if not t or t.state == "signup" then
    local n = t and #t.players or 0
    local pot = t and t.pot or 0
    add(out, L("Inscritos: ") .. c("white", n .. "/" .. C.TOUR_MAX) .. L("   ·   bote: ") .. c("accent", pot .. L(" fichas")) ..
      c("muted", L("   ·   sorteo el jueves (") .. ns.FmtTime(max(0, ws + C.TOUR_DRAW - now)) .. ")"))
    add(out, c("muted", L("Premios: 70% para el campeón y 30% para el finalista. Hacen falta ") .. C.TOUR_MIN .. L(" jugadores.")))
    if now < ws + C.TOUR_DRAW then
      if t and t.inscr[me] then add(out, c("green", L("Estás apuntado. ¡Suerte!")))
      else add(out, L("¿Te apuntas?"), L("Apuntarme"), function() local ok, err = ns.TourSignup(); if not ok then ns.Print(err) end end, "primary") end
    end
    if t and n > 0 then
      local names = {}
      for _, a in ipairs(t.players) do names[#names + 1] = nm(a) end
      add(out, c("muted", table.concat(names, ", ")))
    end
  elseif t.state == "cancel" then
    add(out, c("muted", L("Esta semana no hubo jugadores suficientes. Se devolvieron las entradas.")))
  else
    add(out, c("white", #t.players .. L(" jugadores")) .. L("   ·   bote: ") .. c("accent", t.pot .. L(" fichas")))
    if t.state == "done" then
      add(out, c("accent", L("Campeón: ") .. nm(t.champ)) .. c("muted", " (+" .. (t.prize1 or 0) .. ")") ..
        (t.second and c("muted", L("   ·   finalista: ") .. nm(t.second) .. " (+" .. (t.prize2 or 0) .. ")") or ""))
    end
    local m = ns.MyTourMatch()
    if m and t.state == "running" then
      gap(out); header(out, L("Tu combate de hoy"))
      local rival = (m.a == me) and m.b or m.a
      local d = S.duels[m.id]
      if m.w then
        add(out, (m.w == me) and c("green", L("Ganaste: pasas de ronda.")) or c("red", L("Te eliminaron. Para la semana que viene.")))
      elseif not rival then
        add(out, c("green", L("Pasas sin jugar (no tienes rival).")))
      elseif d then
        local last = d.rolls[#d.rolls]
        local txt = L("Contra ") .. c("white", nm(rival)) .. c("muted", "  ·  ") .. (last and (nm(last.a) .. L(" sacó ") .. c("accent", last.v) .. "  ·  ") or "") ..
          L("tira ") .. c("accent", nm(d.turn)) .. c("muted", " (1-" .. d.cur .. ")")
        if d.turn == me then add(out, c("green", L("¡TU TURNO!  ")) .. txt, L("¡TIRAR!"), function() ns.RollDuel(m.id) end, "primary")
        else add(out, txt) end
      else
        local on = false
        for _, e in ipairs(ns.AddonPlayers(false)) do if e.a == rival and e.online then on = true end end
        local txt = L("Contra ") .. c("white", nm(rival)) .. (on and c("green", L("  (conectado)")) or c("muted", L("  (desconectado)"))) ..
          c("muted", L("  ·  se tira solo en ") .. ns.FmtTime(ns.Sim.TourRoundEnd(t, t.open) - now))
        if m.ready[me] then add(out, txt .. c("muted", L("  ·  esperando a tu rival")))
        else add(out, txt, L("Estoy listo"), function() local ok, err = ns.TourReady(); if not ok then ns.Print(err) end; UI.RefreshWindow() end, "success") end
      end
    end
    for r = 1, t.R do
      local label = (r == t.R) and "Final" or (r == t.R - 1) and L("Semifinales") or (L("Ronda ") .. r)
      gap(out); header(out, label .. " (" .. DAYNAME[ns.Sim.TourRoundDay(t, r)] .. ")")
      local round = t.rounds[r]
      if #round == 0 then add(out, c("muted", L("Por decidir."))) end
      for _, m2 in ipairs(round) do
        local A = nm(m2.a)
        local B = m2.b and nm(m2.b) or c("muted", L("(libre)"))
        local res
        if m2.w then res = c("green", nm(m2.w)) .. (m2.auto and c("muted", L(" (automático)")) or "") .. (m2.bye and c("muted", L(" (pasa sin jugar)")) or "")
        elseif S.duels[m2.id] then res = c("accent", L("jugando..."))
        else res = c("muted", "pendiente") end
        local mine = (m2.a == me or m2.b == me)
        add(out, (mine and c("accent", "> ") or "") .. A .. c("muted", " vs ") .. B .. c("muted", "   ->   ") .. res)
      end
    end
  end
  if S.tourLog and #S.tourLog > 0 then
    gap(out); header(out, L("Campeones"))
    for i = #S.tourLog, max(1, #S.tourLog - 5), -1 do
      local l = S.tourLog[i]
      add(out, c("muted", date("%d/%m", ns.Sim.WeekStart(l.week) + 6 * C.DAY)) .. "   " .. c("accent", nm(l.champ)) ..
        c("muted", "   " .. l.n .. L(" jugadores · bote de ") .. l.pot .. L(" fichas")))
    end
  end
end

local function tabJugar(S, out, inp)
  local me = ns.MyKey()
  if (ns.db.ui.game or "dr") ~= "dr" then
    add(out, c("accent", L("Bote común: ") .. ns.Sim.Pot(S) .. L(" fichas")) .. c("muted", L("   para quien saque tres Oros en la tragaperras apostando ") .. C.POT_MIN_BET .. L(" o más")))
    header(out, L("Actividad reciente"))
    if #S.feed == 0 then add(out, c("muted", L("Aún nadie ha jugado."))) end
    for i = #S.feed, max(1, #S.feed - 9), -1 do
      local f = S.feed[i]
      add(out, c("muted", date("%H:%M", f.t)) .. "   " .. f.x)
    end
    return
  end
  inp[#inp+1]={kind="picker",label="Deathroll   ·   "..tr("Saldo ","Balance ")..ns.Chips()..L(" fichas"),btn=L("Retar").." · "..US.casinoBet,
    placeholder = L("Elige a quién retar..."),
    options = function()
      local opts = {}
      for _, p in ipairs(ns.AddonPlayers()) do
        opts[#opts + 1] = { value = p.a, text = p.name, right = p.chips .. L(" fichas") .. (p.online and "" or L("  ·  desconectado")), online = p.online }
      end
      return opts
    end,
    fn = function(o)
      local ok, res = ns.Challenge(o.value, US.casinoBet)
      if ok then ns.Print(L("Has retado a ") .. nm(res) .. L(" por ") .. US.casinoBet .. L(" fichas.")) else ns.Print(res) end
    end }
  header(out, "Deathroll")
  duelRows(S, out, me)
  add(out, c("accent", L("Bote común: ") .. ns.Sim.Pot(S) .. L(" fichas")) .. c("muted", L("   para quien saque tres Oros en la tragaperras apostando ") .. C.POT_MIN_BET .. L(" o más")))
  gap(out); header(out, L("Actividad reciente"))
  if #S.feed == 0 then add(out, c("muted", L("Aún nadie ha jugado."))) end
  for i = #S.feed, max(1, #S.feed - 9), -1 do
    local f = S.feed[i]
    add(out, c("muted", date("%H:%M", f.t)) .. "   " .. f.x)
  end
end

local function tabFichas(S, out, inp)
  local me = ns.MyKey()
  local officer = ns.AmOfficer()
  local endT = ns.Sim.WeekStart(S.casinoWeek + 1)
  local pos, n = ns.ChipRank()
  intro(out, L("Gana la semana quien tenga más fichas. El lunes todos vuelven a ") .. C.CHIPS_START .. ".")
  header(out, L("Premio de la semana"))
  add(out,S.prize and c("accent",S.prize) or c("muted",L("Aún sin premio")),officer and (UI.editPrize and L("Cerrar") or L("Editar")) or nil,function() UI.editPrize=not UI.editPrize;UI.RefreshWindow() end,"ghost")
  add(out, L("Acaba el ") .. c("white", date(L("%d/%m a las %H:%M"), endT)) .. c("muted", L("   (quedan ") .. ns.FmtTime(endT - GetServerTime()) .. ")"))
  add(out, L("Tienes ") .. c("accent", ns.Chips() .. L(" fichas")) .. L(" y vas ") .. c("white", ns.Ord(pos)) .. c("muted", L(" de ") .. n))
  local lastT = S.tourLog and S.tourLog[#S.tourLog]
  if lastT and lastT.week >= S.casinoWeek - 1 then
    add(out, c("accent", L("Campeón del deathroll: ")) .. c("white", nm(lastT.champ)) .. c("muted", lastT.week == S.casinoWeek and L("  (esta semana)") or L("  (la semana pasada)")))
  end
  gap(out); header(out, L("Cómo ganar fichas"))
  add(out, c("white", "+" .. C.CHIPS_DAILY) .. L("   cada día que juegas"))
  add(out, c("white", "+1") .. L("   por cada ") .. C.CHIPS_PER_XP .. L(" XP que das a la mascota (misiones, niveles, pesca, jefes...)"))
  add(out, c("white", "+" .. C.CAP_CHIPS) .. L("   si ayudas a cumplir un capricho"))
  add(out, c("white", "+" .. C.RESCUE_CHIPS) .. L("   si ayudas a rescatarla cuando agoniza"))
  add(out, c("white", "+10 / 25 / 60") .. L("   si votaste sí y vuelve bien de una aventura"))
  add(out, c("white", L("x1,1 a ") .. mult(C.BET_MAX_ODDS)) .. L("   si aciertas cómo vuelve de una aventura"))
  add(out, c("white", L("+20 a +120")) .. L("   si resuelves el Wowdle del día"))
  add(out, c("white", L("+10 a +50")) .. L("   si participas en un combate contra un jefe y ganáis"))
  add(out, c("white", L("Logros")) .. L("   cada logro da 1 ficha por cada ") .. C.CHIPS_PER_XP .. " XP")
  add(out, c("white", "Casino") .. L("   tragaperras, dados, crash, deathroll, torneo y el bote común"))
  gap(out); header(out, L("Ranking de la semana"))
  local list = {}
  for a, v in pairs(S.chips) do if ns.PlayerInGuild(a) then list[#list + 1] = { a = a, v = v } end end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.a < y.a end)
  if #list == 0 then add(out, c("muted", L("Nadie tiene fichas todavía esta semana."))) end
  local medal = { "accent", "ffd9d9e6", "ffd99a59" }
  for i = 1, min(10, #list) do
    local name = nm(list[i].a)
    if list[i].a == me then name = name .. L(" (tú)") end
    add(out, c(medal[i] or "white", i .. ".  " .. name) .. "   " .. c("accent", list[i].v .. L(" fichas")) ..
      ((i == 1 and S.prize) and c("muted", L("   (se lleva el premio si acaba así)")) or ""))
  end
  gap(out); header(out, L("Ganadores anteriores"))
  if #S.seasons == 0 then add(out, c("muted", L("Todavía no ha terminado ninguna semana."))) end
  for i = #S.seasons, 1, -1 do
    local se = S.seasons[i]
    local names = {}
    for j, a in ipairs(se.winners) do names[j] = nm(a) end
    local txt = c("muted", L("Semana del ") .. date("%d/%m", ns.Sim.WeekStart(se.week)) .. ":  ") .. c("accent", table.concat(names, L(" y "))) ..
      c("muted", " · " .. se.chips .. L(" fichas")) .. (se.prize and (" · " .. se.prize) or "") ..
      (se.delivered and c("green", L("  ·  premio entregado")) or (se.prize and c("red", L("  ·  premio pendiente")) or ""))
    if officer and se.prize and not se.delivered then
      local wk = se.week
      add(out, txt, L("Entregado"), function() ns.MarkDelivered(wk) end, "success")
      add(out, c("muted", L("   ¿No hay premio para esta semana?")), L("Quitar premio"), function()
        local ok, err = ns.ClearPrize(wk)
        if not ok and err then ns.Print(err) end
        UI.RefreshWindow()
      end, "danger")
    else
      add(out, txt)
    end
  end
  if officer and S.prize then
    add(out, c("muted", L("Oficiales: el premio se borra solo al empezar la semana. También puedes quitarlo ahora.")), L("Quitar premio"), function()
      local ok, err = ns.ClearPrize()
      if not ok and err then ns.Print(err) end
      UI.RefreshWindow()
    end, "danger")
  end
  if officer then
    if UI.editPrize then inp[#inp + 1] = { label = L("Oficiales: premio de esta semana (p. ej. 500 de oro, una montura...)"), btn = L("Poner premio"), fn = function(txt)
      local ok, res = ns.SetPrize(txt)
      if ok then ns.Print(L("Premio de la semana: ") .. res) else ns.Print(res) end
    end } end
    -- comprobador de suerte (solo oficiales)
    gap(out); header(out, L("Comprobador de suerte (oficiales)"))
    add(out, c("muted", L("Marca a quien apuesta mucho más cuando gana que cuando pierde, o tiene resultados que por pura suerte saldrían una vez entre un millón (ganar demasiado en dados y tragaperras, retirarse siempre justo antes de que explote el crash, ganar demasiadas manos de blackjack). Solo cuenta desde esta versión. Es una pista, no una prueba.")))
    local function oneIn(p)
      if not p or p <= 0 then return L("menos de 1 entre mil millones") end
      local n = 1 / p
      if n >= 1e9 then return L("menos de 1 entre mil millones") end
      if n >= 1e6 then return L("1 entre ") .. string.format("%.1f", n / 1e6) .. L(" millones") end
      return L("1 entre ") .. floor(n + 0.5)
    end
    local why = {
      bet = function(st) return L("apuesta mucho más al ganar (t ") .. string.format("%.1f", st.t) .. ")" end,
      zd = function(st) return L("gana demasiado en dados y tragaperras (") .. oneIn(ns.Sim.NormTail(st.zd)) .. ")" end,
      zc = function(st) return L("se retira siempre justo antes del crash (") .. oneIn(ns.Sim.NormTail(st.zc)) .. ")" end,
      zb = function(st) return L("gana demasiadas manos de blackjack (") .. oneIn(ns.Sim.NormTail(st.zb)) .. ")" end,
    }
    local rows = {}
    for a2 in pairs(S.luck or {}) do
      local st = ns.Sim.LuckStats(S, a2)
      if st and st.n > 0 then st.a = a2; rows[#rows + 1] = st end
    end
    table.sort(rows, function(x, y)
      if x.flag ~= y.flag then return x.flag end
      local px, py = x.p or 1, y.p or 1
      if px ~= py then return px < py end
      if x.t ~= y.t then return x.t > y.t end
      return x.a < y.a
    end)
    if #rows == 0 then add(out, c("muted", L("Todavía no hay partidas registradas."))) end
    for i = 1, min(12, #rows) do
      local st = rows[i]
      local rtp = st.wag > 0 and floor(st.ret * 100 / st.wag + 0.5) or 0
      add(out, c(st.flag and "red" or "white", nm(st.a)) .. c("muted", "   " .. st.n .. L(" partidas · apuesta media al ganar ") ..
        floor((st.avgW or 0) + 0.5) .. L(" / al perder ") .. floor((st.avgL or 0) + 0.5) .. L(" · devuelve el ") .. rtp .. "%"))
      if st.flag then
        local parts = {}
        for _, k in ipairs(st.reasons) do parts[#parts + 1] = why[k](st) end
        add(out, c("red", L("   SOSPECHOSO: ")) .. c("muted", table.concat(parts, "; ")))
      elseif st.p and st.zmax >= 3 then
        add(out, c("muted", L("   mucha suerte, pero dentro de lo posible (") .. oneIn(st.p) .. ")"))
      end
    end
  end
end

ns.UITabs.duelRows = duelRows
ns.UITabs.tabTorneo = tabTorneo
ns.UITabs.tabJugar = tabJugar
ns.UITabs.tabFichas = tabFichas

-- (1.60.0) mas pestanas sacadas de UI.lua: usan las piezas comunes de ns.UIK
local C, L, RANKS, UI, add, c, caretakerToday, charName = K.C, K.L, K.RANKS, K.UI, K.add, K.c, K.caretakerToday, K.charName
local classColor, floor, gap, header, intro, min, nm, paintWordle = K.classColor, K.floor, K.gap, K.header, K.intro, K.min, K.nm, K.paintWordle
local rankList, sfx, sortedFrom = K.rankList, K.sfx, K.sortedFrom

local function tabRanking(S, out)
  local me = ns.MyKey()
  local def
  for _, rk in ipairs(RANKS) do if rk.key == US.rankKind then def = rk end end
  def = def or RANKS[1]
  if def.key == "xp" then
    local who, xp = caretakerToday(S)
    header(out, L("Cuidador del día"))
    if who then add(out, c("accent", nm(who)) .. c("muted", "  ·  " .. floor(xp) .. L(" XP hoy")))
    else add(out, c("muted", L("Hoy nadie ha cuidado aún de la mascota."))) end
    gap(out); header(out, L("Hoy"))
    rankList(out, sortedFrom(S.today, me, nm), "XP", me)
    local week = {}
    for _, day in pairs(S.week or {}) do for a, v in pairs(day) do week[a] = (week[a] or 0) + v end end
    gap(out); header(out, L("Últimos 7 días"))
    rankList(out, sortedFrom(week, me, nm), "XP", me)
    gap(out); header(out, L("Desde que nació"))
    rankList(out, sortedFrom(S.contrib, me, nm), "XP", me)
  elseif def.key == "fichas" then
    intro(out, L("Fichas de esta semana. El lunes todos vuelven a ") .. C.CHIPS_START .. L(" (el premio está en Juegos > Fichas y premio)."))
    header(out, L("Esta semana"))
    local list = {}
    for a, v in pairs(S.chips or {}) do list[#list + 1] = { a = a, v = v, name = nm(a), me = ns.SamePlayer(a, me) } end
    table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.name < y.name end)
    rankList(out, list, L("fichas"), me)
  elseif def.key == "logros" then
    intro(out, L("Logros conseguidos por cada jugador (y la XP que han dado a las mascotas)."))
    header(out, L("Logros"))
    local list = {}
    for a, got in pairs(S.ach or {}) do
      local n, pts = 0, 0
      for k in pairs(got) do n = n + 1; pts = pts + ((ns.ACH[k] and ns.ACH[k].xp) or 0) end
      if n > 0 then list[#list + 1] = { a = a, v = n, pts = pts, name = nm(a), me = ns.SamePlayer(a, me) } end
    end
    table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end if x.pts ~= y.pts then return x.pts > y.pts end return x.name < y.name end)
    for _, e in ipairs(list) do e.v = e.v .. c("muted", L(" logros  ·  ") .. e.pts .. " XP") end
    rankList(out, list, "", me)
  elseif def.key == "equipo" then
    intro(out, L("Nivel medio del equipo de cada personaje (de quienes tienen el addon)."))
    header(out, L("Equipo"))
    local list = {}
    for ch, e in pairs(S.gear or {}) do
      local avg = tonumber(ns.GearAvg(e.s))
      if avg and avg > 0 then list[#list + 1] = { ch = ch, v = avg, name = classColor(S.roster and S.roster[ch] and S.roster[ch].class, charName(S, ch)), sort = charName(S, ch), me = ch == ns.Me() } end
    end
    table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.sort < y.sort end)
    rankList(out, list, L("de nivel medio"), me)
  else
    intro(out, def.intro .. L(" Cuenta desde que tienes el addon."))
    header(out, def.label)
    rankList(out, sortedFrom(S.ps, me, nm, function(ps) return ps[def.stat] end), def.unit, me)
  end
end

local function tabWowdle(S, out, inp)
  local w, word = ns.WordleState()
  if not w then return end
  local num = ns.WordleNumber(w.day)
  if not w.done then
    inp[#inp+1]={label="Wowdle #"..num.."   ·   "..#word..tr(" letras   ·   Intento "," letters   ·   Try ")..(#w.guesses+1).."/"..ns.WOWDLE_TRIES,
      btn = L("Comprobar"), maxLetters = #word,
      onChange = function(txt) US.wTyped = ns.WordleNorm(txt); paintWordle() end,
      fn = function(txt)
        local ok, res = ns.WordleGuess(txt)
        if not ok then ns.Print(res); return end
        US.wTyped = ""
        local w2 = ns.WordleState()
        if w2.done then
          if w2.won then
            ns.Print(L("¡Wowdle #") .. num .. L(" resuelto en ") .. #w2.guesses .. "/" .. ns.WOWDLE_TRIES .. "! +" .. ns.WOWDLE_CHIPS * (7 - #w2.guesses) .. L(" fichas."))
            sfx("win"); UI.Bounce()
          else
            ns.Print("Wowdle #" .. num .. L(": no lo has sacado. Era ") .. word .. ".")
          end
        end
        UI.RefreshWindow()
      end }
  end
  if w.done then header(out, "Wowdle #" .. num) end
  if w.done then
    if w.won then add(out, c("green", L("¡Resuelto en ") .. #w.guesses .. "/" .. ns.WOWDLE_TRIES .. "!") .. L("   La palabra era ") .. c("white", word) .. c("muted", L(".   Mañana, otra.")))
    else add(out, c("red", L("Hoy no ha habido suerte.")) .. L("   La palabra era ") .. c("white", word) .. c("muted", L(".   Mañana, otra."))) end
  else
    add(out, c("green", L("Verde")) .. L(": letra en su sitio  ·  ") .. c("ffccaa2e", L("Amarilla")) .. L(": está pero en otro sitio  ·  ") .. c("muted", L("Gris: no está")))
    add(out, c("muted", L("Premio: ") .. ns.WOWDLE_CHIPS * 6 .. L(" fichas a la primera, ") .. ns.WOWDLE_CHIPS .. L(" a la sexta. Una partida al día por cuenta.")))
  end
  gap(out); header(out, L("Hoy en la guild"))
  local today = S.wdl[w.day] or {}
  local list = {}
  for a, att in pairs(today) do if ns.PlayerInGuild(a) then list[#list + 1] = { a = a, att = att } end end
  table.sort(list, function(x, y)
    local ax, ay = (x.att == 0) and 99 or x.att, (y.att == 0) and 99 or y.att
    if ax ~= ay then return ax < ay end
    return x.a < y.a
  end)
  if #list == 0 then add(out, c("muted", L("Nadie lo ha jugado todavía. ¡Sé el primero!"))) end
  for _, e in ipairs(list) do
    add(out, nm(e.a) .. "   " .. ((e.att > 0) and c("green", e.att .. "/" .. ns.WOWDLE_TRIES) or c("red", "X/" .. ns.WOWDLE_TRIES)))
  end
  gap(out); header(out, L("Ranking de la semana"))
  add(out, c("muted", L("Cada día acertado suma 7 puntos menos los intentos que gastes.")))
  local pts = {}
  for day, d in pairs(S.wdl) do
    if day > w.day - 7 then
      for a, att in pairs(d) do pts[a] = (pts[a] or 0) + ((att > 0) and (7 - att) or 0) end
    end
  end
  local rk = {}
  for a, p in pairs(pts) do if ns.PlayerInGuild(a) then rk[#rk + 1] = { a = a, p = p } end end
  table.sort(rk, function(x, y) if x.p ~= y.p then return x.p > y.p end return x.a < y.a end)
  if #rk == 0 then add(out, c("muted", L("Sin partidas esta semana."))) end
  for i = 1, min(10, #rk) do add(out, i .. ".  " .. nm(rk[i].a) .. "   " .. c("accent", rk[i].p .. L(" puntos"))) end
end

ns.UITabs.tabRanking = tabRanking
ns.UITabs.tabWowdle = tabWowdle
