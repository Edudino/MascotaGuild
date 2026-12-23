print("Banda de 40 clientes, versiones mixtas, desconexiones y perdidas")
local h = dofile("harness.lua")
local clients = {}
h.world.routeRaid = true
for i = 1, 40 do
  local x = h.Client("Raider" .. i .. " Sol", i == 1 and 0 or 3)
  clients[i] = x
  x.raid = true
end
local a,b,c = clients[1],clients[2],clients[3]
local function login(x,i)
  h.Login(x)
  local e,n=x.env,x.ns
  if i%5 == 0 then n.VERSION = "1.80.5" end
  e.IsInGroup=function() return true end
  e.IsInRaid=e.IsInGroup
  e.GetNumGroupMembers=function() return 40 end
  local function member(u) return clients[tonumber(u:match("^raid(%d+)$"))] or x end
  e.UnitName=function(u) return member(u).name end
  e.UnitExists=function() return true end
  e.UnitIsUnit=function(u,v) return member(u)==member(v) end
  e.UnitGUID=function(u) return member(u).guid end
  e.GetLootMethod=function() return "master",nil,1 end
  n.LootCurrentRaid=function() return 16597 end
  n.RollPopupShow=function() x.pop=(x.pop or 0)+1 end
end
for i,x in ipairs(clients) do login(x,i) end
h.Settle(70,1)
local n,e = a.ns,a.env
local slots = {111,111,333}
e.GetNumLootItems=function() return 3 end
e.GetLootSlotLink=function(i) if slots[i] then return "item:"..slots[i] end end
e.GetLootSlotInfo=function() return nil,"Item",1,nil,4 end
e.GetMasterLootCandidate=function(_,i) if i == 1 then return b.name end end
local given = 0
e.GiveMasterLoot=function(slot)
  given = given+1
  slots[slot] = nil
  h.Fire(a,"LOOT_SLOT_CLEARED",slot)
end
local orig=n.LootGive
e.GetAddOnMemoryUsage=function() return 1234 end
h.Slash(a,"perf on")
local d=n.RaidPerf
check(d and d.memory==1234 and orig~=n.LootGive,"captura solo al activarla")
h.Fire(a,"LOOT_OPENED")
local missed=0
h.world.raidFilter=function(x,m)
  if x==b and m.text:sub(1,4)=="L;r;" and missed<2 then missed=missed+1;return false end
  return true
end
check(n.LootStartItem(16597,n.LootWindowItems()[1]),"inicia en banda de guild")
h.Settle(.4,.05)
local early=0
for i=1,40 do if clients[i].pop==1 then early=early+1 end end
check(early==40,"40 avisos antes de 400 ms simulados incluso con dos mensajes perdidos")
h.Settle(3.6)
local r=n.LootRoll
local queue=n.LootQueue()
check(#queue==2 and queue[1].slot==2 and n.LootPrioritize(r,queue[2]),"prioriza sin confundir copias")
local function roll(x,score,hi)
  for _,p in ipairs(clients) do
    h.Fire(p,"CHAT_MSG_SYSTEM",x.name.." rolls "..score.." (1-"..hi..")")
  end
end
local pop=0
for i=2,40 do if clients[i].pop==1 then pop=pop+1 end end
check(pop==39 and missed==2,"39 receptores sin duplicados al reintentar")
roll(b,87,100);roll(c,87,100);roll(a,99,99)
check(not n.LootGive(b.guid,"ms") and given==0,"no entrega por orden alfabetico")
check(n.LootTieRound(r),"abre desempate")
h.Settle(3)
roll(a,98,98);roll(c,95,100);roll(c,35,98);roll(c,96,98)
check(not n.LootGive(c.guid,"ms") and not n.LootTieRound(r),"espera al segundo empatado")
roll(b,35,98)
check(n.LootTieRound(r),"segundo desempate")
h.Settle(3)
roll(c,88,98);roll(c,12,97);roll(b,60,97)
check(n.LootSortedRolls()[1].guid==b.guid and c.ns.LootSortedRolls()[1].guid==b.guid,"maestro y observador coinciden")
check(not n.LootGive(c.guid,"ms"),"rechaza boton anterior")
for i=37,40 do h.Logout(clients[i]) end
h.world.lossRate=0.2
local ok,status=n.LootGive(b.guid,"ms")
check(ok and status=="pending" and given==1,"entrega unica")
n.LootCancelRoll()
check(n.LootRoll==r and not n.LootStartRoll(16597,333,"item:333",3),"protege la entrega pendiente")
check(n.LootConfirm(r) and not n.LootConfirm(r) and given==1,"confirmacion unica")
h.Settle(5)
local nextItems=n.LootWindowItems()
check(nextItems[1].id==333 and n.LootStartItem(16597,nextItems[1]),"respeta la cola tras confirmar")
h.Settle(61,1)
check(not n.LootOnSystem(b.name.." rolls 80 (1-100)") and given==1,"limite de 60 segundos sin entrega automatica")
h.Fire(a,"LOOT_CLOSED")
check(not n.LootStartItem(16597,queue[1]),"cola caducada")
local errors=d.stats.OnMessage.errors
check(not pcall(n.Comm.OnMessage,nil,"GUILD",b.full) and d.stats.OnMessage.errors==errors+1,"registra y propaga error simulado")
check(d.stats.LootOnSystem.calls>0 and d.stats.LootGive.calls>0 and d.tx>0 and #d.loot<=10,"contadores locales acotados")
h.Slash(a,"perf off")
check(not n.RaidPerf and orig==n.LootGive,"restaura funciones al parar")
h.Slash(a,"perf reset")
for i=37,40 do login(clients[i],i) end
h.Settle(35,1)
h.world.lossRate=nil
h.Settle(900,3)
local digest=n.Comm.ContigDigest(true)
local synced,awards=0,0
for _,x in ipairs(clients) do
  x.ns.Recompute()
  if x.ns.Comm.ContigDigest(true)==digest then synced=synced+1 end
  if x.ns.PlusOf(b.guid)==1 and #x.ns.S.awards==1 then awards=awards+1 end
end
print("Raid40 pop="..pop.." sync="..synced.." awards="..awards.." tx="..d.tx.." rx="..d.rx)
check(synced==40 and awards==40 and h.world.maxLen<=255,"40 historiales recuperados, un cargo y mensajes validos")
