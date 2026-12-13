local H=dofile("harness.lua")
local c={}
for i=1,12 do
 local x=H.Client("Raid "..i,i==1 and 0 or 3)
 if i%3==0 then x.root=assert(os.getenv("OLD_797"),"Set OLD_797") elseif i%3==1 then x.root=assert(os.getenv("PREVIOUS_ADDON"),"Set PREVIOUS_ADDON") end
 c[i]=x
end
for _,x in ipairs(c) do H.Login(x) end H.Settle(80,1)
for i,x in ipairs(c) do if i%4==0 then H.Logout(x) else assert(x.ns.SetReserves(16597,1000+i,0)) end end
H.Settle(60,1)
for i,x in ipairs(c) do if not x.online then H.Login(x) end end
local function report()
 H.Settle(360,1)
 for i,x in ipairs(c) do
 local count=0
 for k=1,12 do if #x.ns.ReservedBy(1000+k,16597)>0 then count=count+1 end end
 print(i,x.ns.VERSION,count,H.StateHash(x))
 end
end
report()
for _,x in ipairs(c) do H.Logout(x);x.root=nil end
for _,x in ipairs(c) do H.Login(x) end
report()
