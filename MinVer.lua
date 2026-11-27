-- Guild Helper - version minima (la fija un oficial) y modo solo lectura
--
-- Un oficial fija la version minima del addon (Ajustes > Oficiales o /mascota minima <version>). Se propaga con el
-- mensaje V;version;hora;guid-del-oficial y cada copia nueva lo repite junto a su resumen, asi llega tambien a quien
-- entra mas tarde. Las versiones viejas ignoran el mensaje (no saben lo que es).
--
-- Quien tenga una version mas vieja que la minima queda en SOLO LECTURA: ve la mascota y se sincroniza, pero no
-- juega y sus aportaciones se guardan en su PC (g.pendOwn) hasta que actualice; al actualizar se mandan con su hora
-- original, asi que no se pierde nada. Para que nadie pueda dejar a la guild en solo lectura con una version que no
-- existe, solo cuenta si alguien conectado tiene esa version o una mas nueva.
--
-- No entra en la simulacion (Sim.lua): no cambia lo que calcula nadie.
local ADDON, ns = ...
local L = function(...) return ns.L(...) end

local VER_PAT = "^%d+%.%d+%.%d+$"

function ns.MinVer()
  local g = ns.G()
  return g and g.minVer or nil
end

-- version minima que esta en vigor (nil si no hay)
function ns.MinVerActive()
  local mv = ns.MinVer()
  return mv and mv.ver or nil
end

-- alguien conectado (con resumen reciente) tiene esta version o una mas nueva
local function someoneHas(ver)
  if not ns.VersionNewer(ver, ns.VERSION) then return true end -- la tengo yo
  local C, t = ns.C, GetTime()
  for _, p in pairs(ns.Comm.peers or {}) do
    if p.ver and t - (p.t or 0) < C.SUMMARY_EVERY * 2 + 60 and not ns.VersionNewer(ver, p.ver) then return true end
  end
  return false
end

function ns.ReadOnly()
  local mv = ns.MinVer()
  if not mv or not mv.ver then return false end
  if not ns.VersionNewer(mv.ver, ns.VERSION) then return false end
  if not mv.confirmed and someoneHas(mv.ver) then mv.confirmed = true end
  return mv.confirmed == true
end

local function store(ver, t, by)
  local g = ns.G()
  if not g then return false end
  local mv = g.minVer
  if mv and (mv.t or 0) >= t then return false end
  g.minVer = { ver = (ver ~= "0") and ver or nil, t = t, by = by }
  if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
  return true
end

-- mensaje V de otro
function ns.OnMinVer(sender, f)
  local ver, t, by = f[2], tonumber(f[3]), f[4]
  if not ver or not t or not by or by == "" then return end
  if ver ~= "0" and not string.match(ver, VER_PAT) then return end
  if t > GetServerTime() + 300 then return end -- del futuro: no
  if not ns.IsOfficer(by) then return end
  if store(ver, t, by) then
    if ver ~= "0" and ns.VersionNewer(ver, ns.VERSION) then ns.ReadOnlyWarn(true) end
  end
end

-- se repite con el resumen (y durante un dia despues de quitarla, para que tambien se quite en todos)
function ns.SendMinVer()
  local mv = ns.MinVer()
  if not mv or not mv.by then return end
  if not mv.ver and GetServerTime() - (mv.t or 0) > 86400 then return end
  ns.Comm.Send("V;" .. (mv.ver or "0") .. ";" .. ns.Num(mv.t) .. ";" .. mv.by, "GUILD", nil, true)
end

-- el oficial la fija (ver = nil para quitarla)
function ns.SetMinVer(ver)
  if not ns.AmOfficer() then return false, L("solo los oficiales pueden fijar la versión mínima") end
  if ver and not string.match(ver, VER_PAT) then return false, L("versión no válida (ejemplo: 1.55.0)") end
  if ver and ns.VersionNewer(ver, ns.VERSION) then return false, L("no puedes pedir una versión más nueva que la tuya") end
  local me = ns.Me()
  if not me then return false, "?" end
  local t = GetServerTime()
  local mv = ns.MinVer()
  if mv and (mv.t or 0) >= t then t = mv.t + 1 end
  store(ver or "0", t, me)
  local g = ns.G()
  if g and g.minVer then g.minVer.confirmed = true end
  ns.SendMinVer()
  return true
end

local lastWarn = -1000
function ns.ReadOnlyWarn(force)
  if not ns.ReadOnly() then return end
  local t = GetTime()
  if not force and t - lastWarn < 600 then return end
  lastWarn = t
  local msg = L("Tu versión del addon (") .. ns.VERSION .. L(") es más antigua que la mínima de la guild (") .. tostring(ns.MinVerActive()) ..
    L("). Actualízala en CurseForge: hasta entonces no puedes jugar y tus aportaciones se guardan y se mandarán al actualizar.")
  ns.Print("|cffff4444" .. msg .. "|r")
  if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, L("Guild Helper: actualiza el addon"), ChatTypeInfo["RAID_WARNING"])
  end
end

-- aportaciones guardadas mientras estaba en solo lectura: se mandan al dejar de estarlo
function ns.FlushPendingOwn()
  local g = ns.G()
  if not g or not g.pendOwn or #g.pendOwn == 0 or ns.ReadOnly() or not ns.ready then return end
  local q = g.pendOwn
  g.pendOwn = nil
  for _, payload in ipairs(q) do ns.AddOwn(payload) end
  ns.Print(L("Mandadas ") .. #q .. L(" aportaciones guardadas mientras tu versión era antigua."))
end
