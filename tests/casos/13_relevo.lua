print("152. Relevo, reintentos, estadisticas y escala")
local h=dofile("harness.lua")
h.world.routeRaid=true
local a,b,c=h.Client("Ana Ruiz",0),h.Client("Beto Gil",1),h.Client("Caro Paz",3)
local clients={a,b,c}
local master=1
for _,x in ipairs(clients) do
  x.raid=true
  h.Login(x)
  local e,n=x.env,x.ns
  e.GetNumGroupMembers=function() return 3 end
  e.UnitExists=function() return true end
  local function member(u) return clients[tonumber(u:match("raid(%d+)"))] or x end
  e.UnitName=function(u) return member(u).name end
  e.UnitFullName=function(u) return member(u).name,"Forever" end
  e.UnitGUID=function(u) return member(u).guid end
  e.UnitIsUnit=function(u,v) return member(u)==member(v) end
  e.GetLootMethod=function() return "master",nil,master end
  e.GetLootSlotLink=function() return "item:111" end
  e.GetMasterLootCandidate=function(_,i) if i==1 then return c.name end end
  e.GiveMasterLoot=function() x.calls=(x.calls or 0)+1 end
  n.IsGuildGroup=function() return true end
  n.RollPopupShow=function() x.show=(x.show or 0)+1 end
  n.lootWindowOpen=true
end
h.Settle(45)
local r=a.ns.LootStartRoll(16597,111,"item:111",1)
local who=b.ns
local original=who.OnLootMsg
local lost=0
who.OnLootMsg=function(sender,f)
  if f[2]=="r" and lost<2 then lost=lost+1;return end
  original(sender,f)
end
h.Settle(4)
check(lost==2 and b.show==1 and c.show==1,"reintento con el mismo token sin ventanas dobles")
local view=who.LootRoll
check(a.ns.LootGive(c.guid,"ms"),"entrega original")
h.Settle(3)
check(view and view.pending and not who.CanRecoverLoot(view),"aviso recibido sin permiso de relevo")
master=2
h.Fire(b,"PARTY_LOOT_METHOD_CHANGED")
check(who.CanRecoverLoot(view),"nuevo maestro y oficial puede revisar la entrega")
check(not c.ns.RecoverLoot(c.ns.LootRoll),"el espectador no puede confirmar")
check(who.RecoverLoot(view) and not who.RecoverLoot(view),"el relevo registra una vez")
check(a.ns.LootConfirm(r),"confirmacion simultanea del anterior")
h.Settle(40)
for _,x in ipairs(clients) do
  x.ns.Recompute()
  check(x.ns.PlusOf(c.guid)==1 and #x.ns.S.awards==1,"un cargo tras doble confirmacion "..x.name)
end
check(a.calls==1 and not b.calls,"el relevo no vuelve a entregar")
local n=a.ns
local sim=n.Sim
local ts=a.env.GetServerTime()
local function parsed(i,k,p)
  return assert(sim.Parse(a.guid.."#"..i,k..";"..(ts+i)..";"..p..";r0"))
end
local payload="16597;111;"..c.guid..";ms;"..r.transferKey
local s0=sim.Run(sim.NewState(ts),{parsed(1,"LA",payload),parsed(2,"LX",a.guid.."#1"),parsed(3,"LA",payload)},ts+4)
check(not s0.plus[c.guid] and #s0.awards==0,"confirmacion tardia tras deshacer no cobra de nuevo")
local t=n.SLOT_V2_T+1
for _,bet in ipairs({1,2,3,10,99}) do
  local mu,var=sim.GameStats("tragaperras","-",t,bet)
  local pay=math.floor(1.5*bet)/bet
  local mean=(66+90*pay)/216
  local sq=(100+144+64+400+256+90*pay*pay)/216
  check(math.abs(mu-mean)<1e-10 and math.abs(var-(sq-mean*mean))<1e-10,"parejas redondeadas "..bet)
end
for _,sz in ipairs({{1366,768},{1920,1080},{1024,768},{2560,1440}}) do
  local s=n.UI.FitScale(1400,1000,1.6,sz[1],sz[2])
  check(1400*s<=sz[1]-23 and 1000*s<=sz[2]-23 and s<=1.6,"cabe en "..sz[1])
end
check(n.UI.FitScale(820,560,1,1920,1080)==1,"respeta el zoom si cabe")
