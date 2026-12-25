print("2.0. Modos de Guild Helper")
local h=dofile("harness.lua")
local a,b=h.Client("Alpha Sol",0),h.Client("Beta Mar",3)
h.Login(a);h.Settle(75,.25)
local n=a.ns
local t=a.env.GetServerTime()-10*86400
local g=n.G()
check(not n.GuildOnly() and n.db.ui.chooseMode,"la instalación nueva ofrece elegir")
n.UI.SetGuildMode(false)
check(not a.reloaded and not n.db.ui.chooseMode,"seguir en completo sin recargar")
assert(n.StoreRecord("Player-X#1","I;"..t..";Alpha Mar;A-x",false))
assert(n.StoreRecord("Player-X#2","G;"..(t+1)..";dados;1;alto",false))
assert(n.StoreRecord("Player-X#3","LA;"..(t+2)..";16597;111;"..a.guid..";ms;r0",false))
n.Comm.MaybeCreateSnapshot();h.Settle(20,.1)
check(g.snap and g.snap.state.games and n.PlusOf(a.guid)==1,"copia antigua con botín y juegos")
t=a.env.GetServerTime()-500
for i=4,523 do
  local p=i%2==0 and "G;"..(t+i)..";dados;1;alto" or "SR;"..(t+i)..";16597;"..n.Sim.LootWeek(t+i)..";"..(90000+i)..";0"
  assert(n.StoreRecord("Player-X#"..i,p,false))
end
local lost,requests=false,0
local send=a.env.C_ChatInfo.SendAddonMessage
a.env.C_ChatInfo.SendAddonMessage=function(p,m,ch,to)
  if p==n.PREFIX_GUILD and m:sub(1,3)=="Z;u" and not lost then lost=true;return true end
  return send(p,m,ch,to)
end
b.saved={ui={onlyGuild=true}}
h.Login(b)
local v=b.ns
local sendB=b.env.C_ChatInfo.SendAddonMessage
b.env.C_ChatInfo.SendAddonMessage=function(p,m,ch,to)
  if p==v.PREFIX_GUILD and m:sub(1,2)=="Q;" then requests=requests+1 end
  return sendB(p,m,ch,to)
end
h.Settle(110,.1)
local vg=v.G()
check(v.GuildOnly() and v.S.guildView and not v.S.stage and not v.UI.MiniFrameForTests() and not v.UI.PetFrameForTests(),"no hay mascota")
local button=v.UI.guildButton
check(button and button:IsShown() and not n.UI.guildButton,"acceso flotante exclusivo de Solo Guild")
local click=button:GetScript("OnClick")
click(button,"RightButton")
check(v.UI.odyn.links.roster.mark:IsShown(),"clic derecho abre el roster")
click(button,"RightButton")
local locked=v.RaidLocked
v.RaidLocked=function() return true end
v.UI.CheckRaid()
check(not button:IsShown(),"el bloqueo de banda oculta el acceso")
v.RaidLocked=locked
v.UI.CheckRaid()
check(button:IsShown(),"el acceso vuelve al desbloquear")
check(vg.toolsSnap and not vg.toolsSnap.state.games and not vg.toolsSnap.state.chips and v.PlusOf(a.guid)==1,"copia reducida conserva el +1")
local complete=true
for i=4,523 do if (vg.recs["Player-X#"..i]~=nil)~=(i%2==1) then complete=false;break end end
check(complete and lost and requests>=3 and requests<=7 and not v.Comm.Syncing(),"páginas, números intercalados y recuperación de un paquete perdido "..requests)
check(not v.AddOwn("G;"..t..";dados;1;alto") and not v.CanPlay(),"solo Guild no genera juegos")
check(not v.StoreRecord("Player-X#524","D;"..t..";1",true),"rechaza actividad social remota")
local function tabs()
  for _,sec in ipairs(v.UI.SECTIONS) do
    for _,k in ipairs(sec.tabs) do v.UI.OpenTab(k) end
  end
