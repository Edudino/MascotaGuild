print("== 33. Aviso sonoro de oficial ==")
local h = dofile("harness.lua")
local o, m = h.Client("Olga Jefa", 0), h.Client("Mario Raso", 4)
local b=h.Client("Beta Mar",4);b.saved={ui={onlyGuild=true}};b.raid=true;h.Login(b);h.Login(o); h.Login(m); h.Settle(30)
h.world.routeRaid, o.raid, m.raid = true, true, true
local played = {}
for _, cl in ipairs({ o, m, b }) do
  played[cl] = {}
  cl.env.PlaySoundFile = function(f, ch) table.insert(played[cl], { f = f, ch = ch }); return true end
  cl.ns.IsGuildGroup = function() return true end
  cl.env.IsInRaid = function() return true end
  cl.env.IsInGroup = function() return true end
  cl.env.GetNumGroupMembers = function() return 3 end
  local units = { raid1 = o, raid2 = m, raid3 = b, player = cl }
  cl.ns.UnitFullName = function(u) return units[u] and units[u].name end
  local base = cl.env.UnitGUID
  cl.env.UnitGUID = function(u) if u ~= "player" and units[u] then return units[u].guid end return base(u) end
end
local function n(cl, key) local k = 0; for _, x in ipairs(played[cl]) do if x.f:find(key, 1, true) then k = k + 1 end end; return k end
-- el boton de la ventana del repaso
m.ns.RCStart()
check(not (m.ns.RCFrame() and m.ns.RCFrame():IsShown()), "un miembro no tiene la ventana del repaso")
o.ns.RCShow()
local panel=o.ns.RCFrame()
check(not rawget(panel,"warn"),"sin botón de sonido colectivo")
local function missing() return {readable=true,flask="0",food="1",oil="-",el=0,elNeed=0,noEnch=2,dur=90,pots=0} end
local alerts,tells={},{}
for _,cl in ipairs({m,b}) do
  cl.ns.RCMyStatus=missing
  cl.ns.BigAlertHook=function(t) alerts[#alerts+1]=t end
  o.ns.RC.answers[cl.guid]=missing()
  o.ns.Comm.peerName[cl.guid]=cl.full
end
o.env.SendChatMessage=function(_,channel,_,target) tells[#tells+1]={channel,target} end
o.ns.RCPaint()
local function notify(cl)
  for _,row in ipairs(panel.rows) do
    if row.guid==cl.guid then row.tell.fn();return end
  end
  error("falta la fila de "..cl.name)
end
notify(m);notify(m)
check(#tells==1 and tells[1][1]=="WHISPER" and tells[1][2]=="Mario-Raso","susurro individual sin duplicados")
h.Settle(1,.1)
check(n(m,"aviso.ogg")==1 and played[m][1].ch=="Master" and #alerts==1 and alerts[1]:find("frasco"),"suena una vez al elegido y le dice qué falta")
check(n(o,"aviso.ogg")==0 and n(b,"aviso.ogg")==0,"ni el oficial ni el resto oyen el aviso")
notify(b);h.Settle(1,.1)
check(n(b,"aviso.ogg")==1 and n(m,"aviso.ogg")==1,"otra fila funciona sin esperar y en Solo Guild")
h.Settle(6,.25)
local function receive(sender,channel,target)
  m.ns.Comm.OnMessage("C;w;15;"..target,channel,sender)
end
receive(o.full,"RAID",m.guid)
receive(o.full,"WHISPER",b.guid)
receive(b.full,"WHISPER",m.guid)
m.ns.Comm.OnMessage("C;w;15","RAID",o.full)
check(n(m,"aviso.ogg")==1 and #alerts==2,"rechaza difusión, otro destinatario y remitentes sin permiso")
m.ns.RCMyStatus=function() local st=missing();st.flask="1";return st end
notify(m);h.Settle(6,.25)
check(n(m,"aviso.ogg")==1 and #alerts==3,"sin sonido cuando solo faltan encantamientos")
m.ns.RCMyStatus=missing;m.ns.Notif().sndWarn=false
notify(m);h.Settle(1,.1)
check(n(m,"aviso.ogg")==1 and #alerts==4,"preferencia de silencio conservada")

-- El lote usa el mismo canal privado, también en Solo Guild.
h.Settle(6,.25)
m.ns.Notif().sndWarn=true
local function batch()
  panel.all.fn()
  panel.preview.send.fn()
  h.Settle(8,.25)
end
local function enchOnly()
  local st=missing()
  st.flask="1"
  return st
end
o.ns.RC.answers[m.guid]=enchOnly()
m.ns.RCMyStatus=enchOnly
batch()
check(n(m,"aviso.ogg")==1 and n(b,"aviso.ogg")==2 and n(o,"aviso.ogg")==0,"lote: solo suena al miembro de Solo Guild sin frasco")
o.ns.RC.answers[m.guid]=missing()
m.ns.RCMyStatus=missing
b.ns.RCMyStatus=enchOnly
batch()
check(n(m,"aviso.ogg")==2 and n(b,"aviso.ogg")==2,"lote: comprueba de nuevo si ya usó el frasco")
m.ns.Notif().sndWarn=false
batch()
check(n(m,"aviso.ogg")==2 and n(b,"aviso.ogg")==2,"lote: respeta la preferencia de silencio")
