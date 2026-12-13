local H=dofile('harness.lua')
local c={}
for i=1,40 do
 local x=H.Client("Raider "..i, math.min(i-1,3))
 x.raid=true
 c[i]=x
 H.Login(x)
end
H.Settle(120,1)
local function report(label)
 local hashes, count, miss={},0,0
 for _,x in ipairs(c) do
  local s=H.StateHash(x)
  if not hashes[s] then hashes[s]=true;count=count+1 end
  for i=1,40 do if #x.ns.ReservedBy(1000+i,16597)~=1 then miss=miss+1 end end
 end
 print(label,count,miss,H.world.msgCount,H.world.maxLen)
end
H.world.lossRate=.12
for pass=1,4 do
 for i,x in ipairs(c) do
  if i%4==pass-1 then H.Logout(x) else assert(x.ns.SetReserves(16597,1000+i,0)) end
 end
 H.Settle(35,1)
 for _,x in ipairs(c) do if not x.online then H.Login(x) end end
 H.Settle(55,1)
end
report("loss")
H.world.lossRate=0
H.Settle(300,1);report("5min")
H.Settle(600,1);report("15min")
