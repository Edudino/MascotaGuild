-- cd tests && lua5.1 raid_load.lua .. 40 (o 20). Medición orientativa por cliente, sin GPU ni servidor.
local size=tonumber(arg[2]) or 40
assert(size==20 or size==40)
local clock=clock or os.clock
local h=dofile("harness.lua")
local team,stats={},{}
local phase="login"
local function record(key,t)
 if phase=="login" then return end
 key=phase.."/"..key
 local s=stats[key] or {}
 s[#s+1]=1000*(clock()-t)
 stats[key]=s
end
function h.world.timeTimers(x,due)
 local t=clock()
 for _,d in ipairs(due)do d.fn() end
 record("timers",t)
end
h.world.routeRaid=true
local classes={"WARRIOR","PALADIN","MAGE","ROGUE","PRIEST","SHAMAN","HUNTER","DRUID","WARLOCK"}
for i=1,size do
 local x=h.Client("Raider"..i.." Sol",i==1 and 0 or 3)
 x.raid=true;x.inInstance=true;x.class=classes[(i-1)%9+1];x.level=60;team[i]=x
end
_G.LOOT_ROLL_GREED="%s ha seleccionado Codicia para: %s"
local function link(id)return "|cffa335ee|Hitem:"..id.."::::::::60:::::|h[Botas"..id.."]|h|r"end
local encounters={{encounterID=1},{encounterID=2}}
local drops={{},{}}
for i=1,250 do drops[1][i]={itemHyperlink=link(70000+i),lootListID=i,allPassed=true} end
local function wrap(tbl,key)
 local f=tbl[key]
 tbl[key]=function(...)local t=clock();local a,b,c=f(...);record(key,t);return a,b,c end
end
for j,x in ipairs(team)do
 h.Login(x)
 local e,n=x.env,x.ns
 e.IsInGroup=function()return true end
 e.GetNumGroupMembers=function()return size end
 e.GetNumSubgroupMembers=function()return 4 end
 local function member(u)return u=="player" and x or team[tonumber(u:match("^raid(%d+)$"))] end
 e.UnitExists=function(u)return member(u)~=nil end
 e.UnitGUID=function(u)local m=member(u);return m and m.guid end
 e.UnitName=function(u)local m=member(u);return m and m.name end
 e.UnitClass=function(u)local m=member(u);return "Clase",m and m.class end
 e.GetRaidRosterInfo=function(i)return team[i].name,0,math.ceil(i/5),60,"Clase",team[i].class,"Hyjal",true end
 e.C_Item.GetItemCount=function(item)return item%2==0 and 1 or 0 end
 e.UnitBuff=function(_,idx)if idx==1 then return "Fortaleza" end end
 e.GetSpellInfo=function(id)if id==1243 then return "Fortaleza" end end
 e.GetWeaponEnchantInfo=function()return false end
 e.IsPlayerSpell=function()return true end
 e.GetSpecialization=function()return (j-1)%3+1 end
 e.IsInInstance=function()return true,"raid" end
 e.GetInventoryItemID=function(_,s)return 77700+s end
 e.GetContainerNumSlots=function()return 18 end
 e.GetContainerItemID=function(b,i)return 55500+b*18+i end
 e.GetLootRollItemLink=function(i)return link(i) end
 e.GetLootRollItemInfo=function(i)return 1,"Botas"..i,1,4,true,true,true end
 e.GetNumLootItems=function()return 4 end
 e.GetLootSlotLink=function(i)return link(980000+i) end
 e.GetLootSlotInfo=function()return nil,"Item",1,nil,4 end
 e.GetLootMethod=function()return "group",nil,1 end
 e.C_LootHistory={GetAllEncounterInfos=function()return encounters end,GetSortedDropsForEncounter=function(id)return drops[id]end}
 n.LootCurrentRaid=function()return 16597,"Hyjal Summit" end
 n.RollsResetPatterns();n.db.rollsOn=true
 wrap(n.UI,"RollsPaint");wrap(n,"RollsFromHistory");wrap(n,"RCPaint");wrap(n,"UpdateRoster")
end
h.Settle(75,.25)
local a=team[1]
print("CLIENTS",size,a.ns.VERSION)
local function every(key,fn)
 for i,x in ipairs(team)do local t=clock();fn(x,i);record(key,t) end
end
local handlers={}
for _,f in ipairs(a.frames)do for ev in pairs(f._events)do handlers[ev]=true end end
-- Solo se entregan eventos a los que el addon esta suscrito.
local function all(ev,...)
 if not handlers[ev] then return end
 for _,x in ipairs(team) do h.Fire(x,ev,...) end
end
phase="prep"
assert(a.ns.RCStart());h.Settle(2,.05)
local got=0
for _,r in ipairs(a.ns.RCRows()) do if r.a then got=got+1 end end
print("REPLIES",got);assert(got==size)
local panel=a.ns.RCFrame()
if a.ns.RaidComposition then
 panel.mode.fn()
 local t=clock()
 panel.plan.calc.fn()
 print("PLAN",#panel.plan.result,"ms",(clock()-t)*1000)
 panel.mode.fn()
end
local function battle(key,secs,mobs)
 phase=key
 for _,x in ipairs(team)do x.combat=true end
 all("PLAYER_REGEN_DISABLED")
 all("ENCOUNTER_START",991,"Elder",1,size)
 local sent=h.world.msgCount
 for f=1,secs*10 do
  for i=1,mobs do
   all("COMBAT_LOG_EVENT_UNFILTERED")
   all("UNIT_HEALTH","nameplate"..i)
   all("UNIT_AURA","raid"..((f+i)%size+1))
  end
  if f%3==0 then all("BAG_UPDATE_COOLDOWN") end
  if f%10==0 then all("GROUP_ROSTER_UPDATE") end
  if f%50==0 then all("GUILD_ROSTER_UPDATE") end
  if f%100==0 then h.Fire(team[2],"PLAYER_DEAD") end
  if key=="trash" and f%8==0 then
    every("open",function(x)h.Fire(x,"LOOT_OPENED");h.Fire(x,"LOOT_CLOSED")end)
    all("BAG_UPDATE_DELAYED")
  end
  h.Advance(.1)
  panel:GetScript("OnUpdate")(panel,.1)
 end
 print(key,"messages",h.world.msgCount-sent)
end
battle("boss",60,4)
all("ENCOUNTER_END",991,"Elder",1,size,1);all("BOSS_KILL",991,"Elder")
for _,x in ipairs(team)do x.combat=false end
all("PLAYER_REGEN_ENABLED");h.Settle(2,.1)
battle("trash",24,35)
phase="loot"
local function loot()
 for i=1,8 do drops[2][i]={lootListID=990000+i,itemHyperlink=link(990000+i),rollInfos={}} end
 every("create",function(x)for i=1,8 do h.Fire(x,"START_LOOT_ROLL",990000+i,60000) end end)
 h.Advance(.12)
 for group=1,8 do
  local messages={}
  for j=math.floor((group-1)*size/8)+1,math.floor(group*size/8)do
   for i=1,8 do
    local d=drops[2][i]
    d.rollInfos[j]={state=3,roll=j,playerName=team[j].name}
    messages[#messages+1]=string.format(_G.LOOT_ROLL_GREED,team[j].name,d.itemHyperlink)
   end
  end
  every("choices",function(x)
    for _,m in ipairs(messages) do h.Fire(x,"CHAT_MSG_LOOT",m) end
    h.Fire(x,"LOOT_HISTORY_FULL_UPDATE")
  end)
  h.Advance(.12)
  every("bars",function(x)
    local rp=x.ns.UI.RollsPanelForTests()
    local frames={rp}
    for _,f in ipairs(x.frames)do if rawget(f,"card") and f:IsShown() then frames[#frames+1]=f end end
    for i=1,7 do
      for _,f in ipairs(frames)do
        local fn=f:GetScript("OnUpdate")
        if fn then fn(f,1/60) end
      end
    end
  end)
 end
 for _,x in ipairs(team)do
  assert(#x.ns.RollsActive()==8)
  for _,r in ipairs(x.ns.RollsActive())do assert(#r.order==size); assert(r.players[team[size].name].n==size)end
 end
 print("CHOICES",size*size*8)
 for i=1,8 do all("CANCEL_LOOT_ROLL",990000+i) end
end
loot()
phase="wipe"
every("dead",function(x)x.combat=false;h.Fire(x,"PLAYER_DEAD");h.Fire(x,"PLAYER_REGEN_ENABLED")end)
h.Settle(15,.1)
print("WIRE",h.world.msgCount,h.world.maxLen)
for _,k in ipairs({"COMBAT_LOG_EVENT_UNFILTERED","UNIT_HEALTH","UNIT_AURA"})do print(k,handlers[k] or false)end
for key,s in pairs(stats)do
 table.sort(s)
 local total=0;for _,v in ipairs(s)do total=total+v end
 print(key,#s,string.format("p50 %.3f p95 %.3f max %.3f total/client %.3f",s[math.ceil(#s/2)],s[math.ceil(#s*.95)],s[#s],total/size))
end
