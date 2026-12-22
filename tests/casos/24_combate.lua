print("Combate, avisos y puesta al día")
local h=dofile("harness.lua")
local a=h.Client("Uno Luz",0)
local b=h.Client("Dos Sol",3)
a.raid,b.raid=true,true
h.Login(a);h.Login(b);h.Settle(75,.25)
local n,e=a.ns,a.env
local function combat(v)
  a.combat=v
  h.Fire(a,v and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
local sound,detail=0,nil
e.PlaySound=function() sound=sound+1 end
n.UI.ShowCopy=function(_,msg)detail=msg end
local function count(pattern)
  local k=0
  for _,msg in ipairs(a.chat) do if msg:find(pattern,1,true) then k=k+1 end end
  return k
end
local function achievements(text)
  local saved=n.S.album
  n.S.album={}
  local t=n.G().lastSeen
  for i=1,8 do n.S.album[i]={k="ach",x=text..i,t=t+i} end
  n.CheckAlerts()
  n.S.album=saved
end
local pref=n.Notif()
pref.chat.logros=false;pref.screen.logros=false
achievements("MUTED")
check(count("MUTED")==0 and sound==0,"ni el quinto ni los siguientes logros silenciados aparecen en chat")
pref.chat.logros=true;pref.screen.logros=true
combat(true)
achievements("LOGRO")
n.UI.Notify("TORNEO",true)
n.BigAlert("BiS ACTIVO")
check(count("LOGRO")==0 and count("TORNEO")==0 and sound==0 and count("BiS ACTIVO")==1,"sin distracciones y con BiS en combate")
combat(false);h.Settle(1,.25);combat(true)
h.Settle(4,.25)
check(count("/mascota resumen")==0,"otro pull aplaza el resumen")
n.UI.Alert({k="exp_back",x="AVENTURA"})
combat(false);h.Settle(4,.25)
check(count("/mascota resumen")==1 and count("8 logros")==1 and sound==0,"un único resumen silencioso tras dos combates")
h.Slash(a,"resumen")
check(detail and detail:find("LOGRO8") and detail:find("AVENTURA") and detail:find("TORNEO") and not detail:find("MUTED"),"detalle consultable con el comando")
local job,roll,rc=0,0,0
n.OnLootMsg=function()roll=roll+1 end
n.OnCheckMsg=function()rc=rc+1 end
combat(true)
local sent=a.sent
n.Comm.Job(function()job=job+1 end)
n.Comm.SendSummary()
n.Comm.OnMessage("L;test","RAID",b.full)
n.Comm.OnMessage("C;test","RAID",b.full)
local id="Player-4184-12340002"
local t=e.GetServerTime()
local data="SR;"..t..";16597;"..n.Sim.LootWeek(t)..";90002;0"
n.Comm.OnMessage("B;"..id..";1="..data,"WHISPER",b.full)
h.Settle(4,.25)
check(job==0 and a.sent==sent and not n.G().recs[id.."#1"],"en combate espera la sincronización de fondo")
check(roll==1 and rc==1,"las tiradas y el repaso se reciben inmediatamente")
combat(false);h.Settle(8,.25)
check(job==1 and n.G().recs[id.."#1"]==data and a.sent>sent,"trabajo y datos aplazados se recuperan")
combat(true)
n.Comm.OnMessage("B;"..id..";2="..data,"WHISPER",b.full)
n.Comm.ChangeGuild()
combat(false);h.Settle(8,.25)
check(not n.G().recs[id.."#2"],"el buzón no pasa de una hermandad a otra")
