-- Guild Helper - pestanas de Guild (lista, reclutar, gemas) (sacadas de UI.lua; usan las piezas comunes de ns.UIK)
local ADDON, ns = ...
local K = ns.UIK
local US = K.state -- estado de la ventana que cambia (apuesta elegida, ficha abierta...)
ns.UITabs = ns.UITabs or {}
local C, L, UI, add, c, charName, classColor, className = K.C, K.L, K.UI, K.add, K.c, K.charName, K.classColor, K.className
local gap, gearOf, header, ilvlTxt, intro, nm, para = K.gap, K.gearOf, K.header, K.ilvlTxt, K.intro, K.nm, K.para
local plural = K.plural

local function tabRoster(S, out, inp)
  local roster = S.roster or {}
  local me = ns.Me()
  local mine = roster[me]
  local cls, lvl = ns.MyClassLevel()
  intro(out, L("Apunta cada personaje: su rol y si es tu main o un alter. La clase y el nivel se ponen solos."))
  if ns.AmOfficer() then
    header(out, L("Oficiales"))
    local mv = ns.MinVerActive()
    add(out, L("Versión mínima del addon ") .. c("muted", L("(quien tenga una más vieja no juega y guarda sus aportaciones hasta actualizar)")) ..
      "  " .. c(mv and "accent" or "muted", mv or L("ninguna")),
      L("Pedir la mía (") .. ns.VERSION .. ")", function()
        local ok, err = ns.SetMinVer(ns.VERSION)
        if not ok then ns.Print(err) end
        UI.RefreshWindow()
      end, "primary",
      mv and L("Quitar") or nil, function()
        local ok, err = ns.SetMinVer(nil)
        if not ok then ns.Print(err) end
        UI.RefreshWindow()
      end, "ghost")
    local list, rn = ns.RaiderInviteList()
    if list then
      add(out, L("Invitar al grupo a los conectados con rango ") .. c("white", rn) .. L(" o superior ") .. c("muted", "(" .. #list .. ")"),
        L("Invitar"), function()
          local ok, a1, a2 = ns.InviteRaiders()
          if ok then ns.Print(L("Invitando a ") .. a1 .. L(" personas (rango ") .. a2 .. L(" o superior).")) else ns.Print(a1) end
        end, (#list > 0) and "primary" or "ghost")
    else
      add(out, c("muted", rn))
    end
    gap(out)
  end
  header(out, L("Este personaje"))
  add(out, classColor(cls, ns.MyName() or "?") .. c("muted", "  ·  " .. className(cls) .. L("  ·  nivel ") .. lvl) ..
    (mine and ("  ·  " .. c("accent", ns.ROLES[mine.role].name) .. c("muted", mine.main and "  ·  main" or L("  ·  alter"))) or c("muted", L("  ·  sin apuntar"))))
  local myAvg = ns.GearAvg(gearOf(S, me))
  if gearOf(S, me) then
    add(out, L("Nivel medio de equipo: ") .. c("white", myAvg or "?"), L("Mi ficha"), function() US.fichaChar = me; UI.OpenTab("personajes") end, "ghost")
  else
    add(out, c("muted", L("Tus profesiones y tu equipo se comparten solos al rato de entrar (y cuando cambian).")))
  end
  local function setRole(role) return function() local ok, e = ns.SetRoster(role); if not ok then ns.Print(e) end end end
  local function kindFor(role) return (mine and mine.role == role) and "primary" or "ghost" end
  -- solo los roles que puede hacer su clase
  local roles = {}
  for _, r in ipairs(ns.ROLE_ORDER) do if ns.ClassCanRole(cls, r) then roles[#roles + 1] = r end end
  if #roles == 1 then
    local r = roles[1]
    if mine then add(out, L("Rol: ") .. c("accent", ns.ROLES[r].name) .. c("muted", L("  (el único de ") .. className(cls) .. ")"))
    else add(out, L("Rol: ") .. ns.ROLES[r].name .. c("muted", L("  (el único de ") .. className(cls) .. ")"), L("Apuntarme"), setRole(r), "primary") end
  else
    -- los botones se colocan de derecha a izquierda: el ultimo rol va en el primer boton
    local def = { text = L("Rol:") }
    local slots = { { "btn", "fn", "kind" }, { "btn2", "fn2", "kind2" }, { "btn3", "fn3", "kind3" } }
    for i = 1, #roles do
      local r = roles[#roles + 1 - i]
      local sl = slots[i]
      def[sl[1]], def[sl[2]], def[sl[3]] = ns.ROLES[r].name, setRole(r), kindFor(r)
    end
    out[#out + 1] = def
  end
  if mine then
    add(out, mine.main and L("Es tu main.") or L("Es un alter."),
      mine.main and L("Hacer alter") or L("Hacer main"), function() ns.SetRoster(mine.role, not mine.main) end, "ghost",
      L("Quitarme"), function() ns.LeaveRoster() end, "danger")
  end

  -- personajes apuntados
  local list = {}
  for _, c2 in ipairs((function() local t = {} for k in pairs(roster) do t[#t + 1] = k end table.sort(t) return t end)()) do
    local e = roster[c2]
    local online = (ns.rosterOnline and ns.rosterOnline[c2]) or c2 == me
    list[#list + 1] = { c = c2, e = e, name = charName(S, c2), online = online }
  end
  local byRole, mainsByRole, byClass = {}, {}, {}
  for _, it in ipairs(list) do
    byRole[it.e.role] = (byRole[it.e.role] or 0) + 1
    if it.e.main then mainsByRole[it.e.role] = (mainsByRole[it.e.role] or 0) + 1 end
    byClass[it.e.class] = (byClass[it.e.class] or 0) + 1
  end
  gap(out); header(out, L("Resumen de la guild (") .. plural(#list, L("personaje apuntado"), L("personajes apuntados")) .. ")")
  if #list == 0 then
    add(out, c("muted", L("Todavía no se ha apuntado nadie. ¡Empieza tú!")))
  else
    local parts, mparts = {}, {}
    for _, r in ipairs(ns.ROLE_ORDER) do
      parts[#parts + 1] = c("white", (byRole[r] or 0)) .. " " .. ns.ROLES[r].plural
      mparts[#mparts + 1] = (mainsByRole[r] or 0) .. " " .. string.lower(ns.ROLES[r].plural)
    end
    add(out, table.concat(parts, c("muted", "   ·   ")))
    add(out, c("muted", L("Solo mains: ") .. table.concat(mparts, " · ")))
    local cparts = {}
    local order = {}
    for _, k in ipairs(ns.CLASS_ORDER) do order[#order + 1] = k end
    for k in pairs(byClass) do if not ns.CLASSES[k] then order[#order + 1] = k end end
    for _, k in ipairs(order) do
      if byClass[k] then cparts[#cparts + 1] = classColor(k, className(k)) .. " " .. byClass[k] end
    end
    para(out, table.concat(cparts, c("muted", "  ·  ")))
  end
  -- por rol y clase
  for _, r in ipairs(ns.ROLE_ORDER) do
    if (byRole[r] or 0) > 0 then
      gap(out); header(out, ns.ROLES[r].plural .. " (" .. byRole[r] .. ")")
      local order = {}
      for _, k in ipairs(ns.CLASS_ORDER) do order[#order + 1] = k end
      local extra = {}
      for _, it in ipairs(list) do if not ns.CLASSES[it.e.class] and not extra[it.e.class] then extra[it.e.class] = true; order[#order + 1] = it.e.class end end
      for _, k in ipairs(order) do
        local here = {}
        for _, it in ipairs(list) do if it.e.role == r and it.e.class == k then here[#here + 1] = it end end
        if #here > 0 then
          table.sort(here, function(x, y)
            if x.e.main ~= y.e.main then return x.e.main end
            if x.e.lvl ~= y.e.lvl then return x.e.lvl > y.e.lvl end
            return x.name < y.name
          end)
          local names = {}
          for _, it in ipairs(here) do
            names[#names + 1] = (it.online and c("green", "* ") or "") .. c("white", it.name) .. c("muted", " " .. it.e.lvl .. ilvlTxt(S, it.c) .. (it.e.main and "" or L(" (alter)")))
          end
          para(out, classColor(k, className(k)) .. c("muted", " (" .. #here .. "):  ") .. table.concat(names, c("muted", ",  ")))
        end
      end
    end
  end
  -- miembros de la guild que aun no se han apuntado (segun la lista de la guild del juego)
  local missing = {}
  for guid, inf in pairs(ns.rosterInfo or {}) do
    if not roster[guid] then missing[#missing + 1] = inf end
  end
  if #missing > 0 then
    table.sort(missing, function(x, y) if (x.level or 0) ~= (y.level or 0) then return (x.level or 0) > (y.level or 0) end return (x.name or "") < (y.name or "") end)
    gap(out); header(out, L("Sin apuntar (") .. #missing .. ")")
    local names = {}
    for i = 1, math.min(40, #missing) do
      local inf = missing[i]
      names[i] = classColor(inf.class, inf.name or "?") .. c("muted", " " .. (inf.level or "?"))
    end
    para(out, table.concat(names, c("muted", ",  ")) .. ((#missing > 40) and c("muted", L("  y ") .. (#missing - 40) .. L(" más")) or ""))
    add(out, c("muted", L("Solo pueden apuntarse quienes tengan el addon. Un * verde = conectado.")))
  end
end

local function tabReclutar(S, out, inp)
  local cfg = ns.RecruitCfg()
  intro(out, L("WoW no deja que un addon escriba solo en los canales públicos: hace falta un clic tuyo. ") ..
    L("Cuando toque, te sale una ventanita con el botón «Enviar anuncio»."))
  inp[#inp + 1] = { label = L("Tu anuncio (máx. 255 letras)"), btn = L("Guardar"), maxLetters = 255, fn = function(txt)
    txt = ns.SanitizeText(txt or "", 255)
    if txt == "" then ns.Print(L("Escribe el anuncio primero.")) return false end
    cfg.msg = txt
    ns.Print(L("Anuncio guardado."))
    UI.RefreshWindow()
    return true
  end }
  inp[#inp + 1] = { kind = "picker", label = L("Canal donde se publica"), btn = L("Usar este"), placeholder = L("Elige un canal..."),
    options = function()
      local opts = {}
      for _, ch in ipairs(ns.RecruitChannels()) do opts[#opts + 1] = { value = ch.name, text = ch.id .. ". " .. ch.name } end
      return opts
    end,
    fn = function(o) cfg.chan = o.value; ns.Print(L("Canal: ") .. o.value); UI.RefreshWindow() end }
  header(out, L("Estado"))
  if cfg.on then
    local due = ns.RecruitDue()
    add(out, c("green", L("Activado")) .. c("muted", L("  ·  cada ") .. cfg.every .. L(" min  ·  próximo aviso ") .. ((due > 0) and (L("en ") .. ns.FmtTime(due)) or "ya")),
      L("Desactivar"), function() cfg.on = false; UI.RefreshWindow() end, "danger")
  else
    add(out, c("muted", L("Desactivado")), L("Activar"), function()
      cfg.on = true
      if cfg.last == 0 then cfg.last = GetServerTime() - cfg.every * 60 + 10 end -- el primer aviso, enseguida
      UI.RefreshWindow()
    end, "success")
  end
  local ch = ns.RecruitChannel()
  add(out, L("Canal: ") .. (ch and c("white", ch.name) or c("red", L("no estás en ningún canal"))) .. c("muted", cfg.chan and "" or L("  (elegido solo; puedes cambiarlo arriba)")))
  gap(out); header(out, L("Anuncio"))
  para(out, c("white", cfg.msg))
  add(out, c("muted", #cfg.msg .. L(" letras")), L("Enviar ahora"), function()
    local ok, res = ns.RecruitSend()
    ns.Print(ok and (L("Anuncio enviado a ") .. res .. ".") or res)
    UI.RefreshWindow()
  end, "primary", (cfg.msg ~= ns.RECRUIT_DEFAULT) and L("Restaurar") or nil, function() cfg.msg = ns.RECRUIT_DEFAULT; UI.RefreshWindow() end, "ghost")
  if cfg.last > 0 then add(out, c("muted", L("Último anuncio: ") .. date("%d/%m %H:%M", cfg.last))) end
end

local function tabGemas(S, out)
  local me = ns.MyKey()
  intro(out, L("Elige una gema y luego una vecina para cambiarlas: si juntas 3 o más iguales, desaparecen y caen otras. El tablero no se acaba nunca. Las cadenas y las líneas largas dan más puntos."))
  header(out, L("Fichas"))
  add(out, L("1 ficha por cada ") .. c("white", C.GEM_PTS .. L(" puntos")) .. L(", hasta ") .. C.GEM_DAY_CAP .. L(" al día.") ..
    c("muted", ns.GemChipsToday() >= C.GEM_DAY_CAP and L("  Hoy ya tienes el tope: puedes seguir jugando por puntos.") or ""))
  local ps = S.ps and S.ps[me]
  if ps and ps.gpts then add(out, L("Tus puntos en total: ") .. c("accent", ps.gpts)) end
  local gc = S.gemc
  local list = {}
  if gc and gc.p and gc.d == ns.Sim.DayIndex(GetServerTime()) then
    for a, v in pairs(gc.p) do if v > 0 then list[#list + 1] = { a = a, v = v } end end
  end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.a < y.a end)
  gap(out); header(out, L("Mejores de hoy"))
  if #list == 0 then add(out, c("muted", L("Hoy nadie ha jugado todavía."))) end
  for i = 1, math.min(5, #list) do add(out, i .. ".  " .. nm(list[i].a) .. c("muted", "   " .. list[i].v .. L(" puntos"))) end
  add(out, c("muted", L("Los movimientos se mandan a la guild de %d en %d (o al poco de parar), y ahí se suman los puntos.", C.GEM_SEND, C.GEM_SEND)))
end

ns.UITabs.tabRoster = tabRoster
ns.UITabs.tabReclutar = tabReclutar
ns.UITabs.tabGemas = tabGemas
