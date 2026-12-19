-- Guild Helper - repaso de la banda antes del pull (oficiales)
--  Un oficial pulsa "Repasar la banda" (Guild > Preparacion, o /mascota repaso) y manda "C;q;token" por RAID/PARTY.
--  Cada uno con el addon contesta "C;a;token;guid;frasco;comida;elixires;elixires_que_tocan;aceite;pociones;sin_encantar;durabilidad"
--  con lo que mira en su propio personaje (ns.PrepRows + ns.PrepScan + ns.PrepGear, igual que Guild > Preparacion):
--    frasco / comida / aceite: 1 puesto, b en la mochila sin poner, 0 no tiene, - no le toca
--    elixires: cuantos lleva puestos / cuantos le tocan; pociones: cuantas lleva en la mochila
--    sin_encantar: huecos sin encantamiento de los que su lista recomienda encantar; durabilidad: la mas baja en %
--  La ventanita (movible; ns.db.ui.rcPos) lista a todo el grupo; quien no contesta sale "sin addon".
--  "Avisar en banda" escribe en el chat de banda lo que falta. Solo en grupos de la guild. No es registro: no se guarda
--  ni toca la simulacion. Prueba 158.
local ADDON, ns = ...
local L = ns.L
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(fn, ...)
  if ok then return a, b, c, d end
end

local function groupChan()
  if safe(IsInRaid) then return "RAID" end
  if safe(IsInGroup) then return "PARTY" end
end

