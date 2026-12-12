-- Mundo separado: no heredar saldos, rangos ni colas de los otros casos.
local h = dofile("harness.lua")
local a, b, c = h.Client("Ana Ruiz", 0), h.Client("Beto Gil", 1), h.Client("Caro Paz", 3)
h.Login(a); h.Login(b); h.Login(c); h.Settle(45)
local n, e, me = b.ns, b.env, b.guid
local t = e.GetServerTime()
local function rank(r)
  b.rank, h.world.roster[2].rank = r, r
  for _, cl in ipairs({a,b,c}) do h.Fire(cl, "GUILD_ROSTER_UPDATE") end
end
print("144. Altas, bajas, permisos y colas")
check(n.SetMinVer("1.79.0"), "el oficial fija la minima")
check(n.SetReserves(16597, 444, 0), "reserva antes de la baja")
h.Settle(35)
local row = table.remove(h.world.roster, 2)
h.Fire(a, "GUILD_ROSTER_UPDATE")
check(#a.ns.ReservedBy(444, 16597) == 0, "la baja oculta reservas")
table.insert(h.world.roster, 2, row); rank(1)
check(#a.ns.ReservedBy(444, 16597) == 1, "el reingreso recupera reservas")
local started = n.InviteRaiders()
rank(3); h.Settle(3)
check(started and #b.invited == 1 and not n.AmOfficer(), "la degradacion interrumpe las invitaciones")
local d = h.Client("Dani Sol", 4)
h.Login(d); rank(3); a.ns.SendMinVer(); h.Settle(90)
check(d.ns.MinVerActive() == "1.79.0", "el nuevo miembro recibe la minima ratificada")
rank(1)
local sim = n.Sim
local function rec(i, p) return assert(sim.Parse(me .. "#" .. i, p)) end
local function la(i, dt) return rec(i, "LA;" .. (t + dt) .. ";16597;111;" .. me .. ";ms;r1") end
local pz = rec(2, "PZ;" .. t .. ";r1")
rank(3)
local st = sim.Run(sim.NewState(t), {la(1,0),pz}, t)
check(pz.rank == 1 and not st.plus[me], "el reinicio conserva su rango historico")
st = sim.Run(sim.NewState(t), {la(1,0),pz,la(3,1),rec(4,"LX;" .. (t+2) .. ";" .. me .. "#1;r1")}, t+2)
check(st.plus[me] == 1, "deshacer antes del reinicio respeta el periodo nuevo")
rank(1)
local short = "PF;" .. t .. ";Mineria:100:300"
local long = short .. ",Pesca:75:150"
local id = a.guid .. "#" .. ((n.G().maxSeq[a.guid] or 0) + 1)
for _, p in ipairs({short, long, short}) do n.StoreRecord(id,p,true) end
check(n.G().recs[id] == long, "la lista completa prevalece en ambos sentidos")
local g, add = n.G(), n.AddOwn
n.AddOwn = function() return false end
check(not n.SetReserves(16597,777,0) and n.MyReserves(16597)[1] ~= 777, "reserva fallida no se muestra")
g.pendOwn = {{owner=me,payload=short},{owner=a.guid,payload=long},short}
n.FlushPendingOwn()
check(#g.pendOwn == 2 and #g.unassigned == 1, "conserva fallos y aparta mensajes sin autor")
n.AddOwn = add; n.FlushPendingOwn()
check(#g.pendOwn == 1 and g.pendOwn[1].owner == a.guid, "no reenvia acciones del alter")
local ro = n.ReadOnly
n.ReadOnly = function() return true end
for i = 2, 1000 do n.AddOwn(short) end
check(not n.AddOwn(long) and #g.pendOwn == 1000, "rechaza una cola llena")
n.ReadOnly, g.pendOwn = ro, nil
print("145. Reparto con confirmacion")
n.IsGuildGroup = function() return true end
n.RollPopupShow = function() end
n.OnLootMsg(a.full, {"L","r","111","60","12345","16597",e.GetServerTime()})
n.OnLootMsg(a.full, {"L","e","12345"})
n.LootOnSystem("Ana Ruiz rolls 99 (1-100)")
check(n.LootRoll.ended and #n.LootRoll.order == 0, "la tirada cerrada no recibe dados")
n.LootCancelRoll()
check(n.LootRoll ~= nil, "un espectador no cancela la tirada")
n.LootRoll = nil
e.IsInRaid = function() return true end
e.GetNumGroupMembers = function() return 1 end
e.UnitExists = function() return true end
e.UnitName = function() return b.name end
e.UnitGUID = function() return me end
n.AmMasterLooter = function() return true end
e.GetMasterLootCandidate = function(_,i) if i == 1 then return b.name end end
local current, calls = 111, 0
e.GetLootSlotLink = function() return "item:" .. current end
e.GiveMasterLoot = function() calls = calls + 1 end
n.lootWindowOpen = true
n.LootStartRoll(16597,111,"item:111",1)
current = 222
check(not n.LootGive(me,"ms") and calls == 0, "rechaza el cambio de objeto")
h.Fire(b,"LOOT_CLOSED"); current = 111; n.lootWindowOpen = true
check(not n.LootGive(me,"ms") and calls == 0, "ni otro cadaver con el mismo objeto")
local roll = n.LootStartRoll(16597,111,"item:111",1)
local give = e.GiveMasterLoot
e.GiveMasterLoot = function() error("simulated failure") end
local before = n.PlusOf(me)
check(not n.LootGive(me,"ms") and n.PlusOf(me) == before, "fallo de entrega no adjudica")
e.GiveMasterLoot = give
local ok, state = n.LootGive(me,"ms")
n.Recompute()
check(ok and state == "pending" and calls == 1 and n.PlusOf(me) == before, "espera confirmacion")
h.Fire(b,"LOOT_CLOSED")
check(n.LootConfirm(roll) and not n.LootConfirm(roll), "confirmacion unica")
n.Recompute()
check(n.PlusOf(me) == before + 1 and calls == 1, "una entrega y un solo cargo")
print("146. Separacion entre hermandades")
n.SetReserves(16597,777,0)
h.Fire(b,"QUEST_TURNED_IN",1,100,0)
e.IsInGuild = function() return false end
e.GetGuildInfo = function() end
h.Fire(b,"PLAYER_GUILD_UPDATE"); h.Fire(b,"GUILD_ROSTER_UPDATE")
check(not n.AmOfficer() and not next(n.rosterInfo) and not n.S, "baja limpia estado y roster")
h.Fire(b,"QUEST_TURNED_IN",1,100,0)
e.IsInGuild = function() return true end
e.GetGuildInfo = function() return "Nueva Guild","Oficial",1,"Forever" end
e.GetNumGuildMembers = function() return 0 end
local leaked = false
e.C_ChatInfo.SendAddonMessage = function(_,txt)
  if txt:find(";SR;",1,true) or txt:find(";C;",1,true) then leaked = true end
  return 0
end
h.Fire(b,"PLAYER_GUILD_UPDATE"); h.Fire(b,"GUILD_ROSTER_UPDATE")
n.SetReady(); n.Recompute(); n.Flush()
for i=1,20 do h.world.gt = h.world.gt + 1; n.Comm.Pump() end
check(n.G() ~= g and not n.MyReserves(16597)[1] and n.PendingCount("q") == 0 and not leaked, "no arrastra reservas ni misiones")
check(g.pendOwn and g.pendOwn[1].owner == me, "guarda la aportacion pendiente en la guild de origen")

print("147. Reservas frente a resumenes largos")
local db = n.G()
for i=1,200 do db.contig[string.format("Player-4184-%08X", i)] = 100 end
local first, sent = nil, 0
e.C_ChatInfo.SendAddonMessage = function(_,txt)
  sent = sent + 1
  if txt:find(";SR;",1,true) then first = first or sent end
  return 0
end
n.Comm.SendSummary()
check(n.SetReserves(16597,666,0), "reserva mientras hay resumenes en cola")
h.world.gt = h.world.gt + 1
n.Comm.Pump()
check(first == 1, "la reserva sale antes de los segmentos del resumen")

print("148. Reservas caducadas y bloqueo semanal")
do
  local initial = sim.NewState(t)
  local week = sim.LootWeek(t)
  local key = "16597:" .. week
  sim.Run(initial,{rec(1,"SR;" .. t .. ";16597;" .. week .. ";444;0"),
    rec(2,"SK;" .. t .. ";16597;" .. week .. ";1;r1"),la(3,0)},t+7*86400)
  check(initial.sr[key] and initial.srLock[key], "conserva la semana anterior")
  sim.Run(initial,{},t+20*86400)
  check(not initial.sr[key] and not initial.srLock[key] and initial.plus[me] == 1, "limpia reservas viejas sin tocar los +1")
end

print("149. Reconectar con la 1.80.0")
-- Con PREVIOUS_ADDON se ejecuta tambien el codigo anterior real.
local function recover(old)
  local world = dofile("harness.lua")
  local x,y = world.Client("Ana Ruiz",0),world.Client("Beto Gil",1)
  local prev = old == 1 and x or y
  prev.root = os.getenv("PREVIOUS_ADDON")
  local function login(cl)
    world.Login(cl)
    if cl == prev and not prev.root then cl.ns.PROTO, cl.ns.VERSION = 54, "1.80.0" end
  end
  login(x); login(y); world.Settle(45); world.Logout(y)
  x.ns.SetReserves(16597,123,0)
  world.Settle(30); login(y); world.Settle(240,1)
  check(#y.ns.ReservedBy(123,16597) == 1 and world.StateHash(x) == world.StateHash(y), "recupera reserva tras desconexion " .. old)
  y.ns.SetReserves(16597,456,0); world.Settle(45)
  y.online = false -- cierre sin PLAYER_LOGOUT
  login(y); world.Settle(240,1)
  check(#y.ns.ReservedBy(456,16597) == 1 and world.StateHash(x) == world.StateHash(y), "recupera registro remoto tras cierre " .. old)
end
recover(1); recover(2)
