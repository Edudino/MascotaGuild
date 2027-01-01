-- Guild Helper - pestanas de la Mascota (inicio, aventuras, votos, cosmeticos, diario, historia) (sacadas de UI.lua; usan las piezas comunes de ns.UIK)
local ADDON, ns = ...
local K = ns.UIK
local function tr(es,en) return ns.lang=="en" and en or es end
local US = K.state -- estado de la ventana que cambia (apuesta elegida, ficha abierta...)
ns.UITabs = ns.UITabs or {}
local C, L, STATUS_TXT, UI, add, c, dayLabel = K.C, K.L, K.STATUS_TXT, K.UI, K.add, K.c, K.dayLabel
local displayStatus, floor, gap, header, intro, max, mult = K.displayStatus, K.floor, K.gap, K.header, K.intro, K.max, K.mult
local nm, para, pct, petName, plural, stageRange, stageText, tombRows = K.nm, K.para, K.pct, K.petName, K.plural, K.stageRange, K.stageText, K.tombRows

local function tabDiario(S, out)
  local pages = {}
  for _, e in ipairs(S.diary or {}) do if e.gen == S.gen then pages[#pages + 1] = e end end
  header(out, L("Diario de ") .. petName(S))
  if #pages == 0 then
    add(out, c("muted", L("Todavía no ha escrito nada. La primera página llega esta noche (al cambiar el día).")))
  end
  for i = #pages, max(1, #pages - 29), -1 do
    local e = pages[i]
    add(out, c("accent", dayLabel(e.day)) .. c("muted", "  ·  " .. e.pet))
    para(out, e.text)
  end
  -- diarios de las anteriores
  local tb = S.cemetery and S.cemetery[#S.cemetery]
  if S.epi then tb = S.epi.tomb end
  if tb and tb.diary and #tb.diary > 0 then
    gap(out); header(out, L("Últimas páginas de ") .. tb.name .. L(" (q.e.p.d.)"))
    for i = #tb.diary, max(1, #tb.diary - 2), -1 do
      local e = tb.diary[i]
      add(out, c("muted", dayLabel(e.day)))
      para(out, c("muted", e.text))
    end
  end
end

local function eventSection(S, out, inp)
  local now = GetServerTime()
  local list = ns.Sim.EventsAt(S, now)
  if #list == 0 then return end
  for _, key in ipairs(list) do
    local ev = ns.EVENTS[key]
    gap(out); header(out, ev.name)
    add(out, c("muted", ev.desc))
    if key == ns.Sim.EventsAt(S, now)[1] then
      local _, costume = ns.Sim.Costume(S, now)
      add(out, L("Hoy lleva puesto: ") .. c("pink", costume))
    end
    if key == "invierno" then
      if ns.EventDoneToday("advent") then add(out, c("muted", L("Ya has abierto el regalo de hoy. Mañana, otro.")))
      else add(out, L("Calendario de adviento: tu regalo de hoy está sin abrir."), L("Abrir regalo"), function() local ok, e = ns.EventAction("advent"); if not ok then ns.Print(e) end end, "success") end
    elseif key == "halloween" then
      if ns.EventDoneToday("trato") then add(out, c("muted", L("Ya has pedido truco o trato hoy.")))
      else add(out, L("¿Truco o trato? (caramelos en fichas... o un susto para ella)"), L("Truco o trato"), function() local ok, e = ns.EventAction("trato"); if not ok then ns.Print(e) end end, "primary") end
    elseif key == "solsticio" then
      if ns.EventDoneToday("hoguera") then add(out, c("muted", L("Ya habéis saltado la hoguera hoy.")))
      elseif S.stage > 0 and not S.rescue then add(out, L("Saltar la hoguera con ella: +40 XP y +10 fichas (15% de que se chamusque)."), L("Saltar"), function() local ok, e = ns.EventAction("hoguera"); if not ok then ns.Print(e) end end, "primary") end
    elseif key == "amor" then
      if S.crush then add(out, L("Hoy está enamorada de ") .. c("pink", nm(S.crush)) .. L(". *suspira*")) end
      if ns.EventDoneToday("carta") then add(out, c("muted", L("Ya has mandado tu carta de hoy.")))
      elseif inp then
        inp[#inp + 1] = { kind = "picker", label = L("Carta de amor anónima: elige a quién"), btn = L("Elegir"), placeholder = L("Elige a quién..."),
          options = function()
            local opts = {}
            for _, p in ipairs(ns.AddonPlayers()) do opts[#opts + 1] = { value = p.a, text = p.name, online = p.online } end
            return opts
          end,
          onSelect = function(o) US.loveTarget = o end,
          fn = function(o) US.loveTarget = o; ns.Print(L("Ahora escribe la carta para ") .. o.text .. L(" y pulsa Enviar.")) end }
        inp[#inp + 1] = { label = L("Tu carta (anónima, máx. 80 letras; saldrá en el diario)"), btn = L("Enviar"), fn = function(txt)
          local ok, e = ns.SendLetter(US.loveTarget and US.loveTarget.value, txt)
          if ok then ns.Print(L("Carta enviada. Nadie sabrá que has sido tú (shhh).")) else ns.Print(e) end
          return ok
        end }
      end
    elseif key == "nochevieja" then
      add(out, c("muted", L("A las 00:00 sale la ventana de las campanadas. Pulsa «¡Uva!» con cada campanada (una cada 3 s).")))
    elseif key == "reyes" then
      add(out, c("muted", L("Esta noche los Reyes han repasado el año. Mira el álbum en Historia.")))
    elseif key == "inocentes" then
      add(out, c("muted", L("Hoy no te creas ningún aviso a la primera.")))
    end
  end
end

local function confirmSacrifice(guild, gen, born)
  local function valid()
    local S = ns.S
    return US.win and US.win:IsShown() and US.currentTab == "inicio" and ns.AmOfficer()
      and not ns.GuildOnly() and guild and guild == ns.GuildKey() and S and not S.guildView
      and S.stage > 0 and S.gen == gen and S.start == born
  end
  if not valid() then return end
  local f = UI.sacrificeDialog
  if not f then
    f = CreateFrame("Frame", "MascotaGuildSacrifice", US.win, "BackdropTemplate")
    UI.sacrificeDialog = f
    f:SetSize(430, 226); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true); f:EnableMouse(true)
    K.panel(f, 32)
    local function line(y, color, text)
      local label = K.font(f, "GameFontHighlight", color)
      label:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -y); label:SetWidth(398)
      label:SetText(text)
      return label
    end
    line(10, K.palette.red, tr("Sacrificar mascota", "Sacrifice pet"))
    f.pet = line(46, K.palette.accent, "")
    line(70, K.palette.text, tr("La mascota morirá y aparecerá un huevo nuevo para toda la hermandad. No se puede deshacer.",
      "The pet will die and the whole guild will receive a new egg. This cannot be undone."))
    line(114, K.palette.text, tr("Escribe SACRIFICAR para confirmar.", "Type SACRIFICE to confirm."))
    local box = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    f.box = box
    K.panel(box, nil, K.palette.panel)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -136); box:SetSize(398, 28)
    box:SetAutoFocus(false); box:SetTextInsets(8, 8, 0, 0); box:SetFontObject(GameFontHighlight)
    box:SetScript("OnEscapePressed", function() f:Hide() end)
    box:SetScript("OnEnterPressed", function() box:ClearFocus() end)
    f:SetScript("OnHide", function() box:ClearFocus(); box:SetText("") end)
    local function typed() return box:GetText() == tr("SACRIFICAR", "SACRIFICE") end
    f.cancel = K.button(f, 112, 28, tr("Cancelar", "Cancel"), "ghost", function() f:Hide() end)
    f.cancel:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 16)
    f.go = K.button(f, 126, 28, tr("Sacrificar", "Sacrifice"), "danger", function()
      if not f:IsShown() or not typed() then return end
      local ok = f.valid() and ns.SacrificePet(f.guild, f.gen, f.born)
      f:Hide()
      if not ok then
        ns.Print(tr("No se pudo sacrificar la mascota. Comprueba tu rango, la generación y la sincronización.",
          "Could not sacrifice the pet. Check your rank, the generation and sync status."))
      end
    end)
    f.go:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 16)
    box:SetScript("OnTextChanged", function()
      f.go:SetEnabled(typed()); f.go:SetAlpha(typed() and 1 or 0.45)
    end)
    table.insert(UISpecialFrames, "MascotaGuildSacrifice")
  end
  f.valid, f.guild, f.gen, f.born = valid, guild, gen, born
  f.pet:SetText(petName(ns.S) .. L(" · generación ") .. gen)
  f.box:SetText(""); f.go:Disable(); f.go:SetAlpha(0.45)
  f:Show(); f.box:SetFocus()
