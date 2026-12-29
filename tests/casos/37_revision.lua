-- Varias sincronizaciones legítimas de Solo Guild durante una misma sesión.
do
local function scenario(loss)
math.randomseed(42)
local sim=dofile("harness.lua")
local a,b=sim.Client("Fuente Sol",0),sim.Client("Nueva Luz",3)
a.saved={ui={onlyGuild=true}}; b.saved={ui={onlyGuild=true}}
sim.Login(a);sim.Login(b);sim.Settle(75,.25)
local n,v=a.ns,b.ns
local t=a.env.GetServerTime()-9000
local lost,requests=false,0
local send=a.env.C_ChatInfo.SendAddonMessage
a.env.C_ChatInfo.SendAddonMessage=function(p,m,ch,to)
  if loss and p==n.PREFIX_GUILD and m:sub(1,3)=="Z;u" and not lost then lost=true;return true end
  return send(p,m,ch,to)
end
local sendB=b.env.C_ChatInfo.SendAddonMessage
b.env.C_ChatInfo.SendAddonMessage=function(p,m,ch,to)
  if p==v.PREFIX_GUILD and m:sub(1,2)=="Q;" then requests=requests+1 end
  return sendB(p,m,ch,to)
end
for j=1,5 do
 for i=(j-1)*30+1,j*30 do
  assert(n.StoreRecord("Player-X#"..i,"SR;"..(t+i)..";16597;"..n.Sim.LootWeek(t+i)..";"..(90000+i)..";0",false))
 end
 n.Recompute()
 lost,requests=false,0
 v.GuildSync.Hello()
 sim.Settle(38,.1)
 local pending=0
 for i=1,j*30 do if not v.G().recs["Player-X#"..i] then pending=pending+1 end end
 check(pending==0 and requests>0 and lost==loss,"sincronización "..j.." con pérdida "..tostring(loss).." pendientes "..pending)
end
sim.Settle(300,.25)
local missing=0
for i=1,150 do if not v.G().recs["Player-X#"..i] then missing=missing+1 end end
check(missing==0,"se mantienen los 150 registros")
end
scenario(false)
scenario(true)
end
do
  local h=dofile("harness.lua")
  local a,b=h.Client("Alpha Sol",0),h.Client("Beta Mar",3)
  b.saved={ui={onlyGuild=true}}
  h.Login(a);h.Login(b);h.Settle(75,.25)
  local n,v,g=a.ns,b.ns,b.guid
  local x,y=16597,16666
  local function balances(i,j)
    h.Settle(8,.25)
    for _,c in ipairs({n,v}) do
      check(c.PlusOf(g,x)==i and c.PlusOf(g,y)==j,"contador por banda "..i.."/"..j.." en "..c.Me())
    end
  end
  local ok,_,ref=n.AwardLoot(x,278488,g,"ms")
  assert(ok and ref)
  balances(1,0)
  assert(n.AwardLoot(y,12345,g,"ms"))
  balances(1,1)
  assert(n.AwardLoot(x,12347,g,"os"))
  assert(n.AwardLoot(y,12348,g,"sr"))
  balances(1,1)
  assert(n.AdjustPlusOne(g,1,y))
  balances(1,2)
  assert(n.ResetPlusOnes(x))
  balances(0,2)
  assert(n.AdjustPlusOne(g,1,x))
  balances(1,2)
  assert(n.UndoAward(ref))
  balances(1,2)
  assert(n.AdjustPlusOne(g,-1,y))
  balances(1,1)
  local s=n.Sim.NewState(1000)
  s.raidPlus=nil;s.plus={[g]=3};s.awards={{kind="ms",t=1000,inst=x,who=g}}
  n.Sim.Upgrade(s);n.Sim.Upgrade(s)
  check(s.raidPlus[tostring(x)].counts[g]==1 and s.raidPlus["0"].counts[g]==2,"migración sin duplicar ni atribuir ajustes sin origen")
  local t=a.env.GetServerTime()
  local function event(raw)
    local r=assert(n.Sim.Parse(a.guid.."#9000",raw))
    n.Sim.Apply(s,r)
  end
  event("PA;"..t..";"..g..";-1;r0")
  check(s.plus[g]==2 and s.raidPlus["0"].counts[g]==1,"descuento histórico sobre el saldo sin asignar")
  event("PZ;"..t..";r0")
  check(not s.plus[g] and not next(s.raidPlus),"reinicio global de una versión anterior")
  for _,done in ipairs({false,true}) do
    local found=false
    for seed=1,500 do
      if (not not n.Sim.BJPlay(seed,"",false).done)==done then found=true;break end
    end
    check(found,"blackjack con cierre al repartir "..tostring(done))
  end
end

do
  local h=dofile("harness.lua")
  local a=h.Client("Prueba Equipo",3)
  a.class="WARRIOR";a.level=60
  h.Login(a);h.Settle(30,.25)
  local n,e=a.ns,a.env
  e.GetSpecialization=function()return 1 end
  local stock={[274387]=200,[13444]=3,[282013]=4}
  local calls=0
  e.C_Item={GetItemCount=function(id) calls=calls+1;return stock[id] or 0 end}
  local res=n.PrepScan({{kind="potion",ids={274387,13444}},{kind="potion",ids={282013,13444}}})
  check(res.pots==7,"suma variantes sin repetir ni contar munición")
  e.GetWeaponEnchantInfo=nil;e.UnitBuff=nil;e.C_UnitAuras=nil
  local rows,inputs={},{}
  n.UI.TabPrep(n.S,rows,inputs)
  for _,r in ipairs(rows) do assert(not r.item or not r.text:find("falta",1,true)) end
  local submit
  for _,row in ipairs(inputs) do if row.bis then submit=row.fn end end
  check(not submit("sin objeto") and not n.PrepCustom(1),"entrada inválida sin cambios")
  n.SetBisPhase("pre")
  n.PrepCustomEnsure("WARRIOR",3).cons[1].opt=true
  n.SetBisPhase("t1")
  check(n.PrepEnchFor("WARRIOR",3)==n.PrepEnchBase("WARRIOR",3),"encantamientos siguen la fase al editar consumibles")
  n.cdb.prepSpec=2;e.GetSpecialization=function() return 3 end
  local st=n.RCMyStatus()
  check(st.rows[1].ids[1]==13510 and st.profile:sub(1,1)=="3" and st.enchUnknown,"perfil activo y enlaces sin leer")
  e.GetInventoryItemLink=function(_,slot) if slot==1 then return "item:123:1:0:0" end end
  local other=n.RCMyStatus()
  check(other.noEnch==0 and other.enchOther==1,"un efecto distinto no valida el casco ni cuenta como ausente")
  local seen={}
  for _,r in ipairs(n.DayFarm("WARRIOR",3,true)) do
    for _,id in ipairs(r.options) do assert(not seen[id]);seen[id]=true end
  end
  calls=0;n.DayFarm("WARRIOR",3,true)
  check(calls==0,"reutiliza cantidades")
  n.InvalidateEquipment();n.DayFarm("WARRIOR",3,true)
  check(calls>0,"renueva cantidades")
  e.GetInventoryItemID=function(_,slot) if slot==17 then return 123 end end
  e.GetItemInfoInstant=function() return 123,nil,nil,"INVTYPE_WEAPON" end
  local function oil(id)
    e.GetWeaponEnchantInfo=function() return true,1,0,2627,true,1,0,id end
    return n.PrepScan({{kind="oil",ids={20750}}})[1]
  end
  check(oil(2627).status=="active" and oil(1).status~="active" and oil(0).unchecked,"dos armas, efecto distinto y efecto ilegible")
end