-- unidades del grupo (tu incluido)
local function groupUnits()
  local out = {}
  local n = tonumber(safe(GetNumGroupMembers)) or 0
  if safe(IsInRaid) then
    for i = 1, n do out[#out + 1] = "raid" .. i end
  else
    out[1] = "player"
    for i = 1, math.max(0, n - 1) do out[#out + 1] = "party" .. i end
  end
  return out
end

---------------------------------------------------------------------------
-- Lo mio
---------------------------------------------------------------------------
function ns.RCMyStatus()
  local cls = ns.MyClassLevel and ns.MyClassLevel() or nil
  -- la spec elegida en Guild > Preparacion (como alli) o la que llevas
  local spec = tonumber(ns.cdb and ns.cdb.prepSpec) or (ns.MySpec and ns.MySpec()) or 1
  local rows = ns.PrepRows and ns.PrepRows(cls, spec) or {}
  local res = ns.PrepScan and ns.PrepScan(rows) or {}
  local st = { flask = "-", food = "-", oil = "-", el = 0, elNeed = 0, pots = 0 }
  local function mark(key, s)
    local v = (s == "active" and "1") or (s == "other" and "o") or (s == "bag" and "b") or "0"
    local rank = { ["-"] = 0, ["0"] = 1, b = 2, o = 3, ["1"] = 4 }
    if rank[v] > rank[st[key]] then st[key] = v end
  end
  for i, r in ipairs(rows) do
    local s = res[i] and res[i].status or "missing"
    if r.kind == "flask" then mark("flask", s)
    elseif r.kind == "food" then mark("food", s)
    elseif r.kind == "oil" then mark("oil", s)
    elseif r.kind == "elixir" then
      if not r.opt then st.elNeed = st.elNeed + 1 end
      if s == "active" or s == "other" then st.el = st.el + 1 end
    elseif r.kind == "potion" then
      st.pots = st.pots + ((res[i] and res[i].count) or 0)
    end
  end
  -- huecos sin encantar de los que tu lista recomienda encantar
  local rec = ns.PrepEnchBase and ns.PrepEnchBase(cls, spec) or nil
  local noEnch = 0
  if rec and ns.PREP_ENCH_SLOT and ns.PrepSlotEnchanted then
    for key in pairs(rec) do -- orden indiferente: solo se cuenta
      local slot = ns.PREP_ENCH_SLOT[key]
      if slot and ns.PrepSlotEnchanted(slot) == false then noEnch = noEnch + 1 end
    end
  end
  st.noEnch = noEnch
  -- consumibles puestos que no son los de su lista (otro frasco u otro elixir)
  local oth = {}
  for _, o in ipairs(res.others or {}) do oth[#oth + 1] = tostring(o.id) end
  st.others = table.concat(oth, ",")
  local _, lowest = nil, nil
  if ns.PrepGear then _, lowest = ns.PrepGear() end
  st.dur = tonumber(lowest) or 100
  return st
end

function ns.RCAnswerPayload(token)
  local s = ns.RCMyStatus()
  return table.concat({ "C", "a", tostring(token), ns.Me() or "?", s.flask, s.food, s.el, s.elNeed, s.oil, s.pots, s.noEnch, s.dur, s.others or "" }, ";")
end

---------------------------------------------------------------------------
-- Mensajes
---------------------------------------------------------------------------
ns.RC = ns.RC or { token = nil, answers = {}, at = nil }
local seenQ = {}

local function send(msg)
  local chan = groupChan()
  if not chan or not ns.Comm or not ns.Comm.SendNow then return false end
  ns.Comm.SendNow(msg, chan, nil, ns.PREFIX_LOOT)
  return true
end

-- f = campos del mensaje (f[1] = "C")
function ns.OnCheckMsg(sender, f)
  if type(f) ~= "table" then return end
  if f[2] == "q" then
    local token = tonumber(f[3])
    if not token or seenQ[tostring(sender) .. ":" .. token] then return end
    seenQ[tostring(sender) .. ":" .. token] = true
    if not ns.IsGuildGroup or not ns.IsGuildGroup() then return end
    send(ns.RCAnswerPayload(token))
  elseif f[2] == "a" then
    local token, guid = tonumber(f[3]), f[4]
    if not token or token ~= ns.RC.token or type(guid) ~= "string" or not string.find(guid, "^Player%-[%w%-]+$") then return end
    local function flag(v) return (v == "1" or v == "o" or v == "b" or v == "0" or v == "-") and v or "-" end
    local others = {}
    for id in string.gmatch(f[13] or "", "%d+") do if #others < 6 then others[#others + 1] = tonumber(id) end end
    ns.RC.answers[guid] = {
      flask = flag(f[5]), food = flag(f[6]), el = tonumber(f[7]) or 0, elNeed = tonumber(f[8]) or 0, oil = flag(f[9]),
      pots = tonumber(f[10]) or 0, noEnch = tonumber(f[11]) or 0, dur = tonumber(f[12]) or 100, others = others,
    }
    if ns.RCPaint then pcall(ns.RCPaint) end
  end
end

function ns.RCStart()
  if not (ns.AmOfficer and ns.AmOfficer()) then return false, L("Solo los oficiales pueden repasar la banda.") end
  if not groupChan() then return false, L("Tienes que estar en un grupo o banda.") end
  if ns.IsGuildGroup and not ns.IsGuildGroup() then return false, L("Solo en grupos de la guild.") end
  ns.RC.token = math.floor((GetServerTime and GetServerTime() or 0) % 100000) * 10 + math.floor((GetTime() * 10) % 10)
  ns.RC.answers = {}
  ns.RC.at = GetTime()
  -- lo mio, sin esperar al mensaje
  ns.OnCheckMsg(ns.Me(), ns.Split(ns.RCAnswerPayload(ns.RC.token), ";"))
  send("C;q;" .. ns.RC.token)
  if ns.RCShow then ns.RCShow() end
  return true
end

---------------------------------------------------------------------------
-- Filas para mostrar (tambien las usan las pruebas)
---------------------------------------------------------------------------
-- { name, class, guid, a = respuesta o nil, bad = lista de lo que falta }
function ns.RCRows()
  local out = {}
  for _, u in ipairs(groupUnits()) do
    local guid = safe(UnitGUID, u)
    if type(guid) == "string" then
      local name = (ns.UnitFullName and ns.UnitFullName(u)) or safe(UnitName, u) or "?"
      local _, cls = safe(UnitClass, u)
      local a = ns.RC.answers[guid]
      local bad = {}
      if a then
        if a.flask == "0" or a.flask == "b" then bad[#bad + 1] = L("frasco") end
        if a.food == "0" or a.food == "b" then bad[#bad + 1] = L("comida") end
        if a.el < a.elNeed then bad[#bad + 1] = L("elixires") end
        if a.oil == "0" or a.oil == "b" then bad[#bad + 1] = L("aceite/piedra") end
        if a.noEnch > 0 then bad[#bad + 1] = L("encantamientos") end
        if a.dur < 30 then bad[#bad + 1] = L("durabilidad") end
      end
      out[#out + 1] = { name = ns.StripRealm and ns.StripRealm(name) or name, class = cls, guid = guid, a = a, bad = bad }
    end
  end
  table.sort(out, function(x, y)
    if (x.a ~= nil) ~= (y.a ~= nil) then return x.a ~= nil end
    if #x.bad ~= #y.bad then return #x.bad > #y.bad end
    return x.name < y.name
  end)
  return out
end

-- texto para el chat de banda con lo que falta (Latin-1, sin simbolos raros)
function ns.RCAnnounceText()
  local miss = {}
  local noAddon = {}
  for _, r in ipairs(ns.RCRows()) do
    if not r.a then noAddon[#noAddon + 1] = r.name
    else
      for _, b in ipairs(r.bad) do
        miss[b] = miss[b] or {}
        table.insert(miss[b], r.name)
      end
    end
  end
  local parts = {}
  for _, key in ipairs({ L("frasco"), L("comida"), L("elixires"), L("aceite/piedra"), L("encantamientos"), L("durabilidad") }) do
    if miss[key] then parts[#parts + 1] = L("Falta ") .. key .. ": " .. table.concat(miss[key], ", ") end
  end
  if #noAddon > 0 then parts[#parts + 1] = L("Sin addon: ") .. table.concat(noAddon, ", ") end
  if #parts == 0 then return L("Repaso: todos listos.") end
  return L("Repaso") .. " - " .. table.concat(parts, " | ")
end

---------------------------------------------------------------------------
-- Ventanita
---------------------------------------------------------------------------
local P
local ROWS, ROW_H, WIDTH = 40, 16, 640
local COLS = { { "name", 12, 130 }, { "flask", 145, 50 }, { "food", 195, 50 }, { "el", 245, 50 }, { "oil", 295, 50 },
  { "pots", 345, 40 }, { "ench", 385, 40 }, { "dur", 425, 40 }, { "others", 470, 160 } }

local function cell(v)
  if v == "1" then return "|cff40ff40" .. L("Sí") .. "|r" end
  if v == "o" then return "|cff9fff60" .. L("Otro") .. "|r" end
  if v == "b" then return "|cffffa040" .. L("Mochila") .. "|r" end
  if v == "0" then return "|cffff4040No|r" end
  return "|cff808080-|r"
end

local function build()
  if P or not CreateFrame or not UIParent then return end
  P = CreateFrame("Frame", "MascotaGuildRaidCheck", UIParent, "BackdropTemplate")
  P:SetSize(WIDTH, 120)
  if P.SetFrameStrata then P:SetFrameStrata("DIALOG") end
  if P.SetBackdrop then
    P:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    P:SetBackdropColor(0.04, 0.04, 0.06, 0.96); P:SetBackdropBorderColor(0.85, 0.65, 0.2, 1)
  end
  P:SetMovable(true); P:EnableMouse(true); P:SetClampedToScreen(true)
  P:RegisterForDrag("LeftButton")
  P:SetScript("OnDragStart", function(self) self:StartMoving() end)
  P:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.ui.rcPos = { p, rp, x, y }
  end)
  P.title = P:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  P.title:SetPoint("TOPLEFT", P, "TOPLEFT", 12, -9)
  P.title:SetText(L("Repaso de la banda"))
  P.count = P:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  P.count:SetPoint("LEFT", P.title, "RIGHT", 10, 0)
  P.close = CreateFrame("Button", nil, P, "UIPanelCloseButton")
  P.close:SetSize(20, 20); P.close:SetPoint("TOPRIGHT", P, "TOPRIGHT", 1, 1)
  P.close:SetScript("OnClick", function() P:Hide() end)
  P.head = {}
  local heads = { L("Nombre"), L("Frasco"), L("Comida"), L("Elixir"), L("Aceite"), L("Poc."), L("Enc."), L("Dur."), L("Otros consumibles") }
  for i, col in ipairs(COLS) do
    local h = P:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetPoint("TOPLEFT", P, "TOPLEFT", col[2], -30); h:SetWidth(col[3]); h:SetJustifyH("LEFT")
    h:SetText(heads[i]); h:SetTextColor(0.85, 0.75, 0.45)
    P.head[i] = h
  end
  P.rows = {}
  for r = 1, ROWS do
    local row = {}
    for i, col in ipairs(COLS) do
      local fs = P:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      fs:SetPoint("TOPLEFT", P, "TOPLEFT", col[2], -30 - r * ROW_H); fs:SetWidth(col[3]); fs:SetJustifyH("LEFT")
      if fs.SetWordWrap then fs:SetWordWrap(false) end
      row[i] = fs
    end
    P.rows[r] = row
  end
  local function fb(text, r, g, b, fn)
    if ns.FancyButton then return ns.FancyButton(P, 140, 24, nil, text, r, g, b, fn) end
    local bt = CreateFrame("Button", nil, P, "UIPanelButtonTemplate"); bt:SetSize(140, 24); bt:SetText(text); bt:SetScript("OnClick", fn); bt.fn = fn
    return bt
  end
  P.again = fb(L("Repasar otra vez"), 0.4, 0.75, 1, function() local ok, e = ns.RCStart(); if not ok then ns.Print(e) end end)
  P.say = fb(L("Avisar en banda"), 1, 0.82, 0.25, function()
    local chan = groupChan()
    if chan and SendChatMessage then pcall(SendChatMessage, ns.RCAnnounceText(), chan) end
  end)
  local p = ns.db and ns.db.ui and ns.db.ui.rcPos
  local ok = type(p) == "table" and p[1] and pcall(P.SetPoint, P, p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
  if not ok then P:ClearAllPoints(); P:SetPoint("CENTER", UIParent, "CENTER", 0, 80) end
  P:Hide()
end

function ns.RCPaint()
  if not P or not P:IsShown() then return end
  local rows = ns.RCRows()
  local got = 0
  for _, r in ipairs(rows) do if r.a then got = got + 1 end end
  P.count:SetText("|cffaaaaaa" .. got .. "/" .. #rows .. " " .. L("con el addon") .. "|r")
  for i = 1, ROWS do
    local row, r = P.rows[i], rows[i]
    for _, fs in ipairs(row) do fs:SetText("") end
    if r then
      local cc = r.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
      local nm = r.name
      if cc then nm = string.format("|cff%02x%02x%02x%s|r", math.floor(cc.r * 255), math.floor(cc.g * 255), math.floor(cc.b * 255), nm) end
      row[1]:SetText(nm)
      local a = r.a
      if not a then
        row[2]:SetText("|cff808080" .. L("sin addon") .. "|r")
      else
        row[2]:SetText(cell(a.flask)); row[3]:SetText(cell(a.food))
        row[4]:SetText((a.elNeed > 0 and a.el < a.elNeed and "|cffff4040" or "|cff40ff40") .. a.el .. "/" .. a.elNeed .. "|r")
        row[5]:SetText(cell(a.oil))
        row[6]:SetText((a.pots > 0 and "|cffffffff" or "|cffff4040") .. a.pots .. "|r")
        row[7]:SetText(a.noEnch > 0 and ("|cffff4040" .. a.noEnch .. "|r") or "|cff40ff40ok|r")
        local on = {}
        for _, id in ipairs(a.others or {}) do on[#on + 1] = (ns.ItemName and ns.ItemName(id)) or ("#" .. id) end
        row[9]:SetText("|cff9fff60" .. table.concat(on, ", ") .. "|r")
        row[8]:SetText((a.dur < 30 and "|cffff4040" or (a.dur < 60 and "|cffffa040" or "|cff40ff40")) .. a.dur .. "%|r")
      end
    end
  end
  local h = 30 + (math.max(1, #rows) + 1) * ROW_H + 40
  P:SetHeight(h)
  P.again:ClearAllPoints(); P.again:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 12, 10)
  P.say:ClearAllPoints(); P.say:SetPoint("LEFT", P.again, "RIGHT", 8, 0)
end

function ns.RCShow()
  build()
  if not P then return end
  P:Show()
  ns.RCPaint()
end
function ns.RCFrame() return P end
