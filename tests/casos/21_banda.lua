local h=dofile("harness.lua")
local a,b=h.Client("Luz Sol",0),h.Client("Paz Mar",2)
a.class="PALADIN"
h.Login(a);h.Login(b);h.Settle(30)
local n,e,u=a.ns,a.env,a.ns.UI
local inst=16597
local x,y=n.LootItems(inst)[1],n.LootItems(inst)[2]
n.SetBisPhase("t1")
n.cdb.bisSpec=1
assert(n.SetBis(1,1,x));n.SetBisPhase("pre");assert(n.SetBis(1,1,y))
assert(n.SetReserves(inst,x,x));h.Settle(20)
check(n.BisItem(n.S,a.guid,"PALADIN",1,1)==y,"Pre-BiS personalizado")
n.SetBisPhase("t1")
check(n.BisItem(n.S,a.guid,"PALADIN",1,1)==x,"BiS independiente de Pre-BiS")
e.GetContainerNumSlots=function(bag) return bag==0 and 1 or 0 end
e.GetContainerItemID=function() return x end
e.C_Container=nil
local hint=n.LootHint(x,inst)
check(hint:find("BiS",1,true) and hint:find("×2",1,true) and hint:find("2 SR",1,true) and hint:find("Mochila",1,true),"aviso BiS, reserva doble, total y mochila "..hint)
check(n.LootHint(y,inst):find("Pre-BiS",1,true),"aviso Pre-BiS")
local r={id=x,inst=inst,order={a.guid,b.guid},rolls={[a.guid]={name=a.name,hi=100,roll=3},[b.guid]={name=b.name,hi=100,roll=98}},link="[Test]",token=333}
n.LootRoll=r
assert(n.LootGive(a.guid,"sr2"))
h.Settle(15)
local award=n.S.awards[#n.S.awards]
local log=n.AwardDetails(award)
r.rolls[a.guid].roll=100
check(log and log[1].roll==3 and log[2].roll==98 and n.PriorityReason(log[1],log[2])=="Prioridad","el historial conserva tiradas y prioridad originales")
local defs={}
n.UITabs.tabBotin(n.S,defs,{}, {page="history"})
check(defs[#defs].btn2=="Tiradas" and defs[#defs].text:find("Prioridad",1,true),"detalle desde Historial")
e.GetLootRollItemLink=function(i)return '|cffa335ee|Hitem:'..x..'::::::::60:::::|h[Botas]|h|r' end
e.GetLootRollItemInfo=function(i) return 1,"Botas",1,4,true,true,true end
e.GetLootRollTimeLeft=nil
local function frame(key)
 for _,f in ipairs(a.frames) do if rawget(f,key) then return f end end
end
n.GLAdd(40,10000)
local endTime=frame("card").card.expires
n.GLDismiss(40);h.Settle(2)
for _,f in ipairs(a.frames) do
 if rawget(f,"age") and f:GetScript("OnUpdate") then f:GetScript("OnUpdate")(f,0.5) end
end
check(n.GLRecover() and frame("card").card.expires==endTime,"recuperar conserva el plazo original")
n.GLDismiss(40);n.GLEnd(40)
check(not n.GLRecover(),"no recuperar una tirada terminada")
n.GLAdd(41,1000);n.GLDismiss(41);h.Settle(3)
check(not n.GLRecover(),"no recuperar una tirada caducada")
n.RollPopupShow({id=x,from=b.name,secs=30,token=12,inst=inst})
local p=frame("bMain")
p.close.fn();n.RollPopupPaint()
check(not p:IsShown() and p.restore:IsShown(),"los dados cerrados esperan tu decisión")
p.restore.fn();check(p:IsShown() and not p.restore:IsShown(),"recuperar dados")
p.close.fn();n.RollPopupEnd(12,b.name);check(not p.restore:IsShown(),"reparto terminado")
u.RecipeStar(123,true);check(u.RecipeStar(123),"receta favorita")
u.RecipeStar(123,true);check(not u.RecipeStar(123),"quitar favorita")
n.CacheReagents("enchant:123",2,function()return 1 end,function()return "Cobre",1,4 end)
check(n.RecipeMaterials(123)[1]=="4 × Cobre","cantidad de materiales conocida")
u.OpenTab("prep")
check(type(u.prepShopping)=="table","lista de compra de preparación")
local row={a={flask="b",food="0",oil="1",noEnch=0,dur=35,el=1,elNeed=1},bad={"comida"}}
local f=n.RCFlags(row)
check(f[3] and f[4] and f[5] and not f[2] and n.RCFlags({})[6],"mochila, faltas, reparar y sin respuesta")
e.IsInRaid=function()return true end
e.GetNumGroupMembers=function()return 40 end
e.UnitGUID=function(u) return u=="raid1" and a.guid or "Player-1-"..u:sub(5) end
e.UnitName=function(u) return "Luz"..u:sub(5) end
n.AmOfficer=function()return true end;n.IsGuildGroup=function()return true end
n.RC.answers={[a.guid]=row.a}
row.a.pots=2
n.RCShow()
local panel=n.RCFrame()
panel.tabs[6].fn()
check(panel.tabs[6].tx:GetText():find("39",1,true) and panel.rows[1].guid~=a.guid,"filtro real de 39 sin respuesta en banda de 40")
local msg,tells,draft
tells=0
local chatSend=e.SendChatMessage
e.ChatFrame_OpenChat=function() draft=true end
e.SendChatMessage=function(t,kind,_,to) msg={t,kind,to};tells=tells+1 end
panel.rows[1].tell.fn();panel.rows[1].tell.fn()
check(msg and msg[1]~="" and msg[2]=="WHISPER" and type(msg[3])=="string" and msg[3]~="" and not draft,"el aviso individual se susurra al pulsar, sin borrador en el chat")
check(tells==1,"dos clics seguidos no susurran dos veces")
e.SendChatMessage=chatSend
local restart=n.RCStart
local refreshed=0
n.RCStart=function() refreshed=refreshed+1 end
n.RC.at=e.GetTime()-31
e.InCombatLockdown=function()return true end
panel:GetScript("OnUpdate")(panel,1)
check(refreshed==0,"el repaso automático espera al final del combate")
e.InCombatLockdown=function()return false end
panel:GetScript("OnUpdate")(panel,1)
check(refreshed==1,"repaso de banda automático al salir de combate")
n.RCStart=restart
panel:Hide()
u.OpenTab("ranking")
local orig,calls=u.RefreshWindow,0
u.RefreshWindow=function()calls=calls+1 end
e.InCombatLockdown=function()return true end
for i=1,80 do u.Refresh() end
check(calls==0 and n.LightRaid(),"agrupar repintados en combate")
h.Settle(2)
check(calls==1,"80 refrescos de fondo agrupados en uno")
u.RefreshWindow=orig
n.db.ui.fullRaid=true
check(not n.LightRaid(),"bajo consumo desactivable")

