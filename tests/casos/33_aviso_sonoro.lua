print("== 33. Aviso sonoro de oficial ==")
local h = dofile("harness.lua")
local o, m = h.Client("Olga Jefa", 0), h.Client("Mario Raso", 4)
h.Login(o); h.Login(m); h.Settle(30)
h.world.routeRaid, o.raid, m.raid = true, true, true
local played = {}
for _, cl in ipairs({ o, m }) do
  played[cl] = {}
  cl.env.PlaySoundFile = function(f, ch) table.insert(played[cl], { f = f, ch = ch }); return true end
  cl.ns.IsGuildGroup = function() return true end
  cl.env.IsInRaid = function() return true end
  cl.env.IsInGroup = function() return true end
  cl.env.GetNumGroupMembers = function() return 2 end
  local units = { raid1 = o, raid2 = m, player = cl }
  cl.ns.UnitFullName = function(u) return units[u] and units[u].name end
  local base = cl.env.UnitGUID
  cl.env.UnitGUID = function(u) if u ~= "player" and units[u] then return units[u].guid end return base(u) end
end
local function n(cl, key) local k = 0; for _, x in ipairs(played[cl]) do if x.f:find(key, 1, true) then k = k + 1 end end; return k end
-- el boton de la ventana del repaso
m.ns.RCStart()
check(not (m.ns.RCFrame() and m.ns.RCFrame():IsShown()), "un miembro no tiene la ventana del repaso")
o.ns.RCShow()
local warn = o.ns.RCFrame().warn
check(warn and type(warn.fn) == "function", "la ventana del repaso tiene el botón de avisar con sonido")
-- el aviso
local alerts = {}
m.ns.BigAlertHook = function(t) alerts[#alerts + 1] = t end
m.ns.RCMyStatus = function() return { readable = true, flask = "0", food = "1", oil = "-", el = 0, elNeed = 0, noEnch = 2, dur = 90 } end
check(not m.ns.RCWarn(), "un miembro no puede avisar")
warn.fn(); check(n(o, "aviso.ogg") == 1, "el oficial avisa al pulsarlo"); h.Settle(5)
check(n(o, "aviso.ogg") == 1, "el oficial oye su propio aviso una vez")
check(n(m, "aviso.ogg") == 1 and played[m][1].ch == "Master", "a quien le falta un consumible le suena una vez")
check(alerts[1] and alerts[1]:find("frasco", 1, true) and alerts[1]:find("encantamientos", 1, true) and not alerts[1]:find("comida", 1, true), "y dice solo lo que falta")
check(not o.ns.RCWarn(), "no se puede repetir enseguida")
h.Settle(30)
m.ns.OnCheckMsg("Mario Raso", { "C", "w", "5" }); o.ns.OnCheckMsg("Mario Raso", { "C", "w", "5" }); m.ns.OnCheckMsg("Nadie Aqui", { "C", "w", "6" }); m.ns.OnCheckMsg(o.name, { "C", "w" })
check(n(o, "aviso.ogg") == 1 and n(m, "aviso.ogg") == 1, "no cuenta si no es oficial, no está en el grupo o llega roto")
local miss = m.ns.RCMyStatus
m.ns.RCMyStatus = function() return { readable = true, flask = "1", food = "1", oil = "-", el = 0, elNeed = 0, noEnch = 2, dur = 90 } end
m.ns.OnCheckMsg(o.name, { "C", "w", "8" })
check(n(m, "aviso.ogg") == 1 and #alerts == 2 and alerts[2]:find("encantamientos", 1, true), "con los consumibles puestos no suena, solo sale el texto")
m.ns.RCMyStatus = miss; h.Settle(30)
m.ns.Notif().sndWarn = false
m.ns.OnCheckMsg(o.name, { "C", "w", "7" })
check(n(m, "aviso.ogg") == 1 and #alerts == 3, "sin sonido si lo apagas, pero con texto")
