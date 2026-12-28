print("34. Resumen y seguimiento por personaje")
local h=dofile("harness.lua")
local function run(only)
  local cl=h.Client(only and "Solo Dia" or "Todo Dia",3)
  cl.level=60;cl.saved={ui={onlyGuild=only}}
  h.Login(cl);h.Settle(30,.25)
  local n=cl.ns
  cl.env.GetSpecialization=function() return 2 end
  local ui=n.UI
  local function rows(render)
    local out={}
    render(n.S,out,{})
    return out
  end
  local function find(render,label)
    for _,r in ipairs(rows(render)) do
      if r.text:find(label,1,true) then return r end
    end
  end
  check(ui.SEC_OF.midia.key=="guild" and ui.SEC_OF.midia.tabs[1]=="midia","Resumen abre la lista de Guild")
  h.Slash(cl,"dia")
  check(ui.odyn.links.midia.mark:IsShown(),"Resumen accesible desde ambos modos")
  local win=n.UIK.state.win
  check(win.secs.guild and (not win.secs.juegos)==only and (not win.secs.mascota)==only,"secciones superiores según el modo")
  check(ui.odyn.spec:IsShown() and ui.dayPicker.options[1].online,"selector de especialización automático")
  local oldWidth,oldSet=win.GetWidth,win.secs.guild.SetWidth
  local span
  win.secs.guild.SetWidth=function(_,w) span=w end
  for _,size in ipairs({{700,500},{820,560},{1400,1000}}) do
    win.GetWidth=function()return size[1] end;ui.UpdateWidths()
    check(span==math.floor((size[1]-18)/(only and 2 or 4))-4 and ui.odyn.links.midia.mark:IsShown(),"navegación al redimensionar "..size[1])
  end
  win.GetWidth,win.secs.guild.SetWidth=oldWidth,oldSet
  check(not n.TodoTracked("writ") and #n.TodoPendingList("d")==0 and not find(ui.TabMyDay,"Libranza"),"diaria desactivada")
  check(#n.TodoPendingList("w")==2 and find(ui.TabMyDay,"0/2"),"semanales seguidas a nivel 60")
  local writ=find(ui.TabTareas,"Libranza")
  check(writ and writ.btn=="Seguir","botón de seguimiento")
  writ.fn()
  check(find(ui.TabMyDay,"Libranza") and #n.TodoPendingList("d")==1,"seguir incluye diaria en panel y recordatorio")
  writ.fn2()
  check(n.TodoDone("writ") and not find(ui.TabMyDay,"Libranza") and find(ui.TabMyDay,"1/3"),"hecha actualiza progreso")
  find(ui.TabTareas,"Libranza").fn()
  check(n.TodoDone("writ") and find(ui.TabMyDay,"0/2"),"dejar de seguir conserva la marca")
  find(ui.TabTareas,"Libranza").fn()
  find(ui.TabTareas,"Pix Xizzix").fn()
  n.TodoDedicatedStudy=function() return 0 end
  check(find(ui.TabMyDay,"Estudio dedicado"),"profesión lista")
  find(ui.TabTareas,"Estudio dedicado").fn()
  check(not find(ui.TabMyDay,"Estudio dedicado"),"oculta el cooldown sin seguimiento")
  n.RCMyStatus=function() return {dur=42,noEnch=2,pots=3,readable=true,
    rows={{label="comida"},{label="frasco"},{label="opcional",opt=true}},
    scan={{status="bag"},{status="missing"},{status="missing"}}} end
  n.LootCurrentRaid=function() return 16597 end
  check(find(ui.TabMyDay,"42%") and find(ui.TabMyDay,"comida") and find(ui.TabMyDay,"0/2 reservas"),"preparación y reservas personales")
  check(find(ui.TabMyDay,"Por conseguir") and not find(ui.TabMyDay,"opcional"),"separa faltantes y objetos en bolsas")
  local dur=find(ui.TabMyDay,"42%")
  check(dur.cells[1]=="Durabilidad" and dur.cells[2]:find("42%%") and dur.btn=="Detalles","etiqueta, estado y acción separados")
  dur.fn()
  check(ui.odyn.links.prep.mark:IsShown(),"enlace a Preparación")
  check(ui.SEC_OF.midia.key=="guild" and ui.SEC_OF.midia.tabs[1]=="midia","Resumen abre la lista de Guild")
  h.Slash(cl,"dia");find(ui.TabMyDay,"0/2 reservas").fn()
  check(ui.odyn.links.botin.mark:IsShown(),"enlace a Botín")
  h.Logout(cl);h.Login(cl);h.Settle(15,.25)
  check(cl.ns.TodoTracked("writ") and not cl.ns.TodoTracked("indemand") and not cl.ns.TodoTracked("study"),"seguimiento persistente por personaje")
  local alt=h.Client(only and "Otro Solo" or "Otro Todo",3)
  alt.saved=cl.saved
  h.Login(alt)
  check(not alt.ns.TodoTracked("writ") and alt.ns.TodoTracked("indemand"),"un alter de la misma cuenta tiene sus propias preferencias")
  alt.ns.S=nil
  alt.ns.UI.OpenTab("midia")
  check(alt.ns.UI.odyn.links.midia.mark:IsShown(),"Resumen sin datos de hermandad")
  alt.ns.UI.OpenTab("tareas")
  check(alt.ns.UI.odyn.links.tareas.mark:IsShown(),"Tareas sin datos de hermandad")
end
run(false)
run(true)
