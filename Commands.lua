-- Guild Helper - comandos
local ADDON, ns = ...

local HELP = {
  "|cffffcc00/mascota|r - abre o cierra la ventana",
  "|cffffcc00/mascota nombre <Nombre>|r - propone un nombre (o lo guarda para la próxima)",
  "|cffffcc00/mascota votar <Nombre>|r - vota un nombre (3 votos por persona)",
  "|cffffcc00/mascota epitafio <frase>|r - propone el epitafio de la última mascota muerta",
  "|cffffcc00/mascota acariciar|r - le das mimos (también con clic en la mascota)",
  "|cffffcc00/mascota llevar|r / |cffffcc00soltar|r - modo valiente (1 h, una vez cada 4 h)",
  "|cffffcc00/mascota aventura facil|media|peligrosa|r - propone mandarla de aventura",
  "|cffffcc00/mascota si|r / |cffffcc00no|r - vota la aventura propuesta",
  "|cffffcc00/mascota dados <apuesta> alto|bajo|siete|r · |cffffcc00/mascota tragaperras <apuesta>|r",
  "|cffffcc00/mascota reto <Nombre Apellido> <apuesta>|r · |cffffcc00aceptar|r · |cffffcc00tirar|r · |cffffcc00cancelar|r - deathroll",
  "|cffffcc00/mascota jefe hogger|vancleef|lich|onyxia|r - propone un combate · |cffffcc00/mascota jefe si|no|r - vota",
  "|cffffcc00/mascota luchar atacar|curar|defender|animar|r - tu acción en el turno",
  "|cffffcc00/mascota torneo|r - te apunta al torneo semanal de deathroll · |cffffcc00/mascota torneo listo|r - tu combate de hoy",
  "|cffffcc00/mascota wowdle <palabra>|r - juega al Wowdle del día (o ábrelo sin palabra)",
  "|cffffcc00/mascota fichas|r - tus fichas",
  "|cffffcc00/mascota apodo <nombre>|r - tu nombre visible (una vez al día)",
  "|cffffcc00/mascota apostar bien|herida|muerta <fichas>|r - apuesta a cómo vuelve de la aventura",
  "|cffffcc00/mascota estado|r - resumen en el chat",
  "|cffffcc00/mascota minimizar|r / |cffffcc00desplegar|r - mascota en icono pequeño",
  "|cffffcc00/mascota mostrar|r - muestra u oculta el marco pequeño",
  "|cffffcc00/mascota tamaño ventana 120|r · |cffffcc00/mascota tamaño mascota 80|r - en % (60-160)",
  "|cffffcc00/mascota reset|r - vuelve al tamaño y posición iniciales",
  "|cffffcc00/mascota sync|r - fuerza la sincronización con la guild",
  "Oficiales: |cffffcc00/mascota vetar <Nombre>|r · |cffffcc00/mascota frase <texto>|r",
  "Oficiales: |cffffcc00/mascota premio <texto>|r (premio semanal del casino) · |cffffcc00/mascota entregado|r",
}

local function status()
  local S = ns.S
  if not S then ns.Print("Aún no hay datos de la mascota (¿estás en una guild?).") return end
  local name = S.name or "(sin nombre)"
  ns.Print(name .. " · gen. " .. S.gen .. " · " .. (ns.STAGES[S.stage] or "?") .. " · " .. S.status ..
    " · XP " .. math.floor(S.xp))
  if S.stage > 0 then
    ns.Print(string.format("Hambre %d · Felicidad %d · Aventura %d", math.floor(S.H + 0.5), math.floor(S.F + 0.5), math.floor(S.A + 0.5)))
  end
end

