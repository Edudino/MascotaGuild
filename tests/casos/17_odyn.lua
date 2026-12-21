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
u.OpenTab("botin")
press("Barrow Deeps")
check(rows(objects)==10 and u.raidInset>0,"primer jefe y columna lateral")
press("Umbrinoth")
check(rows(objects)==21,"ultimo jefe con todas las alternativas de botin")
local w=u._inputs[1]
w.def.onChange("chillhowl");u.RefreshWindow()
check(rows(objects)==10,"busqueda en todos los jefes")
w.def.onChange("");u.RefreshWindow()
press("Reservas de la guild")
check(u.raidInset==0 and not w.def,"reservas separadas del buscador")
press("Reparto y +1")
check(w.def and w.def.kind=="picker","controles de oficial")
press("Historial")
check(not w.def and u.raidInset==0,"historial sin entradas de reparto")
press("Botín")
press("Hyjal Summit")
check(n.UIK.state.lootInst==16597 and rows(objects)>0,"cambio de banda")
u.OpenTab("prep")
check(u.raidInset==0 and get("Pendiente") and get("Repasar la banda") and not w.def,"preparacion compacta de oficial")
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
