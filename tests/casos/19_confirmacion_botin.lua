local h = dofile("harness.lua")
local a = h.Client("Luz Sol", 0)
h.Login(a)
local n, e = a.ns, a.env
local dialog, calls = nil, {}
e.GetLootRollItemLink = function() return "|cffa335ee|Hitem:888::::::::60:::::|h[Botas]|h|r" end
e.GetLootRollItemInfo = function(id)
  if id == 44 then return end -- información aún no disponible
  return 1, "Botas", 1, 4, id ~= 43, true, true
end
e.StaticPopup_FindVisible = function(which)
  if which == "CONFIRM_LOOT_ROLL" then return dialog end
end
e.RollOnLoot = function(id, kind)
  calls[#calls+1] = {id, kind}
  if kind ~= 0 and id ~= 43 then
    dialog = {data = id, data2 = kind}
    h.Fire(a, "CONFIRM_LOOT_ROLL", id, kind)
  end
end
local function frame(id)
  for _, f in ipairs(a.frames) do
    local c = rawget(f, "card")
    if c and c.id == id then return f end
  end
end
local function start(id) h.Fire(a, "START_LOOT_ROLL", id, 60000) end
start(41)
start(42)
local first = frame(41)
local expiration = first.card.expires
n.GLRoll(41, 1)
check(dialog and dialog.data == 41 and frame(41) == first and first:IsShown(), "Necesidad conserva la tarjeta mientras se confirma")
n.GLRoll(41, 1)
n.GLRoll(41, 0)
check(#calls == 1, "no repite la tirada ni pasa con la confirmación abierta")
dialog = nil -- Cancelar o Escape cierra el aviso sin confirmar la elección
h.Advance(1)
n.GLRoll(41, 2)
check(#calls == 2 and dialog.data2 == 2 and first.card.expires == expiration, "tras cancelar permite Codicia sin reiniciar el tiempo")
dialog = nil
h.Fire(a, "CANCEL_LOOT_ROLL", 41)
check(not frame(41) and frame(42) and #n.GLState() == 1, "la confirmación solo retira la copia seleccionada")
n.GLRoll(42, 2)
check(frame(42) and dialog.data == 42, "Codicia también espera al juego")
dialog = nil
n.GLRoll(42, 0)
check(not frame(42) and #calls == 4, "tras Escape se puede pasar inmediatamente")
start(43)
n.GLRoll(43, 1)
check(not frame(43), "un objeto sin vínculo conserva el cierre inmediato")
start(44)
n.GLRoll(44, 2)
check(frame(44) and dialog.data == 44, "la falta de datos no descarta la confirmación")
dialog = nil
h.Fire(a, "CANCEL_LOOT_ROLL", 44)
start(45)
e.RollOnLoot = function() error("simulated failure") end
n.GLRoll(45, 0)
check(frame(45) ~= nil, "un error de la API no oculta la tarjeta")
e.RollOnLoot = function(id) h.Fire(a, "CANCEL_LOOT_ROLL", id) end
n.GLRoll(45, 1)
check(#n.GLState() == 0, "una respuesta inmediata del juego cierra una sola vez")
start(46)
e.RollOnLoot = function(id) dialog = {data = id} end
n.GLRoll(46, 1)
local f = frame(46)
local tick = f:GetScript("OnUpdate")
e.GetLootRollTimeLeft = function() return 0 end
tick(f, 0.1)
h.Advance(3.2)
tick(f, 0.1)
dialog = nil
check(not frame(46), "si se agota el tiempo no se recupera una tirada vencida al cancelar")
