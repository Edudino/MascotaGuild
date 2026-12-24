print("Botin en banda de 40 y maestro despojador")
local h = dofile("harness.lua")
local a = h.Client("Ana Ruiz", 0)
a.raid = true
h.Login(a)
h.Settle(20)
local n, e = a.ns, a.env
local function index(u) return u == "player" and 1 or tonumber(u:match("^raid(%d+)$")) end
local function name(i) return i == 1 and a.name or ("Jugador" .. i) end
e.IsInRaid = function() return true end
e.IsInGroup = e.IsInRaid
e.GetNumGroupMembers = function() return 40 end
e.UnitExists = function(u) return index(u) ~= nil end
e.UnitName = function(u) if index(u) then return name(index(u)) end end
e.UnitGUID = function(u)
  local i = index(u)
  if i then return i == 1 and a.guid or "Player-Banda" .. i end
end
e.UnitIsUnit = function(u,v) return index(u) == index(v) end
n.IsGuildGroup = function() return true end
local function link(id) return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[Botas]|h|r" end
e.GetLootRollItemLink = link
local prev = _G.LOOT_ROLL_NEED
_G.LOOT_ROLL_NEED = "%s ha seleccionado Necesidad para: %s"
n.RollsResetPatterns()
local scans, paints = 0, 0
local history, paint = n.RollsFromHistory, n.UI.RollsPaint
n.RollsFromHistory = function() scans = scans + 1; history() end
n.UI.RollsPaint = function(rs) paints = paints + 1; paint(rs) end
for id = 111, 113 do
  h.Fire(a, "START_LOOT_ROLL", id, 60000)
  for i = 1, 40 do
    h.Fire(a, "CHAT_MSG_LOOT", string.format(_G.LOOT_ROLL_NEED, name(i), link(id)))
    h.Fire(a, "LOOT_HISTORY_ROLL_CHANGED")
  end
end
_G.LOOT_ROLL_NEED = prev
h.Settle(0.4, 0.05)
local rs = n.RollsActive()
check(#rs == 3 and #rs[1].order == 40 and #rs[2].order == 40 and #rs[3].order == 40, "120 elecciones conservadas")
print("Botin40 historial=" .. scans .. " repintados=" .. paints)
check(scans == 1 and paints == 1, "un barrido y un repintado por rafaga")
local master, calls, slots = false, 0, { 111, false, 113 }
n.LootCurrentRaid = function() return 16597 end
e.GetLootMethod = function() if master then return "master",nil,1 end return "group" end
e.GetNumLootItems = function() return 3 end
e.GetLootSlotLink = function(i) if slots[i] then return link(slots[i]) end end
e.GetLootSlotInfo = function(i)
  if i == 2 then return nil, "Botas", 1, 4, false end
  return nil, "Botas", 1, nil, 4
end
e.GetMasterLootCandidate = function(_,i) if i == 1 then return a.name end end
e.GiveMasterLoot = function(slot)
  calls = calls + 1
  slots[slot] = nil
  h.Fire(a, "LOOT_SLOT_CLEARED", slot)
end
h.Fire(a, "LOOT_OPENED")
check(not n.lootWindowOpen, "espera al maestro")
master = true
h.Fire(a, "PARTY_LOOT_METHOD_CHANGED")
h.Settle(0.12,0.02)
check(n.LootPanelShown() and #n.LootWindowItems() == 2, "cambio de metodo con el cuerpo abierto")
slots[2] = 111
h.Settle(0.7,0.05)
local items = n.LootWindowItems()
check(#items == 3 and items[2].slot == 2, "enlace tardio y dos copias distintas")
check(n.LootStartItem(16597,items[1]) and not n.LootStartItem(16597,items[2]), "no pisa otra tirada")
local updates, refresh = 0, n.LootRefresh
n.LootRefresh = function() updates = updates + 1; refresh() end
for i = 1, 40 do h.Fire(a,"CHAT_MSG_SYSTEM",name(i) .. " rolls " .. i .. " (1-100)") end
h.Settle(0.2,0.02)
print("Botin40 reparto=" .. updates)
check(#n.LootRoll.order == 40 and updates == 1, "40 tiradas y una actualizacion")
local r = n.LootRoll
check(n.LootGive(a.guid,"ms") and r.delivery and n.LootRoll == r, "el hueco se vacia durante la entrega")
check(n.LootConfirm(r) and calls == 1 and n.LootPanelShown(), "vuelve al botin tras confirmar")
check(n.LootStartItem(16597,items[2]), "segunda copia disponible")
h.Fire(a,"LOOT_CLOSED")
check(n.LootRoll and n.LootRoll.detached and n.LootPanelShown(), "cerrar conserva la tirada y permite cancelarla")
h.Fire(a,"LOOT_OPENED")
check(not n.LootGive(a.guid,"ms") and calls==1, "sin origen verificable no se entrega otra copia")
n.LootCancelRoll()
check(not n.LootRoll and n.LootPanelShown(), "cancelar libera el reparto para otro objeto")
check(not n.LootStartItem(16597,items[2]), "el boton anterior no vale en otro cuerpo")
local nextItems = n.LootWindowItems()
check(n.LootStartItem(16597,nextItems[2]), "tercer objeto")
h.Fire(a,"LOOT_CLOSED")
h.Settle(6)
check(not n.lootWindowOpen and calls == 1, "los reintentos no reabren ni reparten")
