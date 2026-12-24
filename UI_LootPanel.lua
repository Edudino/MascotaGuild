-- Guild Helper - ventanita de reparto del maestro despojador (Botin.lua), con el estilo del panel de tiradas:
-- tarjeta del objeto (icono, franja y nombre del color de su calidad, tooltip), quien lo reservo y las tiradas
-- ordenadas con el boton Dar. Sin tirada en curso y con el cuerpo abierto, lista el botin con el boton Tirar.
-- Solo la ve un oficial que es maestro despojador. Se mueve arrastrando y recuerda la posicion (ns.db.ui.lootPos).
local ADDON, ns = ...
local L = ns.L

local W, ROW, MAXROWS = 416, 23, 10
local WHITE = "Interface\\Buttons\\WHITE8X8"
local P, rows, closedKey

local function safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g, h, i, j = pcall(fn, ...)
  if ok then return a, b, c, d, e, f, g, h, i, j end
end

local function itemInfo(id, link)
  local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local name, ilink, q, _, _, _, _, _, _, icon = safe(gi, link or id)
  if not icon then icon = safe(C_Item and C_Item.GetItemIconByID, id) or safe(GetItemIcon, id) end
  local r, g, b = 1, 1, 1
  if q then
    local cr, cg, cb = safe(C_Item and C_Item.GetItemQualityColor, q)
    if not cr then cr, cg, cb = safe(GetItemQualityColor, q) end
    if cr then r, g, b = cr, cg, cb end
  end
  return name or ns.ItemName(id) or ("#" .. id), ilink or link, icon or 134400, r, g, b
end

local function tip(owner, id, link)
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if link and string.find(link, "item:", 1, true) then pcall(GameTooltip.SetHyperlink, GameTooltip, link)
  else pcall(GameTooltip.SetItemByID, GameTooltip, id) end
  GameTooltip:Show()
  ns.LootTipLeft(owner)
end

local function savePos()
  local point, _, relPoint, x, y = P:GetPoint()
  ns.db.ui.lootPos = { point, relPoint, x, y }
