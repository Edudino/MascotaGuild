local H=dofile('harness.lua')
local a,b,c=H.Client("Ana Ruiz",0),H.Client("Beto Gil",1),H.Client("Caro Paz",3)
local clients={a,b,c}
for _,x in ipairs(clients) do H.Login(x) end
H.Settle(45)
local master=1
for _,x in ipairs(clients) do
 local e,n=x.env,x.ns
 x.raid=true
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
 n.lootWindowOpen=true
end
local n=a.ns
local r=n.LootStartRoll(16597,111,"item:111",1)
for _,msg in ipairs({"Caro Paz rolls 88 (1-100)","Beto Gil rolls 88 (1-100)","Caro Paz rolls 100 (1-100)"}) do assert(n.LootOnSystem(msg)) end
for _,v in ipairs(n.LootSortedRolls()) do print("tie",v.name,v.roll,v.again) end
assert(n.AmMasterLooter())
master=2
assert(not n.LootGive(c.guid,"ms") and not a.calls)
master=1
assert(n.LootGive(c.guid,"ms") and a.calls==1)
master=2
a.rank,b.rank=3,0;H.world.roster[1].rank,H.world.roster[2].rank=3,0
for _,x in ipairs(clients) do H.Fire(x,"GUILD_ROSTER_UPDATE") end
print("old confirms",n.LootConfirm(r))
print("new confirms",b.ns.LootConfirm(r))
print("new manual",b.ns.AwardLoot(16597,111,c.guid,"ms"))
H.Settle(60)
for _,x in ipairs(clients) do print(x.name,x.ns.PlusOf(c.guid)) end
H.Logout(b);H.Login(b);H.Settle(60)
assert(b.ns.AwardLoot(16597,222,c.guid,"ms"))
H.Settle(45);b.online=false;H.Login(b);H.Settle(300,1)
print("after transmitted crash",b.ns.PlusOf(c.guid))
H.Logout(b);H.Login(b);H.Settle(60)
b.lockdown=true
assert(b.ns.AwardLoot(16597,333,c.guid,"ms"))
b.ns.Recompute();print("unsent local",b.ns.PlusOf(c.guid))
b.online=false;b.lockdown=false;H.Login(b);H.Settle(300,1)
print("after unsent crash",b.ns.PlusOf(c.guid))
