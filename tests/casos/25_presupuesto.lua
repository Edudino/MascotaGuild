print("Presupuesto compartido, botín y memoria")
local h=dofile("harness.lua")
local a=h.Client("Ana Luz",0)
a.raid=true
local ms,previous=0,_G.debugprofilestop
_G.debugprofilestop=function()return ms end
h.Login(a)
_G.debugprofilestop=previous
h.Settle(75,.25)
local n,e=a.ns,a.env
local c=n.Comm
-- El reloj controlado permite probar los cortes incluso en una máquina rápida.
local sync,budget=n.SliceSync,n.SliceBudget
n.SliceSync,n.SliceBudget=false,nil
local actions={}
local function task(mark,cost)
  c.Job(function()
    actions[#actions+1]=mark
    ms=ms+cost
  end,nil,nil,"Sync.Test")
end
local updates=0
e.UpdateAddOnMemoryUsage=function()updates=updates+1 end
e.GetAddOnMemoryUsage=function()return 123+updates end
h.Slash(a,"perf on")
task(1,1.25)
task(2,0.75)
task(3,0.1)
check(#actions==2,"el tercer trabajo espera al agotarse los 2 ms compartidos")
h.Advance(.05)
check(actions[3]==3 and n.RaidPerf.stats["Sync.Test"].calls==3,"el siguiente fotograma reanuda y atribuye el tiempo a la tarea")
local sent=h.world.msgCount
h.Fire(a,"LOOT_OPENED")
task(4,0)
check(c.SendNow("L;test","RAID",nil,n.PREFIX_LOOT) and h.world.msgCount==sent+1,"el aviso de tirada sale durante la pausa")
h.Settle(.5,.05)
check(not actions[4],"no se prepara una copia mientras se abre el botín")
h.Fire(a,"LOOT_CLOSED")
h.Settle(1,.05)
check(actions[4]==4,"la prioridad caduca aunque siga habiendo tiradas")
a.combat=true
h.Fire(a,"PLAYER_REGEN_DISABLED")
local before=updates
h.Settle(16,.25)
check(updates==before,"no se recalcula la memoria de todos los addons en combate")
a.combat=false
h.Fire(a,"PLAYER_REGEN_ENABLED")
h.Settle(8,.25)
local d=n.RaidPerf
check(d.memoryStart==124 and d.memoryLast>124 and d.memoryAt>0,"la captura mide antes y después del combate")
h.Slash(a,"perf off")
n.SliceSync,n.SliceBudget=sync,budget
local now=e.GetServerTime()
local ids={}
for i=1,350 do
  local id="Player-4184-12340002#"..i
  ids[i]=id
  assert(n.StoreRecord(id,"C;"..(now-9000+i)..";1;0;60;0;0;0;0;0",false))
end
n.CpEvery=25
n.Recompute()
local cp=n.CheckpointInfo()
check(cp==4,"el número de copias se mantiene acotado")
local function digest()
  c.InvalidatePrint()
  return c.MyPrint()
end
local cached=digest()
n.ResetIncremental()
check(cached~="0:0:0" and cached==digest(),"la huella desde un punto de control coincide con el cálculo completo")
n.Recompute()
assert(n.StoreRecord("Player-4184-12340003#1","C;"..(now-8850)..";2;0;60;0;0;0;0;0",false))
local late=digest()
n.ResetIncremental()
check(late==digest() and late~=cached,"un registro intercalado invalida las copias posteriores")
-- Cada pieza tarda más de la mitad del presupuesto. No se encadenan dos
-- compresiones en el mismo fotograma y todas las filas llegan al receptor.
local b=h.Client("Beto Sol",3)
h.Login(b)
local ld=n.LibDeflate
local zip=ld.CompressDeflate
local parts,seen,duplicate=0,{},false
ld.CompressDeflate=function(self,raw,level)
  if seen[e.GetTime()] then duplicate=true end
  seen[e.GetTime()]=true
  parts=parts+1
  ms=ms+1.25
  return zip(self,raw,level)
end
local send=c.Send
c.Send=function(text,channel,target,...)
  if text:sub(1,2)=="Z;" and target==b.full then
    b.ns.Comm.OnMessage(text,channel,a.full)
  else return send(text,channel,target,...) end
end
n.SliceSync,n.SliceBudget=false,nil
h.Advance(.1)
c.SendRecordBundles(ids,b.full,"test")
h.Settle(2,.05)
c.Send,ld.CompressDeflate=send,zip
n.SliceSync,n.SliceBudget=sync,budget
local same=true
for _,id in ipairs(ids)do if n.G().recs[id]~=b.ns.G().recs[id] then same=false end end
check(parts>1 and not duplicate and same,"compresión repartida y 350 registros idénticos al recibirlos")
