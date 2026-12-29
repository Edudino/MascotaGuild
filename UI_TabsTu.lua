-- Guild Helper - pestanas de Tu (perfil, logros, funcionalidades, ajustes, ayuda) (sacadas de UI.lua; usan las piezas comunes de ns.UIK)
local ADDON, ns = ...
local K = ns.UIK
local function tr(es,en) return ns.lang=="en" and en or es end
ns.UITabs = ns.UITabs or {}
local C, L, UI, add, c, floor, gap, header = K.C, K.L, K.UI, K.add, K.c, K.floor, K.gap, K.header
local min, nm = K.min, K.nm

local function refresh() UI.resetRaidScroll=true; UI.RefreshWindow() end
local function switches(out, label, opts, active, pick)
  local d={text=label,switch=true}
  for i,t in ipairs(opts) do
    local suffix=({"","2","3","4"})[(i==#opts and #opts==4) and 4 or (math.min(3,#opts)-i+1)]
    local k=t[1]
    d["btn"..suffix]=t[2]
    d["kind"..suffix]=k==active and "primary" or "ghost"
    d["fn"..suffix]=function() pick(k); refresh() end
  end
  out[#out+1]=d
end
local function tabAjustes(S, out)
  local officer=ns.AmOfficer()
  local pages={{"general","General"},{"alerts",tr("Avisos","Alerts")},{"tools",tr("Herramientas","Tools")}}
  if officer then pages[4]={"guild",L("Oficiales")} elseif UI.settingsPage=="guild" then UI.settingsPage=nil end
  local page=UI.settingsPage or "general"
  switches(out,"",pages,page,function(k) UI.settingsPage=k end)
  if page=="tools" then ns.UITabs.tabFunciones(S,out);return end
  local n = ns.Notif()
  local function yesno(v) return v and L("Sí") or "No" end
  local function kind(v) return v and "primary" or "ghost" end
  if page=="guild" and officer then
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
    add(out, L("Avisar por susurro a quien tenga una versión vieja ") .. c("muted", L("(una vez al día a cada uno; lo manda un solo oficial)")),
      ns.OldWarnOn() and L("Sí") or "No", function() ns.db.oldWarnOff = ns.OldWarnOn() and true or nil; UI.RefreshWindow() end,
      ns.OldWarnOn() and "primary" or "ghost")
    local locked = S and S.raidLock
    add(out, L("Cerrar el addon en banda para los demás ") .. c("muted", L("(que nadie se distraiga; los oficiales lo siguen pudiendo abrir)")),
      locked and L("Activado") or L("Desactivado"), function()
        local ok, err = ns.SetRaidLock(not locked)
        if not ok then ns.Print(err) end
        UI.RefreshWindow()
      end, locked and "danger" or "ghost")
    return
  end
  if page=="general" then
  -- idioma: cambia toda la interfaz (hace falta recargarla)
  header(out,tr("Modo del addon","Addon mode"))
  switches(out,tr("En esta cuenta","This account"),{{"full",tr("Completo","Full")},{"guild",tr("Solo Guild","Guild only")}},
    ns.GuildOnly() and "guild" or "full",function(k) UI.SetGuildMode(k=="guild") end)
  add(out,c("muted",tr("Solo Guild conserva las herramientas y desactiva mascota y juegos. Cambiar recarga la interfaz.","Guild only keeps tools and disables the pet and games. Switching reloads the UI.")))
  add(out,c("accent",tr("Abre el menú con /guildhelper","Open the menu with /guildhelper")))
  if not ns.GuildOnly() then
    add(out,tr("Pausar la sincronización social en banda","Pause social sync in raids"),
      yesno(ns.db.ui.pauseSocialRaid),function()
        ns.db.ui.pauseSocialRaid=not ns.db.ui.pauseSocialRaid
        ns.GuildSync.CheckMode()
        refresh()
      end,kind(ns.db.ui.pauseSocialRaid))
  end
  gap(out)
  header(out, "Idioma / Language")
  local function setLang(l)
    return function()
      if ns.lang == l and ns.db.lang == l then return end
      ns.db.lang = l
      ReloadUI()
    end
  end
  out[#out + 1] = { text = L("Idioma del addon") .. c("muted", ns.db.lang and "" or L("  (ahora, el del juego)")),
    btn = "English", fn = setLang("en"), kind = (ns.lang == "en") and "primary" or "ghost",
    btn2 = "Español", fn2 = setLang("es"), kind2 = (ns.lang == "es") and "primary" or "ghost" }
  add(out,c("muted",tr("El cambio de idioma recarga la interfaz.","Changing language reloads the interface.")))
  gap(out)
  header(out, "General")
  if not ns.GuildOnly() then add(out,L("Cuadro de la mascota compacto "),
    yesno(UI.PetCompact()), function() UI.SetPetCompact(not UI.PetCompact()); UI.RefreshWindow() end, kind(UI.PetCompact())) end
  add(out,L("Avisos grandes en pantalla "),
    yesno(n.screenAll), function() n.screenAll = not n.screenAll; UI.RefreshWindow() end, kind(n.screenAll))
  add(out, L("Sonidos"), yesno(n.sound), function() n.sound = not n.sound; UI.RefreshWindow() end, kind(n.sound))
  if n.sound then
    local on = n.sndWarn ~= false
    add(out, tr("Sonido del aviso de un oficial ", "Officer alert sound "), yesno(on), function() n.sndWarn = not on; UI.RefreshWindow() end, kind(on),
      tr("Probar", "Test"), function() ns.RCWarnSound(true) end, "ghost")
  end
  if not ns.GuildOnly() then add(out,L("Bocadillos de la mascota "),
    yesno(n.bubble), function() n.bubble = not n.bubble; UI.RefreshWindow() end, kind(n.bubble)) end
  return
  end
  if not n.screenAll then add(out,c("accent",tr("Pantalla desactivada en General.","Screen alerts disabled in General."))) end
  out[#out+1]={text=tr("Solo para ti","Personal settings"),cells={tr("Solo para ti","Personal settings"),"",tr("Pantalla       Chat","Screen       Chat")},raidWidths={156,177}}
  for _,cat in ipairs(ns.NOTIF_CATS) do
    if ns.NotifAllowed(cat.key) then
    local key=cat.key
    local scr,cht=n.screen[key]~=false,n.chat[key]~=false
    add(out,cat.name,cht and "[x]" or "[  ]",function() n.chat[key]=not cht;UI.RefreshWindow() end,kind(cht),
      scr and "[x]" or "[  ]",function() n.screen[key]=not scr;UI.RefreshWindow() end,kind(scr and n.screenAll))
    out[#out].switch=true;out[#out].buttonWidth=77;out[#out].check=cht and 1 or 0;out[#out].check2=scr and 1 or 0
    out[#out].note=cat.desc
    end
  end
  gap(out)
  add(out, c("muted", L("Volver a dejarlo todo activado")), L("Restablecer"), function()
    ns.db.notif = nil
    UI.RefreshWindow()
  end, "ghost")
end

local function tabPerfil(S, out, inp)
  local me = ns.MyKey()
  header(out, L("Cómo te ven los demás"))
  add(out,c("accent",nm(me)),UI.nickEdit and L("Cerrar") or tr("Cambiar apodo","Edit name"),function() UI.nickEdit=not UI.nickEdit;refresh() end,"ghost")
  if not ns.GuildOnly() then add(out,c("muted",tr("Fichas, votos y puesto compartidos por cuenta.","Chips, votes and rank are shared by your account."))) end
  local last = S.nickT[me]
  if last and GetServerTime() < last + C.DAY then
    add(out, c("muted", L("Podrás cambiar el apodo otra vez en ") .. ns.FmtTime(last + C.DAY - GetServerTime()) .. "."))
  elseif UI.nickEdit then
    inp[#inp + 1] = { label = L("Tu apodo (2-16 caracteres, una vez al día)"), btn = L("Guardar apodo"), fn = function(txt)
      local ok, res = ns.SetNick(txt)
      if ok then ns.Print(L("Ahora te llamas ") .. res .. ".") else ns.Print(res) end
    end }
  end
  gap(out); header(out, L("Tus personajes"))
  local chars = ns.MyChars()
  if #chars == 0 then add(out, c("muted", L("Entra con tus personajes de la guild y aparecerán aquí."))) end
  for _, ch in ipairs(chars) do add(out, ch.name .. (ch.isMe and c("green", L("   (el que usas ahora)")) or "")) end
  if ns.GuildOnly() then
    gap(out);header(out,L("Sincronización con la guild"))
    local busy,missing,total,unknown=ns.Comm.Syncing()
    add(out,busy and ns.Comm.SyncText(missing,total,unknown) or tr("Solo Guild · Datos de hermandad","Guild only · Guild data"),
      tr("Sincronizar","Sync"),function() ns.GuildSync.Hello();refresh() end,"ghost")
    return
  end
  gap(out); header(out, L("Tus números"))
  local pos, n = ns.ChipRank()
  add(out, L("Fichas: ") .. c("accent", ns.Chips()) .. c("muted", L("   ·   puesto ") .. ns.Ord(pos) .. L(" de ") .. n .. L(" esta semana")))
  add(out, L("XP que le has dado: ") .. c("purple", floor(S.contrib[me] or 0)) .. c("muted", L("   ·   hoy: ") .. floor(S.today[me] or 0)))
  add(out, L("Caricias de hoy: ") .. ((S.pets and S.pets[me]) or 0) .. "/" .. C.PETS_PER_DAY)
  local wait = ns.CarryWait()
  if ns.Carrying() then add(out, c("ffff9940", L("Llevas a la mascota contigo (modo valiente).")))
  elseif wait > 0 then add(out, c("muted", L("Modo valiente disponible en ") .. ns.FmtTime(wait) .. "."))
  else add(out, L("Modo valiente disponible (pestaña Inicio).")) end
  -- con quien coincides: version, registros y como ve la mascota cada uno
  gap(out); header(out, L("Sincronización con la guild"))
  local myAt, myRecs, myPet = string.match(ns.Comm.MyPrint(), "^(%d+):(%d+):(%d+)$")
  myAt, myRecs = tonumber(myAt), tonumber(myRecs)
  local syncing, missing, total, unknown = ns.Comm.Syncing()
  add(out, c("muted", L("Tú: versión ") .. ns.VERSION .. " · " .. ns.Comm.RecCount() .. L(" registros") .. (syncing and (" · " .. ns.Comm.SyncText(missing, total, unknown)) or "")))
  local rows = {}
  local now = GetTime()
  for guid, p in pairs(ns.Comm.peers) do
    if now - p.t < C.SUMMARY_EVERY * 2 + 60 and guid ~= ns.Me() then rows[#rows + 1] = { guid = guid, p = p } end
  end
  table.sort(rows, function(x, y) return nm(x.guid) < nm(y.guid) end)
  if #rows == 0 then add(out, c("muted", L("Ahora mismo no hay nadie más conectado con el addon."))) end
  for _, r in ipairs(rows) do
    local p, st = r.p
    -- registros: los que le faltan a el y los que me faltan a mi (exacto, por autor)
    local tl, il = ns.Comm.PeerDiff(r.guid)
    local diff
    if tl == nil then diff = c("muted", L("comprobando..."))
    elseif tl == 0 and il == 0 then diff = c("green", L("mismos registros que tú"))
    else
      local parts = {}
      if tl > 0 then parts[#parts + 1] = L("le faltan ") .. tl end
      if il > 0 then parts[#parts + 1] = L("te faltan ") .. il end
      diff = c("accent", table.concat(parts, " · ") .. L(" registros"))
    end
    if p.old or p.proto ~= ns.PROTO then
      st = c("red", L("tiene la versión ") .. tostring(p.ver) .. L(": tiene que actualizar"))
    elseif p.ver ~= ns.VERSION then
      st = c("accent", L("versión ") .. tostring(p.ver) .. L(" (conviene actualizar)")) .. "  ·  " .. diff
    elseif tl == 0 and il == 0 and p.recs and p.at == myAt and p.recs == myRecs and p.pet ~= myPet then
      st = c("red", L("mismos datos pero ve otra mascota (avísame)"))
    elseif tl == 0 and il == 0 then st = c("green", L("coincide contigo"))
    else st = diff end
    add(out, nm(r.guid) .. "   " .. st)
  end
  if ns.Comm.whisperOK then
    add(out, c("muted", L("Mensajes privados entre addons: funcionan (la puesta al día va rápida).")))
  elseif ns.Comm.whisperBad then
    add(out, c("accent", L("Mensajes privados entre addons: no llegan. Se usa el canal de la guild, que es más lento.")))
  end
  local strictMiss = ns.Comm.SyncMissing(true)
  if not syncing and strictMiss > 0 then
    add(out, c("muted", L("Te faltan ") .. strictMiss .. L(" registros que solo tiene alguien con otra versión o desconectado. Llegarán solos cuando se conecte al día; mientras, puedes jugar con normalidad.")))
  end
  add(out, c("muted", L("Se comprueba cada 3 minutos. Si alguien sale con otra versión, que actualice en CurseForge.")))
  add(out, c("muted", L("¿No terminas de cuadrar con los demás? Borra los datos de este PC y vuelve a pedirlos (no pierdes nada tuyo).")),
    L("Resincronizar"), function()
      local ok, err = ns.Resync()
      ns.Print(ok and L("Pidiéndolo todo a la guild otra vez (tarda unos minutos)...") or err)
    end, "ghost")
end

local function tabLogros(S, out)
  local me = ns.MyKey()
  local got = (S.ach and S.ach[me]) or {}
  local ps = (S.ps and S.ps[me]) or {}
  local n, xp = 0, 0
  for _, a in ipairs(ns.ACHIEVEMENTS) do if got[a.key] then n = n + 1; xp = xp + a.xp end end
  local filter=UI.achFilter or "all"
  switches(out,n.."/"..#ns.ACHIEVEMENTS.." · "..xp.." XP",{{"pending",tr("Pendientes","Pending")},{"done",tr("Conseguidos","Earned")},{"all",tr("Todos","All")}},filter,function(k) UI.achFilter=k end)
  local items={}
  for i,a in ipairs(ns.ACHIEVEMENTS) do
    local done=got[a.key] and true or false
    if filter=="all" or done==(filter=="done") then
      local v=a.stat and min(a.goal,ps[a.stat] or 0) or 0
      items[#items+1]={a=a,i=i,done=done,v=v,p=done and 100 or (a.stat and v*100/a.goal or 0)}
    end
  end
  table.sort(items,function(x,y) if x.done~=y.done then return not x.done end if x.p==y.p then return x.i<y.i end return x.p>y.p end)
  if #items==0 then add(out,c("muted",filter=="pending" and tr("¡Todos conseguidos!","All earned!") or tr("Sin logros todavía.","No achievements yet."))) end
  for _,e in ipairs(items) do
    local a=e.a
    local state=e.done and c("green",tr("Hecho","Done")) or (a.stat and e.v.."/"..a.goal or "")
    out[#out+1]={text=a.name.."  "..a.desc,cells={a.name,c("muted",a.desc),state.."  "..c("accent","+"..a.xp.." XP")},raidWidths={136,136},meter=e.p}
  end
  -- quien tiene mas logros
  local list = {}
  for _, k in ipairs((function() local t = {} for a in pairs(S.ach or {}) do t[#t + 1] = a end table.sort(t) return t end)()) do
    local cnt = 0
    for _ in pairs(S.ach[k]) do cnt = cnt + 1 end
    list[#list + 1] = { a = k, n = cnt }
  end
  table.sort(list, function(x, y) if x.n ~= y.n then return x.n > y.n end return x.a < y.a end)
  if #list > 0 then
    gap(out); header(out, L("Cazadores de logros"))
    for i = 1, min(5, #list) do add(out, i .. ". " .. nm(list[i].a) .. c("muted", "  " .. list[i].n .. L(" logros"))) end
  end
end

local function helpRows(S, out)
  header(out, L("Mascota"))
  add(out, c("white", L("Inicio")) .. L("   cómo está, su personalidad, su capricho, rescates y modo valiente"))
  add(out, c("white", L("Votaciones")) .. L("   nombre de la mascota (10 min) y epitafios"))
  add(out, c("white", L("Aventuras y jefes")) .. L("   aventuras (se votan), apuestas y combates en directo contra jefes"))
  add(out, c("white", L("Armario")) .. L("   votar qué lleva puesto"))
  add(out, c("white", L("Diario")) .. L("   lo que escribe cada noche (sin filtro)"))
  add(out, c("white", L("Historia")) .. L("   cementerio y álbum de recuerdos"))
  header(out, "Guild")
  add(out, c("white", "Roster") .. L("   apunta tu personaje (rol, main o alter) y resumen por roles y clases"))
  add(out, c("white", L("Personajes")) .. L("   todos los personajes con el addon y su ficha de equipo"))
  add(out, c("white", L("Profesiones")) .. L("   quién tiene cada profesión y a qué nivel, con buscador"))
  add(out, c("white", L("Ranking")) .. L("   XP a la mascota, fichas, logros, misiones, pesca, deathroll, equipo..."))
  add(out, c("white", L("Reclutar")) .. L("   anuncio de reclutamiento cada cierto tiempo (con un clic)"))
  header(out, L("Juegos"))
  add(out, c("white", "Casino") .. L("   deathroll, blackjack, crash, tragaperras y dados"))
  add(out, c("white", L("Gemas")) .. L("   junta 3 o más iguales; fichas según los puntos"))
  add(out, c("white", L("La Huida")) .. L("   corre y esquiva huyendo de Hogger; Modo TikTok para dejarlo de fondo"))
  add(out, c("white", L("Torneo")) .. L("   torneo semanal de deathroll (inscripción de lunes a miércoles)"))
  add(out, c("white", L("Fichas y premio")) .. L("   premio semanal, ganadores y cómo ganar fichas"))
  add(out, c("white", "Wowdle") .. L("   la palabra de WoW del día"))
  header(out, L("Tú"))
  add(out, c("white", L("Mi perfil")) .. L("   tu apodo, tus personajes y tus números"))
  add(out, c("white", L("Logros")) .. L("   lo que has conseguido y lo que te falta"))
  add(out, c("white", L("Ajustes")) .. L("   qué avisos ver (en pantalla o en el chat), sonidos y bocadillos"))
  header(out, L("Comandos"))
  add(out, L("/mascota  ·  /mascota estado  ·  /mascota fichas  ·  /mascota acariciar"))
  add(out, L("/mascota apodo Nombre  ·  /mascota reto Nombre Apellido 50  ·  /mascota aceptar  ·  /mascota tirar  ·  /mascota cancelar"))
  add(out, L("/mascota aventura facil|media|peligrosa  ·  /mascota si  ·  /mascota no"))
  add(out, L("/mascota jefe hogger  ·  /mascota jefe si  ·  /mascota luchar atacar|curar|defender|animar"))
  add(out, L("/mascota torneo  ·  /mascota torneo listo"))
  add(out, L("Eventos: /mascota regalo  ·  /mascota trato  ·  /mascota hoguera  ·  /mascota uva"))
  add(out, L("Oficiales: /mascota cumpleguild 15/3 (fecha del cumpleaños de la guild)"))
  add(out, L("/mascota tamaño ventana 120  ·  /mascota reset  ·  /mascota mostrar  ·  /mascota resincronizar"))
end

ns.UITabs.tabAjustes = tabAjustes
ns.UITabs.tabPerfil = tabPerfil
ns.UITabs.tabLogros = tabLogros
local query={text=""}
function ns.UITabs.tabAyuda(S,out,inp)
  local function search(txt)
    if txt~=query.text then query.text=txt;refresh() end
    return true
  end
  if inp then inp[1]={label=tr("Buscar tema o comando","Search topics or commands"),btn=L("Buscar"),guildSearch=query,fn=search,onChange=search} end
  local topics={"inicio","votos","aventuras","armario","diario","historia","roster","personajes","profesiones","ranking","reclutar","jugar","gemas","huida","torneo","fichas","wowdle","perfil","logros","ajustes"}
  local rows={}
  if not ns.GuildOnly() then helpRows(S,rows) end
  local i=0
  local function match(t) return string.find(string.lower(t),string.lower(query.text),1,true) end
  local aliases={
    prep="repaso repasar banda raid check avisar poción pocion frascos elixires susurrar whisper pociones potions frasco comida aceite buffs durabilidad reparar enchants",
    tareas="seguimiento seguir diaria semanal track tracking",
    ajustes="sonido audio avisos alertas sound alerts modo solo guild",
    funciones="trinkets importar exportar sims",
    midia="spec especialización especializacion spec /guildhelper dia /guildhelper today",
    roster="rol roles main alter miembros members",
    personajes="equipo gear ficha",
    botin="sr loot reservas +1"
  }
  local function link(k,t)
    if match(t.." "..k.." "..(aliases[k] or "")) then add(out,t,tr("Abrir","Open"),function() UI.OpenTab(k) end,"ghost") end
  end
  link("botin",tr("Botín · Reservas, reparto, tiradas y +1","Loot · Reserves, rolls and +1"))
  link("prep",tr("Preparación · Consumibles, encantamientos y repaso de banda (oficiales)","Readiness · Consumables, enchants and raid check (officers)"))
  link("bis",tr("BiS · Equipo y alternativas","BiS · Gear and alternatives"))
  link("midia",tr("Resumen · /guildhelper resumen","Summary · /guildhelper summary"))
  link("tareas",tr("Tareas · Diarias y semanales","Tasks · Daily and weekly"))
  link("funciones",tr("Herramientas · Tiradas, abalorios y simulador","Tools · Rolls, trinkets and simulator"))
  if match("sincronizar resincronizar sincronización sincronizacion sync /guildhelper sync") then
    add(out,tr("Sincronizar con la hermandad · /guildhelper sync","Sync guild data · /guildhelper sync"))
  end
  if ns.GuildOnly() then
    for _,k in ipairs({"roster","personajes","profesiones","ranking","reclutar","perfil","ajustes"}) do
      link(k,L(({roster="Roster",personajes="Personajes",profesiones="Profesiones",ranking="Equipo",reclutar="Reclutar",perfil="Mi perfil",ajustes="Ajustes"})[k]))
    end
    if query.text=="" then add(out,c("muted",tr("/guildhelper · /guildhelper ajustes","/guildhelper · /guildhelper settings"))) end
    if #out==0 then add(out,tr("Sin coincidencias","No matches")) end
    return
  end
  link("grindr",tr("Grindr · Perfiles del día","Grindr · Daily profiles"))
  link("cluewow",tr("ClueWoW · Pistas y sospechosos","ClueWoW · Clues and suspects"))
  for _,d in ipairs(rows) do
    if not d.header and not d.gap then
      i=i+1
      if topics[i] then link(topics[i],d.text)
      elseif match(d.text) then out[#out+1]=d end
    end
  end
  if #out==0 then add(out,tr("Sin coincidencias","No matches")) end
end

-- Tu > Funcionalidades: las herramientas que se pueden encender o apagar (tiradas, BiS, trinkets, simulador)
local function tabFunciones(S, out)
  local function yesno(v) return v and L("Sí") or "No" end
  local function kind(v) return v and "primary" or "ghost" end
  header(out,L("Botín"))
  gap(out)
  add(out, L("Tiradas de botín: ver quién elige Necesidad, Codicia o Pasar ") .. c("muted", L("(debajo de la ventana de tirada del juego)")),
    yesno(ns.RollsOn()), function() ns.SetRollsOn(not ns.RollsOn()); UI.RefreshWindow() end, kind(ns.RollsOn()))
  if ns.RollsOn() then
    -- el texto dice las dos opciones; el boton muestra la que esta puesta y al pulsarlo cambia a la otra
    add(out, L("   Estilo de las tiradas: ") .. c("muted", L("clásico (solo texto) o moderno (iconos, como en retail)")),
      UI.RollsModern() and L("Moderno") or L("Clásico"), function() UI.RollsSetModern(not UI.RollsModern()); UI.RefreshWindow() end, "ghost")
  end
  add(out, L("Al entrar en una mazmorra, avisar de lo que te falta de tu BiS que cae ahí ") .. c("muted", L("(también /mascota bis aqui)")),
    yesno(ns.BisHereOn()), function() ns.db.bisHereOff = ns.BisHereOn() and true or nil; UI.RefreshWindow() end, kind(ns.BisHereOn()))
  add(out, L("En el tooltip de los objetos, de quién de la guild es BiS o sub-BiS ") .. c("muted", L("(según su clase y rol del roster)")),
    yesno(ns.BisWhoOn()), function() ns.db.ui.bisWho = (not ns.BisWhoOn()) or nil; UI.RefreshWindow() end, kind(ns.BisWhoOn()))
  add(out, L("Ventanas propias de Necesidad / Codicia / Pasar ") .. c("muted", L("(máximo 3 desplegadas, el resto minimizadas; apagado = las del juego)")),
    yesno(ns.GroupLootOn()), function() ns.SetGroupLoot(not ns.GroupLootOn()); UI.RefreshWindow() end, kind(ns.GroupLootOn()))
  add(out, L("Ventanita para tirar los dados cuando el que reparte empieza una tirada ") .. c("muted", L("(solo en grupos de la guild)")),
    yesno(ns.RollPopupOn()), function() ns.db.ui.rollPopup = not ns.RollPopupOn(); if not ns.RollPopupOn() then ns.RollPopupEnd(nil) end; UI.RefreshWindow() end, kind(ns.RollPopupOn()))
  add(out, L("En mazmorras y bandas, texto con la zona y el terreno donde estás, y aviso de trinkets del terreno ") .. c("muted", L("(se mueve arrastrándolo)")),
    yesno(ns.RaidZoneOn()), function() ns.db.ui.raidZone = (not ns.RaidZoneOn()) or nil; pcall(ns.RaidZoneUpdate); UI.RefreshWindow() end, kind(ns.RaidZoneOn()))
  add(out, L("Trinkets recomendados al poner de objetivo a un jefe y por terreno ") .. c("muted", L("(los que guardes para cada jefe, contra no-muertos y demonios, y los que mejoran en el terreno)")),
    yesno(ns.BossTrinketOn()), function() ns.db.ui.bossTrinket = not ns.BossTrinketOn(); if not ns.BossTrinketOn() and ns.BossTrinketPopup() then ns.BossTrinketPopup():Hide() end; UI.RefreshWindow() end, kind(ns.BossTrinketOn()))
  add(out, L("Barra de trinkets ") .. c("muted", L("(cambio rápido de trinkets; también /mascota trinkets)")),
    yesno(UI.TrinketShown()), function() UI.TrinketInit(not UI.TrinketShown()); UI.RefreshWindow() end, kind(UI.TrinketShown()))
  if UI.TrinketShown() then
    add(out, L("   Bloquear la barra de trinkets ") .. c("muted", L("(sin asa ni botón de cerrar, no se mueve)")),
      yesno(UI.TrinketLocked()), function() UI.TrinketSetLock(not UI.TrinketLocked()); UI.RefreshWindow() end, kind(UI.TrinketLocked()))
    local sm = UI.TrinketShowMode()
    local smTxt = (sm == "combate" and L("solo en combate")) or (sm == "instancia" and L("solo en mazmorras y bandas")) or L("siempre")
    add(out, L("   En combate, dejar el cambio de trinket apuntado y hacerlo al salir: ") .. c("muted", L("(sale en pequeño en la esquina del trinket)")),
      yesno(ns.TrinketQueueOn()), function()
        if ns.TrinketQueueOn() then ns.db.ui.trinketQueue = false; ns.TrinketQueue(13, nil); ns.TrinketQueue(14, nil) else ns.db.ui.trinketQueue = nil end
        UI.TrinketRefresh(); UI.RefreshWindow()
      end, kind(ns.TrinketQueueOn()))
    add(out, L("   Lista para cambiar de trinket (clic derecho): ") .. c("muted", L("hacia abajo o hacia arriba de la barra")),
      UI.TrinketMenuUp() and L("Hacia arriba") or L("Hacia abajo"), function() UI.TrinketSetMenuUp(not UI.TrinketMenuUp()); UI.RefreshWindow() end, "ghost")
    add(out, c("muted", L("   Atajos de teclado: Opciones del juego > Atajos > Addons (los que empiezan por Guild Helper). La tecla sale encima de cada trinket.")))
    add(out, L("   Cuándo se ve la barra: ") .. c("white", smTxt), L("Cambiar"), function()
      UI.TrinketSetShow((sm == nil and "combate") or (sm == "combate" and "instancia") or nil)
      UI.RefreshWindow()
    end, "ghost")
  end
  gap(out); header(out,tr("Rendimiento","Performance"))
  local light=not (ns.db.ui and ns.db.ui.fullRaid)
  add(out,tr("Bajo consumo en grupos, mazmorras y bandas","Reduce background updates in parties, dungeons and raids"),yesno(light),
    function() ns.db.ui=ns.db.ui or {}; ns.db.ui.fullRaid=light; UI.RefreshWindow() end,kind(light))
  gap(out); header(out, L("Simulador"))
  add(out, L("Tu equipo puesto y lo que llevas en las bolsas, en un solo texto para pegar en el simulador ") ..
    c("muted", L("(también vale en wowsims.com/forever: Importar > Addon)")), L("Copiar equipo"), function() ns.SimExportShow() end, "success")
end
function ns.UITabs.tabFunciones(S,out)
  local first=#out+1
  tabFunciones(S,out)
  local labels={
    {"Tiradas de botín","Loot rolls"},{"Estilo de las tiradas · clásico / moderno","Roll style · classic / modern"},
    {"BiS que cae aquí","Local BiS drops"},{"BiS en objetos","BiS in tooltips"},
    {"Necesidad, Codicia y Pasar","Need, Greed and Pass"},{"Dados de reparto","Master loot dice"},
    {"Zona y terreno","Zone and terrain"},{"Trinkets recomendados","Suggested trinkets"},{"Barra de trinkets","Trinket bar"}}
  if not ns.RollsOn() then table.remove(labels,2) end
  local j=0
  for i=first,#out do
    local d=out[i]
    if d.btn and j<#labels then
      j=j+1;d.note=d.text;d.text=tr(labels[j][1],labels[j][2]);d.switch=true
    end
  end
end
