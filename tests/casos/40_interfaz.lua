print("40. Interfaz y envío privado por lotes")
local h=dofile("harness.lua")
local o,m,b,c=h.Client("Jefa Sol",0),h.Client("Agua Mar",3),h.Client("Bella Luz",3),h.Client("Cris Luna",3)
m.saved={ui={onlyGuild=true}}
for _,cl in ipairs({o,m,b,c}) do cl.level=60;h.Login(cl) end
h.Settle(45,.25)
for _,cl in ipairs({o,m}) do
  local n,e=cl.ns,cl.env
  local ui=n.UI
  e.GetSpecialization=function()return 2 end
  ui.OpenTab("tareas")
  e.SlashCmdList.GUILDHELPER("resumen")
  check(n.UIK.state.currentTab=="midia","/guildhelper resumen en ambos modos")
  local function rows(fn)
    local list,inp={},{}
    fn(n.S,list,inp)
    return list,inp
  end
  local _,input=rows(n.UITabs.tabAyuda)
  for _,q in ipairs({"repaso","seguimiento","pociones","avisar","sonido"}) do
    input[1].fn(q)
    local out=rows(n.UITabs.tabAyuda)
    check(out[1] and out[1].fn~=nil,"Ayuda encuentra "..q)
  end
  input[1].fn("zzxxxzzz")
  check(rows(n.UITabs.tabAyuda)[1].text=="Sin coincidencias","búsqueda sin resultados")
  input[1].fn("")
  n.PrepRowsFor=function() return {{kind="potion",ids={13444},label="Mana"}} end
  n.PrepGear=function()return {},95,1 end
  n.PrepEnchFor=function()return {head={enchant=1503},chest={enchant=1891}} end
  e.GetInventoryItemLink=function(_,slot) if slot==1 then return "item:123:1503:0" elseif slot==5 then return "item:124:999:0" end end
  e.C_UnitAuras=nil
  e.UnitBuff=function()end
  e.C_Item=e.C_Item or {}
  e.C_Item.GetItemCount=function(id) return id==13444 and 3 or 0 end
  local links=rows(ui.TabMyDay)
  local visited={}
  local scroll=n.UIK.state.win.scroll
  scroll.SetVerticalScroll=function(_,y) visited[#visited+1]=y end
  for _,r in ipairs(links) do
    if r.btn=="Detalles" or r.btn=="Ver tarea" or r.btn=="Ver lista" then r.fn() end
  end
  check(#visited>=4 and visited[#visited]~=visited[#visited-1],"enlaces a tareas distintas")
  _G.H_CAPTURE={}
  links[2].fn()
  local data=table.concat(_G.H_CAPTURE," ")
  _G.H_CAPTURE=nil
  check(data:find("Preparada x3") and data:find("Pendientes %(0%)"),"pociones en bolsas preparadas")
  check(data:find("Mejoras sugeridas") and #ui.prepShopping==0,"alternativa sin compra obligatoria")
  ui.OpenTab("botin")
  local w=ui._inputs[1]
  local function typeText(txt)
    w.box:SetText(txt); w.box:GetScript("OnTextChanged")(w.box)
  end
  typeText("Ragnaros")
  check(w.btn.label:GetText()=="Limpiar" and n.UIK.state.lootFilter=="ragnaros","filtro sin acción de reserva")
  w.btn.fn()
  check(not n.UIK.state.lootFilter,"limpiar filtro")
  n.ItemName=function() return "Objeto de prueba" end
  typeText("12345")
  check(w.btn.label:GetText()=="Reservar" and w.label:GetText():find("Objeto de prueba"),"vista previa de reserva")
  local saved=n.S
  n.S=nil
  _G.H_CAPTURE={}
  ui.OpenTab("ayuda");ui.OpenTab("prep");ui.OpenTab("botin")
  data=table.concat(_G.H_CAPTURE," ");_G.H_CAPTURE=nil
  check(data:find("Buscar tema") and not data:find("datos de la mascota"),"ayuda y herramientas sin datos de hermandad")
  n.S=saved
  ui.OpenTab("midia")
end
local n,e=o.ns,o.env
local units={raid1=o,raid2=m,raid3=b,raid4=c}
local base=e.UnitGUID
e.IsInRaid=function()return true end
e.GetNumGroupMembers=function()return 4 end
e.UnitGUID=function(u) if units[u] then return units[u].guid end return base(u) end
n.UnitFullName=function(u)return units[u].name end
n.IsGuildGroup=function()return true end
local function result(food)
  return {food=food,oil="-",flask="-",el=0,elNeed=0,pots=0,dur=90,noEnch=0}
end
n.RC.token=50
n.RC.answers={[o.guid]=result("0"),[m.guid]=result("b"),[c.guid]=result("1")}
local sent,signals={},0
e.SendChatMessage=function(txt,chan,_,to) sent[#sent+1]={txt,chan,to} end
local send=n.Comm.SendNow
n.Comm.SendNow=function(msg,...) if msg:find("^C;w;") then signals=signals+1 end;return send(msg,...) end
n.RCShow()
local p=n.RCFrame()
local d=p.preview
check(n.RCAnnounceText():find("Sin usar · comida: Agua Mar",1,true),"sin usar y falta separados")
for _,row in ipairs(p.rows) do
  if row.guid==c.guid then check(not row[6]:GetText():find("ff4040"),"cero opcional neutro") end
end
p.say.fn()
check(d:IsShown() and #sent==0 and d.content:GetText():find("Agua Mar"),"vista previa pública")
d.cancel.fn()
p.tabs[2].fn()
p.all.fn()
local txt=d.content:GetText()
check(txt:find("Agua Mar") and txt:find("Bella Luz") and not txt:find("Cris Luna") and not txt:find("Jefa Sol") and #sent==0,"privados a pendientes y sin respuesta fuera del filtro")
d.send.fn()
check(#sent==1 and sent[1][2]=="WHISPER","envío espaciado")
h.Settle(2,.1)
check(#sent==2 and sent[2][2]=="WHISPER" and sent[1][3]~=sent[2][3] and signals==1,"un susurro por persona y señal solo para la comida sin usar")
p.all.fn()
check(not d:IsShown(),"no repetir inmediatamente")
h.Settle(6,.25)
p.all.fn();d.send.fn();p.stop.fn();h.Settle(2,.25)
check(#sent==3,"detener la cola")
h.Settle(6,.25)
p.all.fn();d.send.fn();n.RC.token=51;h.Settle(2,.25)
check(#sent==4,"no enviar tras otro repaso")
local before=signals
p.say.fn();d.send.fn()
check(#sent==5 and sent[5][2]=="RAID" and signals==before,"publicación confirmada sin audio")
-- 40 jugadores, paginación y cambios de disponibilidad entre vista previa y envío.
h.Settle(6,.25)
for i=5,40 do units["raid"..i]={guid="Player-4184-"..i,name="Persona "..i} end
e.GetNumGroupMembers=function()return 40 end
p.all.fn()
check(d.page:GetText()=="1 / 10" and d.next:IsShown(),"38 privados se paginan")
for _=1,9 do d.next.fn() end
check(d.page:GetText()=="10 / 10","última página accesible")
for i=5,40 do n.RC.answers[units["raid"..i].guid]=result("1") end
n.RC.answers[b.guid]=result("1")
d.send.fn()
h.Settle(3,.25)
check(#sent==6 and sent[6][3]=="Agua-Mar","omite a quienes ya están listos")
h.Settle(6,.25)
n.RC.answers[b.guid]=nil
e.InCombatLockdown=function()return true end
p.all.fn()
check(not d:IsShown() and #sent==6,"sin lote en combate")