end

local function tabEstado(S, out, inp)
  local st = displayStatus(S)
  local done=0
  for _,k in ipairs({"wowdle","grindr","cluewow"}) do if UI.CardStatus(k)~="Disponible" then done=done+1 end end
  add(out,c("accent",petName(S)).."   "..(S.stage==0 and "" or c((st=="enferma" or st=="agonizando") and "red" or "green",STATUS_TXT[st] or st)).."\n"..
    c("muted",stageText(S)..L(" · generación ")..S.gen).."\n"..L("Juegos diarios hechos: ")..done.."/3",
    (UI.todayOpen and "- " or "+ ")..L("Lo de hoy"),function() UI.todayOpen=not UI.todayOpen;UI.resetRaidScroll=true;UI.RefreshWindow() end,"ghost")
  out[#out].portrait=true
  UI.ModeChoice(out)
  if S.padrino then add(out, L("Padrino/Madrina del nombre: ") .. nm(S.padrino)) end
  local _, hi = stageRange(S)
  add(out, L("Experiencia: ") .. c("purple", floor(S.xp)) .. (hi and c("muted", " / " .. hi .. L(" para la siguiente fase")) or ""))
  if S.stage == 3 and not S.has60 then add(out, c("muted", L("Para ser legendaria alguien de la guild tiene que llegar a nivel 60."))) end
  if S.stage > 0 then
    for _,v in ipairs({{tr("Saciedad","Fullness"),S.H},{L("Felicidad "),S.F},{L("Aventura "),S.A}}) do
      out[#out+1]={text=v[1].."  "..pct(v[2]).."%",meter=v[2],tint=v[2]<30 and {1,.62,.34} or nil}
    end
  else
    add(out, c("muted", L("Es un huevo: no necesita comer. Ganad XP para que se abra.")))
  end
  gap(out); header(out, L("Cuidarla"))
  local me = ns.MyKey()
  add(out, L("Tus caricias de hoy: ") .. ((S.pets and S.pets[me]) or 0) .. "/" .. C.PETS_PER_DAY, L("Acariciar"), function() ns.Pet(); UI.RefreshWindow() end, "primary")
  if S.persona then
    local pd = ns.PERSONAS[S.persona]
    add(out, L("Personalidad: ") .. c("pink", pd.name) .. c("muted", "  -  " .. pd.effect))
  elseif S.stage < 2 then
    local best, key = -1, nil
    for _, k in ipairs(ns.PERSONA_ORDER) do
      local v = (S.pers and S.pers[k]) or 0
      if v > best then best, key = v, k end
    end
    add(out, L("Personalidad: ") .. c("muted", L("se decide cuando sea joven") .. ((best and best > 0) and (L(" (ahora va ganando: ") .. ns.PERSONAS[key].name .. ")") or "")))
  end
  if S.scars > 0 then add(out, L("Cicatrices de rescates: ") .. S.scars) end
  if S.trauma then add(out, c("muted", L("Trauma: la anterior murió de hambre, así que esta come más a menudo."))) end
  if S.equipped and not ns.Sim.Costume(S, GetServerTime()) then add(out, L("Lleva puesto: ") .. c("accent", ns.COSMETICS[S.equipped].name)) end
  if S.bdayUntil and S.t < S.bdayUntil then add(out, c("pink", L("¡Es su cumplemés! XP doble durante ") .. ns.FmtTime(S.bdayUntil - S.t))) end
  eventSection(S, out, inp)

  local now = GetServerTime()
  if S.rescue then
    local def = ns.RESCUES[S.rescue.idx]
    local parts = {}
    for _, k in ipairs(ns.KEYS) do
      if def.goal[k] then parts[#parts + 1] = k .. " " .. (S.rescue.prog[k] or 0) .. "/" .. def.goal[k] end
    end
    gap(out); header(out, L("¡Rescate!"))
    add(out, c("red", def.txt .. L(" - quedan ") .. ns.FmtTime(S.rescue.start + C.RESCUE_WINDOW - now)))
    add(out, L("Progreso: ") .. table.concat(parts, ", ") .. c("muted", L("  (q misiones, fi pesca, b jefes, z lugares, l niveles)")))
  elseif S.status == "enferma" and S.zeroSince then
    gap(out)
    add(out, c("red", L("Enferma: si no come, agonizará en ") .. ns.FmtTime(S.zeroSince + C.AGONY_AFTER - now)))
  end
  if S.cap then
    local def = ns.CAPRICHOS[S.cap.idx]
    gap(out); header(out, L("Capricho actual"))
    if S.cap.done then add(out, c("green", L("Cumplido: ")) .. def.txt)
    else add(out, def.txt .. c("muted", "  (" .. S.cap.prog .. "/" .. def.n .. ")")) end
  end
  if S.stage > 0 then
    local carrying, untilT = ns.Carrying()
    local wait, ban = ns.CarryWait(), ns.CarryBan()
    if carrying then
      add(out, c("ffff9940", L("La llevas contigo (modo valiente) ") .. ns.FmtTime(untilT - GetServerTime()) .. L(" más: XP doble. Si mueres (donde sea), 10% de que muera contigo y pierdes ") .. C.BRAVE_FINE .. L(" fichas.")),
        L("Soltarla"), function() ns.Carry(false) end, "ghost")
    elseif ban > 0 then
      add(out, c("ffff6060", L("Vetado: mataste a una mascota en modo valiente. Podrás llevarte otra en ") .. ns.FmtTime(ban) .. "."))
    elseif wait > 0 then
      add(out, c("muted", L("Modo valiente: podrás llevártela otra vez en ") .. ns.FmtTime(wait) .. L(" (máx. 1 h, una vez cada 4 h).")))
    else
      add(out, L("Modo valiente: llévala contigo 1 h (XP doble). Cada muerte tuya: 10% de que muera y pierdas ") .. C.BRAVE_FINE .. L(" fichas. Una vez cada 4 h."), L("Llevármela"), function()
        local ok, err = ns.Carry(true); if not ok then ns.Print(err) end
      end, "danger")
    end
  end
  if ns.PendingCount("q") + ns.PendingCount("fi") + ns.PendingCount("z") + ns.PendingCount("b") + ns.PendingCount("l") > 0 then
    add(out, c("muted", L("Tienes aportaciones pendientes (se envían cada 5 min).")), L("Enviar ya"), function() ns.Flush() end)
  end
  gap(out); header(out, L("Lo que lleváis con ella"))
  local cn = S.cnt
  add(out, table.concat({ plural(cn.q, L("misión"), "misiones"), plural(cn.l, "nivel", "niveles"), plural(cn.fi, "pez", "peces"),
    plural(cn.z, "lugar", "lugares"), plural(cn.b, "jefe", "jefes"), plural(cn.d, "muerte", "muertes"),
    plural(cn.cap, "capricho", "caprichos"), plural(cn.exp or 0, "aventura", "aventuras") }, " · "))
  if ns.AmOfficer() and not ns.GuildOnly() and not S.guildView and S.stage > 0 then
    local guild, gen, born = ns.GuildKey(), S.gen, S.start
    gap(out); header(out, tr("Oficiales", "Officers"))
    add(out, tr("Sacrificar a la mascota actual y empezar con un huevo nuevo.",
      "Sacrifice the current pet and start with a new egg."), tr("Sacrificar...", "Sacrifice..."),
      function() confirmSacrifice(guild, gen, born) end, "danger")
  end
end

local function tabAventuras(S, out, inp)
  local now = GetServerTime()
  local x = S.exp
  local me = ns.MyKey()
  intro(out,tr("Aventura en solitario · Combate en grupo por votación","Solo adventure · Vote to fight as a group"))
  local b = S.boss
  header(out, L("Jefes"))
  if b and b.state == "vote" then
    local def = ns.BOSSES[b.key]
    add(out, c("accent", nm(b.a) .. L(" quiere luchar contra ") .. def.name .. " (" .. def.diff .. ")") ..
      c("muted", "   ·   " .. b.yes .. L(" sí · ") .. b.no .. L(" no · quedan ") .. ns.FmtTime(b.t + C.BOSS_VOTE - now)))
    if not b.voters[me] then
      add(out, L("¿Luchamos? Empieza 2 min después de la votación."), L("Sí"), function() ns.VoteBoss(true); UI.RefreshWindow() end, "success",
        "No", function() ns.VoteBoss(false); UI.RefreshWindow() end, "danger")
    else add(out, c("muted", L("Ya has votado."))) end
  elseif b then
    add(out, c("muted", L("Cada turno (30 s) elige una acción. El jefe avisa un turno antes de su golpe fuerte: ¡defended!")))
    add(out, c("muted", L("Atacar quita vida · Curar la cura · Defender para el golpe · Animar multiplica el daño de quienes atacan.")))
  else
    local today = ns.Sim.DayIndex(now)
    local busy = (S.stage == 0 and L("Un huevo no puede luchar.")) or (S.rescue and L("Está agonizando.")) or (x and L("Está de aventura."))
      or (S.bossDay == today and L("Ya ha luchado hoy. Mañana más."))
    if busy then add(out, c("muted", busy)) end
    local locked={}
    local power = ns.Sim.PetPower(S)
    for _, key in ipairs(ns.BOSS_ORDER) do
      local def = ns.BOSSES[key]
      if def.event and not ns.Sim.EventActive(S, now, def.event) then def = nil end
      if def then
      local txt = c("white", def.name) .. c("muted", "   " .. def.diff .. " · +" .. def.xp .. " XP · +" .. def.chips .. L(" fichas a cada participante"))
      if (S.bossWins or {})[key] then txt = txt .. c("green", L("  ·  ganado ") .. S.bossWins[key] .. "x") end
      if S.stage < def.minStage then
        locked[#locked+1]={text=txt..c("muted","  ·  "..ns.STAGES[def.minStage])}
      elseif busy then add(out, txt)
      else
        add(out, txt, L("Proponer"), function() local ok, err = ns.ProposeBoss(key); if not ok then ns.Print(err) end end, def.lethal > 0 and "danger" or "primary")
      end
      end
    end
    if #locked>0 then
      add(out,tr("Jefes bloqueados","Locked bosses").." ("..#locked..")", UI.lockedBosses and "-" or "+",function() UI.lockedBosses=not UI.lockedBosses;UI.RefreshWindow() end)
      out[#out].fold=true
      if UI.lockedBosses then for _,d in ipairs(locked) do out[#out+1]=d end end
    end
    if S.stage > 0 then add(out, c("muted", L("Su fuerza ahora: ") .. floor(power + 0.5) .. L(". Sube al crecer y baja si tiene hambre o está triste. Contra Onyxia, si perdéis, puede morir."))) end
  end
  if S.bossLog and #S.bossLog > 0 then
    local parts = {}
    for i = #S.bossLog, max(1, #S.bossLog - 3), -1 do
      local l = S.bossLog[i]
      parts[#parts + 1] = ns.BOSSES[l.key].name .. (l.won and c("green", L(" ganado")) or c("red", L(" perdido")))
    end
    add(out, c("muted", L("Últimos: ")) .. table.concat(parts, c("muted", " · ")))
  end
  gap(out)
  header(out, L("Aventura actual"))
  if x and x.state == "away" then
    local tier = ns.ADVENTURES[x.tier]
    add(out, c("blue", petName(S) .. L(" está en ") .. x.dest) .. c("muted", L("  (aventura ") .. tier.name .. L(", la envió ") .. nm(x.a) .. ")"))
    add(out, L("Vuelve en ") .. c("white", ns.FmtTime(x.back - now)) .. L(". Puede volver con XP, herida... o no volver."))
  elseif x and x.state == "vote" then
    local tier = ns.ADVENTURES[x.tier]
    add(out, c("accent", nm(x.a) .. L(" propone ir a ") .. x.dest .. L(" (aventura ") .. tier.name .. ")"))
    add(out, L("Votos: ") .. c("green", x.yes .. L(" sí")) .. " · " .. c("red", x.no .. " no") .. c("muted", L("   ·   quedan ") .. ns.FmtTime(x.t + C.EXP_VOTE_WINDOW - now) ..
      L("   ·   hacen falta ") .. C.EXP_MIN_YES .. L(" sí y más sí que no")))
    if not x.voters[me] then
      add(out, L("¿La mandamos?"), L("Sí"), function() ns.VoteAdventure(true) end, "success", "No", function() ns.VoteAdventure(false) end, "danger")
    else
      add(out, c("muted", L("Ya has votado (") .. (x.votes[me] and L("sí") or "no") .. ")."))
    end
  else
    add(out, c("muted", L("La mascota está en casa.")))
  end

  -- apuestas a como vuelve
  if x then
    local closeT = (x.state == "away") and (x.back - C.BET_CLOSE) or (x.t + C.EXP_VOTE_WINDOW + ns.ADVENTURES[x.tier].dur - C.BET_CLOSE)
    gap(out); header(out, L("Apuesta: ¿cómo vuelve?"))
    local mine = x.bets and x.bets[me]
    local names = { bien = L("Vuelve bien"), herida = L("Vuelve herida"), muerta = L("No vuelve") }
    if mine then
      add(out, L("Has apostado ") .. c("accent", mine.amt .. L(" fichas")) .. L(" a ") .. c("white", names[mine.o]) .. " (x" .. mine.mult .. L(")  ->  si aciertas cobras ") .. c("green", floor(mine.amt * mine.mult)))
    elseif now >= closeT then
      add(out, c("muted", L("Apuestas cerradas.")))
    else
      local odds, prob = ns.Sim.BetOdds(S, x)
      inp[#inp + 1] = { label = L("Cuánto apuestas (ahora: ") .. US.casinoBet .. L(" fichas; tienes ") .. ns.Chips() .. ")", btn = L("Cambiar"), fn = function(txt)
        local n = floor(tonumber(txt) or 0)
        if n >= 1 and n <= C.MAX_BET then US.casinoBet = n; UI.RefreshWindow() else ns.Print(L("Entre 1 y ") .. C.MAX_BET .. ".") end
      end }
      add(out, c("muted", L("Una apuesta por persona. Cierran en ") .. ns.FmtTime(closeT - now) .. "."))
      for _, o in ipairs({ "bien", "herida", "muerta" }) do
        if odds[o] then
          local col = (o == "bien") and "green" or (o == "herida") and "ffff9940" or "red"
          add(out, c(col, names[o]) .. "   " .. c("white", mult(odds[o])) .. c("muted", "   (" .. prob[o] .. "%)  ·  " .. US.casinoBet .. " -> " .. floor(US.casinoBet * odds[o])),
            L("Apostar ") .. US.casinoBet, function()
              local ok, err = ns.BetAdventure(o, US.casinoBet)
              if ok then ns.Print(L("Apuesta hecha: ") .. US.casinoBet .. L(" fichas a '") .. names[o] .. "'.") else ns.Print(err) end
            end, o == "muerta" and "danger" or "primary")
        end
      end
    end
    local nb = 0
    for _ in pairs(x.bets or {}) do nb = nb + 1 end
    if nb > 0 then add(out, c("muted", nb .. (nb == 1 and L(" persona ha apostado.") or L(" personas han apostado.")))) end
  end

  gap(out); header(out, L("Mandarla de aventura"))
  local can = S.stage > 0 and not S.rescue and not x and not S.boss
  if S.stage == 0 then add(out, c("muted", L("Un huevo no puede ir de aventura.")))
  elseif S.rescue then add(out, c("red", L("Está agonizando: primero hay que rescatarla.")))
  elseif x then add(out, c("muted", L("Espera a que termine la aventura actual."))) end
  for _, key in ipairs(ns.ADVENTURE_ORDER) do
    local tier = ns.ADVENTURES[key]
    local death, hurt = ns.Sim.AdventureRisk(S, { tier = key })
    local txt = c("white", L("Aventura %s", tier.name)) .. c("muted", string.format(L("   %d min · +%d XP · %d%% herida · "), floor(tier.dur / 60), tier.xp, hurt)) ..
      c(death >= 10 and "red" or "ffff9940", death .. L("% muerte")) .. c("muted", " · +" .. tier.chips .. L(" fichas a quien vote sí"))
    if can then
      add(out, txt, L("Proponer"), function()
        local ok, err = ns.ProposeAdventure(key)
        if not ok then ns.Print(err) end
      end, key == "peligrosa" and "danger" or "primary")
    else
      add(out, txt)
    end
  end
  add(out, c("muted", L("El riesgo baja cuanto más mayor es, y sube si tiene hambre o está triste (barras por debajo de 30).")))

  gap(out); header(out, L("Últimas aventuras"))
  if #S.expLog == 0 then add(out, c("muted", L("Todavía ninguna."))) end
  for i = #S.expLog, 1, -1 do
    local e = S.expLog[i]
    local res = (e.result == "bien") and c("green", L("volvió bien (+") .. e.xp .. " XP)")
      or (e.result == "herida") and c("ffff9940", L("volvió herida (+") .. e.xp .. " XP)")
      or c("red", L("no volvió"))
    add(out, date("%d/%m %H:%M", e.t) .. "   " .. e.dest .. c("muted", " (" .. ns.ADVENTURES[e.tier].name .. ", " .. nm(e.a) .. ")") .. "  -  " .. res)
  end
end

local function tabVotos(S, out, inp)
  local now = GetServerTime()
  local e = S.elec
  local me = ns.MyKey()
  local officer = ns.AmOfficer()
  if e and not e.done then
    local left = C.MAX_VOTES - ((e.vcount and e.vcount[me]) or 0)
    header(out, L("Nombre de la generación ") .. S.gen)
    if not e.first then
      add(out, L("Aún no hay propuestas. Con el primer nombre empieza una votación de ") .. c("accent", floor(C.NAME_VOTE_WINDOW / 60) .. L(" minutos")) .. ".")
      add(out, c("muted", L("Si nadie propone nada en ") .. ns.FmtTime(e.start + C.NO_NAME_DEFAULT - now) .. L(", se elegirá un nombre al azar.")))
    else
      add(out, c("accent", L("¡Votación abierta! Quedan ") .. ns.FmtTime(e.first + C.NAME_VOTE_WINDOW - now)))
      add(out, c("muted", L("Puedes proponer ") .. C.MAX_PROPOSALS .. L(" nombres y te quedan ") .. left .. L(" votos.")))
    end
    inp[#inp + 1] = { label = L("Proponer nombre (2-16 letras)"), btn = L("Proponer"), fn = function(txt)
      local ok, res = ns.ProposeName(txt)
      if ok then ns.Print(L("Has propuesto: ") .. res) else ns.Print(L("Nombre no válido: ") .. tostring(res)) end
    end }
    if officer then add(out, c("muted", L("Eres oficial: puedes vetar nombres con el botón Vetar."))) end
    gap(out)
    local best = 0
    for _, p in ipairs(e.props) do best = max(best, e.votes[p.key] or 0) end
    for _, p in ipairs(e.props) do
      local v = e.votes[p.key] or 0
      if e.vetoed[p.key] then
        add(out, c("muted", p.name .. L("  (de ") .. nm(p.a) .. L(")  [vetado]")))
      else
        local txt = ((v > 0 and v == best) and c("accent", p.name) or c("white", p.name)) .. c("muted", L("  de ") .. nm(p.a)) .. "   " .. v .. (v == 1 and L(" voto") or L(" votos"))
        add(out, txt, left > 0 and L("Votar") or nil, function() ns.VoteName(p.name) end, "primary",
          officer and L("Vetar") or nil, function() ns.VetoName(p.name) end, "danger")
      end
    end
  else
    header(out, L("Nombre"))
    add(out, L("El nombre de ") .. c("accent", petName(S)) .. L(" ya está decidido."))
    gap(out); header(out, L("Banco de nombres para la próxima"))
    inp[#inp + 1] = { label = L("Guardar un nombre para la próxima mascota"), btn = L("Guardar"), fn = function(txt)
      local ok, res = ns.ProposeName(txt)
      if ok then ns.Print(L("Guardado en el banco: ") .. res) else ns.Print(L("Nombre no válido: ") .. tostring(res)) end
    end }
    for _, p in ipairs(S.bank) do
      add(out, p.name .. c("muted", L("  de ") .. nm(p.a)), officer and L("Vetar") or nil, function() ns.VetoName(p.name) end, "danger")
    end
    if #S.bank == 0 then add(out, c("muted", L("(vacío)"))) end
  end

  local epi = S.epi
  if epi then
    gap(out); header(out, L("Epitafio para ") .. epi.tomb.name)
    add(out, c("muted", L("Quedan ") .. ns.FmtTime(epi.deadline - now) .. L(". Una frase por persona y un voto.")))
    if not epi.authors[me] then
      inp[#inp + 1] = { label = L("Tu epitafio para ") .. epi.tomb.name, btn = L("Proponer"), fn = function(txt)
        if ns.ProposeEpitaph(txt) then ns.Print(L("Epitafio propuesto.")) end
      end }
    end
    local voted = epi.voted[me]
    for _, p in ipairs(epi.props) do
      add(out, "\"" .. p.text .. "\"" .. c("muted", "  - " .. nm(p.a) .. " · " .. (epi.votes[p.id] or 0)),
        not voted and L("Votar") or nil, function() ns.VoteEpitaph(p.id) end, "primary")
    end
    if #epi.props == 0 then add(out, c("muted", L("Nadie ha escrito un epitafio todavía."))) end
  end
end

local function tabCosmeticos(S, out)
  intro(out,tr("Se equipa lo más votado de los últimos 7 días.","Most votes in the last 7 days wins."))
  header(out, L("Lleva puesto"))
  add(out, S.equipped and (UI.AccTag(S.equipped) .. c("accent", ns.COSMETICS[S.equipped].name)) or c("muted", L("Nada")))
  add(out,L("Armario"),UI.lockedLooks and tr("Solo disponibles","Available") or tr("Ver bloqueados","Show locked"),function() UI.lockedLooks=not UI.lockedLooks;UI.RefreshWindow() end)
  out[#out].wide=true
  for _, key in ipairs(ns.COSMETIC_ORDER) do
    local def = ns.COSMETICS[key]
    if S.unlocked[key] then
      local n = (S.cosVotes and S.cosVotes[key]) or 0
      add(out, UI.AccTag(key) .. c("green", def.name) .. c("muted", "   " .. plural(n, "voto", "votos")), L("Votar"), function() ns.VoteCosmetic(key) end, "primary")
    elseif UI.lockedLooks then
      add(out, c("muted", def.name .. L("  ·  se desbloquea: ") .. string.lower(string.sub(def.how, 1, 1)) .. string.sub(def.how, 2)))
    end
  end
end

local function tabCementerio(S, out)
  header(out, L("Cementerio"))
  if S.epi then tombRows(out, S.epi.tomb, true) end
  for i = #S.cemetery, 1, -1 do tombRows(out, S.cemetery[i], false) end
  if not S.epi and #S.cemetery == 0 then add(out, c("muted", L("El cementerio está vacío. Que siga así..."))) end
end

local function tabAlbum(S, out)
  header(out, L("Álbum"))
  for i = #S.album, 1, -1 do
    local e = S.album[i]
    add(out, c("muted", date("%d/%m %H:%M", e.t)) .. "   " .. e.x)
  end
end

local function tabHistoria(S, out)
  add(out,"",L("Cementerio"),function() UI.historyGraves=true;UI.RefreshWindow() end,UI.historyGraves and "primary" or "ghost",
    L("Álbum"),function() UI.historyGraves=false;UI.RefreshWindow() end,not UI.historyGraves and "primary" or "ghost")
  if UI.historyGraves then tabCementerio(S,out) else tabAlbum(S,out) end
end

ns.UITabs.tabDiario = tabDiario
ns.UITabs.eventSection = eventSection
ns.UITabs.tabEstado = tabEstado
ns.UITabs.tabAventuras = tabAventuras
ns.UITabs.tabVotos = tabVotos
ns.UITabs.tabCosmeticos = tabCosmeticos
ns.UITabs.tabCementerio = tabCementerio
ns.UITabs.tabAlbum = tabAlbum
ns.UITabs.tabHistoria = tabHistoria
