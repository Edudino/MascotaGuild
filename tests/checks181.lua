local H=dofile('harness.lua')
local a,b,c=H.Client("Ana Ruiz",0),H.Client("Beto Gil",1),H.Client("Caro Paz",3)
H.Login(a);H.Login(b);H.Login(c);H.Settle(50)
local n,e=b.ns,b.env
local g,key=n.G()
n.IsGuildGroup=function() return true end
n.RollPopupShow=function() end
local function start(x,secs)
 n.OnLootMsg(x.full,{"L","r","111",secs,"123456","16597",e.GetServerTime()})
end
start(a,5);H.Settle(20);start(c,60);H.Settle(16)
print("new roll survives old timeout",n.LootRoll and n.LootRoll.from==c.full or false)
n.LootRoll=nil
n.LootStartRoll(16597,123,"item:123",1)
n.lootWindowOpen=true
n.AmMasterLooter=function() return false end
print("ML change blocks Give",not n.LootGive(a.guid,"ms"))
n.LootCancelRoll()
local function rank(r)
 b.rank,H.world.roster[2].rank=r,r
 for _,x in ipairs({a,b,c}) do H.Fire(x,"GUILD_ROSTER_UPDATE") end
end
for _,r in ipairs({0,1,2,3,1}) do
 rank(r);print("rank",r,n.AmOfficer(),n.LockReserves(16597,false))
end
for i=1,10 do
 assert(n.SetReserves(16597,100+i,0))
 H.Settle(10)
 local row=table.remove(H.world.roster,2)
 H.Fire(a,"GUILD_ROSTER_UPDATE")
 assert(#a.ns.ReservedBy(100+i,16597)==0)
 table.insert(H.world.roster,2,row);rank(1)
 assert(#a.ns.ReservedBy(100+i,16597)==1)
end
print("rejoin",10)
H.Logout(b);H.Login(b);H.Settle(60)
b.lockdown=true;assert(b.ns.SetReserves(16597,999,0));b.online=false
H.Login(b);b.lockdown=false;H.Settle(300,1)
print("unsent after crash",b.ns.MyReserves(16597)[1])
for _,v in ipairs({{schema=1,ui="broken"},{schema=1,guilds="broken"},{schema=1,guilds={[key]={recs=false}}},{schema=1,guilds={[key]=42}},{schema=1,ui={winSize=42}},{schema=1,ui={winScale=10}}}) do
 local w=dofile("harness.lua")
 local z=w.Client("Solo Uno",0);z.saved=v
 local ok,err=pcall(function() w.Login(z);w.Settle(30);z.ns.UI.CreateWindow();z.ns.Recompute() end)
 print("saved",ok,err and tostring(err):match("[^\n]+"),z.ns and z.ns.db.ui.winScale)
end
