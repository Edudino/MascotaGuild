-- Guild Helper - ventanita para tirar los dados cuando el maestro despojador empieza una tirada (Botin.lua)
-- Tarjeta moderna: icono, franja y nombre del color de la calidad del objeto (con tooltip), si tienes reserva o
-- quien la tiene, barra de tiempo y tres botones: Principal (/roll), Secundaria (/roll 99) y Pasar.
-- Opcion ns.db.ui.rollPopup (activada de serie; false la apaga). Se mueve arrastrando (ns.db.ui.rollPopupPos).
local ADDON, ns = ...
local L = ns.L

local W, H = 330, 136
local WHITE = "Interface\\Buttons\\WHITE8X8"
local P, cur

local function safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g, h, i, j = pcall(fn, ...)
  if ok then return a, b, c, d, e, f, g, h, i, j end
end

function ns.RollPopupOn() return not (ns.db and ns.db.ui and ns.db.ui.rollPopup == false) end

local function itemInfo(id)
  local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local name, link, q, _, _, _, _, _, _, icon = safe(gi, id)
  if not icon then icon = safe(C_Item and C_Item.GetItemIconByID, id) or safe(GetItemIcon, id) end
  local r, g, b = 0.64, 0.21, 0.93
  if q then
    local cr, cg, cb = safe(C_Item and C_Item.GetItemQualityColor, q)
    if not cr then cr, cg, cb = safe(GetItemQualityColor, q) end
    if cr then r, g, b = cr, cg, cb end
  end
  return name or ns.ItemName(id) or ("#" .. id), link, icon or 134400, r, g, b
end

local function savePos()
  local point, _, relPoint, x, y = P:GetPoint()
  ns.db.ui.rollPopupPos = { point, relPoint, x, y }
