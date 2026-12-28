local h=dofile("harness.lua")
local a=h.Client("Odyn Luz",0)
local b=h.Client("Caro Paz",3)
h.Login(a);h.Login(b);h.Settle(20)
local n,u=a.ns,a.ns.UI
local controls={}
local make=n.UIK.button
n.UIK.button=function(...)
  local btn=make(...)
  controls[#controls+1]=btn
  return btn
end
local function get(label)
  for _,btn in ipairs(controls) do
    if btn:IsShown() and btn.label:GetText():find(label,1,true) then return btn end
  end
end
local function press(label)
  local btn=assert(get(label),label)
  btn.fn()
end
local function rows(match)
  local count=0
  for _,r in ipairs(u._rows) do
    if r:IsShown() and match(r) then count=count+1 end
  end
  return count
end
local function objects(r) return r.itemId and r.btn:IsShown() end
local lookups,models={},{}
local originalFrame=a.env.CreateFrame
a.env.CreateFrame=function(kind,...)
  local f=originalFrame(kind,...)
  if kind=="PlayerModel" then
    f.SetCreature=function(self,id) models[id]=self end
    f.GetDisplayInfo=function(self) return rawget(self,"resolved") end
  end
  return f
end
a.env.SetPortraitTextureFromCreatureDisplayID=function(tex,id)
  lookups[id]=(lookups[id] or 0)+1
  tex.portraitID=id
end
local function noBoss()
  for _,btn in ipairs(controls) do if btn:IsShown() and rawget(btn,"bossKey") then return false end end
  return true
end
u.OpenTab("botin")
press("Barrow Deeps")
check(rows(objects)==10 and u.raidInset>0,"primer jefe y columna lateral")
local first=assert(get("Chillhowl"))
check(first.face.portraitID==141938 and first.amount:GetText()=="10","retrato y cantidad independientes en el selector de reservas")
local calls=lookups[141938]
u.RefreshWindow()
check(lookups[141938]==calls,"repintar no vuelve a pedir el mismo retrato")
first:GetScript("OnEnter")(first)
first:GetScript("OnLeave")(first)
check(lookups[141938]==calls+1,"el retrato ampliado sólo se pide al pasar el ratón")
-- Al reducir la altura útil, los últimos jefes se consultan con el paginador.
local function lastBoss()
  if not get("Umbrinoth") then press(">") end
  return assert(get("Umbrinoth"))
end
local last=lastBoss()
check(models[259913] and last.face.faceKey=="Umbrinoth","Umbrinoth pide su apariencia por NPC")
press("Umbrinoth")
check(rows(objects)==28,"Umbrinoth muestra sus 28 objetos, incluidos los siete confirmados")
local w=u._inputs[1]
w.def.onChange("chillhowl");u.RefreshWindow()
check(rows(objects)==10,"busqueda en todos los jefes")
local m=assert(models[259913])
m.resolved=777777
m:GetScript("OnModelLoaded")(m)
check(get("Chillhowl").face.portraitID==141938,"una carga tardía no pisa el retrato filtrado")
w.def.onChange("");u.RefreshWindow()
check(lastBoss().face.portraitID==777777,"al limpiar el filtro se recupera el retrato resuelto")
press("Reservas de la guild")
check(noBoss() and u.raidInset==0 and not w.def,"reservas separadas del buscador")
press("Reparto y +1")
check(noBoss() and w.def and w.def.kind=="picker","controles de oficial")
press("Historial")
check(noBoss() and not w.def and u.raidInset==0,"historial sin entradas de reparto")
press("Botín")
press("Hyjal Summit")
check(n.UIK.state.lootInst==16597 and rows(objects)>0,"cambio de banda")
check(get("Bandalar").face.portraitID==136071 and models[250081],"cambio de banda renueva el retrato y pide a Vaelorian")
a.env.SetPortraitTextureFromCreatureDisplayID=nil
press("Onyxia")
check(get("Onyxia's Lair") and not noBoss() and rows(objects)>0,"sin API de retratos el botón de Onyxia sigue funcionando")
a.env.CreateFrame=originalFrame
u.OpenTab("prep")
check(noBoss() and u.raidInset==0 and get("Pendiente") and get("Repasar la banda") and not w.def,"preparacion compacta de oficial")
local function cells(r) return rawget(r,"odynCols") and r.odynCols[1]:IsShown() end
local short=rows(cells)
press("Todo")
check(rows(cells)>=short and rows(cells)>0,"la vista completa incluye opcionales")
press("Editar lista")
check(w.def and w.def.kind=="picker" and u._inputs[2].def.bis,"editor completo separado")
press("Volver")
check(not w.def and get("Todo"),"regreso al resumen")
u.OpenTab("bis")
check(not u.raidPanel:IsShown() and u.raidInset==0 and u.raidTop==0,"el panel no tapa otras pestanas")
local officer=false
local base=b.ns.UIK.button
b.ns.UIK.button=function(...)
  if select(4,...)=="Repasar la banda" then officer=true end
  return base(...)
end
b.ns.UI.OpenTab("prep")
check(not officer,"no se ofrece informe de oficiales a miembros")

-- Navegación, permisos y cambios reversibles.
do
  local function rows(client,page)
    local defs={}
    client.UI.settingsPage=page
    client.UITabs.tabAjustes(client.S,defs)
    return defs
  end
  check(rows(n,"general")[1].btn4=="Oficiales","controles de oficial en su propia sección")
  check(not rows(b.ns,"guild")[1].btn4 and not b.ns.UI.settingsPage,"un miembro no accede a Oficiales")
  local alerts=rows(n,"alerts")
  local first=n.NOTIF_CATS[1].key
  local function enabled() return n.Notif().chat[first]~=false end
  local initial=enabled()
  alerts[3].fn()
  check(initial~=enabled(),"cambia el canal de avisos")
  rows(n,"alerts")[3].fn()
  check(initial==enabled(),"restaura el canal de avisos")
  for _,pair in ipairs({{"Necesidad, Codicia y Pasar",n.GroupLootOn},{"Dados de reparto",n.RollPopupOn},{"Trinkets recomendados",n.BossTrinketOn}}) do
    local function toggle()
      for _,d in ipairs(rows(n,"tools")) do if d.text==pair[1] then d.fn();return true end end
    end
    local before=pair[2]()
    check(toggle() and pair[2]()~=before and toggle() and pair[2]()==before,"interruptor reversible "..pair[1])
  end
  u.OpenTab("funciones")
  check(u.settingsPage=="tools" and u.odyn.links.ajustes.mark:IsShown(),"acceso anterior abre Herramientas")
  u.OpenTab("ayuda")
  u._inputs[1].def.fn("reservas")
  check(u._rows[1].text:GetText():find("Botín",1,true),"búsqueda de reservas en Ayuda")
  u._rows[1].btn.fn()
  check(u.odyn.links.botin.mark:IsShown(),"Ayuda lleva al menú correspondiente")
  u.OpenTab("inicio")
  u._rows[1].btn.fn()
  check(u.todayOpen,"desplegar el resumen diario")
  u._rows[1].btn.fn()
  check(not u.todayOpen,"plegar el resumen diario")
  u.OpenTab("logros")
  u._rows[1].btn3.fn()
  check(u.achFilter=="pending","filtro de logros pendientes")
  u._rows[1].btn2.fn()
  check(u.achFilter=="done","filtro de logros conseguidos")
end
