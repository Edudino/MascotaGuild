print("1.88.1 - rendimiento de banda, grupo y mazmorra")
local h=dofile("harness.lua")
local a=h.Client("Odyn Luz",0)
a.class="PALADIN";h.Login(a);h.Settle(45)
local n,e,u=a.ns,a.env,a.ns.UI
local size=5
e.IsInRaid=function()return size>5 end
e.IsInGroup=function()return size>1 end
e.GetNumGroupMembers=function()return size end
e.UnitExists=function(unit)return unit=="player" or unit:match("^raid%d+$")~=nil end
e.UnitName=function(unit)return unit=="player" and a.name or ("Raider"..(unit:match("%d+") or 1).." Sol")end
e.UnitGUID=function(unit)return unit=="player" and a.guid or "Player-1-"..(unit:match("%d+") or 1) end
check(n.LightRaid(),"grupo de cinco con bajo consumo")
size=0
e.IsInInstance=function() return true,"party" end
check(n.LightRaid(),"mazmorra sin grupo")
e.IsInInstance=function()return false end
check(not n.LightRaid(),"en solitario se conserva el modo normal")
size=10;check(n.LightRaid(),"banda de diez")
size=40;a.combat=true
n.IsGuildGroup=function()return true end
local function fire(...)h.Fire(a,...)end
local previous={old=true}
n.RC.answers=previous
local sent=h.world.msgCount
check(not n.RCStart() and n.RC.answers==previous and sent==h.world.msgCount,"el bloqueo en combate conserva el repaso")
a.combat=false;a.lockdown=true
check(not n.RCStart() and n.RC.answers==previous,"un envío rechazado conserva el repaso")
a.lockdown=false
check(n.RCStart() and n.RC.answers~=previous,"el envío correcto inicia otra ronda")
local p=n.RCFrame()
h.Settle(.5,.05)
local paint,redraws=n.RCPaint,0
n.RCPaint=function() redraws=redraws+1;paint() end
for i=1,10 do fire("GROUP_ROSTER_UPDATE")end
h.Settle(.3,.05)
check(redraws==1,"diez actualizaciones del grupo pintan una vez el repaso")
p:Hide()
local oldRoster,updates=n.UpdateRoster,0
n.UpdateRoster=function() updates=updates+1;oldRoster() end
for i=1,12 do fire("GUILD_ROSTER_UPDATE") end
h.Settle(.5,.05)
check(updates==2,"lectura inicial y final de la ráfaga de roster")
a.combat=true
local inst=16597
n.LootCurrentRaid=function()return inst,"Hyjal Summit" end
local function link(id)return "|cffa335ee|Hitem:"..id.."::::::::60:::::|h[Botas]|h|r" end
e.GetLootRollItemLink=link
e.GetLootRollItemInfo=function(i) return 1,"Botas"..i,1,4,true,true,true end
local calls,slots,bis=0,0,n.BisItem
n.BisItem=function(...)calls=calls+1;return bis(...)end
e.GetInventoryItemID=function(_,slot)slots=slots+1;return 77000+slot end
local scans=0
e.C_LootHistory={GetAllEncounterInfos=function() scans=scans+1;return {} end,GetSortedDropsForEncounter=function()return {}end}
local prev=_G.LOOT_ROLL_GREED
_G.LOOT_ROLL_GREED="%s ha seleccionado Codicia para: %s"
n.RollsResetPatterns()
for i=1,8 do fire("START_LOOT_ROLL",990000+i,60000)end
check(scans==1 and slots==#n.GEAR_SLOTS,"un historial y un equipo para ocho tarjetas")
h.Settle(.2,.05)
for j=1,40 do
 for i=1,8 do
  fire("CHAT_MSG_LOOT",string.format(_G.LOOT_ROLL_GREED,e.UnitName("raid"..j),link(990000+i)))
 end
end
h.Settle(.2,.05)
_G.LOOT_ROLL_GREED=prev
n.RollsResetPatterns()
check(calls==4*#n.GEAR_SLOTS,"un solo índice BiS para 320 elecciones")
local total=0
for _,r in ipairs(n.RollsActive()) do total=total+#r.order end
check(total==320 and scans==2,"320 elecciones distintas y una lectura final del historial")
local before=scans
fire("CHAT_MSG_LOOT","Texto sin objeto");h.Settle(.2,.05)
check(scans==before,"no revisar historial por un mensaje ajeno")
for i=1,8 do fire("CANCEL_LOOT_ROLL",990000+i)end
h.Settle(.3,.05)
local original,draws=u.RollsPaint,0
u.RollsPaint=function(rs)draws=draws+1;return original(rs)end
h.Settle(65,.2)
check(draws==1,"ocho vencimientos se resuelven con un repintado")
h.Settle(30,.2)
check(#n.RollsActive()==0 and draws==2,"una sola limpieza de los ocho resultados")
local x=990001
n.cdb.bisSpec=1;n.SetBisPhase("t1")
check(not n.BisSpecsOf(x),"objeto sin BiS")
assert(n.SetBis(1,1,x))
check(n.BisSpecsOf(x) and n.LootHint(x,inst):find("BiS",1,true),"edición local invalida BiS y tarjeta")
e.GetInventoryItemID=function(_,slot)if slot==1 then return x end end
fire("PLAYER_EQUIPMENT_CHANGED",1)
check(n.LootHint(x,inst):find("Equipado",1,true),"cambio de equipo visible de inmediato")
assert(n.SetBis(1,1,0))
check(not n.BisSpecsOf(x),"volver a la base invalida el índice")
a.combat=false
u.OpenTab("botin");n.UIK.state.lootInst=inst
n.ItemName=function(id)return "Botas"..id end
n.UIK.state.lootFilter="botas";u.lootBoss=nil
u.RefreshWindow()
local seen,paths={},0
repeat
 local more
 local cnt=0
 for _,row in ipairs(u._rows)do
  if row:IsShown() then
   if rawget(row,"itemId") then
     assert(not seen[row.itemId]);seen[row.itemId]=true;cnt=cnt+1
   end
   if row.btn:IsShown() and row.btn.label:GetText()=="Siguiente" then more=row.btn.fn end
  end
 end
 paths=paths+1
 assert(cnt<=40 and paths<30,paths.." items="..cnt)
 if more then more() end
until not more
local expected=n.LootItems(inst)
for _,id in ipairs(expected) do assert(seen[id],id) end
check(paths>1,"la búsqueda paginada conserva todo el botín")
h.Slash(a,"perf on")
n.PerfSpan("RunSliced",5.5)
for i=1,20 do n.PerfSpan("Prueba",i) end
check(#n.RaidPerf.spikes==10 and n.RaidPerf.spikes[1].ms==20 and n.RaidPerf.stats.RunSliced,"registro de los diez mayores picos")
h.Slash(a,"perf off")
check(not n.RaidPerf,"desactivar el medidor restaura las funciones")
h.Settle(20,.1) -- agotar la espera tras PLAYER_EQUIPMENT_CHANGED
local reads,readProf=0,n.ReadProfessions
n.ReadProfessions=function() reads=reads+1;return readProf() end
a.combat=true
n.SendProfGear();n.SendProfGear()
h.Settle(6,.1)
check(reads==0,"las profesiones esperan en combate")
a.combat=false
h.Settle(5,.1)
check(reads==1,"las profesiones se reanudan una vez al salir")
n.ReadProfessions=readProf
for j=1,8 do fire("START_LOOT_ROLL",800000+j,1000)end
h.Settle(.4,.1)
draws=0
h.Settle(15,.1)
check(draws==1 and #n.RollsActive()==8 and n.RollsActive()[8].done,"sin aviso final también se agrupan los vencimientos")
