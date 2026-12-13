print("150. Cambios simultaneos de version y de maestro")
local h = dofile("harness.lua")
local a,b,c = h.Client("Ana Ruiz",0), h.Client("Beto Gil",1), h.Client("Caro Paz",3)
h.Login(a); h.Login(b); h.Login(c); h.Settle(45)
a.ns.SetMinVer("1.79.7"); b.ns.SetMinVer("1.80.1")
h.Settle(50)
for _,x in ipairs({a,b,c}) do check(x.ns.MinVerActive()=="1.80.1","desempate "..x.name) end
a.ns.SetMinVer(nil); h.Settle(45)
check(not b.ns.MinVerActive() and not c.ns.MinVerActive(),"la orden posterior puede quitar el minimo")
local n = c.ns
n.IsGuildGroup = function() return true end
n.RollPopupShow = function() end
local function start(x,secs)
  n.OnLootMsg(x.full,{"L","r","111",secs,"123456","16597",c.env.GetServerTime()})
end
start(a,5); h.Settle(20); start(b,60); h.Settle(16)
check(n.LootRoll and n.LootRoll.from==b.full,"el temporizador viejo no cierra otra tirada")
n.OnLootMsg(a.full,{"L","e","123456"})
check(n.LootRoll and not n.LootRoll.ended,"ignora el cierre del maestro anterior")
h.Settle(80)
check(not n.LootRoll,"caduca la segunda tirada")
print("151. Estructura de datos guardados")
local w = dofile("harness.lua")
local z = w.Client("Solo Uno",0)
local _,key = a.ns.G()
z.saved = {schema=1,ui={winSize=42,winScale=10,petScale="bad"},guilds={[key]={recs=false},Other=7,Valid={recs={test="keep"}}}}
z.savedChar = {zones=1}
w.Login(z); w.Settle(35); z.ns.UI.CreateWindow(); z.ns.Recompute()
local db = z.ns.db
check(not db.ui.winSize and not db.ui.winScale and not db.ui.petScale,"descarta dimensiones invalidas")
check(db.guilds.Valid.recs.test=="keep" and type(z.ns.G().recs)=="table","preserva registros validos")
check(#db.damagedFields==3 and type(z.ns.cdb.zones)=="table","aparta campos danados")
w.Logout(z); w.Login(z); w.Settle(30)
check(#z.ns.db.damagedFields==3,"no duplica copias al reconectar")
