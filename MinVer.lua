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
  -- Dos oficiales pueden decidir en el mismo segundo. Usar el mismo
  -- desempate en todos los clientes, independientemente del orden de llegada.
  if mv then
    local prev = mv.t or 0
    if prev > t then return false end
    if prev == t then
      local old = mv.ver or "0"
      if not ns.VersionNewer(ver, old) then return false end
    end
  end
  g.minVer = { ver = (ver ~= "0") and ver or nil, t = t, by = by }
  if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
  return true
end

-- Solo la jefa ratifica una decision ya aceptada. Conservar su fecha evita
-- que una copia antigua sustituya a una decision mas reciente.
function ns.ReviewMinVer()
  local mv, me = ns.MinVer(), ns.Me()
  if not mv or not mv.by or mv.by == me or ns.MyRank() ~= 0 then return end
  if not ns.rosterInfo or not ns.rosterInfo[me] or ns.IsOfficer(mv.by) then return end
  if mv.ver and ns.VersionNewer(mv.ver, ns.VERSION) then return end
  mv.by = me
  ns.SendMinVer()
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
  -- el aviso grande respeta "Avisos grandes en pantalla" (Tu > Avisos); el del chat sale siempre
  if ns.Notif().screenAll then
    pcall(ns.BigAlert, L("Guild Helper: actualiza el addon"), { r = 1, g = 0.28, b = 0 })
  end
end

-- aportaciones guardadas mientras estaba en solo lectura: se mandan al dejar de estarlo
function ns.FlushPendingOwn()
  local g = ns.G()
  if not g or not g.pendOwn or #g.pendOwn == 0 or ns.ReadOnly() or not ns.ready then return end
  local keep, sent, me = {}, 0, ns.Me()
  local blocked = false
  for _, item in ipairs(g.pendOwn) do
    if type(item) ~= "table" or not item.owner then
      -- La cola antigua no permite reconstruir el GUID. Conservarla sin atribuirla al alter.
      g.unassigned = g.unassigned or {}
      g.unassigned[#g.unassigned + 1] = item
    elseif item.owner ~= me or blocked then
      keep[#keep + 1] = item
    elseif ns.AddOwn(item.payload) then sent = sent + 1
    else keep[#keep + 1] = item; blocked = true end
  end
  g.pendOwn = #keep > 0 and keep or nil
  if g.unassigned and not ns.warnedUnassigned then
    ns.warnedUnassigned = true
    ns.Print(L("Acciones antiguas sin personaje identificado. Se han guardado sin reenviar."))
  end
  if sent > 0 then ns.Print(L("Mandadas ") .. sent .. L(" aportaciones guardadas mientras tu versión era antigua.")) end
end

---------------------------------------------------------------------------
-- Aviso por susurro (de chat normal) a quien tenga una version vieja: las versiones viejas no entienden V, asi que
-- no ven ningun aviso del addon. Lo manda UN solo oficial (el de GUID menor entre los oficiales conectados con esta
-- version o una nueva), como mucho una vez al dia a cada jugador. Se puede apagar en Ajustes > Oficiales.
---------------------------------------------------------------------------
local OLD_WARN_VER = "1.58.0" -- primera version que avisa (para saber que oficiales lo hacen)

local function verKey(v)
  local a, b = string.match(tostring(v or ""), "^(%d+)%.(%d+)")
  return (tonumber(a) or 0) * 1000 + (tonumber(b) or 0)
end

-- ¿esta version merece aviso? Si hay version minima, la que este por debajo; si no, la que vaya al menos una version
-- "de las de en medio" por detras de la mia (1.55 frente a 1.57; 1.57.0 frente a 1.57.2 no)
function ns.IsOldVersion(ver)
  local mv = ns.MinVerActive()
  if mv then return ns.VersionNewer(mv, ver) end
  return verKey(ver) < verKey(ns.VERSION)
end

function ns.OldWarnOn() return ns.db and not ns.db.oldWarnOff end

function ns.WarnOldVersions()
  if not ns.OldWarnOn() or not ns.AmOfficer() or not ns.ready then return 0 end
  local Comm, C, t = ns.Comm, ns.C, GetTime()
  local me = ns.Me()
  if not me then return 0 end
  -- solo el oficial de GUID menor entre los conectados que avisan
  for guid, p in pairs(Comm.peers) do
    if guid < me and t - (p.t or 0) < C.SUMMARY_EVERY * 2 + 60 and ns.IsOfficer(guid) and p.ver
      and not ns.VersionNewer(OLD_WARN_VER, p.ver) then return 0 end
  end
  local g = ns.G()
  if not g then return 0 end
  g.oldWarned = g.oldWarned or {}
  local day = math.floor(GetServerTime() / 86400)
  local n = 0
  local list = {}
  for guid in pairs(Comm.peers) do list[#list + 1] = guid end
  table.sort(list)
  for _, guid in ipairs(list) do
    local p, name = Comm.peers[guid], Comm.peerName[guid]
    if name and p.ver and t - (p.t or 0) < C.SUMMARY_EVERY * 2 + 60 and ns.IsOldVersion(p.ver) and g.oldWarned[guid] ~= day then
      g.oldWarned[guid] = day
      local msg = L("[Guild Helper] Tienes una versión antigua del addon (") .. tostring(p.ver) .. L("). Actualízala en CurseForge: la actual es la ") ..
        ns.VERSION .. L(". Con versiones viejas la guild no se sincroniza bien. Gracias!")
      if pcall(SendChatMessage, msg, "WHISPER", nil, ns.TellName(name) or name) then n = n + 1 end
    end
  end
  for guid, d in pairs(g.oldWarned) do if day - d > 7 then g.oldWarned[guid] = nil end end
  return n
end
