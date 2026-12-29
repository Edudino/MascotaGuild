-- Guild Helper - pestanas de Guild (lista, reclutar, gemas) (sacadas de UI.lua; usan las piezas comunes de ns.UIK)
local ADDON, ns = ...
local K = ns.UIK
local function tr(es,en) return ns.lang=="en" and en or es end
local US = K.state -- estado de la ventana que cambia (apuesta elegida, ficha abierta...)
ns.UITabs = ns.UITabs or {}
local C, L, UI, add, c, charName, classColor, className = K.C, K.L, K.UI, K.add, K.c, K.charName, K.classColor, K.className
local gap, gearOf, header, ilvlTxt, intro, nm, para = K.gap, K.gearOf, K.header, K.ilvlTxt, K.intro, K.nm, K.para
local plural = K.plural

local presencePath="|TInterface\\AddOns\\"..ADDON.."\\art\\odyn_"
local dotOn=presencePath.."online:10:10:0:0|t "
local dotOff=presencePath.."blank:10:10:0:0|t "
local function tabRoster(S, out, inp)
  local roster = S.roster or {}
  local me = ns.Me()
  local mine = roster[me]
  local cls, lvl = ns.MyClassLevel()
  cls = ns.DisplayClass(S, me, cls) or "?"
  if ns.AmOfficer() then
    add(out,L("Oficiales"),UI.rosterTools and "-" or "+",function() UI.rosterTools=not UI.rosterTools;UI.RefreshWindow() end)
    out[#out].fold=true
  end
  if ns.AmOfficer() and UI.rosterTools then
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
    -- editar el roster de los demas: quitar a quien se fue, cambiar rol o main/alter, apuntar a quien falta
    add(out, L("Editar el roster de los demás ") .. c("muted", L("(quitar a quien se fue, cambiar rol, apuntar)")),
      US.rosterEdit and L("Cerrar") or L("Editar"), function() US.rosterEdit = not US.rosterEdit; UI.RefreshWindow() end,
      US.rosterEdit and "primary" or "ghost")
    if US.rosterEdit then
      local function act(guid, role, main)
        return function()
          local ok, e = ns.OfficerSetRoster(guid, role, main)
          if not ok and e then ns.Print(e) end
        end
      end
      local haveGuild = ns.rosterInfo and next(ns.rosterInfo) ~= nil
      local keys = {}
      for k in pairs(roster) do keys[#keys + 1] = k end -- orden indiferente: se ordena abajo
      local gone = function(k) return haveGuild and not ns.rosterInfo[k] end
      table.sort(keys, function(x, y)
        if gone(x) ~= gone(y) then return gone(x) end
        return charName(S, x) < charName(S, y)
      end)
      if #keys > 0 then
        add(out, c("white", L("Apuntados")) .. c("muted", L("  (clic en el rol para cambiarlo)")))
        for _, k in ipairs(keys) do
          local e = roster[k]
          local roles = {}
          for _, r in ipairs(ns.ROLE_ORDER) do if ns.ClassCanRole(e.class, r) then roles[#roles + 1] = r end end
          local nextRole = e.role
          for i, r in ipairs(roles) do if r == e.role then nextRole = roles[(i % #roles) + 1] end end
          out[#out + 1] = {
            text = "   " .. ns.CharacterText(S, k, charName(S, k)) .. c("muted", " " .. (e.lvl or 0)) ..
              (gone(k) and c("red", L("  ya no está en la guild")) or ""),
            btn = L("Quitar"), fn = act(k, nil), kind = gone(k) and "danger" or "ghost",
            btn2 = e.main and "Main" or L("Alter"), fn2 = act(k, e.role, not e.main), kind2 = "ghost",
            btn3 = ns.ROLES[e.role] and ns.ROLES[e.role].name or "?", fn3 = act(k, nextRole, e.main), kind3 = "primary",
          }
        end
      end
      if haveGuild then
        local miss = {}
        for guid, inf in pairs(ns.rosterInfo) do -- orden indiferente: se ordena abajo
          if not roster[guid] and (tonumber(inf.level) or 0) >= 55 and guid ~= me then miss[#miss + 1] = { g = guid, inf = inf } end
        end
        table.sort(miss, function(x, y)
          if x.inf.level ~= y.inf.level then return (x.inf.level or 0) > (y.inf.level or 0) end
          return (x.inf.name or "") < (y.inf.name or "")
        end)
        if #miss > 0 then
          add(out, c("white", L("Sin apuntar")) .. c("muted", L("  (nivel 55 o más; se apuntan como main)")))
          for _, m in ipairs(miss) do
            local def = { text = "   " .. classColor(m.inf.class, m.inf.name or "?") .. c("muted", " " .. (m.inf.level or 0)) }
            local roles = {}
            for _, r in ipairs(ns.ROLE_ORDER) do if ns.ClassCanRole(m.inf.class, r) then roles[#roles + 1] = r end end
            local slots = { { "btn", "fn", "kind" }, { "btn2", "fn2", "kind2" }, { "btn3", "fn3", "kind3" } }
            for i = 1, math.min(3, #roles) do
              local r = roles[#roles + 1 - i]
              local sl = slots[i]
              def[sl[1]], def[sl[2]], def[sl[3]] = ns.ROLES[r].name, act(m.g, r, true), "ghost"
            end
            out[#out + 1] = def
          end
        end
      end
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

  local function choose(role) UI.roleFilter=role; UI.RefreshWindow() end
  local sel=UI.roleFilter
  gap(out)
  add(out,tr("Filtrar miembros","Filter members").."  ·  "..(sel and ns.ROLES[sel].plural or tr("Todos","All"))..(UI.onlineOnly and tr(" · En línea"," · Online") or ""),
    UI.showFilters and "-" or "+",function() UI.showFilters=not UI.showFilters;UI.RefreshWindow() end)
  out[#out].fold=true
  if UI.showFilters then
  local filters={text=tr("Rol","Role"),switch=true}
  for i,key in ipairs(ns.ROLE_ORDER) do
    local suffix=({"3","2",""})[i]
    filters["btn"..suffix]=ns.ROLES[key].name
    filters["fn"..suffix]=function() choose(key) end
    filters["kind"..suffix]=sel==key and "primary" or "ghost"
  end
  filters.btn4=tr("Todos","All");filters.kind4=not sel and "primary" or "ghost";filters.fn4=function() choose(nil) end
  out[#out+1]=filters
  add(out,tr("Solo conectados","Online only"),UI.onlineOnly and L("Sí") or "No",function() UI.onlineOnly=not UI.onlineOnly;UI.RefreshWindow() end,UI.onlineOnly and "primary" or "ghost")
  end
  -- personajes apuntados
  local list = {}
  for _, c2 in ipairs((function() local t = {} for k in pairs(roster) do if ns.CharInGuild(k) then t[#t + 1] = k end end table.sort(t) return t end)()) do
    local e = roster[c2]
    local online = (ns.rosterOnline and ns.rosterOnline[c2]) or c2 == me
    if (not UI.onlineOnly or online) and (not sel or sel==e.role) then list[#list+1]={c=c2,e=e,name=charName(S,c2),online=online,class=ns.DisplayClass(S,c2) or "?"} end
  end
  local byRole, mainsByRole, byClass = {}, {}, {}
  for _, it in ipairs(list) do
    byRole[it.e.role] = (byRole[it.e.role] or 0) + 1
    if it.e.main then mainsByRole[it.e.role] = (mainsByRole[it.e.role] or 0) + 1 end
    byClass[it.class] = (byClass[it.class] or 0) + 1
  end
  gap(out); header(out, L("Resumen de la guild (") .. plural(#list, L("personaje apuntado"), L("personajes apuntados")) .. ")")
  if #list == 0 then
    add(out, c("muted", (sel or UI.onlineOnly) and tr("Sin coincidencias","No matches") or L("Todavía no se ha apuntado nadie. ¡Empieza tú!")))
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
      for _, it in ipairs(list) do if not ns.CLASSES[it.class] and not extra[it.class] then extra[it.class] = true; order[#order + 1] = it.class end end
      for _, k in ipairs(order) do
        local here = {}
        for _, it in ipairs(list) do if it.e.role == r and it.class == k then here[#here + 1] = it end end
        if #here > 0 then
          table.sort(here, function(x, y)
            if x.e.main ~= y.e.main then return x.e.main end
            if x.e.lvl ~= y.e.lvl then return x.e.lvl > y.e.lvl end
            return x.name < y.name
          end)
          local names = {}
          for _, it in ipairs(here) do
            names[#names + 1] = (it.online and dotOn or dotOff) .. classColor(it.class, it.name) .. c("muted", " " .. it.e.lvl .. ilvlTxt(S, it.c) .. (it.e.main and "" or L(" (alter)")))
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
  if #missing > 0 and not sel and not UI.onlineOnly then
    table.sort(missing, function(x, y) if (x.level or 0) ~= (y.level or 0) then return (x.level or 0) > (y.level or 0) end return (x.name or "") < (y.name or "") end)
    gap(out); header(out, L("Sin apuntar (") .. #missing .. ")")
    local names = {}
    for i = 1, math.min(40, #missing) do
      local inf = missing[i]
      names[i] = classColor(inf.class, inf.name or "?") .. c("muted", " " .. (inf.level or "?"))
    end
    para(out, table.concat(names, c("muted", ",  ")) .. ((#missing > 40) and c("muted", L("  y ") .. (#missing - 40) .. L(" más")) or ""))
    add(out,c("muted",tr("Para apuntarse hace falta el addon.","Registration requires the addon.")))
  end
end

local function tabReclutar(S, out, inp)
  local cfg = ns.RecruitCfg()
  intro(out,tr("El aviso te recuerda cuándo enviar. Solo se publica al pulsar Enviar.","Reminders only. Click Send to post."))
  inp[#inp + 1] = { label = L("Tu anuncio (máx. 255 letras)"), btn = L("Guardar"), maxLetters = 255, prefill = cfg.msg, fn = function(txt)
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
  if cfg.inDungeon then
    add(out, c("green", L("También en mazmorra")) .. c("muted", L("  ·  en banda y en combate no avisa nunca")),
      L("Desactivar"), function() cfg.inDungeon = nil; UI.RefreshWindow() end, "ghost")
  else
    add(out, c("muted", L("En mazmorra no avisa")), L("Avisar también en mazmorra"), function() cfg.inDungeon = true; UI.RefreshWindow() end, "ghost")
  end
  local ch = ns.RecruitChannel()
  add(out, L("Canal: ") .. (ch and c("white", ch.name) or c("red", L("no estás en ningún canal"))) .. c("muted", cfg.chan and "" or L("  (elegido solo; puedes cambiarlo arriba)")))
  gap(out); header(out,tr("Vista previa","Preview"))
  para(out, c("white", cfg.msg))
  add(out, c("muted", #cfg.msg .. "/255"), L("Enviar ahora"), function()
    local ok, res = ns.RecruitSend()
    ns.Print(ok and (L("Anuncio enviado a ") .. res .. ".") or res)
    UI.RefreshWindow()
  end, "primary", (cfg.msg ~= ns.RECRUIT_DEFAULT) and L("Restaurar") or nil, function() cfg.msg = ns.RECRUIT_DEFAULT; UI.RefreshWindow() end, "ghost")
  if cfg.last > 0 then add(out, c("muted", L("Último anuncio: ") .. date("%d/%m %H:%M", cfg.last))) end
end

local function tabGemas(S, out)
  local me = ns.MyKey()
  intro(out,tr("Intercambia gemas vecinas y junta 3 iguales. Las cadenas dan más puntos.","Swap adjacent gems to match 3. Chains score more."))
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

-- (1.60.0) mas pestanas sacadas de UI.lua: usan las piezas comunes de ns.UIK
local L, UI, add, c, charName, classColor = K.L, K.UI, K.add, K.c, K.charName, K.classColor
local className, gap, gearOf, header, ilvlTxt, intro = K.className, K.gap, K.gearOf, K.header, K.ilvlTxt, K.intro
local para = K.para

-- Las marcas de progreso y la selección se guardan por separado en el personaje.
local function taskProgress(out)
  local total,done=0,0
  for _,it in ipairs(ns.TODO_ITEMS) do
    if ns.TodoTracked(it.key) and ns.TodoAvailable(it) then
      total=total+1
      if ns.TodoDone(it.key) then done=done+1 end
    end
  end
  local text=total>0 and (tr("Tareas seguidas","Tracked tasks").."   ·   "..done.."/"..total.." "..tr("hechas","done"))
      or tr("Sin diarias ni semanales en seguimiento","No daily or weekly tasks tracked")
  out[#out+1]={text=text,meter=total>0 and 100*done/total or nil}
  return total,done
end

local function trackButton(out,key,label,it)
  local tracked=ns.TodoTracked(key)
  local done=it and ns.TodoDone(key)
  local function toggle()
    ns.TodoToggleTracking(key)
    UI.RefreshWindow()
  end
  local function complete()
    ns.TodoToggle(key,it.period)
    UI.RefreshWindow()
  end
  add(out,label,tracked and tr("Dejar de seguir","Untrack") or tr("Seguir","Track"),toggle,tracked and "ghost" or "primary",
    it and (done and tr("Desmarcar","Undo") or tr("Hecha","Done")),it and complete,done and "success" or "ghost")
  out[#out].focusKey=key
  out[#out].buttonWidth=104
  out[#out].switch=true
end

function UI.TabTareas(S,out,inp)
  taskProgress(out)
  add(out,c("muted",tr("Solo las tareas que sigues aparecen en Resumen y en los avisos de inicio.",
    "Only tracked tasks appear in Summary and login reminders.")),L("Resumen"),function() UI.OpenTab("midia") end,"ghost")
  for _,period in ipairs({"d","w"}) do
    gap(out);header(out,period=="d" and L("Diarias") or L("Semanales"))
    local any=false
    for _,it in ipairs(ns.TODO_ITEMS) do
      if it.period==period and ns.TodoAvailable(it) then
        any=true
        local st=ns.TodoDone(it.key) and (c("green",L("hecha")).."  "..c("muted",L("se reinicia en").." "..ns.FmtTime(ns.TodoLeft(it.key))))
          or (ns.TodoTracked(it.key) and c("accent",L("pendiente")) or c("muted",tr("sin seguimiento","not tracked")))
        trackButton(out,it.key,L(it.label).."   ·   "..st,it)
      end
    end
    if period=="w" and not any then
      add(out,c("muted",L("Las tareas semanales son para personajes de nivel 60.")))
    elseif period=="w" and ns.TodoData().wkApprox then
      add(out,c("muted",L("Tu cliente no da la hora del reset semanal: el aviso semanal es aproximado. Desmarca la tarea cuando se reinicie.")))
    end
  end
  gap(out);header(out,tr("Profesiones · Automático","Professions · Automatic"))
  local function timer(key,name,left)
    local st=left<=0 and c("green",L("disponible")) or c("muted",ns.FmtTime(left))
    trackButton(out,key,name.."   ·   "..st)
  end
  local ds=ns.TodoDedicatedStudy()
  if ds then timer("study",L("Estudio dedicado (Legacy)"),ds) end
  local pc=ns.TodoProfCooldowns(ns.ReadProfessions and ns.ReadProfessions() or {})
  for _,e in ipairs(pc) do timer(e.key,e.name.."  ·  "..L(e.prof),e.left) end
  if #pc==0 then add(out,c("muted",tr("Abre tu profesión para actualizar los tiempos.","Open your profession to update timers."))) end
end

-- Guild > Resumen. Los datos personales no necesitan sincronización con la guild.
local function daySpec(cls)
  local names=ns.SPEC_NAMES[cls] or {}
  local active=ns.CurrentSpec(cls)
  if not names[UI.daySpec] then UI.daySpec=nil end
  local selected=UI.daySpec or active
  if UI.dayShown~=selected then
    UI.dayShown,UI.daySlot,UI.dayRetry=selected,nil,0
  end
  local auto=tr("Automática","Auto")
  local current=names[active] and L(names[active]) or tr("Sin detectar","Unknown")
  local options={{text=auto.." · "..current,online=not UI.daySpec}}
  for i,name in ipairs(names) do
    options[#options+1]={value=i,text=L(name),online=i==UI.daySpec}
  end
  UI.dayPicker=#names>0 and {class=className(cls),options=options,
    label=UI.daySpec and L(names[selected])..tr(" · Vista previa"," · Preview") or (active and current..tr(" · Activa"," · Active") or current),
    choose=function(i)
      UI.daySpec,UI.daySlot=i,nil
      UI.RefreshWindow()
    end} or nil
  return selected,active
end

local function dayHeader(out,text)
  out[#out+1]={header=true,day=true,text=text}
  return out[#out]
end
local function dayRow(out,label,value,action,fn)
  out[#out+1]={text=label.."   "..value,day=true,cells={label,value,""},btn=action,fn=fn,
    buttonWidth=102,fold=fn~=nil,kind="ghost"}
  return out[#out]
end

local function dayFarm(out,cls,spec,active)
  local saved=UI.farmView
  local learned=ns.S and ns.S.raidLoot
  if not saved or saved.cls~=cls or saved.spec~=spec or saved.active~=active or saved.gear~=ns.gearRev
    or saved.bis~=ns.bisRev or saved.learned~=learned or saved.untilTime<=GetTime() or not UI.dayClock then
    local items,count=ns.DayFarm(cls,spec,active)
    saved={cls=cls,spec=spec,active=active,gear=ns.gearRev,bis=ns.bisRev,learned=learned,
      untilTime=GetTime()+45,items=items,count=count}
    UI.farmView=saved
  end
  UI.dayClock=nil
  local list,total=saved.items,saved.count
  dayHeader(out,tr("Equipo farmeable","Gear to farm").."   ·   "..#list)
  if total==0 then
    add(out,c("muted",tr("No hay lista para esta especialización.","No list for this spec.")))
    return
  end
  if #list==0 then
    add(out,c("green",tr("No hay piezas farmeables pendientes.","No farmable items pending.")))
    return
  end
  local pending=false
  local function item(id,label)
    local _,source=ns.BisSource(id)
    local name,loading=ns.ItemText(id)
    pending=pending or loading
    out[#out+1]={item=id,text=label.."   "..name.."   "..c("muted",source or tr("Origen desconocido","Source unknown"))}
  end
  for _,row in ipairs(list) do
    local slot=row.slot
    local open=UI.daySlot==slot
    local primary=row.pre or row.bis or row.options[1]
    local _,source=ns.BisSource(primary)
    local _,loading=ns.ItemText(primary)
    pending=pending or loading
    local entry=dayRow(out,L(ns.SLOT_NAMES[slot]),source or tr("Origen desconocido","Source unknown"),
      open and L("Cerrar") or tr("Ver origen","View source"),
      function() UI.daySlot=not open and slot or nil; UI.RefreshWindow() end)
    entry.item=primary
    if open and row.pre then item(row.pre,c("accent",row.pre==row.bis and "Pre-BiS + BiS" or "Pre-BiS")) end
    if open and row.bis and row.bis~=row.pre then item(row.bis,c("green","BiS")) end
    local zones,byZone={},{}
    for i=1,open and #row.options or 0 do
      local id=row.options[i]
      local kind,src=ns.BisSource(id)
      local zone=kind=="D" and src:match("^[^:]+") or tr("Otros orígenes","Other sources")
      if not byZone[zone] then zones[#zones+1]=zone;byZone[zone]={} end
      table.insert(byZone[zone],id)
    end
    for _,zone in ipairs(zones) do
      local label=tr("Opción","Option")
      if row.shared then label=row.key==11 and tr("Ambos anillos","Either ring") or tr("Ambos abalorios","Either trinket") end
      if open then add(out,c("accent",zone)) end
      for _,id in ipairs(byZone[zone]) do item(id,c("muted",label)) end
    end
  end
  if pending and (UI.dayRetry or 0)<4 and not UI.dayWaiting then
    UI.dayRetry=(UI.dayRetry or 0)+1
    UI.dayWaiting=true
    C_Timer.After(0.7,function()
      UI.dayWaiting=nil
      if UI.odyn and UI.odyn.links.midia.mark:IsShown() then UI.QueueWindow() end
    end)
  elseif not pending then UI.dayRetry=0 end
end

function UI.TabMyDay(S,out)
  local cls=ns.MyClassLevel()
  local spec,active=daySpec(cls)
  local function tasks() UI.OpenTab("tareas") end
  local function prep(key)
    UI.focusKey=key
    UI.prepChar,UI.prepViewSpec,UI.prepSel=nil,nil,nil
    UI.dayPrep=spec
    UI.OpenTab("prep")
  end
  dayHeader(out,tr("Antes de la banda","Before the raid"))
  local ok,st
  if spec then ok,st=pcall(ns.RCMyStatus,spec) end
  local function gear(label,value,action,key)
    dayRow(out,label,value,S and action,S and function() prep(key or "supplies") end)
  end
  if not spec then
    add(out,c("muted",tr("Elige una especialización para ver las recomendaciones.","Select a spec to see recommendations.")))
  elseif ok and st then
    local review=tr("Revisar","Review")
    local unknown=tr("Sin comprobar","Unchecked")
    local ench=st.noEnch>0 and (st.noEnch..tr(st.noEnch==1 and " pendiente" or " pendientes"," pending"))
      or (st.enchUnknown and unknown or tr("Correctos","OK"))
    if st.enchUnknown and st.noEnch>0 then ench=ench..tr(" · datos parciales"," · partial") end
    if (st.enchOther or 0)>0 then
      local other=st.enchOther..tr(" distintos"," different")
      if st.enchOther==1 then other=tr("1 distinto","1 different") end
      ench=st.noEnch==0 and not st.enchUnknown and other or ench.." · "..other
    end
    gear(tr("Encantamientos","Enchants"),c((st.noEnch>0 or st.enchUnknown or (st.enchOther or 0)>0) and "accent" or "green",ench),review,"ench")
    local low=st.dur>=0 and st.dur<50
    local dur=st.dur<0 and unknown or st.dur.."%"..(low and tr(" · Repara"," · Repair") or "")
    gear(tr("Durabilidad","Durability"),c(low and "red" or st.dur<0 and "muted" or "green",dur),tr("Detalles","Details"),"dur")
    gear(tr("Pociones","Potions"),st.potsUnknown and c("muted",unknown)
      or c(st.pots>0 and "green" or "white",st.pots..tr(" en bolsas"," in bags")),tr("Ver lista","View list"),"pots")
    if st.readable then
      local missing,bag={},{}
      for i,row in ipairs(st.rows) do
        local state=st.scan[i]
        if not row.opt and state and not state.unchecked then
          if state.status=="bag" and row.kind~="potion" then bag[#bag+1]=L(row.label)
          elseif state.status=="missing" then missing[#missing+1]=L(row.label) end
        end
      end
      if #missing>0 then gear(tr("Por conseguir","To get"),c("red",table.concat(missing,", ")),review) end
      if #bag>0 then gear(tr("En bolsas, sin usar","In bags, not active"),c("accent",table.concat(bag,", ")),review) end
    end
    if not st.readable or st.unchecked then
      gear(tr("Beneficios","Buffs"),c("muted",st.readable and tr("Datos parciales","Partial data") or unknown),review)
    end
  else
    add(out,c("muted",tr("Preparación sin datos.","Readiness unavailable.")))
  end
  local total,done=taskProgress(out)
  local meter=out[#out]
  meter.day,meter.header,meter.display=true,true,L("Tareas")
  meter.count=done.."/"..total
  if total==0 or done==total then
    dayRow(out,L("Tareas"),total==0 and tr("Sin seguimiento","None tracked") or c("green",tr("Completadas","Complete")),L("Tareas"),tasks)
  end
  for _,period in ipairs({"d","w"}) do
    local keys={}
    for i,label in ipairs(ns.TodoPendingList(period,keys)) do
      dayRow(out,period=="d" and tr("Hoy","Today") or tr("Esta semana","This week"),label,tr("Ver tarea","View task"),function() UI.focusKey=keys[i]; tasks() end)
    end
  end
  if ns.TodoData().wkApprox then add(out,c("muted",tr("Reinicio semanal aproximado","Estimated weekly reset"))) end
  for _,name in ipairs(ns.TodoReadyList()) do
    dayRow(out,tr("Profesión disponible","Profession ready"),c("green",name),L("Tareas"),tasks)
  end
  if S then
    dayHeader(out,tr("Reservas","Reserves"))
    local inst=ns.LootCurrentRaid() or US.lootInst
    local function loot()
      if inst then US.lootInst=inst end
      UI.OpenTab("botin")
    end
    local text=inst and (#ns.MyReserves(inst).."/2 "..tr("reservas","reserves")
      ..(ns.ReservesLocked(inst) and tr(" · Cerradas"," · Locked") or "")) or tr("Elige una banda","Select a raid")
    dayRow(out,inst and ns.LootRaidName(inst) or L("Botín"),text,tr("Ver botín","View loot"),loot)
  end
  if spec then dayFarm(out,cls,spec,spec==active) end
  gap(out)
  add(out,c("muted",tr("Datos de este personaje","Current character")),tr("Actualizar","Refresh"),function() ns.InvalidateEquipment(); UI.RefreshWindow() end,"ghost")
end

-- Guild > Preparación: que consumibles, encantamientos y durabilidad te faltan para la raid (todo local a tu personaje)
function UI.TabPrep(S, out, inp, overview)
  local me = ns.Me()
  -- como en Guild > BiS: tu preparacion (con lo que llevas) o la de otro personaje de la guild (solo la lista)
  if UI.prepChar and not ns.CharInGuild(UI.prepChar) then UI.prepChar=nil; UI.prepViewSpec=nil; UI.prepSel=nil end
  local ch = UI.prepChar or me
  if ch ~= me and not ((S.roster and S.roster[ch]) or (ns.rosterInfo and ns.rosterInfo[ch])) then ch = me; UI.prepChar = nil end
  local mine = (ch == me)
  local cls = ns.DisplayClass(S, ch, mine and ns.MyClassLevel())
  local names = ns.SPEC_NAMES[cls or ""] or {}
  local spec = mine and (UI.dayPrep or ns.CheckSpec(cls)) or (UI.prepViewSpec or 1)
  if not names[spec] then spec=1 end
  local role=ns.PrepRole(cls,spec)
  if mine and overview then
    UI.PrepOverview(S,out,cls,spec,role,names)
    return
  end
  add(out, c("muted", tr("El repaso de la guild comparte preparación, beneficios y consumibles pendientes con el grupo.","Guild checks share readiness, buffs and pending consumables with the group.")))
  if ns.AmOfficer() and ns.RCStart then
    add(out, c("muted", L("Oficiales: ver de toda la banda quién no lleva frasco, comida, elixires, encantamientos o durabilidad (contestan los que tienen el addon).")),
      L("Repasar la banda"), function() local ok, e2 = ns.RCStart(); if not ok then ns.Print(e2) end end, "primary")
  end
  inp[#inp + 1] = { kind = "picker", guildOnly=true, label = L("Ver la preparación de otro personaje"), btn = L("Ver"), placeholder = L("Elige un personaje..."),
    options = function()
      local opts, seen = {}, {}
      local function addc(c2)
        if seen[c2] then return end
        seen[c2] = true
        opts[#opts + 1] = { value = c2, text = charName(S, c2) }
      end
      addc(me)
      for c2 in pairs(S.roster or {}) do if ns.CharInGuild(c2) then addc(c2) end end
      table.sort(opts, function(x, y) if x.text ~= y.text then return x.text < y.text end return tostring(x.value) < tostring(y.value) end)
      return opts
    end,
    fn = function(o) UI.prepChar = (o.value ~= me) and o.value or nil; UI.prepViewSpec = nil; UI.prepSel = nil; UI.RefreshWindow() end }
  header(out, mine and L("Preparación de raid") or (L("Preparación de ") .. charName(S, ch) .. (cls and ("  -  " .. className(cls)) or "")))
  if not mine then
    add(out, c("muted", tr("Lista recomendada de su clase y especialización.","Recommended class and spec list.")), L("Volver a la mía"), function()
      UI.prepChar = nil; UI.prepViewSpec = nil; UI.RefreshWindow()
    end, "ghost")
  end
  do -- spec (cambia la lista que se usa)
    local function specName(i) return names[i] and L(names[i]) or (L("Spec ") .. i) end
    local function pick(sp)
      return function()
        UI.dayPrep=nil
        if mine then
          UI.dayPrep=sp
          if not ns.CurrentSpec(cls) then ns.cdb.prepSpec=sp end
        else UI.prepViewSpec = sp end
        UI.prepSel = nil; UI.RefreshWindow()
      end
    end
    if mine and UI.dayPrep then
      add(out,c("muted",tr("Vista previa · En banda se usa ","Preview · Raid check uses ")..L(names[ns.CheckSpec(cls)] or "?")),
        tr("Automática","Auto"),function() UI.dayPrep=nil;UI.prepSel=nil;UI.RefreshWindow() end,"ghost")
    end
    local def = { text = L("Spec:") }
    local slots = { { "btn", "fn", "kind" }, { "btn2", "fn2", "kind2" }, { "btn3", "fn3", "kind3" } }
    for i = 1, 3 do
      local sp = 4 - i -- de derecha a izquierda
      local sl = slots[i]
      def[sl[1]], def[sl[2]], def[sl[3]] = specName(sp), pick(sp), (sp == spec) and "primary" or "ghost"
    end
    out[#out + 1] = def
    if names[4] then out[#out + 1] = { text = L("Variante:"), btn = specName(4), fn = pick(4), kind = (spec == 4) and "primary" or "ghost" } end
  end
  -- alternativas de un consumible (lo mismo, otro objeto): una fila cada una con su icono y tooltip
  local function prepAlts(r, shown)
    for _, aid in ipairs(r.ids or {}) do
      if aid ~= shown then
        local aic = ns.ItemIcon(aid) or "Interface\\Icons\\INV_Misc_QuestionMark"
        local aq = ns.ItemQuality(aid)
        local acol = aq and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[aq] and ITEM_QUALITY_COLORS[aq].hex or nil
        local an = ns.PrepName(aid)
        out[#out + 1] = { text = "      " .. c("muted", L("o")) .. "  |T" .. aic .. ":14:14|t " .. (acol and (acol .. an .. "|r") or an), item = aid }
      end
    end
  end
  if not mine then
    -- la de otro: solo la lista (sin mirar mochila ni equipo, que no se comparten)
    gap(out); header(out, L("Consumibles"))
    for _, r in ipairs(ns.PrepRows(cls, spec)) do
      local id = r.ids[1] or 0
      local ic = ns.ItemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
      out[#out + 1] = { text = c("white", L(r.label)) .. (r.opt and c("muted", L("  (opcional)")) or "") .. "   |T" .. ic .. ":16:16|t " ..
        (ns.PrepName(id)), item = id }
      prepAlts(r, id)
    end
    local rec = ns.PrepEnchBase(cls, spec)
    if rec then
      gap(out); header(out, L("Encantamientos"))
      for _, k in ipairs(ns.PREP_ENCH_ORDER) do
        local en = rec[k]
        if en then
          local info = ns.PrepEnchInfo(en)
          local what = info and ((info.icon and ("|T" .. info.icon .. ":16:16|t ") or "") .. c("accent", info.name)) or en
          out[#out + 1] = { text = c("white", L(ns.SLOT_NAMES[ns.PREP_ENCH_SLOT[k]] or "?")) .. "   " .. what, ench = info and info.ench, item = info and info.item }
        end
      end
    end
    return
  end
  -- lista personalizada (importada del simulador o editada a mano) de esa spec, si la hay
  local useCustom = true
  local rows, isCustom = ns.PrepRowsFor(cls, spec, role, useCustom)
  for _, row in ipairs(rows) do
    if row.kind == "flask" then
      for _, id in ipairs(row.ids) do
        if id == 274273 or id == 274274 or id == 274275 or id == 274276 then
          add(out, c("muted", L("Los frascos naturales solo dan su bonus extra en Monte Hyjal, Hyjal Summit y Barrow Deeps.")))
          break
        end
      end
      break
    end
  end
  local sel = UI.prepSel
  local function editable(part)
    return ns.PrepCustomEnsure(cls, spec, role,part or "cons")
  end
  -- caja para poner un objeto o encantamiento en lo elegido (Mayus+clic en un objeto, su numero o el de un encantamiento)
  inp[#inp + 1] = { bis = true, maxLetters = 300,
    label = (sel and sel.t == "ench") and L("Encantamiento para el hueco elegido (número de encantamiento, o Mayús+clic en el kit o arcano)")
      or (sel and sel.t == "cons") and L("Consumible para la fila elegida (Mayús+clic en el objeto o su número; varios = cualquiera vale)")
      or L("Añadir un consumible (Mayús+clic en el objeto o su número)"),
    btn = (sel and L("Poner")) or L("Añadir"),
    fn = function(txt)
      if sel and sel.t == "ench" then
        local e = { item = tonumber(string.match(txt, "item:(%d+)")), spell = tonumber(string.match(txt, "enchant:(%d+)") or string.match(txt, "spell:(%d+)")) }
        if not (e.item or e.spell) then e.enchant = tonumber(string.match(txt, "^%s*(%d+)%s*$")) end
        if not (e.item or e.spell or e.enchant) then ns.Print(L("Pon el número del encantamiento o un enlace (Mayús+clic).")); return false end
        local id=e.item or e.spell or e.enchant
        if id<1 or id>9999999 then return false end
        local cur=editable("ench")
        if not cur then return false end
        cur.ench[sel.k] = e
      else
        local list = {}
        for id in string.gmatch(txt, "item:(%d+)") do list[#list + 1] = tonumber(id) end
        if #list == 0 and not txt:find("[^%d%s,]") then for id in string.gmatch(txt, "%d+") do list[#list + 1] = tonumber(id) end end
        if #list == 0 then ns.Print(L("Pon un enlace de objeto (Mayús+clic) o su número.")); return false end
        for _,id in ipairs(list) do if id<1 or id>9999999 then return false end end
        local cur=editable("cons")
        if not cur then return false end
        if sel and sel.t == "cons" and cur.cons[sel.i] then cur.cons[sel.i].ids = list
        else cur.cons[#cur.cons + 1] = { label = "Consumible", kind = "other", ids = list } end
      end
      UI.prepSel = nil
      UI.RefreshWindow()
      return true
    end }
  local srcTxt = isCustom and c("accent", L("Lista personalizada")) or c("muted", L("Lista recomendada del addon"))
  out[#out + 1] = { text = srcTxt .. c("muted", L("  (importa la del simulador o cambia las filas a mano)")),
    btn = L("Importar"), kind = "success", fn = function()
      UI.ShowInput(L("Importar del simulador (consumibles, encantamientos, BiS)"),
        L("Pega el texto del simulador (Ctrl+V) y pulsa Importar. Se guarda para tu spec actual si el texto no dice otra."),
        function(txt) return ns.SimImport(txt, spec) end)
    end,
    btn2 = L("Copiar"), kind2 = "ghost", fn2 = function()
      UI.ShowCopy(L("Tu BiS, consumibles y encantamientos de esta spec (Ctrl+C)"), ns.SimExportPlan(spec))
    end,
    btn3 = isCustom and L("Recomendada") or nil, kind3 = "ghost", fn3 = function()
      ns.PrepCustomReset(spec,"cons"); UI.prepSel = nil; UI.RefreshWindow()
    end }
  local res = ns.PrepScan(rows)
  local pending, okCount, total = false, 0, 0
  for i, r in ipairs(rows) do
    local st = res[i]
    local id = st.id
    local nameTxt, loaded = ns.PrepName(id)
    if not loaded then pending = true end
    local ic = ns.ItemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
    local q = ns.ItemQuality(id)
    local col = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] and ITEM_QUALITY_COLORS[q].hex or nil
    local itx = "|T" .. ic .. ":16:16|t " .. (col and (col .. nameTxt .. "|r") or nameTxt)
    local stTxt
    if st.unchecked then stTxt=c("muted",tr("Sin comprobar","Unchecked"))
    elseif st.status == "active" then stTxt = c("green", L("puesto"))
    elseif st.status == "other" then stTxt = c("green", L("llevas otro"))
    elseif st.status=="bag" and r.kind=="potion" then stTxt=c("green",tr("Preparada","Ready").." x"..st.count)
    elseif st.status == "bag" then stTxt = c("accent", L("en la mochila") .. " x" .. st.count)
    elseif r.opt then stTxt=c("muted",tr("No disponible","Unavailable"))
    else stTxt = c("red", L("falta")) end
    if st.hands then stTxt=stTxt.." · "..st.hands end
    if not r.opt and not st.unchecked then total = total + 1; if st.status == "active" or st.status == "other" or (r.kind=="potion" and st.status=="bag") then okCount = okCount + 1 end end
    local label = c("white", L(r.label)) .. (r.opt and c("muted", L("  (opcional)")) or "")
    local row = { text = label .. "   " .. itx .. "   " .. stTxt, item = id }
    if useCustom then
      -- cambiar (elegir la fila y poner el objeto en la caja de arriba), marcar opcional o quitar
      local chosen = sel and sel.t == "cons" and sel.i == i
      row.btn, row.kind = chosen and L("Elegido") or L("Cambiar"), chosen and "primary" or "ghost"
      row.fn = function() UI.prepSel = (not chosen) and { t = "cons", i = i } or nil; UI.RefreshWindow() end
      row.btn2, row.kind2 = r.opt and L("Imprescindible") or L("Opcional"), "ghost"
      row.fn2 = function() local cur = editable(); if cur and cur.cons[i] then cur.cons[i].opt = (not r.opt) or nil end; UI.RefreshWindow() end
      row.btn3, row.kind3 = L("Quitar"), "ghost"
      row.fn3 = function() local cur = editable(); if cur then table.remove(cur.cons, i) end; UI.prepSel = nil; UI.RefreshWindow() end
    end
    out[#out + 1] = row
    prepAlts(r, id)
  end
  for _, o in ipairs(res.others or {}) do
    if not o.used then
      local ic = ns.ItemIcon(o.id) or "Interface\\Icons\\INV_Misc_QuestionMark"
      out[#out + 1] = { text = c("white", L("También llevas")) .. "   |T" .. ic .. ":16:16|t " .. (ns.PrepName(o.id)) .. "   " .. c("green", L("puesto")), item = o.id }
    end
  end
  add(out, c("muted", tr("Preparados: ","Ready: ") .. okCount .. L(" de ") .. total .. L(" imprescindibles.")), L("Actualizar"), function() UI.RefreshWindow() end, "ghost")
  gap(out)
  header(out, L("Equipo"))
  local noEnch, lowest, lowSlot = ns.PrepGear()
  local recEnch, enchCustom = ns.PrepEnchFor(cls, spec)
  if recEnch then
    add(out, c("muted", enchCustom and L("Tus encantamientos (personalizados; pasa el ratón para ver el tooltip):")
      or L("Encantamientos recomendados para tu spec (pasa el ratón por encima para ver el tooltip):")),
      enchCustom and L("Recomendados") or nil, function() ns.PrepCustomReset(spec, "ench"); UI.prepSel = nil; UI.RefreshWindow() end, "ghost")
    for _, k in ipairs(ns.PREP_ENCH_ORDER) do
      local en = recEnch[k]
      local slot = ns.PREP_ENCH_SLOT[k]
      local chosen = sel and sel.t == "ench" and sel.k == k
      do -- todos los huecos que se suelen encantar, para poder poner uno que no venga en la lista
        local st
        local info, what, item, ench, note
        if en then
          info=type(en)=="table" and ns.PrepEnchCustomInfo(en) or ns.PrepEnchInfo(en)
          if info and info.note then note=L("Hay 5 variantes de este arcano, una por estadística: elige la que necesites.") end
          local status=ns.EnchantState(slot,en)
          if status=="ok" then st=c("green",L("encantado"))
          elseif status=="other" then st=c("accent",L("lleva otro encantamiento"))
          elseif status=="missing" then st=c("red",L("falta"))
          elseif status=="empty" then st=c("muted",L("sin objeto"))
          else st=c("muted",tr("Sin comprobar","Unchecked")) end
        else
          st=c("muted",L("(sin encantamiento)"))
        end
        what = (type(en) == "string") and en or ""
        if info then
          if not info.loaded then pending = true end
          local col = info.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality] and ITEM_QUALITY_COLORS[info.quality].hex
          what = (info.icon and ("|T" .. info.icon .. ":16:16|t ") or "") .. (col and (col .. info.name .. "|r") or c("accent", info.name))
          item, ench = info.item, info.ench
        end
        local row = { text = c("white", L(ns.SLOT_NAMES[slot] or "?")) .. "   " .. what .. "   " .. st, item = item, ench = ench, note = note }
        -- elegir el hueco (y poner el encantamiento en la caja), usar el que llevas puesto o quitarlo
        row.btn, row.kind = chosen and L("Elegido") or L("Cambiar"), chosen and "primary" or "ghost"
        row.fn = function() UI.prepSel = (not chosen) and { t = "ench", k = k } or nil; UI.RefreshWindow() end
        row.btn2, row.kind2 = L("Llevo"), "ghost"
        row.fn2 = function()
          local id = ns.PrepSlotEnchantId(slot)
          if not id or id == 0 then ns.Print(L("Ese hueco no lleva encantamiento (o está vacío).")); return end
          local cur = editable("ench"); if cur then cur.ench[k] = { enchant = id } end
          UI.RefreshWindow()
        end
        if en then
          row.btn3, row.kind3 = L("Quitar"), "ghost"
          row.fn3 = function() local cur = editable("ench"); if cur then cur.ench[k] = nil end; UI.prepSel = nil; UI.RefreshWindow() end
        end
        out[#out + 1] = row
      end
    end
    add(out, c("muted", L("Los kits de armadura y los arcanos de cabeza y piernas cuentan como encantamiento.")))
  end
  if noEnch and not recEnch then
    if #noEnch == 0 then
      add(out, c("green", L("Todos los huecos habituales llevan encantamiento.")))
    else
      local names = {}
      for _, slot in ipairs(noEnch) do names[#names + 1] = L(ns.SLOT_NAMES[slot] or "?") end
      add(out, c("red", L("Sin encantar: ")) .. table.concat(names, ", "))
      add(out, c("muted", L("Algunos objetos no se pueden encantar: si es tu caso, ignora ese hueco.")))
    end
  end
  if lowest then
    local colr = (lowest < 25) and "red" or ((lowest < 50) and "accent" or "green")
    add(out, c(colr, L("Durabilidad más baja: ") .. lowest .. "%") .. c("muted", "  (" .. L(ns.SLOT_NAMES[lowSlot] or "?") .. ")"))
  elseif not noEnch then
    add(out, c("muted", L("No se puede leer el equipo ahora.")))
  end
  if pending and (UI.prepRetry or 0) < 4 then
    UI.prepRetry = (UI.prepRetry or 0) + 1
    if C_Timer and C_Timer.After then C_Timer.After(1.5, function() if UI.RefreshWindow and US.currentTab == "prep" then UI.RefreshWindow() end end) end
  elseif not pending then
    UI.prepRetry = 0
  end
end

-- Personajes: todos los que tienen el addon, con su ficha de equipo
local function tabPersonajes(S, out)
  local roster = S.roster or {}
  local me = ns.Me()
  if US.fichaChar and not ns.CharInGuild(US.fichaChar) then US.fichaChar=nil end
  if US.fichaChar and S.gear and S.gear[US.fichaChar] then
    add(out, L("Ficha de ") .. ns.CharacterText(S, US.fichaChar, charName(S, US.fichaChar)) .. c("muted", L("  (pasa el ratón por los objetos para verlos)")),
      L("Cerrar ficha"), function() US.fichaChar = nil; UI.RefreshWindow() end, "ghost")
    gap(out)
  end
  local seen, list = {}, {}
  local function addChar(c2)
    if seen[c2] then return end
    seen[c2] = true
    local e = roster[c2]
    local inf = ns.rosterInfo and ns.rosterInfo[c2]
    list[#list + 1] = {
      c = c2, e = e, name = charName(S, c2),
      class = ns.DisplayClass(S, c2), lvl = (e and e.lvl) or (inf and inf.level),
      online = (ns.rosterOnline and ns.rosterOnline[c2]) or c2 == me,
    }
  end
  for c2 in pairs(roster) do if ns.CharInGuild(c2) then addChar(c2) end end
  for c2 in pairs(S.gear or {}) do if ns.CharInGuild(c2) then addChar(c2) end end
  for c2 in pairs(S.prof or {}) do if ns.CharInGuild(c2) then addChar(c2) end end
  table.sort(list, function(x, y)
    if x.online ~= y.online then return x.online and true or false end
    return x.name < y.name
  end)
  header(out, L("Personajes (") .. #list .. ")")
  if #list == 0 then add(out, c("muted", L("Aún no hay ninguno. Se añaden solos al rato de entrar con el addon."))) end
  for _, it in ipairs(list) do
    local txt = (it.online and dotOn or dotOff) .. classColor(it.class, it.name) ..
      c("muted", "  " .. (it.lvl or "?") .. (it.e and ("  ·  " .. ns.ROLES[it.e.role].name .. (it.e.main and "  ·  main" or L("  ·  alter"))) or L("  ·  sin apuntar")) .. ilvlTxt(S, it.c))
    if gearOf(S, it.c) then
      local cc = it.c
      add(out, txt, (US.fichaChar == cc) and L("Cerrar") or L("Ficha"), function()
        US.fichaChar = (US.fichaChar ~= cc) and cc or nil
        US.win.scroll:SetVerticalScroll(0)
        UI.RefreshWindow()
      end, (US.fichaChar == cc) and "primary" or "ghost")
      out[#out].fold=true
    else
      add(out, txt)
    end
  end
end

-- Profesiones: las de cada uno, leidas del juego
local query, catalog, page = { text = "" }, false, 1
local function showPage(p)
  page = p
  US.win.scroll:SetVerticalScroll(0)
  UI.RefreshWindow()
end

local expanded = {}
local recipeCounts=setmetatable({}, {__mode="k"})
local function recipeCount(entry)
  if not (entry and entry.s) then return -1 end
  local memo=recipeCounts[entry]
  if memo and memo.data==entry.s then return memo.n end
  local _,n=string.gsub(entry.s,"%.","")
  recipeCounts[entry]={data=entry.s,n=n}
  return n
end
local function searchGuild(text, players)
  UI.starOnly=nil
  local term = (text or ""):match("^%s*(.-)%s*$")
  query = { text = term }
  expanded = {}
  US.profFilter = term ~= "" and string.lower(term) or nil
  UI.recipeView = nil
  catalog = not players
  showPage(1)
  return true
end

-- Reutilizar el indice al cambiar de pagina. Comprobar tambien cambios en
-- el mismo estado, como recetas recibidas o personajes que salen de la guild.
local function artisanName(S,guid,name,pad)
  name=ns.CharacterText(S,guid,name)
  if guid==ns.Me() or (ns.rosterOnline and ns.rosterOnline[guid]) then return dotOn..name end
  return (pad and dotOff or "")..name
end
local index
-- Una profesión actualizada sustituye a la anterior. Si aún no tenemos el
-- perfil, seguir admitiendo recetas recibidas antes que el resto de datos.
local function hasCraft(S, ch, code)
  local p = S.prof and S.prof[ch]
  if not p then return true end
  for _, v in ipairs(ns.ParseProf(p.s)) do
    if ns.RecipeProfCode(v.name) == code then return true end
  end
  return false
end
local function available(ch)
  return not UI.onlyConnected or ch==ns.Me() or (ns.rosterOnline and ns.rosterOnline[ch])
end
local function contact(ch)
  local info=ns.rosterInfo and ns.rosterInfo[ch]
  if info and ns.CharInGuild(ch) and ChatFrame_OpenChat then ChatFrame_OpenChat("/w "..(info.full or info.name).." ") end
end
local function guildRecipes(S)
  local sources, changed, count = {}, not index, 0
  for ch, byCode in pairs(S.rcp or {}) do
    local name = charName(S, ch)
    for code, e in pairs(byCode) do
      if available(ch) and ns.CharInGuild(ch) and ns.RECIPE_PROFS[code] and hasCraft(S,ch,code) then
        local key = ch .. ":" .. code
        local old = index and index.sources[key]
        if not old or old.s ~= e.s or old.name ~= name then changed = true end
        sources[key] = { s = e.s, code = code, name = name, guid = ch }
        count = count + 1
      end
    end
  end
  if not changed and count == index.count then return index.groups end
  local groups, parsed = {}, {}
  for _, src in pairs(sources) do
    local group = groups[src.code] or {}
    groups[src.code] = group
    local pe = parsed[src.s] or (UI.rcpParsed and UI.rcpParsed[src.s]) or { ns.ParseRecipes(src.s) }
    parsed[src.s] = pe
    for _, id in ipairs(pe[1]) do
      local h = group[id] or { id = id, code = src.code, who = {} }
      group[id] = h
      local item = pe[2][id]
      if item and item > 0 and (not h.item or item < h.item) then h.item = item end
      h.who[#h.who + 1] = src
    end
  end
  UI.rcpParsed = parsed
  index = { sources = sources, count = count, groups = groups }
  return groups
end

local function catalogHits(S,filter)
  local groups=guildRecipes(S)
  local now=GetTime()
  if index.hits and index.filter==filter and index.starOnly==UI.starOnly and index.starRev==UI.starRev and
      index.lang==ns.lang and now<index.untilTime then return index.hits end
  local hits,pending={},false
  for code, group in pairs(groups) do
    local prof = ns.RECIPE_PROFS[code]
    local whole = not filter or string.find(string.lower(prof), filter, 1, true)
      or string.find(string.lower(L(prof)), filter, 1, true)
    for _, h in pairs(group) do
      h.name = ns.RecipeName(h.id, h.item)
      if h.name:sub(1,1)=="#" then pending=true end
      if (not UI.starOnly or UI.RecipeStar(h.id)) and (whole or string.find(string.lower(h.name),filter,1,true)) then hits[#hits+1]=h end
    end
  end
  table.sort(hits, function(a, b)
    if a.code ~= b.code then return a.code < b.code end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
  end)
  index.hits,index.filter,index.starOnly,index.starRev=hits,filter,UI.starOnly,UI.starRev
  index.lang,index.untilTime=ns.lang,now+(pending and 1 or 30)
  return hits
end
-- Cada material usa la misma fila de objeto que el botín (tooltip y Mayús+clic).
local matRetry
local function showMaterials(out,h,row,authors)
  local _,materials,product=ns.RecipeMaterials(h.id)
  local pending=false
  local function itemLabel(id,name)
    local text,waiting=ns.ItemText(id)
    if waiting then
      pending=true
      if name and name:sub(1,1)~="#" then
        text=text:gsub("#"..id,function() return name end)
      end
    end
    return text
  end
  row.item=h.item or product
  if row.item then
    row.ench=nil
    row.text=itemLabel(row.item,h.name)..c("muted",":  ")..authors
  end
  if #materials==0 then
    para(out,c("muted",tr("Sin cantidades disponibles. Pasa el ratón por la receta.","No quantities available. Hover over the recipe.")))
  end
  for _,m in ipairs(materials) do
    local qty=m.qty and c("accent",m.qty.." ×  ") or ""
    local prefix=m.alt and c("muted",tr("       o  ","       or  ")) or "      "
    local label=m.item and itemLabel(m.item,m.name) or c("muted",m.name)
    out[#out+1]={text=prefix..qty..label,item=m.item,wrap=true}
  end
  -- Una única actualización pendiente para toda la receta, sólo mientras siga abierta.
  if pending and C_Timer and C_Timer.After then
    if not matRetry or matRetry.id~=h.id then matRetry={id=h.id,tries=0} end
    local job=matRetry
    if not job.waiting and job.tries<4 then
      job.tries=job.tries+1
      job.waiting=true
      C_Timer.After(job.tries*.5,function()
        job.waiting=nil
        if matRetry==job and UI.matId==job.id and US.currentTab=="profesiones" and catalog and not UI.recipeView then
          UI.RefreshWindow()
        end
      end)
    end
  else matRetry=nil end
end

local function showCatalog(S,out)
  local filter=US.profFilter
  local hits=catalogHits(S,filter)
  local pages = math.max(1, math.ceil(#hits / 30))
  page = math.min(page, pages)
  local function pager()
    add(out, #hits .. L(" recetas") .. "   ·   " .. page .. " / " .. pages,
      page < pages and L("Siguiente") or nil, function() showPage(page + 1) end, "primary",
      page > 1 and L("Anterior") or nil, function() showPage(math.max(1, page - 1)) end, "ghost")
  end
  gap(out)
  header(out, filter and (L("Recetas: «") .. query.text .. "»") or L("Recetas de la guild"))
  pager()
  local previous
  for i = (page - 1) * 30 + 1, math.min(page * 30, #hits) do
    local h = hits[i]
    if previous ~= h.code then header(out, L(ns.RECIPE_PROFS[h.code])); previous = h.code end
    if not h.sorted then
      table.sort(h.who,function(a,b) return a.name<b.name end)
      h.sorted=true
    end
    local authors={}
    for j,src in ipairs(h.who) do authors[j]=artisanName(S,src.guid,src.name,false) end
    local names=table.concat(authors,c("muted",",  "))
    para(out, c("accent", h.name) .. c("muted", ":  ") .. names)
    local row=out[#out]
    row.item=h.item
    if not h.item then row.ench=h.id end
    local star=UI.RecipeStar(h.id)
    row.btn,row.kind=star and tr("Guardada","Saved") or tr("Favorita","Favorite"),star and "primary" or "ghost"
    row.fn=function() UI.RecipeStar(h.id,true); UI.RefreshWindow() end
    row.btn2=UI.matId==h.id and tr("Ocultar","Hide") or tr("Materiales","Materials")
    row.fn2=function()
      matRetry=nil
      UI.matId=UI.matId~=h.id and h.id or nil; UI.RefreshWindow()
    end
    if UI.matId==h.id then showMaterials(out,h,row,names) end
  end
  if pages > 1 then pager() end
  return #hits
end

local function tabProfesiones(S, out, inp)
  local me = ns.Me()
  if inp then
    inp[#inp + 1] = { label = (ns.lang=="en" and "Search profession, character or recipe" or "Buscar profesión, personaje o receta"), btn = L("Buscar"),
      guildSearch = query, fn = searchGuild }
  end
  add(out, L("Recetas de la guild"), L("Mostrar todo"), function() searchGuild("") end, "primary",
    (catalog or UI.recipeView) and L("Por jugador") or nil, function() searchGuild("", true) end, "ghost")
  add(out,tr("Filtros","Filters"),tr("Conectados","Online"),function()
    UI.onlyConnected=not UI.onlyConnected; showPage(1)
  end,UI.onlyConnected and "primary" or "ghost",tr("Favoritas","Favorites"),function()
    UI.starOnly=not UI.starOnly; UI.recipeView=nil; catalog=true; showPage(1)
  end,UI.starOnly and "primary" or "ghost")
  if not (S.rcp and S.rcp[me] and next(S.rcp[me])) then intro(out,L("Las recetas se comparten al abrir la ventana de tu profesión en el juego.")) end

  -- recetas de una persona (se abre con el boton Recetas de cada una)
  local rv = UI.recipeView
  if rv and not (available(rv.c) and ns.CharInGuild(rv.c) and hasCraft(S,rv.c,rv.code) and S.rcp and S.rcp[rv.c] and S.rcp[rv.c][rv.code] and S.rcp[rv.c][rv.code].s~="") then rv = nil; UI.recipeView = nil end
  if rv then
    gap(out)
    local updated=S.rcp[rv.c][rv.code].t
    add(out, L("Recetas de ")..ns.CharacterText(S,rv.c,charName(S,rv.c))..c("muted",updated and (" · "..date("%d/%m %H:%M",updated)) or ""),
      L("Cerrar"),function() UI.recipeView=nil; UI.RefreshWindow() end,"ghost",
      rv.c~=me and tr("Susurrar","Whisper") or nil,function() contact(rv.c) end,"ghost")
    gap(out)
  end

  local myProf = S.prof and S.prof[me]

  if myProf then
    local parts = {}
    for _, p in ipairs(ns.ParseProf(myProf.s)) do parts[#parts + 1] = L(p.name) .. " " .. p.lv .. "/" .. p.mx end
    add(out, #parts > 0 and (c("accent",L("Las tuyas")).."   "..c("white", table.concat(parts, "  ·  "))) or c("muted", L("Este personaje no tiene profesiones.")))
  else
    add(out, c("muted", L("Se comparten solas al rato de entrar (y cuando suben).")))
  end

  local total = catalog and not rv and showCatalog(S, out) or 0

  -- profesiones de la guild
  local byProf, profNames = {}, {}
  for c2, e in pairs(S.prof or {}) do
    for _, p in ipairs(available(c2) and ns.CharInGuild(c2) and ns.ParseProf(e.s) or {}) do
      if not US.profFilter or string.find(string.lower(charName(S,c2)), US.profFilter, 1, true) or string.find(string.lower(p.name), US.profFilter, 1, true) or string.find(string.lower(L(p.name)), US.profFilter, 1, true) then
        if not byProf[p.name] then byProf[p.name] = {}; profNames[#profNames + 1] = p.name end
        local list2 = byProf[p.name]
        list2[#list2 + 1] = { c = c2, name = charName(S, c2), lv = p.lv, mx = p.mx }
      end
    end
  end
  table.sort(profNames)
  gap(out); header(out, US.profFilter and (L("Profesiones: «") .. US.profFilter .. "»") or L("Profesiones de la guild"))
  if #profNames == 0 and total == 0 and not rv then
    add(out, c("muted", US.profFilter and L("Nadie tiene esa profesión ni receta (de quienes tienen el addon).") or L("Todavía no ha compartido nadie sus profesiones.")))
  end
  for _, pn in ipairs(profNames) do
    local people,code=byProf[pn],ns.RecipeProfCode(pn)
    local open=expanded[pn]
    if open==nil then open=US.profFilter~=nil end
    local function toggle()
      expanded[pn]=not open
      if open and UI.recipeView and UI.recipeView.code==code then UI.recipeView=nil end
      UI.RefreshWindow()
    end
    add(out,c("accent",(open and "[-]  " or "[+]  ")..L(pn))..c("muted","   ("..#people..")"),
      open and tr("Plegar","Collapse") or tr("Desplegar","Expand"),toggle,"ghost")
    out[#out].fold=true
    if open then
      for _,it in ipairs(people) do
        local e=code and S.rcp and S.rcp[it.c] and S.rcp[it.c][code]
        it.n=recipeCount(e)
      end
      table.sort(people,function(a,b)
        if a.lv~=b.lv then return a.lv>b.lv end
        if a.n~=b.n then return a.n>b.n end
        if a.name~=b.name then return a.name<b.name end
        return a.c<b.c
      end)
      for _,it in ipairs(people) do
        local on=rv and rv.c==it.c and rv.code==code
        local canOpen=it.n>0
        local count=it.n>=0 and (it.n..L(" recetas")) or (code and tr("Sin datos","Not shared") or "-")
        local level=it.lv.."/"..it.mx
        local function details()
          if not ns.CharInGuild(it.c) then UI.RefreshWindow(); return end
          UI.recipeView=not on and {c=it.c,code=code} or nil
          US.win.scroll:SetVerticalScroll(0)
          UI.RefreshWindow()
        end
        out[#out+1]={text=it.name.."   "..level.."   "..count,prof=true,wrap=false,
          cells={artisanName(S,it.c,it.name,true),level,c(it.n<0 and "muted" or "white",count)},
          btn=canOpen and (on and L("Cerrar") or L("Recetas")) or nil,
          fn=canOpen and details or nil,kind=on and "primary" or "ghost",
          btn2=it.c~=me and tr("Susurrar","Whisper") or nil,fn2=function() contact(it.c) end,kind2="ghost"}
      end
    end
  end
end

---------------------------------------------------------------------------
-- BiS: lista de mejor equipo por personaje y spec (base del addon + cambios de cada jugador)
---------------------------------------------------------------------------
do
  local hooked = false
  -- Mayus+clic en un objeto con el cuadro de BiS activo: pone el enlace en el cuadro
  local function installHook()
    if hooked or not hooksecurefunc or not ChatEdit_InsertLink then return end
    hooked = true
    pcall(hooksecurefunc, "ChatEdit_InsertLink", function(link)
      local f = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
      if f and f.mgBis and type(link) == "string" then f:SetText(link) end
    end)
  end

  function UI.TabBis(S, out, inp)
    installHook()
    local me = ns.Me()
    local ch = UI.bisChar or me
    if not (S.roster[ch] or (ns.rosterInfo and ns.rosterInfo[ch]) or (S.gear and S.gear[ch]) or ch == me) then ch = me; UI.bisChar = nil end
    if not ns.CharInGuild(ch) then ch=me; UI.bisChar=nil; UI.bisSpec=nil; UI.bisSlot=nil end
    local mineChar = (ch == me)
    if not mineChar then UI.bisSlot=nil end
    local editing=UI.bisSlot
    local first=#out+1
    local cls = ns.DisplayClass(S, ch, mineChar and ns.MyClassLevel())
    local names = ns.SPEC_NAMES[cls or ""] or {}
    local spec = UI.bisSpec or (mineChar and (tonumber(ns.cdb and ns.cdb.bisSpec) or ns.MySpec()) or 1)
    if spec < 1 or spec > 4 or (spec == 4 and not names[4]) then spec = 1 end
    local function specName(i) return names[i] and L(names[i]) or (L("Spec ") .. i) end

    inp[#inp + 1] = { kind = "picker", label = tr("Personaje","Character"), btn = L("Ver"), placeholder = charName(S,ch), guildOnly=true,
      options = function()
        local opts, seen = {}, {}
        local function addc(c2)
          if seen[c2] then return end
          seen[c2] = true
          opts[#opts + 1] = { value = c2, text = charName(S, c2) }
        end
        addc(me)
        for c2 in pairs(S.roster or {}) do if ns.CharInGuild(c2) then addc(c2) end end
        for c2 in pairs(S.gear or {}) do if ns.CharInGuild(c2) then addc(c2) end end
        table.sort(opts, function(x, y) if x.text ~= y.text then return x.text < y.text end return tostring(x.value) < tostring(y.value) end)
        return opts
      end,
      fn = function(o) UI.bisChar = o.value; UI.bisSpec = nil; UI.bisSlot = nil; UI.RefreshWindow() end }
    if mineChar and UI.bisSlot then
      inp[#inp + 1] = { bis = true, label = tr("Añadir por ID o Mayús+clic en un objeto","Enter item ID or Shift-click an item"), btn = tr("Usar en BiS","Set as BiS"), slot=editing, maxLetters = 200, fn = function(txt)
        local id = ns.ParseItemId(txt)
        if not id then ns.Print(L("Pon un enlace de objeto (Mayús+clic) o su número.")); return false end
        if not UI.bisSlot then ns.Print(tr("Abre Alternativas en un hueco.","Open Alternatives for a slot.")); return false end
        local ok, err = ns.SetBis(spec, UI.bisSlot, id)
        if not ok then ns.Print(err) return false end
        UI.RefreshWindow()
        return true
      end }
    end

    local function choose(slot, id)
      local ok, err = ns.SetBis(spec, slot, id)
      if not ok then ns.Print(err) end
      UI.RefreshWindow()
    end
    local who = L("BiS de ") .. charName(S,ch) .. (cls and ("  -  " .. className(cls)) or "")
    if not mineChar then header(out,who) end
    if mineChar then
      -- lista del simulador: un texto con tu BiS (y si quieres consumibles y encantamientos) para esta spec
      add(out, c("accent",who), L("Importar"), function()
        UI.ShowInput(L("Importar del simulador (BiS, consumibles, encantamientos)"),
          L("Pega el texto del simulador (Ctrl+V) y pulsa Importar. Si no dice la spec, va a la que tienes elegida arriba."),
          function(txt)
            local ok, lines = ns.SimImport(txt, spec)
            return ok, lines
          end)
      end, "success", L("Copiar"), function()
        UI.ShowCopy(L("Tu BiS, consumibles y encantamientos de esta spec (Ctrl+C)"), ns.SimExportPlan(spec))
      end, "ghost")
    end
    if ns.BIS_T1 and next(ns.BIS_T1) then
      -- dos listas: la de banda (BiS) y la pre-raid (Pre-BiS); los huecos que elijas a mano valen para las dos
      local ph = ns.BisPhase()
      out[#out + 1] = { text = L("Lista:") .. "  " .. c("muted", ph == "t1" and L("BiS de banda (fase 1)") or L("Pre-BiS (sin banda)")),
        btn = L("Pre-BiS"), fn = function() ns.SetBisPhase("pre"); UI.bisSlot = nil; UI.RefreshWindow() end,
        kind = (ph == "pre") and "primary" or "ghost",
        btn2 = L("BiS"), fn2 = function() ns.SetBisPhase("t1"); UI.bisSlot = nil; UI.RefreshWindow() end,
        kind2 = (ph == "t1") and "primary" or "ghost" }
    end
    local def = { text = L("Spec:"), display=tr("Especialización","Spec") }
    local slots = { { "btn", "fn", "kind" }, { "btn2", "fn2", "kind2" }, { "btn3", "fn3", "kind3" } }
    for i = 1, 3 do
      local sp = 4 - i -- los botones se colocan de derecha a izquierda
      local sl = slots[i]
      def[sl[1]], def[sl[2]], def[sl[3]] = specName(sp), function()
        UI.bisSpec = sp; UI.bisSlot = nil
        if mineChar and ns.cdb then ns.cdb.bisSpec = sp end -- se recuerda la ultima spec de tu propio BiS
        UI.RefreshWindow()
      end, (sp == spec) and "primary" or "ghost"
    end
    out[#out + 1] = def
    if names[4] then
      def.btn4=cls=="HUNTER" and tr("Superv. CaC","Melee Survival") or specName(4)
      def.kind4=spec==4 and "primary" or "ghost"
      def.fn4=function()
        UI.bisSpec=4; UI.bisSlot=nil
        if mineChar and ns.cdb then ns.cdb.bisSpec=4 end
        UI.RefreshWindow()
      end
    end
    if editing then
      for i=#out,first,-1 do out[i]=nil end
      table.remove(inp,1)
    end
    local have, total = 0, 0
    local rows = {}
    local pendingMain = false
    local known = S.gear and S.gear[ch] ~= nil
    local onlyMissing = UI.odynMissing and known
    local itemText
    for _, slot in ipairs(ns.GEAR_SLOTS) do
      local id, src = ns.BisItem(S, ch, cls, spec, slot)
      local owned = id and ns.EquippedHas(S, ch, slot, id) or false
      if id then total = total + 1; if owned then have = have + 1 end end
      local txt = c("white", L(ns.SLOT_NAMES[slot])) .. "   "
      if id then
        local itx, itPending = ns.ItemText(id)
        itemText = itx
        if itPending then pendingMain = true end
        txt = txt .. itx .. c("muted", (src == "mine") and L("  (elegido)") or L("  (base)")) ..
          (S.gear and S.gear[ch] and (owned and c("green", L("   lo lleva")) or c("red", L("   le falta"))) or "")
      else
        txt = txt .. c("muted", L("(sin definir)"))
      end
      local row = { text = txt, item = id, wrap=false }
      local state = not id and "" or not known and "-" or owned and c("ff83ddb9",tr("Equipado","Equipped")) or c("ffffb18e",tr("Sin equipar","Unequipped"))
      if mineChar and id and not owned and ns.BagHas(id) then state=c("accent",tr("Mochila","In bags")) end
      row.cells={c("muted",L(ns.SLOT_NAMES[slot])), (id and itemText or c("muted",L("(sin definir)"))) .. (src=="mine" and c("accent",tr("  · Personal","  · Custom")) or ""),state}
      if mineChar then
        local sel = (UI.bisSlot == slot)
        row.btn, row.kind = sel and L("Cerrar") or tr("Alternativas","Alternatives"), sel and "primary" or "ghost"
        row.fn = function()
          if sel then UI.CloseAlternatives(); return end
          UI.bisReturn=US.win.scroll:GetVerticalScroll() or 0
          UI.bisSlot=slot; UI.bisRetry=0
          US.win.scroll:SetVerticalScroll(0)
          UI.RefreshWindow()
        end
        row.btn2, row.kind2 = tr("Usar equipado","Use equipped"), "ghost"
        row.fn2 = function()
          local eq = ns.EquippedIn(S, ch, slot)
          if not eq then ns.Print(L("Ese hueco está vacío o aún no se ha compartido tu equipo.")); return end
          choose(slot, eq)
        end
        if src == "mine" then
          row.btn3, row.kind3 = tr("Restaurar BiS","Reset to base"), "ghost"
          row.fn3 = function() choose(slot, 0) end
        end
      end
      local visible = (editing==slot) or (not editing and (not onlyMissing or (id and not owned)))
      if visible then
        local actions
        if mineChar and UI.bisSlot==slot then
          actions={wide=true,text=c("muted",charName(S,ch).."  ·  "..specName(spec).."  ·  "..(ns.BisPhase()=="t1" and "BiS" or "Pre-BiS")),
            btn=row.btn2,fn=row.fn2,btn2=row.btn3,fn2=row.fn3}
        end
        row.btn2,row.fn2,row.btn3,row.fn3=nil,nil,nil,nil
        if editing then row.btn=nil; row.fn=nil end
        rows[#rows+1]=row
        if actions then
          local eq=ns.EquippedIn(S,ch,slot)
          local rec=(ns.BisBaseOf(cls,spec) or {})[slot]
          rows[#rows+1]={text=c("muted",tr("Equipado","Equipped").."   ")..(eq and ns.ItemText(eq) or "-"),item=eq}
          local _,origin=ns.BisSource(rec)
          rows[#rows+1]={text=c("muted",tr("Recomendado","Recommended").."   ")..(rec and ns.ItemText(rec) or "-")
            ..(origin and c("muted","   "..origin) or ""),item=rec}
          rows[#rows+1]=actions
        end
      end
      if visible and mineChar and UI.bisSlot == slot then -- selector: el BiS y sus alternativas, agrupadas por origen
        local opts = ns.BisOptions(cls, spec, slot)
        -- las alternativas que trajo tu lista del simulador, delante de todo
        local simAlts = ns.SimBisAlts(spec, slot)
        if #simAlts > 0 then
          rows[#rows + 1] = { text = c("accent", "   " .. L("De tu simulador")) }
          for _, aid in ipairs(simAlts) do
            local itx = ns.ItemText(aid)
            local _,origin=ns.BisSource(aid)
            itx=itx..c("muted","   "..(origin or tr("Sin fuente verificada","Unverified source").." · ID "..aid))
            local cur = (id == aid)
            rows[#rows + 1] = { text = "   " .. itx .. (cur and c("green",tr("   Seleccionado","   Selected")) or ""), item = aid, btn = not cur and tr("Usar en BiS","Set as BiS") or nil, kind = "ghost",
              fn = function() choose(slot, aid) end }
          end
        end
        if #opts == 0 then
          rows[#rows + 1] = { text = c("muted", L("   No hay alternativas en el addon para este hueco: usa Mayús+clic en un objeto o su número.")) }
        else
          local pending, lastKind = false, "-"
          for _, o in ipairs(opts) do
            local grp = o.bis and "B" or (o.kind or "O")
            if grp ~= lastKind then
              lastKind = grp
              local label = (grp == "B") and L("Recomendado (BiS)") or (grp == "D") and L("Mazmorra") or (grp == "Q") and L("Misión") or
                (grp == "P") and L("Oficio") or (grp == "J") and L("JcJ") or (grp == "S") and L("Conjunto") or
                (grp == "W") and L("Mundo") or ns.SourceLabel(grp) or L("Otros (origen desconocido)")
              rows[#rows + 1] = { text = c("accent", "   " .. label) }
            end
            local itx, itPending = ns.ItemText(o.id)
            if itPending then pending = true end
            local t = "   " .. itx
            t=t..c("muted","   "..(o.src or tr("Sin fuente verificada","Unverified source").." · ID "..o.id))
            local cur = (id == o.id)
            rows[#rows + 1] = { text = t .. (cur and c("green",tr("   Seleccionado","   Selected")) or ""), item = o.id, btn = not cur and tr("Usar en BiS","Set as BiS") or nil, kind = "ghost",
              fn = function() choose(slot, o.id) end }
          end
          if pending and (UI.bisRetry or 0) < 4 then
            UI.bisRetry = (UI.bisRetry or 0) + 1
            if C_Timer and C_Timer.After then C_Timer.After(1.5, function() if UI.bisSlot == slot then UI.RefreshWindow() end end) end
          end
        end
      end
    end
    if pendingMain and (UI.bisRetryMain or 0) < 5 then
      UI.bisRetryMain = (UI.bisRetryMain or 0) + 1
      if C_Timer and C_Timer.After then C_Timer.After(1.5, function() if UI.RefreshWindow then UI.RefreshWindow() end end) end
    elseif not pendingMain then
      UI.bisRetryMain = 0
    end
    UI.odynCount={total=total,have=have,known=known}
    if not editing and onlyMissing and have==total and total>0 then
      add(out,c("green",ns.lang=="en" and "All listed items equipped." or "Llevas todos los objetos de la lista."))
    end
    if next(ns.BIS_BASE) == nil and not (ns.BIS_T1 and next(ns.BIS_T1)) and total == 0 then
      add(out, c("muted", tr("Sin lista base. Abre Alternativas para elegir objetos.","No base list. Open Alternatives to choose items.")))
    end
    for _, r in ipairs(rows) do out[#out + 1] = r end
    -- lo que falta de esta lista (la spec elegida, de cualquier personaje), agrupado por mazmorra; cada objeto en su
    -- fila con icono y tooltip, como la lista de arriba
    if cls and not editing then
      local by = ns.BisMissingByDungeon(spec, ch, cls)
      local dl = {}
      for dn, list in pairs(by) do dl[#dl + 1] = { dn = dn, list = list } end -- orden indiferente: se ordena abajo
      table.sort(dl, function(a, b) if #a.list ~= #b.list then return #a.list > #b.list end return a.dn < b.dn end)
      if #dl > 0 then
        header(out, mineChar and L("Lo que te falta, por mazmorra") or L("Lo que le falta, por mazmorra"))
        for _, d in ipairs(dl) do
          add(out, c("accent", d.dn) .. "  " .. c("muted", "(" .. #d.list .. ")"))
          for _, e in ipairs(d.list) do
            out[#out + 1] = { text = "   " .. c("white", L(ns.SLOT_NAMES[e.slot] or "?")) .. "   " .. ns.ItemText(e.id) ..
              (e.boss and c("muted", "   " .. e.boss) or ""), item = e.id }
          end
        end
        if mineChar then
          add(out, c("muted", L("Al entrar en una de estas mazmorras el addon te lo recuerda en el chat (se puede quitar en Tú > Funcionalidades).")))
        end
      end
    end
  end
end

ns.UITabs.tabPersonajes = tabPersonajes
ns.UITabs.tabProfesiones = tabProfesiones
