local H=dofile('harness.lua')
local x=H.Client("Ana Gil",0); H.Login(x); H.Settle(30)
local n=x.ns;local sim=n.Sim
local t=sim.WeekStart(sim.WeekIndex(H.world.server)+1)+10
local s=sim.NewState(t)
local games={"dados;1;alto","dados;1;bajo","dados;1;siete","tragaperras;1;","tragaperras;2;"}
local stats={}
for i=1,5 do stats[i]={0,0,0,0} end
local recs={}
for i=1,10080 do
 local j=1+(i-1)%5
 local guid=string.format("Player-4184-%08X",1000+((i-1)%200))
 local r=assert(sim.Parse(guid.."#"..i,"G;"..(t+60*(i-1))..";"..games[j]..";~"..(i*7919%1000000+100000)))
 recs[i]=r
 sim.Run(s,{r},r.t)
 local g=s.games[#s.games];assert(g.id==r.id)
 local a=stats[j]
 if g.rejected then a[4]=a[4]+1 else
 a[1]=a[1]+g.bet;a[2]=a[2]+g.win;a[3]=a[3]+(g.bonus or 0)
 end
 for _,bal in pairs(s.chips) do assert(bal>=0) end
end
for j,v in ipairs(stats) do print(games[j],unpack(v)) end
for _,k in ipairs({"alto","bajo","siete","slots"}) do print(k,sim.GameStats(k=="slots" and "tragaperras" or "dados",k,t)) end
local total=0
for _,m in ipairs(n.SLOT_TRIPLE) do total=total+m end
print("slots actual base", (total+90)/216,(total+135)/216)
sim.Run(s,{},t+604800)
local b=sim.Run(sim.NewState(t),recs,t+604800)
print("same replay",n.Serialize(b)==n.Serialize(s))
