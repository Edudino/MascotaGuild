print("Aviso de tirada inmediato, pérdida y reanuncio")
local h=dofile("harness.lua")
h.world.routeRaid=true
local a,b,c=h.Client("Ana Luz",0),h.Client("Beto Gil",3),h.Client("Caro Paz",3)
local team={a,b,c}
for _,x in ipairs(team) do
  x.raid=true
  h.Login(x)
  local e=x.env
  e.IsInGroup=function() return true end
  e.GetNumGroupMembers=function() return #team end
  e.UnitExists=function() return true end
  local function at(u) return team[tonumber(u:match("raid(%d+)"))] or x end
  e.UnitName=function(u) return at(u).name end
  e.UnitFullName=function(u) return at(u).name,"Forever" end
  e.UnitGUID=function(u) return at(u).guid end
  e.UnitIsUnit=function(u,v) return at(u)==at(v) end
  e.GetLootMethod=function() return "master",nil,1 end
  local show=x.ns.RollPopupShow
  x.cards=0
  x.ns.RollPopupShow=function(info)
    x.cards=x.cards+1
    x.last=info
    show(info)
  end
end
h.Settle(45,.25)
local n,e=a.ns,a.env
local chat=0
e.SendChatMessage=function() chat=chat+1 end
local lost,drop=0,true
h.world.raidFilter=function(x,m)
  if m.text:sub(1,4)=="L;r;" then
    if x==b and lost<2 then lost=lost+1;return false end
    if x==c and drop then return false end
  end
  return true
end
local inst,id=16597,278208
local r=n.LootStartRoll(inst,id,"item:278208")
check(a.cards==1 and n.RollPopupShown(),"el maestro ve los botones sin esperar eco")
local packet=h.world.bus[1]
h.Fire(a,"CHAT_MSG_ADDON",packet.prefix,packet.text,"RAID",a.full)
check(a.cards==1 and n.LootRoll==r and not r.watch,"el eco no reinicia ni duplica el roll local")
h.Settle(.4,.05)
check(b.cards==1 and lost==2,"el primer reintento llega antes de 400 ms")
h.Settle(5,.1)
n.LootOnSystem(b.name.." rolls 83 (1-100)")
b.ns.LootOnSystem(b.name.." rolls 83 (1-100)")
drop=false
local watch=b.ns.LootRoll
local deadline=r.deadline
n.LootAnnounce()
h.Settle(.1,.05)
check(chat==1 and c.cards==1 and c.last.token==r.token and c.last.secs<=55,"Anunciar recupera al que se perdió todos los avisos con el tiempo restante")
check(n.LootRoll==r and r.deadline==deadline and b.ns.LootRoll==watch and b.cards==1 and
  r.rolls[b.guid].roll==83 and watch.rolls[b.guid].roll==83,"reanunciar conserva dados, ventanas y plazo")
n.LootCancelRoll()
check(not n.RollPopupShown(),"cancelar cierra el aviso del maestro de inmediato")
h.Settle(.5,.05)
a.combat=true
r=n.LootStartRoll(inst,id,"item:278208")
h.Settle(.1,.05)
check(c.last and c.last.token==r.token,"el aviso puede salir en combate si WoW permite mensajes")
a.combat=false
n.LootCancelRoll()
h.Settle(1,.05)
a.lockdown=true
r=n.LootStartRoll(inst,id,"item:278208")
local received=c.cards
h.Settle(3.1,.1)
check(c.cards==received,"se respeta el bloqueo de mensajes del cliente")
a.lockdown=false
h.Settle(1.5,.05)
check(c.cards==received+1 and c.last.token==r.token,"una restricción de más de tres segundos se recupera sin depender de la cola de sincronización")
n.LootCancelRoll()
h.Settle(1,.05)
a.lockdown=true
n.LootStartRoll(inst,id,"item:278208")
n.LootCancelRoll()
received=c.cards
a.lockdown=false
h.Settle(5,.1)
check(c.cards==received,"ningún reintento abre una tirada cancelada")
