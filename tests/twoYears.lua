local H=dofile("harness.lua")
local c={}
for i=1,1000 do c[i]=H.Client("Member "..i,i==1 and 0 or 3) end
H.Login(c[1]);H.Settle(35)
local n=c[1].ns
local sim=n.Sim
c[1].env.GetGuildRosterInfo=function(i) local x=c[i]; return x.full,"r",x.rank,10,"Guerrero","Zona","","",x.online,0,"WARRIOR",0,0,false,false,0,x.guid end; local start=os.clock()
for i=1,100 do n.UpdateRoster() end
print("roster ms",10*(os.clock()-start))
local t=H.world.server
local s=sim.NewState(t)
local function size(x) local k=0 for _ in pairs(x) do k=k+1 end return k end
for d=1,730 do
 local day=t+(d-1)*86400
 local recs={}
 for i,x in ipairs(c) do
  recs[i]=assert(sim.Parse(x.guid.."#"..d,"SR;"..day..";16597;"..sim.LootWeek(day)..";"..(1000+i)..";0"))
 end
 sim.Run(s,recs,day+86399)
 if d%100==0 or d==730 then
  collectgarbage("collect")
  print(d,size(s.sr),#n.Serialize(s),math.floor(collectgarbage("count")),os.clock()-start)
 end
end
