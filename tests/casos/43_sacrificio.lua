print("43. Sacrificio de la mascota por un oficial")
local h=dofile("harness.lua")
local a,b,c=h.Client("Jefa Sol",0),h.Client("Alfa Mar",1),h.Client("Beta Mar",3)
h.Login(a);h.Login(b);h.Login(c);h.Settle(45,.25)
local n=b.ns
local function action(ns)
  local out={}
  ns.UITabs.tabEstado(ns.S,out,{})
  for _,row in ipairs(out) do if row.btn=="Sacrificar..." then return row.fn end end
end
local function hatch(player)
  for i=1,35 do h.Fire(player,"QUEST_TURNED_IN",i,100,0) end
  player.ns.Flush();h.Settle(20,.25)
end

check(not action(n) and not n.SacrificePet(n.GuildKey(),n.S.gen,n.S.start),"El huevo queda protegido")
n.ProposeName("Odyn")
hatch(a)
local guild,gen,born=n.GuildKey(),n.S.gen,n.S.start
local function sacrifice(ns) return ns.SacrificePet(guild,gen,born) end
check(action(a.ns) and action(n) and not action(c.ns) and not sacrifice(c.ns),"Solo el líder y los oficiales pueden sacrificar")
check(not n.SacrificePet("Otra",gen,born) and not n.SacrificePet(guild,gen,born+1),"Se comprueban hermandad y nacimiento")
n.onlyGuild=true
check(not action(n) and not sacrifice(n),"Solo Guild oculta y bloquea la acción")
n.onlyGuild=false
local read,sync=n.ReadOnly,n.Comm.Syncing
n.ReadOnly=function() return true end
check(not sacrifice(n),"No se aplaza el sacrificio en modo de solo lectura")
n.ReadOnly=read
n.Comm.Syncing=function() return true end
check(not sacrifice(n),"No se sacrifica mientras sincroniza")
n.Comm.Syncing=sync
local record="SC;"..b.env.GetServerTime()..";"..gen..";"..born
check(not n.Sim.Parse("X#1",record) and not n.Sim.Parse("X#1",record..";r3")
  and not n.Sim.Parse("X#1","SC;10;1;11;r0"),"Se descartan registros sin rango, sin permiso o con nacimiento futuro")
n.UI.OpenTab("inicio")
local open=action(n)
open()
local f=n.UI.sacrificeDialog
local function typeWord(word)
  f.box:SetText(word)
  f.box:GetScript("OnTextChanged")(f.box)
end
local function countSC(ns)
  local count=0
  for _,p in pairs(ns.G().recs) do if p:match("^SC;") then count=count+1 end end
  return count
end
typeWord("SACRIF")
f.go.fn()
check(f:IsShown() and countSC(n)==0,"Hace falta la palabra exacta")
typeWord("SACRIFICAR")
f.box:GetScript("OnEnterPressed")()
f.cancel.fn();f.go.fn()
check(not f:IsShown() and countSC(n)==0,"Enter y Cancelar nunca confirman")
open()
check(f.box:GetText()=="","La confirmación no se reutiliza")
typeWord("SACRIFICAR")
b.rank=3
f.go.fn()
check(countSC(n)==0 and not sacrifice(n),"Se revalida el rango al confirmar")
b.rank=1
open()
n.UI.OpenTab("diario")
check(not f:IsShown(),"Cambiar de pestaña cierra la confirmación")
n.UI.OpenTab("inicio")
a.ns.UI.OpenTab("inicio")
action(a.ns)()
open()
typeWord("SACRIFICAR")
f.go.fn();f.go.fn()
h.Settle(30,.25)
local t=n.S.epi and n.S.epi.tomb
check(countSC(n)==1 and t and t.gen==gen and t.cause=="sacrificio" and t.by==n.MyKey()
  and #t.diary>0 and n.UI.TombCause(t):find("Alfa Mar",1,true),"Una lápida con el oficial, diario y votación de epitafio")
check(n.S.gen==gen+1 and n.S.stage==0 and n.S.xp==0 and not sacrifice(a.ns),"El sacrificio deja un huevo y no admite confirmaciones antiguas")
a.ns.UI.RefreshWindow()
check(not a.ns.UI.sacrificeDialog:IsShown(),"La confirmación del otro oficial caduca al cambiar de generación")
hatch(c) -- otro personaje que aún tiene margen de aportaciones esta hora
check(not sacrifice(n),"Una confirmación anterior tampoco sirve tras la nueva eclosión")
gen,born=n.S.gen,n.S.start
check(sacrifice(n) and sacrifice(a.ns),"Dos oficiales pueden confirmar simultáneamente en clientes distintos")
h.Settle(30,.25)
check(n.S.gen==gen+1 and n.S.stage==0 and n.S.epi.tomb.gen==gen and #n.S.cemetery==1,
  "Las confirmaciones simultáneas solo crean una nueva generación")
local hashes=h.Hashes({a,b,c})
check(hashes[1]==hashes[2] and hashes[2]==hashes[3],"Los tres clientes conservan el mismo estado")
b.rank=3
n.ResetIncremental()
n.DropSortCache()
check(h.StateHash(b)==hashes[2],"El historial sobrevive a un cambio de rango y recálculo completo")
