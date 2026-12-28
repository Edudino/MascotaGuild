print("Composición, detalle y comparación de botín")
local h=dofile("harness.lua")
local a=h.Client("Uno Luz",0)
a.class="SHAMAN";a.raid=true
h.Login(a);h.Settle(45,.5)
local n,e=a.ns,a.env
local manifest=assert(io.open(arg[1].."/MascotaGuild.toc"))
local toc=manifest:read("*a");manifest:close()
check(toc:match("## Version:%s*([^%s]+)")==n.VERSION,"la versión publicada coincide con la versión interna")
local rows={
 {kind="flask",ids={13512}}, {kind="food",ids={13933,13935}}, {kind="elixir",ids={13454}},
 {kind="potion",ids={13444},opt=true}, {kind="oil",ids={20750}}, {kind="other",ids={12345}},
}
n.PrepRowsFor=function()return rows end
e.GetSpecialization=function()return 3 end
e.IsPlayerSpell=function(id)return id==16190 end
e.GetSpellInfo=function(id)if id==1243 then return "Fortaleza" end end
e.UnitBuff=function(_,i)if i==1 then return "Fortaleza" end end
e.GetWeaponEnchantInfo=function()return true,10000,0,2627 end
e.C_Item.GetItemCount=function(id) return id==13454 and 1 or 0 end
n.PrepName=function(id)return "Item"..id end
n.RC.token=987
local function receive()
 local s=n.RCAnswerPayload(987)
 n.OnCheckMsg(a.name,n.Split(s,";"))
 return n.RC.answers[a.guid],s
end
local v,msg=receive()
check(#msg<=240 and v.sp==3 and v.kit=="M" and v.cover:sub(1,1)=="A","una sola respuesta con beneficios y especialización")
local txt=n.RCDetailText(v)
check(txt:find("Falta · Item13512") and txt:find("Item13933 o Item13935") and txt:find("Item12345"),"objetos precisos y alternativas")
check(txt:find("Sin usar · Item13454") and txt:find("Opcional · Item13444") and not txt:find("20750"),"mochila, opcionales y activo")
check(not n.RCDetailText(v,true):find("13444"),"el aviso no exige opcionales")
e.UnitBuff=nil
local u=receive()
check(u.unknown and not u.missing and not u.scanned,"lectura desconocida no acusa una falta")
e.UnitBuff=function()end
for j=1,60 do rows[#rows+1]={kind="other",ids={300000+j}} end
local huge,wire=receive()
check(#wire<=240 and huge.partial and #huge.details>=6,"listas largas acotadas con aviso")
local legacy="C;a;987;"..a.guid..";0;b;0;1;-;2;1;90"
n.OnCheckMsg(a.name,n.Split(legacy,";"))
check(n.RC.answers[a.guid].food=="b" and not n.RC.answers[a.guid].details,"compatibilidad con respuesta anterior")
n.RC.answers[a.guid]=v
local roster={}
local count=40
for i=1,count do
 local g=math.ceil(i/5)
 local r={class=g%2==1 and "ROGUE" or "MAGE",guid="Player-42-"..i,name="Persona"..i,group=g}
 local z={role="D",sp=1,kit="",cover=string.rep("-",12),flask="1",food="1",oil="-",el=0,elNeed=0,pots=0,noEnch=0,dur=99,scanned=true}
 if i%10==1 then z.role,z.kit,r.class="H","M","SHAMAN" end
 if i%10==6 then z.role,r.class="H","PRIEST" end
 if i==3 then z.role="T" end
 roster[i]=r
 n.RC.answers[r.guid]=z
end
roster[1].guid=a.guid
e.GetNumGroupMembers=function()return count end
e.IsInGroup=function()return true end
local function who(unit)return roster[tonumber(unit:match("^raid(%d+)$")) or 1]end
e.UnitName=function(unit)return who(unit).name end
e.UnitGUID=function(unit)return who(unit).guid end
e.UnitClass=function(unit)return "Clase",who(unit).class end
e.GetRaidRosterInfo=function(i)return roster[i].name,0,roster[i].group end
e.UnitIsConnected=function(unit)return who(unit)~=roster[4] end
n.AmOfficer=function()return true end
n.IsGuildGroup=function()return true end
local plan=n.RaidComposition(n.RCRows())
check(#plan.groups==8 and plan.offline==1 and plan.roles.T==1 and plan.roles.H==8,"ocho grupos, roles y desconexión")
check(#plan.coverage[1].seen==1 and #plan.coverage[1].absent==38,"cobertura sin desconectados")
local old=plan.groups[1][1]
local swaps=n.RaidSwaps(plan)
check(#swaps==4 and plan.groups[1][1]==old,"cuatro intercambios sin cambiar el roster")
local touched={}
for _,s in ipairs(swaps)do
 assert(s.gain>0 and s.a.role==s.b.role and s.a.role~="T" and s.a.online and s.b.online)
 assert(not touched[s.i] and not touched[s.j])
 touched[s.i],touched[s.j]=true,true
end
check(true,"sin mover tanques, último sanador o desconectados")
local q=n.RC.answers[roster[2].guid]
q.kit="CA"; roster[2].class="PALADIN"
local dual=n.RaidComposition(n.RCRows())
check(not (dual.groups[1].summary:find("Devoción") and dual.groups[1].summary:find("Concentración")),"un paladín no ofrece dos auras simultáneas")
q.kit=""; roster[2].class="ROGUE"
n.RCShow()
local p=n.RCFrame()
local row
for _,r in ipairs(p.rows)do if r.guid==a.guid then row=r end end
check(row and row[9]:GetText():find("Item13512"),"objeto en la fila")
row.hit:GetScript("OnClick")(row.hit)
check(p.detail.text:GetText():find("Item13454"),"detalle abierto desde el jugador")
p.mode.fn()
check(p.plan:IsShown() and not p.detail:IsShown(),"sección composición")
p.plan.calc.fn()
check(#p.plan.result==4 and p.plan.swaps[1].tip:find("Marea"),"recomendación y beneficiarios")
roster[2].group,roster[7].group=2,1
n.RCPaint()
check(not p.plan.result,"cambio de grupo descarta recomendaciones anteriores")
a.combat=true;p.plan.calc.fn()
check(not p.plan.result,"optimización bloqueada en combate")
a.combat=false;p.mode.fn()
check(not p.plan:IsShown(),"volver a consumibles")
local function box(x,w)
 return {IsShown=function()return true end,GetRight=function()return x+w end,GetLeft=function()return x end,
 GetWidth=function()return w end,GetTop=function()return 600 end,GetEffectiveScale=function()return 1 end,
 ClearAllPoints=function(self) self.point=nil end,SetPoint=function(self,...) self.point={...} end}
end
local owner,main,one,two=box(1030,28),box(1010,330),box(600,380),box(200,340)
local actual=owner
e.UIParent=box(0,1566)
main.IsOwned=function(_,o)return o==actual end
main.shoppingTooltips={one,two};e.GameTooltip=main
n.LootTipLeft(owner)
check(main.point and main.point[4]>0 and main.point[4]+1062<1566 and one.point[2]==main and two.point[2]==one,"botín a la izquierda y dos equipados a la derecha")
actual=box(0,0);one.point=nil;h.Settle(.25,.05)
check(not one.point,"no modificar fichas ajenas al cambiar de dueño")
e.UIParent=box(0,800);actual=owner;n.LootTipLeft(owner)
check(not one.point,"respetar la comparación nativa si no cabe")