end
local function restorePos()
  local p = ns.db and ns.db.ui and ns.db.ui.rollPopupPos
  P:ClearAllPoints()
  local ok = type(p) == "table" and p[1] and pcall(P.SetPoint, P, p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
  if not ok then P:ClearAllPoints(); P:SetPoint("CENTER", UIParent, "CENTER", 0, 160) end
end

-- boton moderno: fondo oscuro, borde fino, icono y texto; se ilumina al pasar el raton
local function modernButton(parent, icon, text, r, g, b, fn)
  if ns.FancyButton then return ns.FancyButton(parent, (W - 24) / 3, 30, icon, text, r, g, b, fn) end
  local bt = CreateFrame("Button", nil, parent, "BackdropTemplate")
  bt:SetSize((W - 24) / 3, 30)
  bt:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  bt:SetBackdropColor(0.10, 0.10, 0.13, 1)
  bt:SetBackdropBorderColor(r * 0.7, g * 0.7, b * 0.7, 1)
  bt.ic = bt:CreateTexture(nil, "ARTWORK"); bt.ic:SetSize(20, 20); bt.ic:SetPoint("LEFT", bt, "LEFT", 8, 0)
  bt.ic:SetTexture(icon)
  bt.tx = bt:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bt.tx:SetPoint("LEFT", bt.ic, "RIGHT", 5, 0); bt.tx:SetText(text)
  bt.tx:SetTextColor(r, g, b)
  bt:SetScript("OnEnter", function(self) self:SetBackdropColor(r * 0.25, g * 0.25, b * 0.25, 1) end)
  bt:SetScript("OnLeave", function(self) self:SetBackdropColor(0.10, 0.10, 0.13, 1) end)
  bt:SetScript("OnClick", fn)
  return bt
end

local function build()
  if P then return end
  P = CreateFrame("Frame", "MascotaGuildRollPopup", UIParent, "BackdropTemplate")
  P:SetSize(W, H)
  if P.SetFrameStrata then P:SetFrameStrata("DIALOG") end
  P:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  P:SetBackdropColor(0.05, 0.09, 0.13, 0.97)
  P:SetMovable(true); P:EnableMouse(true); P:SetClampedToScreen(true)
  P:RegisterForDrag("LeftButton")
  P:SetScript("OnDragStart", function(self) self:StartMoving() end)
  P:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
  P.stripe = P:CreateTexture(nil, "ARTWORK"); P.stripe:SetTexture(WHITE)
  P.stripe:SetPoint("TOPLEFT", P, "TOPLEFT", 1, -1); P.stripe:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 1, 1); P.stripe:SetWidth(3)
  P.head = P:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  P.head:SetPoint("TOPLEFT", P, "TOPLEFT", 12, -7)
  P.restore=ns.LootControl(UIParent,ns.lang=="en" and "Reopen dice" or "Recuperar dados",function()
    P.restore:Hide()
    if cur and not cur.done and cur.ends>GetTime() and ns.RollPopupOn() then
      cur.hidden=nil;cur.mini=nil;ns.RollPopupPaint()
    end
  end)
  P.restore:SetSize(174,24);P.restore:SetPoint("TOP",P,"TOP",0,0)
  P.restore:SetClampedToScreen(true)
  P.restore:SetScript("OnUpdate",function(self)
    if not cur or cur.done or cur.ends<=GetTime() then self:Hide() end
  end)
  P.restore:Hide()
  P.close = ns.LootControl(P, "x", function()
    P:Hide()
    if cur and not cur.done and cur.ends>GetTime() then cur.hidden=true; P.restore:Show() else cur=nil end
  end)
  P.close:SetPoint("TOPRIGHT", P, "TOPRIGHT", -4, -3)
  P.toggle = ns.LootControl(P, "-", function()
    if cur then cur.mini = not cur.mini; ns.RollPopupPaint() end
  end)
  P.toggle:SetPoint("RIGHT", P.close, "LEFT", -3, 0)
  P.clock = P:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  P.clock:SetPoint("RIGHT", P.toggle, "LEFT", -8, 0)
  P.head:SetWidth(W - 110); P.head:SetJustifyH("LEFT")
  if P.head.SetWordWrap then P.head:SetWordWrap(false) end
  P.iconBtn = CreateFrame("Button", nil, P)
  P.iconBtn:SetSize(36, 36); P.iconBtn:SetPoint("TOPLEFT", P, "TOPLEFT", 12, -24)
  P.icon = P.iconBtn:CreateTexture(nil, "ARTWORK"); P.icon:SetAllPoints()
  P.name = P:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  P.name:SetPoint("TOPLEFT", P.iconBtn, "TOPRIGHT", 8, -1); P.name:SetPoint("RIGHT", P, "RIGHT", -10, 0)
  P.name:SetJustifyH("LEFT")
  P.sub = P:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  P.sub:SetPoint("BOTTOMLEFT", P.iconBtn, "BOTTOMRIGHT", 8, 1); P.sub:SetPoint("RIGHT", P, "RIGHT", -10, 0)
  P.sub:SetJustifyH("LEFT")
  P.hint=P:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
  P.hint:SetPoint("TOPLEFT",P.iconBtn,"BOTTOMLEFT",0,-4)
  P.hint:SetWidth(W-26); P.hint:SetJustifyH("LEFT")
  if P.hint.SetWordWrap then P.hint:SetWordWrap(false) end
  local function tip(self)
    if not cur or not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if cur.link then pcall(GameTooltip.SetHyperlink, GameTooltip, cur.link) else pcall(GameTooltip.SetItemByID, GameTooltip, cur.id) end
    GameTooltip:Show()
    ns.LootTipLeft(self)
  end
  P.iconBtn:SetScript("OnEnter", tip)
  P.iconBtn:SetScript("OnLeave", function() ns.LootTipDone() end)
  local function share(_,mouse)
    if cur then ns.ChatItemClick(cur.id,cur.link,mouse) end
  end
  P.iconBtn:SetScript("OnClick",share)
  P:SetScript("OnMouseUp",share)
  -- barra de tiempo
  P.barBg = P:CreateTexture(nil, "BACKGROUND", nil, 1); P.barBg:SetTexture(WHITE); P.barBg:SetVertexColor(0.15, 0.15, 0.18, 1)
  P.barBg:SetPoint("TOPLEFT", P.iconBtn, "BOTTOMLEFT", 0, -26); P.barBg:SetPoint("RIGHT", P, "RIGHT", -12, 0); P.barBg:SetHeight(4)
  P.bar = P:CreateTexture(nil, "ARTWORK"); P.bar:SetTexture(WHITE)
  P.bar:SetPoint("TOPLEFT", P.barBg, "TOPLEFT", 0, 0); P.bar:SetHeight(4)
  -- botones
  local function roll(hi, label) -- (la barra dura lo que diga quien reparte: ns.LOOT_ROLL_SECS)
    return function()
      if not cur or cur.done or GetTime() >= cur.ends then return end
      local card, r = cur, ns.LootRoll
      if r and (r.token ~= card.token or r.id ~= card.id or r.ended or r.pending or r.delivery or r.tie
          or (r.watch and r.from ~= card.from) or (r.deadline and GetTime() >= r.deadline)) then return end
      local previous = r and r.rolls[ns.Me()]
      local double = hi == 100 and card.double
      -- Si ya llegó un /roll manual, solo completar el dado que falta.
      local remaining = double and 2 or 1
      if previous then
        remaining = double and previous.first and not previous.second and 1 or 0
        label = previous.hi == 99 and "os" or "ms"
      end
      card.done = label
      for i=1,remaining do
        if cur ~= card or ns.LootRoll ~= r or GetTime() >= card.ends or (r and (r.tie or r.ended or r.pending or r.delivery)) then return end
        if not ns.DoRoll(hi) then
          if i == 1 then
            card.done = nil
            ns.Print(ns.lang == "en" and "Roll failed. Try again." or "No se pudo tirar. Vuelve a intentarlo.")
            return
          end
          card.partial = true
          break
        end
      end
      ns.RollPopupPaint()
    end
  end
  P.bMain = modernButton(P, "Interface\\Buttons\\UI-GroupLoot-Dice-Up", L("Principal"), 0.25, 0.85, 0.35, roll(100, "ms"))
  P.bOff = modernButton(P, "Interface\\Buttons\\UI-GroupLoot-Coin-Up", L("Secundaria"), 1, 0.82, 0.2, roll(99, "os"))
  P.bPass = modernButton(P, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", L("Pasar"), 0.75, 0.75, 0.78, function()
    if cur then cur.done = "pass" end
    P:Hide()
  end)
  P.bMain:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 8, 8)
  P.bOff:SetPoint("LEFT", P.bMain, "RIGHT", 4, 0)
  P.bPass:SetPoint("LEFT", P.bOff, "RIGHT", 4, 0)
  P.doneTxt = P:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  P.doneTxt:SetPoint("BOTTOM", P, "BOTTOM", 0, 16)
  P:SetScript("OnUpdate", function()
    if not cur then return end
    local left = cur.ends - GetTime()
    if left <= 0 then P:Hide(); return end
    local seconds = math.ceil(left)
    if seconds ~= cur.second then cur.second = seconds; P.clock:SetText(seconds .. "s") end
    P.bar:SetWidth(math.max(1, (P.barBg:GetWidth() or (W - 60)) * left / cur.secs))
  end)
  restorePos()
