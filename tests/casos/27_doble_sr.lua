print("Doble reserva, dados públicos y compatibilidad")
local h=dofile("harness.lua")
h.world.routeRaid=true
local a,b,c=h.Client("Ana Ruiz",0),h.Client("Beto Gil",3),h.Client("Caro Paz",3)
local clients={a,b,c}
local inst=16597
for _,x in ipairs(clients) do
  x.raid=true
  h.Login(x)
  local e=x.env
  e.GetNumGroupMembers=function() return #clients end
  e.IsInGroup=function() return true end
  e.IsInRaid=e.IsInGroup
  e.UnitExists=function() return true end
  local function member(u) return clients[tonumber(u:match("raid(%d+)"))] or x end
  e.UnitName=function(u) return member(u).name end
  e.UnitFullName=function(u) return member(u).name,"Forever" end
  e.UnitGUID=function(u) return member(u).guid end
  e.UnitIsUnit=function(u,v) return member(u)==member(v) end
  e.GetLootMethod=function() return "master",nil,1 end
end
h.Settle(45,.25)
local n=a.ns
local id=n.LootItems(inst)[1]
assert(b.ns.SetReserves(inst,id,id))
assert(c.ns.SetReserves(inst,id,0))
h.Settle(20,.25)
local function result(x,value,hi)
  for _,p in ipairs(clients) do
    h.Fire(p,"CHAT_MSG_SYSTEM",x.name.." rolls "..value.." (1-"..(hi or 100)..")")
  end
end
local function start()
  local r=n.LootStartRoll(inst,id,"[Prueba]")
  h.Settle(.5,.05)
  assert(b.ns.LootRoll and b.ns.LootRoll.token==r.token)
  return r
end
local function click(x,key)
  for _,p in ipairs(x.frames) do
    if rawget(p,"bMain") then
      local btn=p[key or "bMain"]
      return (rawget(btn,"fn") or btn:GetScript("OnClick"))(btn)
    end
  end
  error("Falta la ventana de tiradas")
end
local calls,other={},0
b.env.C_RandomRoll={RandomRoll=function(lo,hi) calls[#calls+1]={lo,hi} end}
c.env.RandomRoll=function() other=other+1 end
-- El maestro envía sus reservas con la tirada, aunque Beto siga sincronizando.
local orig=b.ns.ReservedBy
b.ns.ReservedBy=function()return {} end
local r=start()
click(b);click(b);click(c)
check(#calls==2 and calls[1][1]==1 and calls[1][2]==100 and calls[2][2]==100 and other==1,"Principal envía dos /roll con doble reserva y uno con SR simple, incluso con doble clic")
b.ns.ReservedBy=orig
result(b,12)
check(n.LootAwaitingSecond(r) and not n.LootGive(b.guid,"sr2"),"no se entrega entre los dos dados")
result(b,84);result(c,91);result(a,100)
for _,x in ipairs(clients) do
  local rows=x.ns.LootSortedRolls()
  check(#rows==3 and rows[1].guid==c.guid and rows[2].guid==b.guid and rows[1].rank==rows[2].rank
    and rows[2].first==12 and rows[2].second==84 and not rows[2].again and rows[2].roll==84
    and rows[3].kind=="ms","91 con SR gana a 12/84 y al 100 sin SR · "..x.name)
end
result(b,100);result(c,100)
local rows=n.LootSortedRolls()
check(rows[2].roll==84 and rows[2].again and rows[1].roll==91 and rows[1].again,"tercer dado doble y segundo simple se descartan")
assert(n.LootGive(c.guid,"sr"))
h.Settle(12,.25)
local log=n.AwardDetails(n.S.awards[#n.S.awards])
check(log and log[2].first==12 and log[2].second==84 and n.LootDice(log[2]):find("12/84",1,true)
  and n.PriorityReason(log[1],log[2])=="Mayor tirada" and n.PlusOf(c.guid)==0,"el historial conserva ambos dados y la razón y no suma +1")
r=start()
result(b,73); result(b,18); result(c,73)
check(#n.LootTied(n.LootSortedRolls())==2 and not n.LootGive(b.guid,"sr2") and n.LootTieRound(r),"mismo mejor dado entre SR simple y doble abre desempate")
h.Settle(.5,.05)
result(b,94,98);result(b,98,98);result(c,96,98)
rows=n.LootSortedRolls()
check(rows[1].guid==c.guid and rows[2].scores[1]==94 and rows[2].roll==73,"el desempate conserva los dos dados y solo permite un intento por persona")
n.LootCancelRoll();h.Settle(.5,.05)
r=start()
calls={};click(b,"bOff")
result(b,51,99);result(b,100)
rows=n.LootSortedRolls()
check(#calls==1 and calls[1][2]==99 and rows[1].kind=="os" and rows[1].roll==51 and not rows[1].second,"Secundaria siempre usa un dado de 99 y no se cambia a principal")
n.LootCancelRoll();h.Settle(.5,.05)
r=start()
calls={};result(b,85);click(b)
result(b,85);result(c,11)
rows=n.LootSortedRolls()
check(#calls==1 and rows[1].guid==b.guid and rows[1].second==85 and not rows[1].again,"se completa una tirada manual, también con dos dados idénticos")
n.S.raidPlus[tostring(inst)]={counts={[b.guid]=1}}
check(n.LootSortedRolls()[1].guid==c.guid,"se sigue comparando el +1 antes del dado entre reservistas")
n.S.raidPlus[tostring(inst)]=nil
n.LootCancelRoll();h.Settle(.5,.05)
r=start()
calls={}
b.env.C_RandomRoll.RandomRoll=function()calls[#calls+1]=1;return #calls==1 end
click(b);click(b);result(b,25);h.Settle(3,.1)
check(#calls==2 and not n.LootAwaitingSecond(r) and n.LootSortedRolls()[1].roll==25,"si falta el segundo dado se conserva el primero sin bloquear la entrega")
result(b,97)
check(n.LootSortedRolls()[1].roll==97,"el segundo dado manual sigue siendo válido en plazo")
n.LootCancelRoll();h.Settle(.5,.05)
calls={}
b.ns.OnLootMsg(a.full,{"L","r",tostring(id),"60","321",tostring(inst),tostring(b.env.GetServerTime())})
click(b);result(b,3);result(c,99)
rows=b.ns.LootSortedRolls()
check(#calls==1 and rows[1].guid==b.guid and rows[1].kind=="sr2","respeta la prioridad antigua cuando reparte un maestro sin la regla nueva")
