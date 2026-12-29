-- Guild Helper - repaso de la banda antes del pull (oficiales)
--  Un oficial pulsa "Repasar la banda" (Guild > Preparacion, o /mascota repaso) y manda "C;q;token" por RAID/PARTY.
--  Cada uno con el addon contesta "C;a;token;guid;frasco;comida;elixires;elixires_que_tocan;aceite;pociones;sin_encantar;durabilidad"
--  con lo que mira en su propio personaje (ns.PrepRows + ns.PrepScan + ns.PrepGear, igual que Guild > Preparacion):
--    frasco / comida / aceite: 1 puesto, b en la mochila sin poner, 0 no tiene, - no le toca
--    elixires: cuantos lleva puestos / cuantos le tocan; pociones: cuantas lleva en la mochila
--    sin_encantar: huecos sin encantamiento de los que su lista recomienda encantar; durabilidad: la mas baja en %
--  La ventanita (movible; ns.db.ui.rcPos) lista a todo el grupo; quien no contesta sale "sin respuesta".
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
-- El miembro calcula los estados con su lista. El oficial traduce los huecos
-- con su propio idioma sin inferir especialización, fase o equipo del compañero.
function ns.RCDecodeEnchants(a,wire)
  if type(wire)~="string" or #wire~=#ns.PREP_ENCH_ORDER+1 or not wire:match("^[CB][MYOU%-]+$") then return false end
  local groups={M={},O={},U={},Y={}}
  for i,key in ipairs(ns.PREP_ENCH_ORDER) do
    local list=groups[wire:sub(i+1,i+1)]
    if list then list[#list+1]=ns.PREP_ENCH_SLOT[key] end
  end
  if a.noEnch and a.noEnch~=#groups.M then return false end
  a.enchSlots,a.enchCustom=groups,wire:sub(1,1)=="C"
  a.noEnch,a.enchOther=#groups.M,#groups.O
  a.enchChecked=#groups.M+#groups.O+#groups.Y
  a.enchUnknown=#groups.U>0 or a.enchChecked==0
  return true
end

function ns.RCMyStatus(previewSpec)
  local cls = ns.MyClassLevel and ns.MyClassLevel() or nil
  local spec=previewSpec or ns.CheckSpec(cls)
  local role=ns.PrepRole(cls,spec)
  local rows = ns.PrepRowsFor(cls, spec, role, true)
  local res = ns.PrepScan and ns.PrepScan(rows) or {}
  local st = { flask = "-", food = "-", oil = "-", el = 0, elNeed = 0, elBag = 0, pots = 0 }
  st.pots=res.pots or 0
  st.potsUnknown=res.potsUnknown
  local function mark(key, s)
    local v = (s == "active" and "1") or (s == "other" and "o") or (s == "bag" and "b") or "0"
    local rank = { ["-"] = 0, ["0"] = 1, b = 2, o = 3, ["1"] = 4 }
    if rank[v] > rank[st[key]] then st[key] = v end
  end
  for i, r in ipairs(rows) do
    local s = res[i] and res[i].status or "missing"
    if not r.opt and res[i] and res[i].unchecked then st.unchecked=true end
    if r.kind~="potion" and not r.opt and res[i] and not res[i].unchecked then
      if r.kind == "flask" then mark("flask", s)
      elseif r.kind == "food" then mark("food", s)
      elseif r.kind == "oil" then mark("oil", s)
      elseif r.kind == "elixir" then
        st.elNeed=st.elNeed+1
        if s == "active" or s == "other" then st.el = st.el + 1
        elseif s=="bag" then st.elBag=st.elBag+1 end
      end
    end
  end
  -- Solo un efecto ausente es una falta. El orden de transmisión es fijo.
  local rec,custom=ns.PrepEnchFor(cls,spec)
  local codes={}
  for i,key in ipairs(ns.PREP_ENCH_ORDER) do
    local state=rec and rec[key] and ns.EnchantState(ns.PREP_ENCH_SLOT[key],rec[key])
    codes[i]=state=="missing" and "M" or state=="other" and "O" or state=="unknown" and "U"
      or state=="ok" and "Y" or "-"
  end
  st.enchWire=(custom and "C" or "B")..table.concat(codes)
  ns.RCDecodeEnchants(st,st.enchWire)
  -- consumibles puestos que no son los de su lista (otro frasco u otro elixir)
  local oth = {}
  for _, o in ipairs(res.others or {}) do
    if #oth>=6 then break end
    oth[#oth+1]=tostring(o.id)
  end
  st.others = table.concat(oth, ",")
  local _, lowest = nil, nil
  if ns.PrepGear then _, lowest = ns.PrepGear() end
  st.dur = tonumber(lowest) or -1
  st.profile=ns.RCProfile(cls,res.auras,spec)
  st.readable=res.readable
  st.rows,st.scan=rows,res
  return st
end

function ns.RCAnswerPayload(token)
  local s = ns.RCMyStatus()
  local base=table.concat({ "C", "a", tostring(token), ns.Me() or "?", s.flask, s.food, s.el, s.elNeed, s.oil, s.pots, s.noEnch, s.dur, s.others or "", s.elBag or 0 }, ";")
  local head=base..";"..s.profile..";"..(s.readable and "1" or "0")..";"
  local tail=";"..(s.enchUnknown and "1" or "0")..(s.potsUnknown and "1" or "0")..(s.enchWire and ";"..s.enchWire or "")
  return head..ns.RCDetails(s.rows,s.scan,240-#head-#tail)..tail
end

---------------------------------------------------------------------------
-- Mensajes
---------------------------------------------------------------------------
ns.RC = ns.RC or { token = nil, answers = {}, at = nil }
local seenQ, recentQ, repaint = {}, {}, false
local function tr(a,b) return ns.lang == "en" and b or a end

---------------------------------------------------------------------------
-- Aviso sonoro del oficial (sound/aviso.ogg, grabado para la guild)
---------------------------------------------------------------------------
-- va por el canal general para oirlo aunque los efectos esten bajos; se apaga con Sonidos o con su interruptor
function ns.RCWarnSound(force)
  local n = ns.Notif()
  if not force and (not n.sound or n.sndWarn == false) then return false end
  return (pcall(PlaySoundFile, "Interface\\AddOns\\MascotaGuild\\sound\\aviso.ogg", "Master"))
end

-- lo que me falta a mi, para el texto del aviso (nil = no se puede saber)
function ns.RCMyMissing()
  local ok, st = pcall(ns.RCMyStatus)
  if not ok or type(st) ~= "table" or not st.readable then return nil end
  local out = {}
  -- out.supplies: falta algun consumible (solo entonces suena el aviso)
  local function item(v, name) if v == "0" or v == "b" then out[#out + 1] = name; out.supplies = true end end
  item(st.flask, L("frasco")); item(st.food, L("comida")); item(st.oil, L("aceite/piedra"))
  if st.el < st.elNeed then out[#out + 1] = L("elixires"); out.supplies = true end
  for i,r in ipairs(st.rows or {}) do
    local v=st.scan and st.scan[i]
    if not r.opt and v and not v.unchecked and (r.kind=="other" or r.kind=="potion") then
      if v.status=="missing" or (r.kind=="other" and v.status=="bag") then
        out[#out+1]=ns.PrepName(v.id)
        out.supplies=true
      end
    end
  end
  if st.noEnch > 0 then out[#out + 1] = L("encantamientos") end
  if st.dur >= 0 and st.dur < 50 then out[#out + 1] = L("durabilidad") end
  out.partial=st.unchecked or st.enchUnknown or st.potsUnknown
  return out
end
ns.RC_WARN_EVERY = 5 -- segundos entre avisos a la misma persona
local lastGot
function ns.RCWarnShow(who)
  local miss = ns.RCMyMissing()
  local txt
  if miss and #miss > 0 then txt = tr("Prepárate para la banda. Te falta: ", "Get ready for the raid. You are missing: ") .. table.concat(miss, ", ")
  elseif miss and miss.partial then txt=tr("Preparación parcialmente comprobada.","Readiness partially checked.")
  elseif miss then txt = tr("Aviso de preparación: tú ya lo tienes todo.", "Raid prep reminder: you are all set.")
  else txt = tr("Prepárate para la banda: consumibles y encantamientos.", "Get ready for the raid: consumables and enchants.") end
  if miss and miss.partial and #miss>0 then txt=txt..tr(" · Datos parciales"," · Partial data") end
  if miss and miss.supplies then ns.RCWarnSound() end
  if ns.Notif().screenAll then ns.BigAlert(txt) end
  ns.Print((who and (who .. ": ") or "") .. txt)
end
-- solo vale si lo manda un oficial que esta en tu grupo
local function warnFrom(sender)
  local key = ns.NameKey(ns.StripRealm(tostring(sender)))
  for _, u in ipairs(groupUnits()) do
    local name, guid = ns.UnitFullName(u), safe(UnitGUID, u)
    if name and ns.NameKey(name) == key then
      if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) or not ns.IsOfficer(guid) then return nil end
      return name, guid
    end
  end
end

local function send(msg)
  local chan = groupChan()
  if not chan or not ns.Comm or not ns.Comm.SendNow then return false end
  return ns.Comm.SendNow(msg, chan, nil, ns.PREFIX_LOOT)
end

-- f = campos del mensaje (f[1] = "C")
local function queuePaint()
  if repaint then return end
  if not C_Timer or not C_Timer.After then ns.RCPaint(); return end
  repaint=true
  C_Timer.After(0.15,function() repaint=false; pcall(ns.RCPaint) end)
end
function ns.OnCheckMsg(sender, f, channel)
  if type(f) ~= "table" then return end
  if f[2] == "q" then
    local token = tonumber(f[3])
    if not token or seenQ[tostring(sender) .. ":" .. token] then return end
    local key = tostring(sender) .. ":" .. token
    seenQ[key] = true
    recentQ[#recentQ+1] = key
    if #recentQ > 128 then seenQ[table.remove(recentQ,1)] = nil end
    if not ns.IsGuildGroup or not ns.IsGuildGroup() then return end
    send(ns.RCAnswerPayload(token))
  elseif f[2] == "w" then
    if channel ~= "WHISPER" or not ns.Me() or f[4] ~= ns.Me() then return end
    if not tonumber(f[3]) or safe(InCombatLockdown) or not ns.IsGuildGroup or not ns.IsGuildGroup() then return end
    local who, guid = warnFrom(sender)
    if not who or guid == ns.Me() then return end
    local t = GetTime()
    if lastGot and t - lastGot < ns.RC_WARN_EVERY then return end
    lastGot = t
    ns.RCWarnShow(who)
  elseif f[2] == "a" then
    local token, guid = tonumber(f[3]), f[4]
    if not token or token ~= ns.RC.token or type(guid) ~= "string" or not string.find(guid, "^Player%-[%w%-]+$") then return end
    local function flag(v) return (v == "1" or v == "o" or v == "b" or v == "0" or v == "-") and v or "-" end
    local others = {}
    for id in string.gmatch(f[13] or "", "%d+") do if #others < 6 then others[#others + 1] = tonumber(id) end end
    ns.RC.answers[guid] = {
      flask = flag(f[5]), food = flag(f[6]), el = tonumber(f[7]) or 0, elNeed = tonumber(f[8]) or 0, oil = flag(f[9]),
      pots = tonumber(f[10]) or 0, noEnch = tonumber(f[11]) or 0, dur = tonumber(f[12]) or -1, others = others, elBag = tonumber(f[14]) or 0,
    }
    local a=ns.RC.answers[guid]
    ns.RCDecode(a,f[15],f[17])
    a.scanned=f[16]=="1"
    a.enchUnknown=(f[18] or ""):sub(1,1)=="1"
    a.potsUnknown=(f[18] or ""):sub(2,2)=="1"
    if not ns.RCDecodeEnchants(a,f[19]) then
      -- Hasta 2.2.4 el total podía mezclar huecos vacíos y mejoras distintas.
      a.enchLegacy=true
      if f[19] or not tonumber(f[11]) or a.noEnch>0 then a.enchUnknown=true end
    end
    if a.enchUnknown or a.potsUnknown then a.unknown=true end
    queuePaint()
  end
end

function ns.RCStart()
  if not (ns.AmOfficer and ns.AmOfficer()) then return false, L("Solo los oficiales pueden repasar la banda.") end
  if not groupChan() then return false, L("Tienes que estar en un grupo o banda.") end
  if ns.IsGuildGroup and not ns.IsGuildGroup() then return false, L("Solo en grupos de la guild.") end
  if InCombatLockdown and InCombatLockdown() then
    return false,tr("Espera a salir de combate para repasar.","Wait until combat ends to check the raid.")
  end
  local token=math.floor((GetServerTime and GetServerTime() or 0)%100000)*10+math.floor((GetTime()*10)%10)
  if token==ns.RC.token then token=token+1 end
  if not send("C;q;"..token) then
    return false,tr("No se pudo enviar el repaso. Se conservan las respuestas.","Check not sent. Previous replies kept.")
  end
  ns.RC.token,ns.RC.answers,ns.RC.at=token,{},GetTime()
  ns.OnCheckMsg(ns.Me(),ns.Split(ns.RCAnswerPayload(token),";"))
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
        if a.noEnch > 0 and not a.enchLegacy then bad[#bad + 1] = L("encantamientos") end
        if a.dur < 0 then bad[#bad+1] = L("Sin datos") elseif a.dur < 50 then bad[#bad + 1] = L("durabilidad") end
      end
      if a and a.details then
        local custom=a.missing or a.inBag
        if custom and a.flask~="0" and a.flask~="b" and a.food~="0" and a.food~="b" and a.oil~="0" and a.oil~="b" and a.el>=a.elNeed then
          bad[#bad+1]=tr("consumibles","consumables")
        end
      end
      if a and (a.unknown or a.partial) and a.dur>=0 then bad[#bad+1]=L("Sin datos") end
      out[#out + 1] = { unit=u, full = name, name = ns.StripRealm and ns.StripRealm(name) or name, class = cls, guid = guid, a = a, bad = bad }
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
  for _, key in ipairs({ L("frasco"), L("comida"), L("elixires"), L("aceite/piedra"), tr("consumibles","consumables"), L("encantamientos"), L("durabilidad"), L("Sin datos") }) do
    if miss[key] then parts[#parts + 1] = (key == L("Sin datos") and "" or L("Falta ")) .. key .. ": " .. table.concat(miss[key], ", ") end
  end
  if #noAddon > 0 then parts[#parts + 1] = (ns.lang == "en" and "No reply: " or "Sin respuesta: ") .. table.concat(noAddon, ", ") end
  if #parts == 0 then return L("Repaso: todos listos.") end
  return L("Repaso") .. " - " .. table.concat(parts, " | ")
end

---------------------------------------------------------------------------
-- Ventanita
---------------------------------------------------------------------------
-- Dividir por nombres completos, sin cortar caracteres UTF-8.
function ns.RCChatLines()
  local lines, line = {}, ""
  for part in ns.RCAnnounceText():gmatch("[^|]+") do
    part = part:match("^%s*(.-)%s*$")
    local head, names = part:match("^(.-: )(.*)$")
    if not head then return {part} end
    local prefix = head
    for name in names:gmatch("[^,]+") do
      name = name:match("^%s*(.-)%s*$")
      local nextPart = line .. (line == "" and "" or (prefix and " | " or ", ")) .. (prefix or "") .. name
      if #nextPart > 240 then
        lines[#lines+1], line = line, head .. name
      else line = nextPart end
      prefix = nil
    end
  end
  if line ~= "" then lines[#lines+1] = line end
  return lines
end

local sending
local function announce()
  local chan, token = groupChan(), ns.RC.token
  if not chan or not SendChatMessage or sending then return end
  local lines, i = ns.RCChatLines(), 1
  local function nextLine()
    if groupChan() ~= chan or ns.RC.token ~= token or not ns.AmOfficer() or not ns.IsGuildGroup() then sending = nil; return end
    local ok = pcall(SendChatMessage, lines[i], chan)
    i = i+1
    if ok and lines[i] then C_Timer.After(1, nextLine) else sending = nil end
  end
  sending = true
  nextLine()
end
local P
local labels = { {"Todos","All"}, {"Listos","Ready"}, {"Mochila","In bags"}, {"Faltas","Missing"},
  {"Reparar","Repair"}, {"Sin resp.","Waiting"}, {"Sin datos","Unknown"} }
function ns.RCFlags(r)
  local a=r.a
  if not a then return {[1]=true,[6]=true} end
  return {true, #r.bad==0, a.inBag or a.flask=="b" or a.food=="b" or a.oil=="b" or (a.elBag or 0)>0,
    a.missing or a.flask=="0" or a.food=="0" or a.oil=="0" or a.el+(a.elBag or 0)<a.elNeed or (a.noEnch>0 and not a.enchLegacy),
    a.dur>=0 and a.dur<50, false, a.dur<0 or a.unknown or a.partial}
end
-- boton "Avisar" de cada fila: el susurro sale al pulsar (no deja el texto escrito en el chat). 5 s entre avisos a la misma persona.
local told = {}
function ns.RCWhisper(guid)
  if not groupChan() or not ns.AmOfficer() or not ns.IsGuildGroup() or not SendChatMessage then return end
  if C_ChatInfo and safe(C_ChatInfo.InChatMessagingLockdown) then
    ns.Print(tr("El juego no deja susurrar ahora. Prueba al acabar el combate.", "The game does not allow whispers right now. Try after the fight."))
    return
  end
  if told[guid or ""] and GetTime() - told[guid] < ns.RC_WARN_EVERY then return end
  for _, r in ipairs(ns.RCRows()) do
    if r.guid==guid and r.guid~=ns.Me() and r.full~="?" then
      local text = r.a and (#r.bad>0 and (tr("Revisa ","Please check ")..table.concat(r.bad,", ")) or nil)
      if r.a and r.a.details and text then
        local precise=ns.RCDetailText(r.a,true)
        if r.a.noEnch>0 and not r.a.enchLegacy then
          local ench=ns.RCEnchantText(r.a,true)
          precise=ench..(precise~="" and (", "..precise) or "")
        end
        if precise~="" then
          if r.a.dur>=0 and r.a.dur<50 then precise=precise..", "..L("durabilidad") end
          text=ns.Utf8Trunc(precise,200)
        end
      end
      if not r.a then text=tr("¿Tienes todo listo para la banda?","Ready for the raid?") end
      if text then
        text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|", "/")
        local target = ns.TellName(r.full) or r.full
        local ok, sent = pcall(SendChatMessage, text, "WHISPER", nil, target)
        if ok and sent ~= false then
          told[guid] = GetTime()
          local signal=false
          if not safe(InCombatLockdown) then
            local peer = ns.Comm.peerName[guid]
            if peer and ns.NameKey(ns.StripRealm(peer)) == ns.NameKey(r.full) then target = peer end
            signal=ns.Comm.SendNow("C;w;" .. math.floor(GetTime()*10) .. ";" .. guid, "WHISPER", target, ns.PREFIX_LOOT)
          end
          ns.Print(r.name.." · "..(signal and tr("Susurro y señal enviados","Whisper and signal sent")
            or tr("Susurro enviado · señal no enviada","Whisper sent · signal not sent")))
        else ns.Print(tr("No se ha podido enviar el susurro.", "The whisper could not be sent.")) end
      end
      return
    end
  end
end
local ROWS, ROW_H, WIDTH = 40, 17, 812
local COLS = { { "name", 12, 130 }, { "flask", 145, 50 }, { "food", 195, 50 }, { "el", 245, 50 }, { "oil", 295, 50 },
  { "pots", 345, 40 }, { "ench", 385, 40 }, { "dur", 425, 40 }, { "others", 470, 257 } }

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
  P.tabs, P.filter = {}, 1
  P.mode=ns.LootControl(P,tr("Composición","Composition"),function()
    P.planning=not P.planning
    ns.RCPaint()
  end)
  P.mode:SetSize(150,21);P.mode:SetPoint("TOPRIGHT",P,"TOPRIGHT",-32,-5)
  P.planning=false
  for i=1,#labels do
    local b=ns.LootControl(P,"",function() P.filter=i; ns.RCPaint() end)
    b:SetSize(109,21); b:SetPoint("TOPLEFT",P,"TOPLEFT",12+(i-1)*113,-31)
    P.tabs[i]=b
  end
  P.auto=ns.LootControl(P,"",function()
    ns.db.ui=ns.db.ui or {}
    ns.db.ui.rcManual=not ns.db.ui.rcManual
    ns.RCPaint()
  end)
  P.auto:SetSize(132,24); P.auto:SetPoint("BOTTOMRIGHT",P,"BOTTOMRIGHT",-12,10)
  P.elapsed,P.nextTryAt=0,0
  P:SetScript("OnUpdate",function(self,dt)
    self.elapsed=(self.elapsed or 0)+dt
    if self.elapsed<1 then return end
    self.elapsed=0
    if not groupChan() or not ns.AmOfficer() or not ns.IsGuildGroup() then self:Hide(); return end
    if not (ns.db.ui and ns.db.ui.rcManual) and not sending and not safe(InCombatLockdown)
       and GetTime()-(ns.RC.at or 0)>=30 and GetTime()>=(self.nextTryAt or 0) then
      self.nextTryAt=GetTime()+10
      ns.RCStart()
    end
  end)
  P:RegisterEvent("GROUP_ROSTER_UPDATE")
  P:SetScript("OnEvent",function(self)
    if not self:IsShown() then return end
    if not groupChan() then self:Hide() else queuePaint() end
  end)
  P.head = {}
  local heads = { L("Nombre"), L("Frasco"), L("Comida"), L("Elixir"), L("Aceite"), L("Poc."), L("Enc."), L("Dur."), tr("Preparación · ver detalle","Readiness · details") }
  for i, col in ipairs(COLS) do
    local h = P:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetPoint("TOPLEFT", P, "TOPLEFT", col[2], -58); h:SetWidth(col[3]); h:SetJustifyH("LEFT")
    h:SetText(heads[i]); h:SetTextColor(0.85, 0.75, 0.45)
    P.head[i] = h
  end
  P.rows = {}
  for r = 1, ROWS do
    local row = {}
    for i, col in ipairs(COLS) do
      local fs = P:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      fs:SetPoint("TOPLEFT", P, "TOPLEFT", col[2], -58 - r * ROW_H); fs:SetWidth(col[3]); fs:SetJustifyH("LEFT")
      if fs.SetWordWrap then fs:SetWordWrap(false) end
      row[i] = fs
    end
    row.tell=ns.LootControl(P,tr("Avisar","Whisper"),function() ns.RCWhisper(row.guid) end)
    row.tell:SetSize(64,15); row.tell:SetPoint("TOPRIGHT",P,"TOPRIGHT",-10,-56-r*ROW_H)
    row.hit=CreateFrame("Button",nil,P)
    row.hit:SetSize(721,ROW_H);row.hit:SetPoint("TOPLEFT",P,"TOPLEFT",10,-56-r*ROW_H)
    row.hit:SetScript("OnEnter",function(self)
      if not row.data or not GameTooltip then return end
      ns.RCDetailTip(self,row.data)
    end)
    row.hit:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    row.hit:SetScript("OnClick",function()
      if row.data then ns.RCDetailPanel(P,row.data) end
    end)
    P.rows[r] = row
  end
  local function fb(text, r, g, b, fn)
    if ns.FancyButton then return ns.FancyButton(P, 140, 24, nil, text, r, g, b, fn) end
    local bt = CreateFrame("Button", nil, P, "UIPanelButtonTemplate"); bt:SetSize(140, 24); bt:SetText(text); bt:SetScript("OnClick", fn); bt.fn = fn
    return bt
  end
  P.again = fb(L("Repasar otra vez"), 0.4, 0.75, 1, function() local ok, e = ns.RCStart(); if not ok then ns.Print(e) end end)
  P.say = fb(L("Avisar en banda"), 1, 0.82, 0.25, announce)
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
  P.count:SetText("|cffaaaaaa" .. got .. "/" .. #rows .. " " .. (ns.lang == "en" and "replies" or "respuestas") .. "|r")
  if type(P.detail)=="table" and P.detail:IsShown() then
    local found
    for _,r in ipairs(rows) do if r.guid==P.detail.guid then found=r end end
    if found and not P.planning and found.a then ns.RCDetailPanel(P,found) else P.detail:Hide() end
  end
  P.mode.tx:SetText(P.planning and tr("Consumibles","Consumables") or tr("Composición","Composition"))
  for _,b in ipairs(P.tabs) do b:SetShown(not P.planning) end
  for _,t in ipairs(P.head) do t:SetShown(not P.planning) end
  if P.planning then
    for _,row in ipairs(P.rows) do
      row.tell:Hide();row.hit:Hide()
      for _,t in ipairs(row) do t:Hide() end
    end
    ns.ShowRaidPlan(P,rows)
  elseif type(P.plan)=="table" then P.plan:Hide() end
  local filtered, counts={}, {}
  for _,r in ipairs(rows) do
    local flags=ns.RCFlags(r)
    for i=1,#labels do if flags[i] then counts[i]=(counts[i] or 0)+1 end end
    if flags[P.filter] then filtered[#filtered+1]=r end
  end
  for i,b in ipairs(P.tabs) do
    b.tx:SetText((P.filter==i and "|cffffd180" or "|cffdddddd")..tr(labels[i][1],labels[i][2]).." "..(counts[i] or 0).."|r")
  end
  P.auto.tx:SetText(ns.db.ui and ns.db.ui.rcManual and "Manual" or "Auto · 30 s")
  rows=P.planning and {} or filtered
  for i = 1, ROWS do
    local row, r = P.rows[i], rows[i]
    row.guid=r and r.guid
    row.data=r
    if r then row.hit:Show() else row.hit:Hide() end
    if r and r.guid~=ns.Me() and (not r.a or #r.bad>0) then row.tell:Show() else row.tell:Hide() end
    for _, fs in ipairs(row) do fs:SetText(""); if r then fs:Show() end end
    if r then
      row[1]:SetText(ns.CharacterText(ns.S, r.guid, r.name, r.class))
      local a = r.a
      if not a then
        row[2]:SetText("|cff808080" .. (ns.lang == "en" and "Waiting" or "Sin resp.") .. "|r")
      else
        row[2]:SetText(cell(a.flask)); row[3]:SetText(cell(a.food))
        row[4]:SetText((a.elNeed > 0 and a.el < a.elNeed and "|cffff4040" or "|cff40ff40") .. a.el .. "/" .. a.elNeed .. "|r")
        row[5]:SetText(cell(a.oil))
        row[6]:SetText(a.potsUnknown and "?" or (a.pots > 0 and "|cffffffff" or "|cffff4040") .. a.pots .. "|r")
        row[7]:SetText(ns.RCEnchantCell(a))
        row[9]:SetText(ns.RCPreview(a))
        row[8]:SetText(a.dur < 0 and "-" or (a.dur < 50 and "|cffff4040" or (a.dur < 60 and "|cffffa040" or "|cff40ff40")) .. a.dur .. "%|r")
      end
    end
  end
  local h = 58 + (math.max(1, #rows) + 1) * ROW_H + 40
  if P.planning then h=548 end
  P:SetHeight(h)
  if P.SetScale and UIParent and UIParent.GetHeight then
    local height=UIParent:GetHeight()
    local width=UIParent:GetWidth()
    if height and height>0 then P:SetScale(math.min(1,(height-24)/h,width and (width-24)/WIDTH or 1)) end
  end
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
