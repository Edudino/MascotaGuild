local h=dofile("harness.lua")
local a,b=h.Client("Zoe Luz",0),h.Client("Caro Paz",3)
a.class="PALADIN"
h.Login(a);h.Login(b);h.Settle(35)
local n,e=a.ns,a.env
b.profs={{"Herrería",245,300}}
b.trade={line="Herrería",recipes={2660}}
b.ns.SendProfGear();b.ns.SendRecipes();h.Settle(10)
b.trade=nil;b.profs={};b.ns.SendProfGear()
h.Settle(2)
check(n.S.prof[b.guid]~=nil,"una lectura vacía no borra el oficio")
h.Settle(15)
check(not n.S.prof[b.guid] and n.S.rcp[b.guid][2].s=="","el último oficio abandonado deja de ofrecer recetas")
local inst,real=16597,9911
local items=n.LootItems(inst)
local x,y,z=items[1],items[2],items[3]
assert(b.ns.SetReserves(real,x,x))
h.Settle(10)
for _,cl in ipairs({a,b}) do assert(cl.ns.LootCanon(real,nil,{x})==inst) end
assert(b.ns.SetReserves(inst,y,z))
h.Settle(20)
for _,cl in ipairs({a,b}) do
 local q=cl.ns
 check(#q.ReservedBy(x,inst)==0 and #q.ReservedBy(x,nil)==0 and #q.ReservedBy(y,inst)==1,"una reserva antigua no reaparece")
end
n.LootRoll={id=x,inst=inst,order={a.guid,b.guid},rolls={[a.guid]={name=a.name,hi=100,roll=98},[b.guid]={name=b.name,hi=100,roll=3}},link="[Test]",token=333}
local r=n.LootSortedRolls()
check(r[1].guid==a.guid and r[2].kind=="ms","98 gana frente a un 3 sin reserva")
assert(n.LootGive(a.guid,r[1].kind))
h.Settle(15)
for _,cl in ipairs({a,b}) do check(cl.ns.PlusOf(a.guid)==1,"el +1 coincide en ambos clientes") end
assert(b.ns.SetReserves(inst,0,0));h.Settle(20)
check(#b.ns.MyReserves(inst)==0,"vaciar la lista respeta ambos identificadores")
assert(b.ns.SetReserves(inst,x,x));h.Settle(8)
check(n.ReservedBy(x,inst)[1].n==2,"la reserva doble vigente conserva sus dos dados")
local custom=n.PrepCustomEnsure("PALADIN",1)
n.cdb.prepSpec=1
custom.cons={{label="Poción",kind="potion",ids={999999}}}
e.C_Item.GetItemCount=function(id) return id==999999 and 7 or 0 end
e.GetInventoryItemDurability=nil
local st=n.RCMyStatus()
check(st.pots==7 and st.dur==-1,"el repaso respeta el perfil y la durabilidad desconocida")
assert(n.SetBis(1,1,12345)); assert(n.SetBis(1,1,0)); h.Settle(17)
local _,source=n.BisItem(n.S,a.guid,"PALADIN",1,1)
check(source=="base","restaurar inmediatamente no pierde la última elección")
local save=n.AddOwn
n.AddOwn=function() return false end
check(not n.SetBis(1,1,12345),"fallo de guardado de BiS visible")
n.AddOwn=save
e.GetNumGroupMembers=function() return 40 end
e.IsInRaid=function() return true end
e.UnitGUID=function(u) return 'guid'..u end
e.UnitName=function(u) return 'Jugador'..u:sub(5) end
for i=1,40 do n.RC.answers["guidraid"..i]={flask="0",food="0",oil="1",el=0,elNeed=0,pots=0,noEnch=0,dur=88} end
local lines=n.RCChatLines()
for _,line in ipairs(lines) do assert(#line<=240) end
local _,hits=table.concat(lines," "):gsub("Jugador%d+","")
check(#lines>1 and hits==80,"los 40 nombres completos se conservan en dos categorías")
e.GetLootRollItemLink=function(i)return '|cffa335ee|Hitem:888::::::::60:::::|h[Botas]|h|r' end
for i=1,8 do n.RollsStart(i,60000) end
check(#n.RollsActive()==8,"ocho tiradas vivas simultáneas")
n.SetRollsOn(false)
check(not n.UI.RollsPanelForTests():IsShown(),"apagar el seguimiento oculta su panel")

