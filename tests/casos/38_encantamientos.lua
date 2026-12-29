print("38. Repasar banda: encantamientos por hueco")
local h=dofile("harness.lua")
local o,m=h.Client("Oficial Sol",0),h.Client("Miembro Luz",3)
m.saved={ui={onlyGuild=true}}
h.Login(o);h.Login(m);h.Settle(45,.25)
local n,v,e=o.ns,m.ns,m.env
n.RC.token=287
o.env.IsInRaid=function() return true end
o.env.GetNumGroupMembers=function() return 1 end
local unit=o.env.UnitGUID
o.env.UnitGUID=function(u) if u=="raid1" then return m.guid end return unit(u) end
n.UnitFullName=function() return m.name end
v.PrepRowsFor=function() return {} end
v.PrepGear=function() return {},95 end
local rec={head={enchant=1503},neck={enchant=8218},chest={enchant=1891},offhand={enchant=1704}}
v.PrepEnchFor=function() return rec,true end
local links={[1]="|cffabcdef|Hitem:123:1503:0:0|h[Casco]|h|r",[2]="item:456:904:0",[5]="item:999::0"}
e.GetInventoryItemLink=function(_,slot) return links[slot] end
e.GetInventoryItemID=function(_,slot) return slot==17 and 123 or nil end
local function receive()
  local msg=v.RCAnswerPayload(287)
  assert(#msg<=240)
  n.OnCheckMsg(m.name,n.Split(msg,";"),"RAID")
  local r=n.RCRows()[1]
  assert(r and r.guid==m.guid and r.a)
  return r.a,r
end
local a,r=receive()
check(a.noEnch==1 and a.enchOther==1 and a.enchUnknown and a.enchChecked==3 and a.enchCustom,"cuenta por separado faltas, alternativas y lecturas pendientes")
local text=n.RCEnchantText(a,false)
check(text:find("Cabeza") and text:find("Cuello") and text:find("Pecho") and text:find("Mano izquierda"),"detalle individual de los cuatro estados")
check(n.RCEnchantText(a,true)=="Sin encantar · Pecho" and n.RCPreview(a):find("Pecho"),"aviso y vista previa identifican solo la pieza sin encantar")
check(n.RCFlags(r)[4] and n.RCFlags(r)[7] and n.RCAnnounceText():find("encantamientos"),"falta real y lectura parcial")
n.IsGuildGroup=function() return true end
o.env.IsInGroup=function() return true end
local whisper
o.env.SendChatMessage=function(msg,chan) if chan=="WHISPER" then whisper=msg end end
n.RCShow()
local frame=n.RCFrame()
local row=frame.rows[1]
row.hit:GetScript("OnClick")(row.hit)
check(frame.detail.text:GetText():find("Cuello") and row[7]:GetText():find("1?"),"ventana del oficial con huecos y estado parcial")
n.RCWhisper(m.guid)
check(whisper and whisper:find("Pecho") and not whisper:find("Cuello"),"el susurro no exige sustituir encantamientos alternativos")
links[5]="item:999:1891:0"
links[17]="item:123:1704:0"
a,r=receive()
check(a.noEnch==0 and a.enchOther==1 and not a.enchUnknown and not n.RCFlags(r)[4] and n.RCEnchantCell(a):find("Otro"),"otro encantamiento se indica en ámbar y no es una falta")
check(not n.RCAnnounceText():find("encantamientos") and not n.RCPreview(a):find("Al día"),"sin acusar al jugador de no llevar encantamiento")
links[2]="item:456:8218:0"
a=receive()
check(n.RCEnchantCell(a):find("ok") and a.enchChecked==4,"coinciden los cuatro efectos")
links[2]="item:456:ilegible:0"
a,r=receive()
check(a.noEnch==0 and a.enchUnknown and not n.RCFlags(r)[2] and n.RCFlags(r)[7],"un campo ilegible no cuenta como falta ni como listo")
links[17]="item:123:0:0"
e.C_Item=e.C_Item or {}
e.C_Item.GetItemInfoInstant=function() return 123,nil,nil,"INVTYPE_HOLDABLE" end
a=receive()
check(a.noEnch==0 and a.enchChecked==2,"no exige encantar un objeto de mano secundaria que no es arma ni escudo")
rec={}
a=receive()
check(a.enchUnknown and a.enchChecked==0,"una lista vacía no da un falso positivo")
n.OnCheckMsg(m.name,n.Split("C;a;287;"..m.guid..";1;1;0;0;-;3;2;97",";"),"RAID")
a=n.RC.answers[m.guid]
check(a.enchLegacy and a.enchUnknown and not n.RCAnnounceText():find("encantamientos"),"un cliente antiguo no confirma que falten los dos encantamientos")
