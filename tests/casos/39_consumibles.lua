print("39. Repasar banda: consumibles y aviso individual")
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
local rows={
  {kind="flask",ids={13510}}, {kind="food",ids={13931}}, {kind="oil",ids={20750}},
  {kind="potion",ids={13444}}, {kind="other",ids={12345}}, {kind="other",ids={23456},opt=true},
}
local bags,auras={}, {"Buff13510","Bien alimentado"}
v.PrepRowsFor=function() return rows end
v.PrepGear=function() return {},95 end
v.PrepEnchFor=function() return {head={enchant=1503}} end
e.GetInventoryItemLink=function() return "item:123:1503:0" end
v.PrepName=function(id) return "Item"..id end
e.C_UnitAuras=nil
e.UnitBuff=function(_,i) return auras[i] end
e.C_Item=e.C_Item or {}
e.C_Item.GetItemSpell=function(id) return "Buff"..id end
e.C_Item.GetItemCount=function(id) return bags[id] or 0 end
e.GetWeaponEnchantInfo=function() return true,10000,0,2627 end
local function receive()
  local msg=v.RCAnswerPayload(287)
  assert(#msg<=240)
  n.OnCheckMsg(m.name,n.Split(msg,";"),"RAID")
  local r=n.RCRows()[1]
  assert(r and r.guid==m.guid and r.a)
  return r.a,r
end
local a,r=receive()
local miss=v.RCMyMissing()
check(a.missing and a.flask=="1" and a.food=="1" and a.oil=="1" and n.RCFlags(r)[4],"activos y faltas")
check(miss.supplies and #miss==2 and miss[1]=="Item13444" and miss[2]=="Item12345","avisa de pociones y extras obligatorios")
bags[13444],bags[12345]=3,1
a,r=receive()
miss=v.RCMyMissing()
check(a.pots==3 and a.inBag and not a.missing and #miss==1 and miss[1]=="Item12345","pociones listas y extra sin usar")
auras[3]="Buff12345"
a,r=receive()
check(n.RCFlags(r)[2] and not v.RCMyMissing().supplies,"un opcional no impide estar listo")
auras[2]="otro"
bags[13931]=1
a=receive()
check(a.food=="b" and a.inBag and v.RCMyMissing().supplies,"comida sin usar")
bags[13931]=0
a=receive()
check(a.food=="0" and a.missing,"comida ausente")
e.UnitBuff=nil
a=receive()
check(a.unknown and not v.RCMyMissing(),"sin lectura de beneficios")
e.UnitBuff=function() end
v.PrepOthersActive=function() return {{kind="elixir",id=123}} end
rows={{kind="elixir",ids={1},opt=true},{kind="elixir",ids={2}}}
a=receive()
check(a.el==1 and a.elNeed==1 and not a.missing,"alternativa primero al hueco obligatorio")
check(v.RCDetails(rows,{{id=123,status="missing"}},3)=="=","omitir un opcional no marca lectura parcial")