end

function ns.RollPopupShown() return P ~= nil and P:IsShown() end

function ns.RollPopupPaint()
  if not cur or cur.hidden then return end
  build()
  local name, link, icon, r, g, b = itemInfo(cur.id)
  cur.link = link
  P.stripe:SetVertexColor(r, g, b, 1)
  P:SetBackdropBorderColor(r * 0.55, g * 0.55, b * 0.55, 1)
  P.bar:SetVertexColor(r, g, b, 1)
  P.icon:SetTexture(icon)
  P.name:SetText(name); P.name:SetTextColor(r, g, b)
  P.head:SetText(L("Tirada de ") .. (ns.StripRealm(cur.from) or "?"))
  -- tu reserva, o quien la tiene
  local res = cur.reserves or ns.ReservedBy(cur.id, cur.inst and cur.inst > 0 and cur.inst or nil)
  local mine, names = nil, {}
  for _, e in ipairs(res) do
    if e.ch == ns.Me() then mine = e.n end
    names[#names + 1] = ns.CharacterText(ns.S, e.ch, ns.Short(e.ch)) .. (e.n > 1 and " x2" or "")
  end
  cur.double = mine == 2 and not cur.legacy
  if cur.double then
    P.sub:SetText(ns.lang=="en" and "|cff40ff40Double SR · Main rolls twice, best counts|r" or "|cff40ff40Doble SR · Principal tira dos dados|r")
  elseif mine then
    P.sub:SetText("|cff40ff40" .. (mine > 1 and L("Tienes reserva doble: tira Principal") or L("Tienes reserva: tira Principal")) .. "|r")
  elseif #names > 0 then
    P.sub:SetText("|cff9d9d9dSR: |r" .. table.concat(names, ", "))
  else
    P.sub:SetText("|cff9d9d9d" .. L("Sin reservas") .. "|r")
  end
  local ok,hint=pcall(ns.LootHint,cur.id,cur.inst,res)
  P.hint:SetText(ok and hint or "")
  if cur.mini then P.hint:Hide() else P.hint:Show() end
  P.restore:Hide()
  local done = cur.done
  P.bMain:SetShown(not done); P.bOff:SetShown(not done); P.bPass:SetShown(not done)
  if done == "ms" and cur.double then
    local text=ns.lang=="en" and "Main ×2 · Best roll counts" or "Principal ×2 · Cuenta el mayor"
    if cur.partial then text=ns.lang=="en" and "Second roll failed · Use /roll" or "Falta el segundo dado · Usa /roll" end
    P.doneTxt:SetText("|cff40ff40"..text.."|r"); P.doneTxt:Show()
  elseif done == "ms" then P.doneTxt:SetText("|cff40ff40" .. L("Has tirado Principal") .. "|r"); P.doneTxt:Show()
  elseif done == "os" then P.doneTxt:SetText("|cffffd100" .. L("Has tirado Secundaria") .. "|r"); P.doneTxt:Show()
  else P.doneTxt:Hide() end
  if P.name.SetWordWrap then P.name:SetWordWrap(false); P.sub:SetWordWrap(false) end
  P:SetHeight(cur.mini and 42 or H)
  P.toggle.tx:SetText(cur.mini and "+" or "-")
  P.iconBtn:SetShown(not cur.mini); P.name:SetShown(not cur.mini); P.sub:SetShown(not cur.mini)
  P.barBg:ClearAllPoints()
  if cur.mini then
    P.head:SetText(name); P.head:SetTextColor(r,g,b)
    P.bMain:Hide(); P.bOff:Hide(); P.bPass:Hide(); P.doneTxt:Hide()
    P.barBg:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 12, 7)
  else
    P.head:SetTextColor(0.78,0.83,0.9)
    P.barBg:SetPoint("TOPLEFT", P.iconBtn, "BOTTOMLEFT", 0, -26)
  end
  P.barBg:SetPoint("RIGHT", P, "RIGHT", -12, 0)
  P:Show()
end

function ns.RollPopupShow(info)
  if not ns.RollPopupOn() then return end
  info.secs = math.max(1, tonumber(info.secs) or 60)
  info.ends = GetTime() + info.secs
  cur = info
  ns.RollPopupPaint()
  if ns.Sfx then pcall(ns.Sfx, "click") end
end

function ns.RollPopupEnd(token, sender)
  if cur and (not sender or cur.from == sender) and (token == nil or cur.token == token) then
    cur = nil
    if P then P:Hide(); P.restore:Hide() end
  end
end