end
local ok,err=pcall(tabs)
check(ok and #v.UI.SECTIONS==2 and #v.UI.RANKS==1 and not v.UI.SEC_OF.logros,"menús sin secciones sociales "..tostring(err))
b.env.GetGuildTabardFiles=function() return 1,2,3,4,5,6 end
h.Slash(b,"ajustes")
check(v.UI.odyn.links.ajustes.mark:IsShown(),"acceso directo a ajustes")
v.UI.OpenTab("jugar")
check(v.UI.odyn.links.roster.mark:IsShown(),"un enlace antiguo de casino abre el roster")
b.combat=true
check(not v.UI.SetGuildMode(false) and not b.reloaded,"cambio seguro fuera de combate")
b.combat=false
h.Fire(b,"START_LOOT_ROLL",56,60000)
check(not v.UI.SetGuildMode(false) and #v.GLState()==1,"el cambio de modo no pierde tiradas")
h.Fire(b,"CANCEL_LOOT_ROLL",56);h.Settle(3)
check(v.UI.SetGuildMode(false) and b.reloaded==1,"volver al modo completo")
h.Logout(b);h.Login(b);h.Settle(90,.25)
check(not b.ns.GuildOnly() and b.ns.S.stage and b.ns.PlusOf(a.guid)==1,"restauración sin doblar el +1")
local before=g.recs["Player-X#4"]
local oldSnap=g.snap.hash
assert(n.UI.SetGuildMode(true))
h.Logout(a);h.Login(a);h.Settle(30,.25)
check(a.ns.G().socialArchive["Player-X#4"]==before and not a.ns.G().recs["Player-X#4"],"migración separa el registro antiguo")
check(a.ns.AddOwn("PA;"..a.env.GetServerTime()..";"..a.guid..";1;r0"),"oficial solo Guild puede repartir")
h.Settle(10,.25)
check(b.ns.PlusOf(a.guid)==2 and a.ns.PlusOf(a.guid)==2,"ambos modos comparten el +1")
assert(a.ns.UI.SetGuildMode(false));h.Logout(a);h.Login(a);h.Settle(30,.25)
check(a.ns.G().recs["Player-X#4"]==before and a.ns.G().snap.hash==oldSnap and a.ns.PlusOf(a.guid)==2,"volver al archivo social sin perder cambios")
local base=a.ns
base.db.ui.pauseSocialRaid=true
a.raid=true;h.Settle(2)
local now=b.env.GetServerTime()
local id=b.guid.."#"..(b.ns.G().maxSeq[b.guid]+1)
assert(b.ns.AddOwn("G;"..now..";dados;1;alto"))
assert(b.ns.AddOwn("PA;"..now..";"..a.guid..";1;r0"))
h.Settle(10,.25)
check(not base.G().recs[id] and base.PlusOf(a.guid)==3,"pausa en banda conserva la sincronización de botín")
a.raid=false;h.Settle(100,.25)
check(base.G().recs[id] and base.PlusOf(a.guid)==3,"al salir recupera sólo lo pendiente sin duplicar la entrega")
check(h.world.maxLen<=255,"todos los mensajes respetan el límite")

-- Avisos en Solo Guild, incluso si todas las preferencias sociales siguen activadas.
do
  local sim=dofile("harness.lua")
  local cl=sim.Client("Solo Avisos",3)
  cl.saved={ui={onlyGuild=true}}
  sim.Login(cl);sim.Settle(30,.25)
  local ns=cl.ns
  local chat,screen,sounds={},{},0
  ns.Print=function(msg) chat[#chat+1]=msg end
  ns.BigAlertHook=function(msg) screen[#screen+1]=msg end
  cl.env.PlaySound=function() sounds=sounds+1 end
  cl.env.PlaySoundFile=cl.env.PlaySound
  local function social()
    for kind in pairs(ns.NOTIF_KIND) do ns.UI.Alert({k=kind,x="social"}) end
    ns.UI.Alert({k="desconocido",x="social"},true)
    ns.UI.Notify("personal",true)
    ns.UI.GameResult({rejected=true})
    ns.UI.GameResult({roll="1",win=2,bet=1})
  end
  social()
  sim.Slash(cl,"resumen");sim.Slash(cl,"summary")
  check(#chat==0 and #screen==0 and sounds==0,"sin avisos sociales ni respuesta al antiguo resumen")
  cl.combat=true;sim.Fire(cl,"PLAYER_REGEN_DISABLED")
  social()
  ns.TodoReadyList=function() return {"PRUEBA"} end
  ns.TodoPendingList=function() return {} end
  ns.TodoLoginReminder()
  check(#chat==0 and #screen==0,"tareas en espera durante el combate")
  cl.combat=false;sim.Fire(cl,"PLAYER_REGEN_ENABLED");sim.Settle(4,.25)
  check(#chat==1 and chat[1]:find("PRUEBA") and #screen==1 and screen[1]:find("PRUEBA") and sounds==0,
    "solo se entrega la tarea, sin resumen ni sonidos sociales")
  check(ns.NotifOn("bis","chat") and not ns.NotifOn("otros","chat"),"BiS activo y categorías desconocidas silenciadas")
  cl.combat=true;sim.Fire(cl,"PLAYER_REGEN_DISABLED")
  ns.TodoLoginReminder()
  ns.Notif().chat.tareas=false
  ns.Notif().screenAll=false
  cl.combat=false;sim.Fire(cl,"PLAYER_REGEN_ENABLED");sim.Settle(4,.25)
  check(#chat==1 and #screen==1,"al salir se respetan los ajustes actuales de chat y pantalla")
end
