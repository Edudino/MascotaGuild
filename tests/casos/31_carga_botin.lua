print("Tiradas al liberar y cambiar de mapa")
local h=dofile("harness.lua")
local a=h.Client("Luz Sol",0)
a.raid=true
h.Login(a);h.Settle(10)
local n,e=a.ns,a.env
local function fire(...) h.Fire(a,...) end
local function card(id)
  for _,f in ipairs(a.frames) do
    local c=rawget(f,"card")
    if c and c.id==id then return c end
  end
end
local function tick(dt)
  h.Advance(dt)
  for i=41,51 do
    local c=card(i)
    if c then c.frame:GetScript("OnUpdate")(c.frame,dt) end
  end
end
local ms,links,calls={},{},0
e.GetLootRollItemLink=function(i) return links[i] end
e.GetLootRollItemInfo=function() return 1,"Botas",1,4,true,true,true end
e.GetLootRollTimeLeft=function(i) return ms[i] end
e.RollOnLoot=function() calls=calls+1 end
for i=41,50 do
  ms[i]=(i==46 or i==50) and 3000 or 60000
  links[i]="item:"..i
  fire("START_LOOT_ROLL",i,ms[i])
end
local deadline=card(41).expires
n.GLToggle(42)
n.GLDismiss(47)
fire("PLAYER_DEAD");fire("PLAYER_ALIVE")
fire("PLAYER_LEAVING_WORLD");fire("LOADING_SCREEN_ENABLED")
for i=41,49 do ms[i]=0 end
ms[43]=nil
for _,i in ipairs({42,44,45,46}) do fire("CANCEL_LOOT_ROLL",i) end
card(41).frame:Hide()
h.Advance(7)
fire("PLAYER_ENTERING_WORLD",false,false);fire("LOADING_SCREEN_DISABLED")
check(not card(50),"no vuelve a mostrar una tarjeta caducada durante la pantalla de carga")
tick(.2);tick(3.2)
check(card(41) and card(41).frame:IsShown() and card(41).expires==deadline,"cero transitorio durante más de tres segundos")
check(card(43) and card(43).expires==deadline,"sin datos sigue corriendo el plazo original")
check(not card(42) and not card(44),"no fabricar tiradas canceladas sin tiempo positivo")
links[44]="item:444"
for i=41,49 do if i~=45 then ms[i]=60000 end end
tick(.6)
check(card(42) and not card(42).open and card(42).expires==deadline,"recupera la minimizada sin ampliar tiempo")
check(not card(44) and not card(46),"ni otro objeto ni una tirada vencida durante la carga")
check(not card(47) and n.GLRecover() and card(47).expires==deadline,"respeta cerrar manualmente y conserva Recuperar")
check(calls==0,"la carga nunca elige por el jugador")
fire("PLAYER_LEAVING_WORLD")
n.GLRoll(48,1);fire("CANCEL_LOOT_ROLL",48)
fire("CANCEL_LOOT_ROLL",49)
fire("PLAYER_ENTERING_WORLD",false,false)
fire("START_LOOT_ROLL",49,60000)
ms[49]=0
tick(.6);tick(3.2)
ms[49]=40000
check(calls==1 and not card(48),"una elección confirmada no reaparece")
check(card(49) and card(49).expires==deadline and #n.GLState()==5,"reinicio del servidor sin duplicar ni alargar")
tick(13)
ms[45]=15000
tick(.6)
check(not card(45),"se abandona la recuperación si el servidor no valida")
fire("CANCEL_LOOT_ROLL",41);tick(.6)
check(not card(41),"una cancelación normal es definitiva")
tick(40);tick(3.2)
check(#n.GLState()==0,"ni el tiempo obsoleto del servidor prolonga las tarjetas")
print("Maestro despojador y reapertura de cadáveres")
local guid,item,raid="Creature-A",111,16597
e.IsInGroup=function() return true end
e.IsInRaid=e.IsInGroup
e.GetNumGroupMembers=function() return 1 end
e.UnitExists=function() return true end
e.UnitName=function() return a.name end
e.UnitGUID=function() return a.guid end
n.AmMasterLooter=function() return true end
n.IsGuildGroup=function() return true end
n.LootCurrentRaid=function() return raid end
e.GetNumLootItems=function() return 1 end
e.GetLootSlotLink=function() return "item:"..item end
e.GetLootSlotInfo=function() return nil,"Item",1,nil,4 end
e.GetLootSourceInfo=function() return guid,1 end
e.GetMasterLootCandidate=function(_,i) if i==1 then return a.name end end
local given=0
e.GiveMasterLoot=function() given=given+1;fire("LOOT_SLOT_CLEARED",1) end
local function start()
  fire("LOOT_OPENED")
  assert(n.LootStartItem(raid,n.LootWindowItems()[1]))
  return n.LootRoll
end
local r=start()
local limit=r.deadline
fire("LOOT_CLOSED")
fire("CHAT_MSG_SYSTEM",a.name.." rolls 81 (1-100)")
check(n.LootRoll==r and #r.order==1 and n.RollPopupShown() and n.LootDetachedHint(r),"sigue aceptando dados con el cuerpo cerrado")
check(not n.LootGive(a.guid,"ms") and not n.LootAnnounce(),"no permite entregar ni reanunciar sin cuerpo")
guid="Creature-B";fire("LOOT_OPENED");fire("LOOT_SLOT_CLEARED",1)
check(n.LootRoll==r and r.detached and not n.LootGive(a.guid,"ms"),"un objeto igual de otro cuerpo no cancela ni sustituye")
guid="Creature-A";item=222;fire("LOOT_OPENED")
check(r.detached and not n.LootGive(a.guid,"ms"),"rechaza cambio de objeto en el mismo cuerpo")
item=111;raid=999;fire("LOOT_OPENED")
check(r.detached and not n.LootGive(a.guid,"ms"),"otra instancia no recupera la entrega")
raid=16597;fire("LOOT_OPENED")
check(n.LootRoll==r and not r.detached and #r.order==1 and r.deadline==limit,"recupera los dados sin otro anuncio")
guid="Creature-B"
check(not n.LootGive(a.guid,"ms") and given==0,"vuelve a validar el origen al pulsar Dar")
guid="Creature-A"
check(n.LootGive(a.guid,"ms") and r.delivery and given==1,"una única entrega al origen verificado")
fire("LOOT_CLOSED")
check(n.LootConfirm(r) and not n.LootConfirm(r) and given==1,"se mantiene la confirmación única aunque se cierre")
r=start();fire("LOOT_SLOT_CLEARED",1)
check(not n.LootRoll,"saquear el hueco sigue cerrando una tirada")
r=start();fire("LOOT_CLOSED");h.Advance(61)
check(n.LootRoll==r and not n.LootOnSystem(a.name.." rolls 80 (1-100)"),"la espera de reapertura no acepta dados fuera de plazo")
h.Advance(30)
check(not n.LootRoll and given==1,"un cuerpo que nunca vuelve no bloquea la siguiente tirada")