end
local function restorePos()
  local p = ns.db and ns.db.ui and ns.db.ui.lootPos
  P:ClearAllPoints()
  local ok = type(p) == "table" and p[1] and pcall(P.SetPoint, P, p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
  if not ok then P:ClearAllPoints(); P:SetPoint("CENTER", UIParent, "CENTER", 360, 80) end
end

local function button(parent, text, w, fn)
  local b = ns.UIK.button(parent, w, 19, text, "ghost")
  b:SetScript("OnClick", fn)

  return b
end

-- una fila: icono pequeno opcional, texto y un boton a la derecha
local function row(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Frame", nil, P)
  r:SetSize(W - 16, ROW)
  r.shade = r:CreateTexture(nil, "BACKGROUND")
  r.shade:SetAllPoints(r); r.shade:SetTexture(WHITE)
  r.shade:SetVertexColor(0.55,0.72,0.95,i % 2 == 0 and 0.07 or 0.02)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
  r.txt = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  if r.txt.SetWordWrap then r.txt:SetWordWrap(false) end
  r.txt:SetJustifyH("LEFT")
  r.btn = button(r, "", 88, function(self) if self.fn then self.fn() end end)
  r.btn:SetPoint("RIGHT", r, "RIGHT", 0, 0)
  r.txt:SetPoint("RIGHT", r.btn, "LEFT", -4, 0)
  if r.EnableMouse then r:EnableMouse(true) end
  r:SetScript("OnMouseUp",function(self,mouse)
    if self.itemId then ns.ChatItemClick(self.itemId,self.link,mouse) end
  end)
  r:SetScript("OnEnter", function(self) if self.itemId then tip(self, self.itemId, self.link)
    elseif self.reason and GameTooltip then
      GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
      GameTooltip:SetText(self.reason)
      if ns.LootRoll and ns.LootRoll.legacy then
        GameTooltip:AddLine(ns.lang=="en" and "Legacy · 2 SR > SR > Main > Off" or "Anterior · 2 SR > SR > Principal > Secundaria")
      else
        GameTooltip:AddLine(ns.lang=="en" and "SR > Main > Off" or "SR > Principal > Secundaria")
        GameTooltip:AddLine(ns.lang=="en" and "Double SR · Best of two" or "Doble SR · Cuenta el mayor de dos dados")
      end
      GameTooltip:AddLine(ns.lang=="en" and "Fewer +1, then higher roll" or "Menos +1 y después mayor tirada")
      GameTooltip:Show()
    end end)
  r:SetScript("OnLeave", function() ns.LootTipDone() end)
  rows[i] = r
  return r
end

local function build()
  if P then return end
  P = CreateFrame("Frame", "MascotaGuildLootPanel", UIParent, "BackdropTemplate")
  P:SetSize(W, 120)
  if P.SetFrameStrata then P:SetFrameStrata("HIGH") end
  P:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  P:SetBackdropColor(0.05, 0.09, 0.13, 0.97)
  P:SetBackdropBorderColor(0.35, 0.35, 0.4, 1)
  P:SetMovable(true); P:EnableMouse(true); P:SetClampedToScreen(true)
  P:RegisterForDrag("LeftButton")
  P:SetScript("OnDragStart", function(self) self:StartMoving() end)
  P:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
  P.title = P:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  P.title:SetPoint("TOPLEFT", P, "TOPLEFT", 8, -6)
  P.clock = P:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  P.clock:SetPoint("TOPRIGHT", P, "TOPRIGHT", -53, -7)
  P:SetScript("OnUpdate", function(self)
    local r = ns.LootRoll
    if not r or r ~= self.key or not r.deadline or r.pending or r.delivery or r.ended then return end
    local left = math.max(0, math.ceil(r.deadline - GetTime()))
    if left == self.lastSecond then return end
    self.lastSecond = left
    self.clock:SetText((r.tie and ("/roll " .. r.tie.hi .. "  ") or "") .. left .. "s")
    if left == 0 then self.announce:Hide() end
  end)
  P.close = ns.LootControl(P, "x", function() closedKey = P.key; P:Hide() end)
  P.close:SetPoint("TOPRIGHT", P, "TOPRIGHT", -4, -3)
  P.toggle = ns.LootControl(P, "-", function()
    P.mini = not P.mini
    ns.LootPanelPaint()
  end)
  P.toggle:SetPoint("RIGHT", P.close, "LEFT", -3, 0)
  P.title:SetWidth(W - 158); P.title:SetJustifyH("LEFT")
  if P.title.SetWordWrap then P.title:SetWordWrap(false) end
  -- tarjeta del objeto (tirada en curso)
  P.card = CreateFrame("Frame", nil, P, "BackdropTemplate")
  P.card:SetPoint("TOPLEFT", P, "TOPLEFT", 6, -22); P.card:SetSize(W - 12, 46)
  P.card:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  P.card:SetBackdropColor(0.09, 0.14, 0.19, 1)
  P.card.stripe = P.card:CreateTexture(nil, "ARTWORK"); P.card.stripe:SetTexture(WHITE)
  P.card.stripe:SetPoint("TOPLEFT", P.card, "TOPLEFT", 1, -1); P.card.stripe:SetPoint("BOTTOMLEFT", P.card, "BOTTOMLEFT", 1, 1)
  P.card.stripe:SetWidth(3)
  P.card.icon = P.card:CreateTexture(nil, "ARTWORK"); P.card.icon:SetSize(32, 32)
  P.card.icon:SetPoint("LEFT", P.card, "LEFT", 9, 0)
  P.card.name = P.card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  P.card.name:SetPoint("TOPLEFT", P.card.icon, "TOPRIGHT", 7, -1); P.card.name:SetPoint("RIGHT", P.card, "RIGHT", -6, 0)
  P.card.name:SetJustifyH("LEFT")
  P.card.sr = P.card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  P.card.sr:SetPoint("BOTTOMLEFT", P.card.icon, "BOTTOMRIGHT", 7, 1); P.card.sr:SetPoint("RIGHT", P.card, "RIGHT", -6, 0)
  if P.card.sr.SetWordWrap then P.card.sr:SetWordWrap(false); P.card.name:SetWordWrap(false) end
  P.card.sr:SetJustifyH("LEFT")
  if P.card.EnableMouse then P.card:EnableMouse(true) end
  P.card:SetScript("OnMouseUp",function(self,mouse)
    if self.itemId then ns.ChatItemClick(self.itemId,self.link,mouse) end
  end)
  P.card:SetScript("OnEnter", function(self) if self.itemId then tip(self, self.itemId, self.link) end end)
  P.card:SetScript("OnLeave", function() ns.LootTipDone() end)
  P.card:RegisterForDrag("LeftButton")
  P.card:SetScript("OnDragStart", function() P:StartMoving() end)
  P.card:SetScript("OnDragStop", function() P:StopMovingOrSizing(); savePos() end)
  P.announce = button(P, L("Anunciar"), 80, function() ns.LootAnnounce() end)
  P.announce:SetKind("primary")
  P.cancel = button(P, L("Cancelar"), 80, function() ns.LootCancelRoll(); ns.LootPanelPaint() end)
  P.tie = button(P, L("Desempate"), 108, function() ns.LootTieRound(P.key) end)
  P.tie:SetPoint("LEFT", P.cancel, "RIGHT", 6, 0)
  P.recover = button(P, L("Confirmar"), 120, function()
    local r = P.recover.roll
    if not ns.CanRecoverLoot(r) then ns.LootPanelPaint(); return end
    if not r.armed or GetTime() > r.armed then
      r.armed = GetTime() + 10
      ns.Print(L("Comprueba la entrega y el historial antes de confirmar."))
      ns.LootPanelPaint()
      C_Timer.After(10, function() if ns.LootRoll == r then r.armed = nil; ns.LootPanelPaint() end end)
    else
      ns.RecoverLoot(r)
    end
  end)
  P.more = P:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  rows = {}
  restorePos()
end

local KIND = { sr2 = "SR x2", sr = "SR", ms = "Principal", os = "Secundaria" }

function ns.LootPanelShown() return P ~= nil and P:IsShown() end

function ns.LootPanelPaint()
  local roll = ns.LootRoll
  local corpse = not roll and ns.lootWindowOpen and ns.LootWindowItems() or {}
  local watch = roll ~= nil and roll.watch
  local can = (watch and ns.IsGuildGroup()) or
    (ns.AmOfficer() and ns.IsGuildGroup() and (roll ~= nil or (#corpse > 0 and ns.AmMasterLooter())))
  if not can then if P then P:Hide() end return end
  build()
  local key = roll or ns.lootWindowOpen
  if closedKey and closedKey == key then P:Hide() return end
  closedKey = nil
  if P.key ~= key then P.mini = false end
  P.key = key
  P.toggle.tx:SetText(P.mini and "+" or "-")
  P.tie:Hide()
  P.lastSecond = nil
  P.clock:SetText("")
  local y = -24
  P.recover:Hide()
  P.recover.roll = nil
  if P.mini then
    P.title:SetText(roll and itemInfo(roll.id, roll.link) or (L("Botín del cuerpo") .. " (" .. #corpse .. ")"))
    P.card:Hide(); P.announce:Hide(); P.cancel:Hide(); P.more:Hide()
    for _, row in ipairs(rows) do row:Hide() end
    P:SetHeight(26); P:Show()
    return
  end
  local n = 0
  local function nextRow()
    n = n + 1
    local r = row(n)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", P, "TOPLEFT", 8, y)
    y = y - ROW
    r.btn:SetKind("ghost")
    r:Show()
    return r
  end
  if roll then
    P.title:SetText(watch and (roll.ended and L("Tirada cerrada") or L("Tiradas")) or L("Reparto"))
    local name, link, icon, cr, cg, cb = itemInfo(roll.id, roll.link)
    P.card:Show()
    P.card.itemId, P.card.link = roll.id, link
    P.card.icon:SetTexture(icon)
    P.card.stripe:SetVertexColor(cr, cg, cb, 1)
    P.card:SetBackdropBorderColor(cr * 0.6, cg * 0.6, cb * 0.6, 1)
    P.card.name:SetText(name); P.card.name:SetTextColor(cr, cg, cb)
    local res = roll.reserves or ns.ReservedBy(roll.id, roll.inst)
    local names = {}
    for _, e in ipairs(res) do names[#names + 1] = ns.CharacterText(ns.S, e.ch, ns.Short(e.ch)) .. (e.n > 1 and " x2" or "") end
    P.card.sr:SetText(#names > 0 and ("SR: " .. table.concat(names, ", ")) or L("Sin reservas: principal /roll, secundaria /roll 99"))
    y = -72
    if watch then
      P.announce:Hide(); P.cancel:Hide()
      if ns.CanRecoverLoot(roll) then
        P.card.sr:SetText(L("Verificar entrega a ") .. ns.CharacterText(ns.S, roll.pending.guid, roll.pending.name) .. " (" .. roll.pending.kind .. ")")
        P.recover.roll = roll
        P.recover:SetLabel(roll.armed and L("Confirmar") or L("Revisar entrega"))
        P.recover:ClearAllPoints(); P.recover:SetPoint("TOPLEFT", P, "TOPLEFT", 8, y); P.recover:Show()
        y = y - 24
      end
    else
      P.announce:ClearAllPoints(); P.announce:SetPoint("TOPLEFT", P, "TOPLEFT", 8, y); P.announce:Show()
      P.cancel:ClearAllPoints(); P.cancel:SetPoint("LEFT", P.announce, "RIGHT", 6, 0); P.cancel:Show()
      y = y - 24
    end
    local list = ns.LootSortedRolls()
    local waiting = ns.LootAwaitingSecond(roll)
    local detached = ns.LootDetachedHint(roll)
    local blocked = not roll.delivery and (detached or waiting or ns.LootTieWaiting(roll) or #ns.LootTied(list) > 1)
    if not watch then
      if roll.delivery or roll.tie or (roll.deadline and GetTime() >= roll.deadline) then P.announce:Hide() end
      if detached then
        P.announce:Hide()
        P.card.sr:SetText("|cffffd100" .. detached .. "|r")
        P.cancel:ClearAllPoints(); P.cancel:SetPoint("TOPLEFT", P, "TOPLEFT", 8, y+24)
      elseif blocked and not waiting and not ns.LootTieWaiting(roll) then P.tie:Show() end
      if roll.delivery then P.title:SetText(L("Pendiente de confirmar")) end
    end
    if #list == 0 then
      local r = nextRow(); r.reason=nil
      r.itemId = nil; r.icon:Hide(); r.btn:Hide()
      r.txt:ClearAllPoints(); r.txt:SetPoint("LEFT", r, "LEFT", 0, 0); r.txt:SetPoint("RIGHT", r, "RIGHT", 0, 0)
      r.txt:SetText("|cff9d9d9d" .. L("Esperando tiradas...") .. "|r")
    end
    local pinned
    if roll.delivery then
      for i = MAXROWS + 1, #list do
        if list[i].guid == roll.delivery.guid then pinned = i; break end
      end
    end
    for pos = 1, math.min(MAXROWS, #list) do
      local i = pos == MAXROWS and pinned or pos
      local e = list[i]
      local r = nextRow(); r.reason=nil
      r.itemId = nil; r.icon:Hide()
      r.txt:ClearAllPoints(); r.txt:SetPoint("LEFT", r, "LEFT", 0, 0); r.txt:SetPoint("RIGHT", r.btn, "LEFT", -4, 0)
      local col = (i == 1 and not blocked) and "|cff40ff40" or "|cffffffff"
      local result = ns.LootDice(e)
      if roll.tie and e.scores then
        local latest = e.scores[roll.tie.round]
        if latest or roll.tie.waiting[e.guid] then result = result .. ">" .. (latest or "-") end
      end
      r.reason=e.name.." · "..ns.PriorityReason(e,list[2])
      if i>1 then r.reason=(ns.lang=="en" and "Behind " or "Por detrás de ")..list[i-1].name.." · "..ns.PriorityReason(list[i-1],e) end
      if e.first then r.reason=r.reason.." · "..result end
      r.txt:SetText(col .. i .. ". |r" .. ns.CharacterText(ns.S, e.guid, e.name, e.class) .. "  |cffffd100" .. result .. "|r  |cff9d9d9d" .. L(KIND[e.kind] or e.kind) ..
        "  |cff66ccff+1: " .. e.plus .. "|r" .. (e.again and ("|r  |cffff4040" .. L("(otra vez)")) or "") .. "|r")
      local delivery = roll.delivery
      if watch or blocked or (roll.tie and not delivery and i ~= 1) or (delivery and delivery.guid ~= e.guid) then r.btn:Hide()
      else r.btn:SetLabel(delivery and L("Confirmar") or L("Dar")); r.btn:Show() end
      r.btn:SetKind((delivery or i == 1) and "primary" or "ghost")
      r.btn.fn = function()
        if ns.LootRoll ~= roll then return end
        local ok, a
        if delivery then ok, a = ns.LootConfirm(roll) else ok, a = ns.LootGive(e.guid, e.kind) end
        if not ok then ns.Print(a) end
        ns.LootPanelPaint()
      end
    end
    if #list > MAXROWS then
      P.more:ClearAllPoints(); P.more:SetPoint("TOPLEFT", P, "TOPLEFT", 8, y - 2)
      P.more:SetText("+" .. (#list - MAXROWS)); P.more:Show()
      y = y - 16
    else P.more:Hide() end
    for i, it in ipairs(ns.LootQueue()) do
      local r = nextRow(); r.reason=nil
      r.itemId, r.link = it.id, it.link
      r.icon:Hide()
      r.txt:ClearAllPoints(); r.txt:SetPoint("LEFT", r, "LEFT", 0, 0); r.txt:SetPoint("RIGHT", r.btn, "LEFT", -4, 0)
      r.txt:SetText(L("Cola") .. " " .. i .. " · " .. it.link)
      r.btn:SetLabel(L("Priorizar")); r.btn:Show()
      r.btn.fn = function() ns.LootPrioritize(roll, it) end
    end
  else
    P.title:SetText(L("Botín del cuerpo") .. " (" .. #corpse .. ")")
    P.card:Hide(); P.announce:Hide(); P.cancel:Hide(); P.more:Hide()
    local inst = ns.LootCurrentRaid()
    for _, it in ipairs(corpse) do
      local r = nextRow(); r.reason=nil
      local name, link, icon, cr, cg, cb = itemInfo(it.id, it.link)
      r.itemId, r.link = it.id, link
      r.icon:SetTexture(icon); r.icon:Show()
      r.txt:ClearAllPoints(); r.txt:SetPoint("LEFT", r.icon, "RIGHT", 4, 0); r.txt:SetPoint("RIGHT", r.btn, "LEFT", -4, 0)
      local res = ns.ReservedBy(it.id, inst)
      local hex = string.format("|cff%02x%02x%02x", math.floor(cr * 255), math.floor(cg * 255), math.floor(cb * 255))
      r.txt:SetText(hex .. name .. "|r" .. (#res > 0 and ("  |cff9d9d9d" .. #res .. " SR|r") or ""))
      r.btn:SetLabel(L("Tirar")); r.btn:Show()
      r.btn.fn = function() ns.LootStartItem(inst, it) end
    end
  end
  for i = n + 1, #rows do rows[i]:Hide() end
  P:SetHeight(-y + 8)
  P:Show()
end