SLASH_MASCOTAGUILD1 = "/mascota"
SLASH_MASCOTAGUILD2 = "/mguild"
SLASH_MASCOTAGUILD3 = "/guildhelper"
SlashCmdList["MASCOTAGUILD"] = function(msg)
  msg = ns.Trim(msg or "")
  local cmd, rest = string.match(msg, "^(%S+)%s*(.*)$")
  cmd = cmd and string.lower(cmd) or ""
  if not ns.started then ns.Print("El addon aún se está cargando.") return end
  if cmd == "" then
    ns.UI.Toggle()
  elseif cmd == "ayuda" or cmd == "help" then
    for _, l in ipairs(HELP) do ns.Print(l) end
  elseif cmd == "nombre" then
    local ok, res = ns.ProposeName(rest)
    if ok then ns.Print("Has propuesto el nombre: " .. res) else ns.Print("Nombre no válido: " .. tostring(res)) end
  elseif cmd == "votar" then
    local ok, res = ns.VoteName(rest)
    if ok then ns.Print("Has votado por: " .. res) else ns.Print("Nombre no válido.") end
  elseif cmd == "vetar" then
    if not ns.AmOfficer() then ns.Print("Solo los oficiales pueden vetar nombres.") return end
    local ok, res = ns.VetoName(rest)
    if ok then ns.Print("Has vetado: " .. res) end
  elseif cmd == "epitafio" then
    if not (ns.S and ns.S.epi) then ns.Print("Ahora mismo no hay ningún funeral.") return end
    if ns.ProposeEpitaph(rest) then ns.Print("Epitafio propuesto.") end
  elseif cmd == "frase" then
    if not ns.AmOfficer() then ns.Print("Solo los oficiales pueden añadir frases.") return end
    if ns.AddPhrase(rest) then ns.Print("Frase añadida.") end
  elseif cmd == "acariciar" then
    ns.Pet()
  elseif cmd == "llevar" then
    local ok, err = ns.Carry(true)
    if ok then ns.Print("Te llevas a la mascota durante 1 hora (XP doble). Si mueres, 10% de que muera contigo y pierdas " .. ns.C.BRAVE_FINE .. " fichas.") else ns.Print(err) end
  elseif cmd == "soltar" then
    ns.Carry(false); ns.Print("Has dejado a la mascota a salvo.")
  elseif cmd == "aventura" then
    local tier = string.lower(rest or "")
    if tier == "fácil" then tier = "facil" end
    local ok, err = ns.ProposeAdventure(tier)
    if ok then ns.Print("Has propuesto la aventura. Los demás tienen 3 minutos para votar.") else ns.Print(err) end
  elseif cmd == "si" or cmd == "sí" or cmd == "no" then
    if ns.VoteAdventure(cmd ~= "no") then ns.Print("Voto registrado.") else ns.Print("No hay ninguna aventura en votación.") end
  elseif cmd == "regalo" or cmd == "trato" or cmd == "hoguera" then
    local kind = (cmd == "regalo") and "advent" or cmd
    local ok, err = ns.EventAction(kind)
    if not ok then ns.Print(err) end
  elseif cmd == "uva" then
    local ok, res = ns.UvasEat()
    ns.Print(ok and ("¡Uva " .. res .. "!") or res)
  elseif cmd == "cumpleguild" then
    local ok, err = ns.SetGuildBirthday(rest)
    ns.Print(ok and "Cumpleaños de la guild guardado." or err)
  elseif cmd == "cancelar" then
    local ok, res = ns.CancelDuel()
    ns.Print(ok and ("Reto a " .. ns.Short(res.b) .. " cancelado.") or res)
  elseif cmd == "jefe" then
    local arg = string.lower(rest or "")
    if arg == "si" or arg == "sí" or arg == "no" then
      local ok, err = ns.VoteBoss(arg ~= "no")
      ns.Print(ok and "Voto registrado." or err)
    elseif arg == "" then
      ns.UI.OpenTab("aventuras")
    else
      local ok, err = ns.ProposeBoss(arg)
      ns.Print(ok and "Has propuesto el combate. Los demás tienen 2 minutos para votar." or err)
    end
  elseif cmd == "luchar" then
    local map = { atacar = "atk", curar = "cur", defender = "def", animar = "ani" }
    local ok, err = ns.BossAction(map[string.lower(rest or "")] or string.lower(rest or ""))
    if not ok then ns.Print(err) end
  elseif cmd == "torneo" then
    local arg = string.lower(rest or "")
    local ok, err
    if arg == "listo" or arg == "jugar" then ok, err = ns.TourReady() else ok, err = ns.TourSignup() end
    if ok then ns.Print(arg == "" and ("Te has apuntado al torneo (" .. ns.C.TOUR_FEE .. " fichas).") or "Listo. En cuanto tu rival también lo esté, empieza el deathroll.")
    else ns.Print(err) end
  elseif cmd == "dados" then
    local bet, choice = string.match(rest or "", "^(%d+)%s+(%S+)")
    local ok, err = ns.PlayDice(bet, choice and string.lower(choice))
    if not ok and err then ns.Print(err) end
  elseif cmd == "tragaperras" then
    local ok, err = ns.PlaySlots(string.match(rest or "", "^(%d+)"))
    if not ok and err then ns.Print(err) end
  elseif cmd == "reto" then
    local who, bet = string.match(rest or "", "^(.-)%s+(%d+)%s*$") -- el nombre puede llevar espacios
    local ok, res = ns.Challenge(who, bet)
    if ok then ns.Print("Has retado a " .. ns.Short(res) .. " por " .. bet .. " fichas.") else ns.Print(res) end
  elseif cmd == "aceptar" then
    local ok, err = ns.AcceptDuel()
    if ok then ns.Print("¡Reto aceptado! Empieza tirando quien te retó.") else ns.Print(err) end
  elseif cmd == "tirar" then
    local ok, err = ns.RollDuel()
    if not ok then ns.Print(err) end
  elseif cmd == "apodo" then
    local ok, res = ns.SetNick(rest)
    if ok then ns.Print("Ahora te llamas " .. res .. ".") else ns.Print(res) end
  elseif cmd == "apostar" then
    local outcome, bet = string.match(rest or "", "^(%S+)%s+(%d+)")
    local map = { bien = "bien", herida = "herida", muerta = "muerta", muere = "muerta", ["novuelve"] = "muerta" }
    local ok, err = ns.BetAdventure(map[outcome or ""] or outcome, bet)
    if ok then ns.Print("Apuesta hecha.") else ns.Print(err) end
  elseif cmd == "wowdle" then
    if rest == "" then ns.UI.OpenTab("wowdle") return end
    local ok, res = ns.WordleGuess(rest)
    if not ok then ns.Print(res) return end
    local w, word = ns.WordleState()
    local g = w.guesses[#w.guesses]
    local cols = ns.WordleColors(g, word)
    local out = {}
    for i = 1, #g do
      local hex = (cols[i] == "g") and "ff40c050" or (cols[i] == "y") and "ffe0b030" or "ff808080"
      out[i] = "|c" .. hex .. string.sub(g, i, i) .. "|r"
    end
    ns.Print("Wowdle " .. #w.guesses .. "/" .. ns.WOWDLE_TRIES .. ":  " .. table.concat(out, " ") ..
      (w.done and (w.won and "   ¡Acertado!" or ("   Era " .. word)) or ""))
  elseif cmd == "crash" then
    local bet = tonumber(string.match(rest or "", "^(%d+)"))
    local ok, err
    if ns.MyCrash() then ok, err = ns.CrashCashOut() else ok, err = ns.CrashBet(bet or 10) end
    if not ok then ns.Print(err) end
  elseif cmd == "fichas" then
    local pos, n = ns.ChipRank()
    ns.Print("Tienes " .. ns.Chips() .. " fichas · vas " .. tostring(pos) .. "º de " .. n .. " esta semana." ..
      (ns.S and ns.S.prize and (" Premio: " .. ns.S.prize) or ""))
  elseif cmd == "premio" then
    local ok, res = ns.SetPrize(rest)
    if ok then ns.Print("Premio de la semana: " .. res) else ns.Print(res) end
  elseif cmd == "entregado" then
    local ok, err = ns.MarkDelivered()
    if ok then ns.Print("Premio marcado como entregado.") else ns.Print(err) end
  elseif cmd == "estado" then
    status()
  elseif cmd == "tamaño" or cmd == "tamano" or cmd == "escala" then
    local what, n = string.match(rest or "", "^(%S+)%s+(%d+)")
    n = tonumber(n)
    if not what or not n then ns.Print("Uso: /mascota tamaño ventana 120  o  /mascota tamaño mascota 80") return end
    if what == "ventana" then ns.UI.CreateWindow(); ns.UI.SetWinScale(n / 100)
    elseif what == "mascota" then ns.UI.SetPetScale(n / 100); ns.Print("Tamaño de la mascota: " .. n .. "%")
    else ns.Print("Elige 'ventana' o 'mascota'.") end
  elseif cmd == "reset" then
    ns.UI.ResetLayout()
  elseif cmd == "minimizar" or cmd == "mini" then
    ns.UI.SetMini(true)
  elseif cmd == "desplegar" then
    ns.UI.SetMini(false)
  elseif cmd == "mostrar" then
    ns.UI.TogglePet()
  elseif cmd == "reclutar" then
    local arg = string.lower(rest or "")
    local cfg = ns.RecruitCfg()
    if arg == "on" or arg == "activar" then cfg.on = true; ns.Print("Anuncio de reclutamiento activado (cada " .. cfg.every .. " min).")
    elseif arg == "off" or arg == "desactivar" then cfg.on = false; ns.Print("Anuncio de reclutamiento desactivado.")
    else ns.UI.OpenTab("reclutar") end
  elseif cmd == "resincronizar" then
    local ok, err = ns.Resync()
    ns.Print(ok and "Datos borrados de este PC. Pidiéndolo todo a la guild otra vez (tarda unos minutos)..." or err)
  elseif cmd == "sync" then
    ns.Flush()
    ns.Comm.SendSummary()
    ns.Print("Sincronizando con la guild...")
  elseif cmd == "debug" then
    ns.debug = not ns.debug
    local g = ns.G()
    local n = 0
    if g then for _ in pairs(g.recs) do n = n + 1 end end
    local h, l, p = ns.Comm.QueueSizes()
    ns.Print("debug " .. (ns.debug and "on" or "off") .. " · v" .. ns.VERSION .. " · yo: " .. tostring(ns.MyName()) .. " (" .. tostring(ns.Me()) .. ") · registros: " .. n ..
      " · snapshot día: " .. tostring(g and g.snap and g.snap.day or 0) .. " · cola: " .. h .. "/" .. l .. "/" .. p)
    if ns.S then
      for _, d in pairs(ns.S.duels) do
        ns.Print("duelo: " .. ns.Short(d.a) .. " -> " .. ns.Short(d.b) .. " · " .. d.bet .. " fichas · " .. d.state ..
          (d.turn and (" · turno " .. d.turn) or ""))
      end
    end
  else
    for _, l in ipairs(HELP) do ns.Print(l) end
  end
end
