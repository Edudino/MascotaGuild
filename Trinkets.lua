-- Guild Helper - cambio rapido de trinkets (estilo TrinketMenu). Todo local: no se comparte ni entra en la simulacion.
-- Logica aqui; la barra con los dos huecos y el menu de la mochila esta en UI.lua (UI.TrinketInit).
local ADDON, ns = ...
local L = ns.L

ns.TRINKET_SLOTS = { 13, 14 }

local function call(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
  return nil
end

local function itemLoc(id)
  if C_Item and C_Item.GetItemInfoInstant then
    local _, _, _, loc = call(C_Item.GetItemInfoInstant, id)
    return loc
  end
  if type(GetItemInfoInstant) == "function" then
    local _, _, _, loc = call(GetItemInfoInstant, id)
    return loc
  end
end

-- lo que llevas puesto en el hueco 13 o 14
function ns.TrinketEquipped(slot)
  local id = tonumber(call(GetInventoryItemID, "player", slot))
  if not id then return nil end
  local link = call(GetInventoryItemLink, "player", slot)
  local name = type(link) == "string" and string.match(link, "%[(.-)%]") or nil
  return { id = id, link = link, name = name or ("#" .. id), icon = call(GetInventoryItemTexture, "player", slot), slot = slot }
end

-- cooldown (inicio, duracion) de lo equipado
function ns.TrinketEquippedCooldown(slot)
  local s, d = call(GetInventoryItemCooldown, "player", slot)
  return tonumber(s) or 0, tonumber(d) or 0
end

local function containerCount(bag)
  if C_Container and C_Container.GetContainerNumSlots then return tonumber(call(C_Container.GetContainerNumSlots, bag)) or 0 end
  return tonumber(call(GetContainerNumSlots, bag)) or 0
end

local function containerItem(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local info = call(C_Container.GetContainerItemInfo, bag, slot)
    if type(info) == "table" then return info.itemID, info.iconFileID, info.hyperlink end
    return nil
  end
  local icon, _, _, _, _, _, link = call(GetContainerItemInfo, bag, slot)
  local id = link and tonumber(string.match(link, "item:(%d+)"))
  return id, icon, link
end

-- trinkets de la mochila, ordenados por nombre
function ns.TrinketBagList()
  local out = {}
  for bag = 0, 4 do
    for slot = 1, containerCount(bag) do
      local id, icon, link = containerItem(bag, slot)
      if id and itemLoc(id) == "INVTYPE_TRINKET" then
        local name = type(link) == "string" and string.match(link, "%[(.-)%]") or nil
        if not name and C_Item and C_Item.GetItemNameByID then name = call(C_Item.GetItemNameByID, id) end
        out[#out + 1] = { bag = bag, slot = slot, id = id, link = link, icon = icon, name = name or ("#" .. id) }
      end
    end
  end
  table.sort(out, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
  end)
  return out
end

function ns.TrinketBagCooldown(e)
  local s, d
  if C_Container and C_Container.GetContainerItemCooldown then s, d = call(C_Container.GetContainerItemCooldown, e.bag, e.slot)
  elseif type(GetContainerItemCooldown) == "function" then s, d = call(GetContainerItemCooldown, e.bag, e.slot) end
  return tonumber(s) or 0, tonumber(d) or 0
end

-- pone el trinket de la mochila e en el hueco 13 o 14 (el que habia vuelve a la mochila). Devuelve ok, motivo.
function ns.TrinketEquip(e, slot)
  if not e or (slot ~= 13 and slot ~= 14) then return false, "?" end
  if call(CursorHasItem) then return false, L("Tienes un objeto en el cursor.") end
  local ok = pcall(function()
    if C_Container and C_Container.PickupContainerItem then C_Container.PickupContainerItem(e.bag, e.slot)
    else PickupContainerItem(e.bag, e.slot) end
    PickupInventoryItem(slot)
  end)
  local stuck = call(CursorHasItem)
  if stuck then call(ClearCursor) end
  if not ok then return false, L("No se ha podido cambiar el trinket.") end
  if stuck then return false, L("No se ha podido cambiar el trinket (¿en combate?).") end
  return true
end
