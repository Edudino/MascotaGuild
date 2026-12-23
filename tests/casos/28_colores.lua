print("Colores de personaje por GUID")
local h=dofile("harness.lua")
local a=h.Client("Luz Sol",0)
local b=h.Client("Alex Mar",3)
local d=h.Client("Alex Gil",3)
local p=h.Client("Paz Rio",3)
local x=h.Client("Sin Clase",3)
h.Login(a); h.Settle(60); a.ns.Recompute()
local n=a.ns
local S=n.S
local classes={[a.guid]="WARRIOR",[b.guid]="MAGE",[d.guid]="?",[p.guid]="PRIEST"}
local read=a.env.GetGuildRosterInfo
a.env.GetGuildRosterInfo=function(i)
  local fields={read(i)}
  fields[11]=classes[fields[17]]
  return unpack(fields,1,17)
end
n.UpdateRoster()
local function saved(cls) return {class=cls,role="dps",main=true,lvl=60} end
S.roster[b.guid]=nil
S.roster[d.guid]=saved("HUNTER")
S.roster[p.guid]=saved("ROGUE")
S.roster[x.guid]=saved("?")
local inst=16597
local id=n.LootItems(inst)[1]
n.UIK.state.lootInst=inst
S.sr[inst..":"..n.LootWeek()]={[b.guid]={id,id},[d.guid]={id},[p.guid]={id},[x.guid]={id}}
local function reserves()
  local out={}
  n.UITabs.tabBotin(S,out,{}, {page="guild"})
  for _,row in ipairs(out) do if row.item==id then return row.text end end
  return ""
end
local before=h.world.msgCount
local text=reserves()
local mage="|cff3fc7ebAlex Mar|r"
local hunter="|cffaad372Alex Gil|r"
local priest="|cffffffffPaz Rio|r"
local grey="|cffaaaaaaSin Clase|r"
check(not n.rosterInfo[b.guid].online and text:find(mage,1,true),"desconectado sin apuntar con la clase de WoW")
check(text:find(hunter,1,true) and text:find("x2",1,true) and text:find(mage,1,true)<text:find(hunter,1,true),"clase guardada ante ? y doble SR delante, sin mezclar homónimos")
check(text:find(priest,1,true) and text:find(grey,1,true),"sacerdote blanco y desconocido gris en la misma reserva")
check(not S.roster[b.guid] and S.roster[p.guid].class=="ROGUE","consultar la clase no reescribe el roster compartido")
local info=n.rosterInfo
n.rosterInfo=nil
check(n.DisplayClass(S,p.guid)=="ROGUE" and n.DisplayClass(S,b.guid)==nil,"sin lista de hermandad se usa solo la clase guardada")
n.rosterInfo=info
check(n.DisplayClass(S,p.guid,"DRUID")=="DRUID" and n.DisplayClass(S,p.guid,"?")=="PRIEST","clase de la unidad y respaldo de la hermandad")
local function rendered(tab)
  local out,lines={},{}
  tab(S,out,{})
  for _,row in ipairs(out) do lines[#lines+1]=row.cells and row.cells[1] or row.text or "" end
  return table.concat(lines," ")
end
check(rendered(n.UITabs.tabRoster):find(priest,1,true) and rendered(n.UITabs.tabPersonajes):find(priest,1,true),"roster y personajes coinciden aunque la clase guardada sea antigua")
S.prof[b.guid]={s="Cocina:300:300"}
n.UIK.state.profFilter="alex"
local prof=rendered(n.UITabs.tabProfesiones)
check(prof:find("odyn_blank",1,true) and prof:find(mage,1,true),"profesiones conserva la búsqueda, la alineación y el color")
classes[x.guid]="DRUID"
n.UpdateRoster()
check(reserves():find("|cffff7c0aSin Clase|r",1,true),"al llegar la clase, la próxima vista ya usa el color")
check(h.world.msgCount==before,"repintar nombres no genera mensajes")
