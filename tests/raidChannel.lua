local H=dofile('harness.lua')
H.world.routeRaid=true
local c={}
for i=1,40 do c[i]=H.Client("Player "..i,i==1 and 0 or 3) end
for _,x in ipairs(c) do
 x.raid=true;H.Login(x)
 x.ns.IsGuildGroup=function() return true end
end
H.Settle(90,1)
local a=c[1].ns
a.AmMasterLooter=function() return true end
local function run(loss)
 H.world.lossRate=loss
 local r=a.LootStartRoll(16597,111,"item:111",1)
 H.Settle(3)
 local seen,ended=0,0
 for i=2,40 do local q=c[i].ns.LootRoll; if q and q.token==r.token then seen=seen+1 end end
 a.LootCancelRoll(); H.Settle(3)
 for i=2,40 do local q=c[i].ns.LootRoll; if q and q.token==r.token and q.ended then ended=ended+1 end end
 H.Settle(100,1)
 local pending=0
 for i=2,40 do if c[i].ns.LootRoll then pending=pending+1 end end
 print(loss,seen,ended,pending)
end
run(0)
for i=1,5 do run(.12) end
-- Misma matriz de perdidas por destinatario e intento en las dos versiones.
-- Comparar con el codigo base pasando la carpeta antigua como primer argumento.
H.world.lossRate=0
local rng,open,closed=1729,0,0
for round=1,100 do
 local masks={}
 for i=2,40 do
  local t={r={},e={}}
  masks[c[i]]=t
  for _,kind in ipairs({"r","e"}) do
   for j=1,4 do
    rng=rng*48271%2147483647
    t[kind][j]=rng/2147483647>=.12
   end
  end
 end
 H.world.raidFilter=function(x,m)
  local t=masks[x][m.text:sub(3,3)]
  if t then return table.remove(t,1) end
  return true
 end
 local r=a.LootStartRoll(16597,111,"item:111",1)
 H.Settle(3)
 a.LootCancelRoll(); H.Settle(3)
 for i=2,40 do
  local q=c[i].ns.LootRoll
  if q and q.token==r.token then
   open=open+1
   if q.ended then closed=closed+1 end
  end
 end
end
print("matched",open,closed,3900)
