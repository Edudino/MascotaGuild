-- Guild Helper - ventanas propias de tirada de botin en grupo (Necesidad / Codicia / Pasar) en lugar de las del juego.
--  * Una tarjeta por objeto (START_LOOT_ROLL): icono, nombre con su color, barra de tiempo y botones modernos.
--  * Como mucho ns.GL_MAX_OPEN (3) desplegadas a la vez; las demas salen minimizadas (una fila con icono, nombre y
--    tiempo). Boton "+" junto a la X para desplegar una y "-" para minimizarla. Al acabar una desplegada se despliega
--    la siguiente minimizada.
--  * La X solo cierra la tarjeta (sin tirar: al acabar el tiempo el juego cuenta como Pasar).
--  * Las ventanas del juego (GroupLootFrame1..4) se esconden mientras la opcion este activada; la confirmacion de
--    "se liga al recogerlo" sigue siendo la del juego.
--  Opcion ns.db.ui.groupLoot (de serie activada; false deja las del juego). Posicion en ns.db.ui.glPos. Prueba 157.
--  ns.FancyButton(parent, w, h, icono, texto, r, g, b, fn) es el boton moderno que usan tambien otras ventanas.
local ADDON, ns = ...
local L = ns.L
local WHITE = "Interface\\Buttons\\WHITE8X8"
ns.GL_MAX_OPEN = 3

local function safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
  if ok then return a, b, c, d, e, f, g, h end
end
local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end

function ns.GroupLootOn() return not (ns.db and ns.db.ui and ns.db.ui.groupLoot == false) end

---------------------------------------------------------------------------
-- Boton moderno: fondo oscuro con degradado, borde fino del color del boton, franja de color a la izquierda,
-- icono y texto. Se ilumina al pasar el raton, se hunde al pulsar y se apaga si no se puede usar.
---------------------------------------------------------------------------
local function grad(tex, r1, g1, b1, a1, r2, g2, b2, a2)
  if CreateColor and tex.SetGradient then
    if pcall(tex.SetGradient, tex, "VERTICAL", CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2)) then return end
  end
  tex:SetColorTexture((r1 + r2) / 2, (g1 + g2) / 2, (b1 + b2) / 2, (a1 + a2) / 2)
end

function ns.FancyButton(parent, w, h, icon, text, r, g, b, fn)
  local bt = CreateFrame("Button", nil, parent, "BackdropTemplate")
  bt:SetSize(w, h)
  if bt.SetBackdrop then
    bt:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    bt:SetBackdropColor(0.07, 0.07, 0.09, 1)
    bt:SetBackdropBorderColor(r * 0.55, g * 0.55, b * 0.55, 1)
  end
  bt.bg = bt:CreateTexture(nil, "BACKGROUND", nil, 1)
  bt.bg:SetPoint("TOPLEFT", bt, "TOPLEFT", 1, -1); bt.bg:SetPoint("BOTTOMRIGHT", bt, "BOTTOMRIGHT", -1, 1)
  bt.bg:SetTexture(WHITE)
  grad(bt.bg, r * 0.10, g * 0.10, b * 0.10, 1, r * 0.22, g * 0.22, b * 0.22, 1)
  bt.accent = bt:CreateTexture(nil, "ARTWORK")
  bt.accent:SetPoint("TOPLEFT", bt, "TOPLEFT", 1, -1); bt.accent:SetPoint("BOTTOMLEFT", bt, "BOTTOMLEFT", 1, 1)
  bt.accent:SetWidth(3); bt.accent:SetColorTexture(r, g, b, 0.9)
  bt.shine = bt:CreateTexture(nil, "ARTWORK")
  bt.shine:SetPoint("TOPLEFT", bt, "TOPLEFT", 1, -1); bt.shine:SetPoint("TOPRIGHT", bt, "TOPRIGHT", -1, -1)
  bt.shine:SetHeight(math.floor(h / 2)); bt.shine:SetTexture(WHITE)
  grad(bt.shine, 1, 1, 1, 0, 1, 1, 1, 0.06)
  bt.ic = bt:CreateTexture(nil, "OVERLAY")
  bt.ic:SetSize(h - 10, h - 10); bt.ic:SetPoint("LEFT", bt, "LEFT", 9, 0)
  if icon then bt.ic:SetTexture(icon) end
  bt.tx = bt:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bt.tx:SetPoint("LEFT", bt.ic, "RIGHT", 5, 0); bt.tx:SetPoint("RIGHT", bt, "RIGHT", -4, 0)
  bt.tx:SetJustifyH("LEFT"); bt.tx:SetText(text); bt.tx:SetTextColor(r, g, b)
  bt.label = bt.tx
  bt.off = false
  bt.col = { r, g, b }
  bt:SetScript("OnEnter", function(self)
    if self.off then return end
    if self.SetBackdropBorderColor then self:SetBackdropBorderColor(r, g, b, 1) end
    grad(self.bg, r * 0.18, g * 0.18, b * 0.18, 1, r * 0.38, g * 0.38, b * 0.38, 1)
    if self.tipText and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tipText, 1, 1, 1, 1, true); GameTooltip:Show()
    end
  end)
  bt:SetScript("OnLeave", function(self)
    if self.SetBackdropBorderColor then self:SetBackdropBorderColor(r * 0.55, g * 0.55, b * 0.55, 1) end
    grad(self.bg, r * 0.10, g * 0.10, b * 0.10, 1, r * 0.22, g * 0.22, b * 0.22, 1)
    if GameTooltip then GameTooltip:Hide() end
  end)
  bt:SetScript("OnMouseDown", function(self) if not self.off then self.ic:SetPoint("LEFT", self, "LEFT", 10, -1) end end)
  bt:SetScript("OnMouseUp", function(self) self.ic:SetPoint("LEFT", self, "LEFT", 9, 0) end)
  bt:SetScript("OnClick", function(self) if not self.off and fn then fn(self) end end)
  bt.fn = function() if not bt.off and fn then fn(bt) end end
  -- apagado: gris y sin efecto (p. ej. no puedes pedir Necesidad de ese objeto)
  function bt:SetUsable(on, why)
    self.off = not on
    self.tipText = (not on) and why or nil
    local k = on and 1 or 0.35
    self.tx:SetTextColor(r * k + (1 - k) * 0.5, g * k + (1 - k) * 0.5, b * k + (1 - k) * 0.5)
    if self.ic.SetDesaturated then self.ic:SetDesaturated(not on) end
    self.accent:SetAlpha(on and 0.9 or 0.25)
  end
  return bt
end

---------------------------------------------------------------------------
-- Tarjetas
---------------------------------------------------------------------------
local W, H_OPEN, H_MIN, GAP = 300, 120, 26, 4
local cards = {}   -- en orden de llegada: { id = rollID, open = bool, frame = Frame }
local pool = {}
local anchor

local QCOL = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 } }

local function savePos()
  local p, _, rp, x, y = anchor:GetPoint()
  ns.db.ui.glPos = { p, rp, x, y }
end

local function buildAnchor()
  if anchor or not CreateFrame or not UIParent then return end
  anchor = CreateFrame("Frame", "MascotaGuildGroupLoot", UIParent)
  anchor:SetSize(W, 16)
  anchor:SetMovable(true); anchor:SetClampedToScreen(true)
  if anchor.EnableMouse then anchor:EnableMouse(false) end -- (solo sirve de ancla: no tapa clics)
  local p = ns.db and ns.db.ui and ns.db.ui.glPos
  local ok = type(p) == "table" and p[1] and pcall(anchor.SetPoint, anchor, p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
  if not ok then anchor:ClearAllPoints(); anchor:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 260) end
end

function ns.LootControl(parent, text, fn)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(18, 18)
  if b.SetBackdrop then
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b:SetBackdropColor(0.125, 0.175, 0.225, 1); b:SetBackdropBorderColor(0.35, 0.35, 0.4, 1)
  end
  b.tx = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  b.tx:SetPoint("CENTER", b, "CENTER", 0, 1); b.tx:SetText(text); b.tx:SetTextColor(0.9, 0.9, 0.9)
  b.label = b.tx
  b:SetScript("OnEnter", function(self) if self.SetBackdropBorderColor then self:SetBackdropBorderColor(0.9, 0.75, 0.3, 1) end end)
  b:SetScript("OnLeave", function(self) if self.SetBackdropBorderColor then self:SetBackdropBorderColor(0.35, 0.35, 0.4, 1) end end)
  b:SetScript("OnClick", fn)
  b.fn = fn
  return b
end

local function cardOf(id) for i, c in ipairs(cards) do if c.id == id then return c, i end end end
local relayout
-- Un cero durante el cambio de mapa no debe borrar el último plazo conocido.
local loading, suspended = false, {}
local RESYNC, CANCEL_WINDOW = 12, 2
local function protected(c, now)
  return loading or (c.guard and now < c.guard)
end
local function timeLeft(id)
  local ms = safe(GetLootRollTimeLeft, id)
  if notSecret(ms) then return tonumber(ms) end
end

local function newFrame()
  local f = table.remove(pool)
  if f then return f end
  f = CreateFrame("Frame", nil, anchor, "BackdropTemplate")
  f:SetSize(W, H_OPEN)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(0.05, 0.09, 0.13, 0.97)
  end
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() anchor:StartMoving() end)
  f:SetScript("OnDragStop", function() anchor:StopMovingOrSizing(); savePos() end)
  f.stripe = f:CreateTexture(nil, "ARTWORK")
  f.stripe:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1); f.stripe:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1); f.stripe:SetWidth(3)
  f.close = ns.LootControl(f, "x", function() if f.card then ns.GLDismiss(f.card.id) end end)
  f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
  f.toggle = ns.LootControl(f, "-", function() if f.card then ns.GLToggle(f.card.id) end end)
  f.toggle:SetPoint("RIGHT", f.close, "LEFT", -3, 0)
  f.iconBtn = CreateFrame("Button", nil, f)
  f.icon = f.iconBtn:CreateTexture(nil, "ARTWORK"); f.icon:SetAllPoints()
  f.iconBtn:SetScript("OnEnter", function(self)
    if f.card and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if not pcall(GameTooltip.SetLootRollItem, GameTooltip, f.card.id) and f.card.link then
        pcall(GameTooltip.SetHyperlink, GameTooltip, f.card.link)
      end
      GameTooltip:Show()
      ns.LootTipLeft(self)
    end
  end)
  f.iconBtn:SetScript("OnLeave", function() ns.LootTipDone() end)
  f.iconBtn:SetScript("OnClick", function(_,mouse)
    if not f.card then return end
    local link=f.card.link or safe(GetLootRollItemLink,f.card.id)
    if not ns.ChatItemClick(nil,link,mouse) and link and HandleModifiedItemClick then pcall(HandleModifiedItemClick,link) end
  end)
  f:SetScript("OnMouseUp",function(_,mouse)
    if f.card then ns.ChatItemClick(nil,f.card.link or safe(GetLootRollItemLink,f.card.id),mouse) end
  end)
  f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.name:SetJustifyH("LEFT"); f.name:SetWordWrap(false)
  f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.sub:SetJustifyH("LEFT")
  f.hint=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
  f.hint:SetPoint("TOPLEFT",f.iconBtn,"BOTTOMLEFT",0,-4)
  f.hint:SetWidth(W-62); f.hint:SetJustifyH("LEFT")
  if f.hint.SetWordWrap then f.hint:SetWordWrap(false) end
  f.time = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.barBg = f:CreateTexture(nil, "ARTWORK"); f.barBg:SetColorTexture(0.15, 0.15, 0.18, 1)
  f.bar = f:CreateTexture(nil, "OVERLAY"); f.bar:SetTexture(WHITE)
  local bw = math.floor((W - 24 - 8) / 3)
  f.bNeed = ns.FancyButton(f, bw, 28, "Interface\\Buttons\\UI-GroupLoot-Dice-Up", L("Necesidad"), 0.30, 0.90, 0.40, function() ns.GLRoll(f.card.id, 1) end)
  f.bGreed = ns.FancyButton(f, bw, 28, "Interface\\Buttons\\UI-GroupLoot-Coin-Up", L("Codicia"), 1, 0.82, 0.25, function() ns.GLRoll(f.card.id, 2) end)
  f.bPass = ns.FancyButton(f, bw, 28, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", L("Pasar"), 0.80, 0.80, 0.85, function() ns.GLRoll(f.card.id, 0) end)
  f:SetScript("OnUpdate", function(self, el)
    self.acc = (self.acc or 0) + (el or 0)
    if self.acc < 0.1 then return end
    self.acc = 0
    local c = self.card
    if not c then return end
    local now = GetTime()
    local left = timeLeft(c.id)
    if left and (left > 0 or not protected(c, now)) then
      local deadline = now + left / 1000
      c.expires = math.min(c.limit or deadline, deadline)
      c.left = math.max(0, c.expires - now)
      c.total = math.max(c.total or 0, c.left)
    elseif c.expires then
      c.left = math.max(0, c.expires - now)
    end
    -- por si el juego no avisa del final (CANCEL_LOOT_ROLL perdido): a los 3 s de acabarse el tiempo se quita sola,
    -- para que no se quede una tarjeta tapando la pantalla
    if ns.GLStale(c, now) then ns.GLEnd(c.id); return end
    local frac = (c.total and c.total > 0 and c.left) and math.max(0, math.min(1, c.left / c.total)) or 0
    self.bar:SetWidth(math.max(1, (self.barW or 1) * frac))
    self.bar:SetVertexColor(frac > 0.5 and 0.3 or 1, frac > 0.25 and 0.85 or 0.3, 0.3, 1)
    self.time:SetText(c.left and string.format("%d s", math.floor(c.left + 0.5)) or "")
  end)
  return f
end

local display
local function lootData(inst)
  local cls=ns.MyClassLevel()
  local sp=tonumber(ns.cdb and ns.cdb.bisSpec) or ns.MySpec() or 1
  local phase=ns.BisPhase()
  local now,me=GetTime(),ns.Me()
  local state,roster=ns.CacheStamp(ns.S),ns.CacheStamp(ns.rosterInfo)
  if display and display.state==state and display.cls==cls and display.spec==sp and
     display.me==me and display.phase==phase and display.inst==inst and display.bis==ns.bisRev and
     display.gear==ns.gearRev and display.roster==roster and now<display.untilTime then return display end
  local d={state=state,cls=cls,spec=sp,me=me,phase=phase,inst=inst,bis=ns.bisRev,gear=ns.gearRev,
    roster=roster,untilTime=now+1,t1={},pre={},eq={},alt={},sr={},mine={},bags={}}
  local function add(set,id) if id and notSecret(id) then set[id]=true end end
  for _,slot in ipairs(ns.GEAR_SLOTS) do
    add(d.t1,ns.PhaseItem(cls,sp,slot,"t1"))
    add(d.pre,ns.PhaseItem(cls,sp,slot,"pre"))
    if GetInventoryItemID then add(d.eq,safe(GetInventoryItemID,"player",slot))
    else add(d.eq,ns.EquippedIn(ns.S,me,slot)) end
    for _,it in ipairs(ns.SimBisAlts(sp,slot)) do add(d.alt,it) end
  end
  for _,tbl in ipairs({ns.BIS_T1_ALT or {},ns.BIS_ALT or {}}) do
    for _,list in pairs(tbl[cls] and tbl[cls][sp] or {}) do
      for _,it in ipairs(list) do add(d.alt,it) end
    end
  end
  -- Solo presentación. La entrega vuelve a consultar reservas y permisos.
  if inst then
    for ch,list in pairs(ns.ReservesFor(inst)) do
      if ns.CharInGuild(ch) then
        for _,id in ipairs(list) do
          d.sr[id]=(d.sr[id] or 0)+1
          if ch==me then d.mine[id]=(d.mine[id] or 0)+1 end
        end
      end
    end
  end
  display=d
  return d
end
function ns.LootHint(id,inst,reserves)
  if not id or not ns.S or not ns.ready then return "" end
  local d=lootData(inst or ns.LootCurrentRaid())
  local t1,pre,alt,eq=d.t1[id],d.pre[id],d.alt[id],d.eq[id]
  local en=ns.lang=="en"
  local parts={}
  local label=t1 and "BiS" or pre and "Pre-BiS" or alt and (en and "Alternative" or "Alternativa")
  if label then parts[1]="|cffffd180"..label.."|r" end
  local mine,n=d.mine[id] or 0,d.sr[id] or 0
  if reserves then
    mine,n=0,0
    for _,e in ipairs(reserves) do
      if e.ch==ns.Me() then mine=e.n end
      n=n+e.n
    end
  end
  if n>0 then parts[#parts+1]=(mine>0 and ("|cff83ddb9"..(en and "You" or "Tú").." ×"..mine.."|r · ") or "")..n.." SR" end
  if not eq and d.bags[id]==nil then d.bags[id]=ns.BagHas(id) end
  if eq then parts[#parts+1]=en and "Equipped" or "Equipado"
  elseif d.bags[id] then parts[#parts+1]=en and "In bags" or "Mochila" end
  return table.concat(parts," · ")
end
local function paint(c)
  local f = c.frame
  c.drawn=c.open
  local col = QCOL[c.quality or 1] or QCOL[1]
  f.stripe:SetColorTexture(col[1], col[2], col[3], 1)
  if f.SetBackdropBorderColor then f:SetBackdropBorderColor(col[1] * 0.6, col[2] * 0.6, col[3] * 0.6, 1) end
  f.icon:SetTexture(c.icon or 134400)
  if f.name.SetWordWrap then f.name:SetWordWrap(false) end
  f.name:SetText((c.name or "?") .. ((c.count or 1) > 1 and (" x" .. c.count) or ""))
  f.name:SetTextColor(col[1], col[2], col[3])
  f.close:Show(); f.toggle:Show()
  f.iconBtn:ClearAllPoints(); f.name:ClearAllPoints(); f.time:ClearAllPoints(); f.barBg:ClearAllPoints(); f.bar:ClearAllPoints()
  if c.open then
    f:SetHeight(H_OPEN)
    f.toggle.tx:SetText("-")
    f.iconBtn:SetSize(38, 38); f.iconBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -10)
    f.name:SetPoint("TOPLEFT", f.iconBtn, "TOPRIGHT", 8, -2); f.name:SetPoint("RIGHT", f.toggle, "LEFT", -6, 0)
    f.sub:ClearAllPoints(); f.sub:SetPoint("BOTTOMLEFT", f.iconBtn, "BOTTOMRIGHT", 8, 2)
    f.sub:SetText(c.bop and ("|cffff8040" .. L("Se liga al recogerlo") .. "|r") or ("|cffaaaaaa" .. L("Tirada de grupo") .. "|r"))
    f.sub:Show()
    local ok,hint=pcall(function() return ns.LootHint(ns.ParseItemId(c.link)) end)
    f.hint:SetText(ok and hint or ""); f.hint:Show()
    f.barBg:SetPoint("TOPLEFT", f.iconBtn, "BOTTOMLEFT", 0, -25); f.barBg:SetPoint("RIGHT", f, "RIGHT", -12, 0); f.barBg:SetHeight(4)
    f.time:SetPoint("BOTTOMRIGHT", f.barBg, "TOPRIGHT", 0, 3)
    f.bar:SetPoint("TOPLEFT", f.barBg, "TOPLEFT", 0, 0); f.bar:SetHeight(4)
    f.barW = W - 24
    f.bNeed:ClearAllPoints(); f.bNeed:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 9)
    f.bGreed:ClearAllPoints(); f.bGreed:SetPoint("LEFT", f.bNeed, "RIGHT", 4, 0)
    f.bPass:ClearAllPoints(); f.bPass:SetPoint("LEFT", f.bGreed, "RIGHT", 4, 0)
    f.bNeed:SetUsable(c.canNeed == true or c.canNeed == 1, L("No puedes pedir Necesidad de este objeto"))
    f.bGreed:SetUsable(c.canGreed == true or c.canGreed == 1, L("No puedes pedir Codicia de este objeto"))
    f.bPass:SetUsable(true)
    f.bNeed:Show(); f.bGreed:Show(); f.bPass:Show()
  else
    f:SetHeight(H_MIN)
    f.toggle.tx:SetText("+")
    f.iconBtn:SetSize(18, 18); f.iconBtn:SetPoint("LEFT", f, "LEFT", 8, 0)
    f.name:SetPoint("LEFT", f.iconBtn, "RIGHT", 6, 0); f.name:SetPoint("RIGHT", f.time, "LEFT", -6, 0)
    f.time:SetPoint("RIGHT", f.toggle, "LEFT", -6, 0)
    f.sub:Hide(); f.hint:Hide()
    f.barBg:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 2); f.barBg:SetPoint("RIGHT", f, "RIGHT", -4, 0); f.barBg:SetHeight(2)
    f.bar:SetPoint("TOPLEFT", f.barBg, "TOPLEFT", 0, 0); f.bar:SetHeight(2)
    f.barW = W - 8
    f.bNeed:Hide(); f.bGreed:Hide(); f.bPass:Hide()
  end
end

relayout = function()
  if not anchor then return end
  local y = 0
  for _, c in ipairs(cards) do
    local f = c.frame
    f:ClearAllPoints()
    f:SetPoint("BOTTOM", anchor, "TOP", 0, y)
    if c.drawn~=c.open then paint(c) end
    f:Show()
    y = y + (c.open and H_OPEN or H_MIN) + GAP
  end
end

local hintDue
function ns.QueueLootHints()
  if hintDue or not C_Timer then return end
  if #cards==0 and not (ns.RollPopupShown and ns.RollPopupShown()) then return end
  hintDue=true
  C_Timer.After(0.1,function()
    hintDue=nil
    display=nil
    if ns.RollPopupShown and ns.RollPopupShown() then pcall(ns.RollPopupPaint) end
    for _,c in ipairs(cards) do
      if c.open then
        local ok,hint=pcall(function() return ns.LootHint(ns.ParseItemId(c.link)) end)
        c.frame.hint:SetText(ok and hint or "")
      end
    end
  end)
end

local function countOpen()
  local n = 0
  for _, c in ipairs(cards) do if c.open then n = n + 1 end end
  return n
end

-- estado para las pruebas: lista de { id, open }
function ns.GLState()
  local out = {}
  for _, c in ipairs(cards) do out[#out + 1] = { id = c.id, open = c.open } end
  return out
end

local function loadCard(c, tries)
  if cardOf(c.id) ~= c then return end
  local tex, name, count, quality, bop, need, greed = safe(GetLootRollItemInfo, c.id)
  c.link = safe(GetLootRollItemLink, c.id) or c.link
  if name then
    c.icon, c.name, c.count, c.quality = tex, name, tonumber(count) or 1, tonumber(quality) or 1
    c.bop, c.canNeed, c.canGreed = bop, need, greed
    paint(c)
  end
  if tries < 10 and (not name or not c.link or need == nil or greed == nil) then
    C_Timer.After(0.5, function() loadCard(c, tries+1) end)
  end
end

function ns.GLAdd(id, secs)
  if not id or cardOf(id) then return end
  buildAnchor()
  if not anchor then return end
  local tex, name, count, quality, bop, canNeed, canGreed = safe(GetLootRollItemInfo, id)
  local c = { id = id, icon = tex, name = name, count = tonumber(count) or 1, quality = tonumber(quality) or 1,
    bop = bop, canNeed = canNeed, canGreed = canGreed,
    link = safe(GetLootRollItemLink, id), total = tonumber(secs) and (secs / 1000) or nil }
  c.left = c.total
  c.t0 = GetTime()
  c.expires = c.left and (c.t0 + c.left)
  c.limit = c.total and c.total > 0 and c.expires or nil
  c.open = countOpen() < ns.GL_MAX_OPEN
  c.frame = newFrame()
  c.frame.card = c
  c.frame.acc = 0
  cards[#cards + 1] = c
  if not name or not c.link or canNeed == nil or canGreed == nil then
    if C_Timer and C_Timer.After then C_Timer.After(0.5, function() loadCard(c, 1) end) end
  end
  relayout()
end

local function removeCard(id, dismiss)
  local c, i = cardOf(id)
  if not c then return end
  table.remove(cards, i)
  c.frame:Hide(); c.frame.card = nil
  pool[#pool + 1] = c.frame
  -- si se cerro una desplegada, se despliega la siguiente minimizada
  if not dismiss and c.open and countOpen() < ns.GL_MAX_OPEN then
    for _, o in ipairs(cards) do if not o.open and not o.manualMini then o.open = true; break end end
  end
  relayout()
end

local function confirmingRoll(id)
  local popup = safe(StaticPopup_FindVisible, "CONFIRM_LOOT_ROLL", id)
  return popup and notSecret(popup.data) and popup.data == id
end

function ns.GLRoll(id, kind)
  local c = cardOf(id)
  if not c or (c.limit and GetTime() >= c.limit) or confirmingRoll(id) then return end
  c.acted = true
  local ok, result = pcall(RollOnLoot, id, kind)
  if not ok or result == false then c.acted = nil; return end
  if cardOf(id) ~= c then return end
  -- En objetos ligados (o aún sin datos) el clic solo solicita la tirada.
  -- WoW cierra esta tarjeta con CANCEL_LOOT_ROLL al confirmar. Cancelar
  -- el aviso o pulsar Escape deja la tarjeta y su tiempo original intactos.
  if kind == 0 or (c.bop == false and not confirmingRoll(id)) then
    removeCard(id)
  end
end
-- tarjeta que ya deberia haberse ido (el juego no aviso del final): 3 s con el tiempo a cero, o 5 min sin saber el tiempo
function ns.GLStale(c, now)
  if not c then return false end
  if not c.left then return now - (c.t0 or now) > 300 end
  if c.left <= 0 then
    c.zeroAt = c.zeroAt or now
    return now - c.zeroAt > 3
  end
  c.zeroAt = nil
  return false
end

local dismissed, restore={},nil
local function pruneClosed()
  for i=#dismissed,1,-1 do
    local d=dismissed[i]
    local ms=timeLeft(d.id)
    if d.expires<=GetTime() or (ms and ms<=0 and not protected(d,GetTime())) or cardOf(d.id) then table.remove(dismissed,i) end
  end
  if restore then
    if #dismissed==0 then restore:Hide()
    else
      restore.tx:SetText((ns.lang=="en" and "Reopen roll" or "Recuperar tirada").." ("..#dismissed..")")
      restore:Show()
    end
  end
end
function ns.GLRecover()
  pruneClosed()
  local d=dismissed[#dismissed]
  if not d then return false end
  local ms=(d.expires-GetTime())*1000
  ms=math.min(ms,timeLeft(d.id) or ms)
  if ms<=0 then return false end
  ns.GLAdd(d.id,ms)
  pruneClosed()
  return cardOf(d.id)~=nil
end
function ns.GLDismiss(id)
  local c=cardOf(id)
  if not c then return end
  if not restore then
    restore=ns.LootControl(anchor,"",ns.GLRecover)
    restore:SetSize(174,24); restore:SetPoint("TOP",anchor,"BOTTOM",0,0)
    restore:SetClampedToScreen(true)
    restore.age=0
    restore:SetScript("OnUpdate",function(self,dt)
      self.age=(self.age or 0)+dt
      if self.age>=0.25 then self.age=0; pruneClosed() end
    end)
  end
  dismissed[#dismissed+1]={id=id,expires=c.expires or (c.t0+300),guard=c.guard}
  removeCard(id,true)
  pruneClosed()
end
function ns.GLEnd(id)
  if id then suspended[id]=nil end
  for i=#dismissed,1,-1 do if dismissed[i].id==id then table.remove(dismissed,i) end end
  removeCard(id)
  pruneClosed()
end

function ns.GLToggle(id)
  local c = cardOf(id)
  if not c then return end
  c.open = not c.open
  c.manualMini = not c.open
  relayout()
end

-- El contenedor comparte la pila inferior con la barra de lanzamiento.
-- Hide() sobre la tarjeta sola deja un hueco en rollFrames.
local hooked = {}
-- No dejar al jugador sin opción de tirar al desactivar la sustitución.
function ns.SetGroupLoot(on)
  if not on then
    suspended = {}
    for i=#dismissed,1,-1 do if not ns.GLRecover() then break end end
  end
  ns.db.ui.groupLoot = on
  if on then return end
  for i = #cards,1,-1 do
    local c = cards[i]
    if not confirmingRoll(c.id) and GroupLootFrame_OpenNewFrame then
      local ms = safe(GetLootRollTimeLeft, c.id) or (c.expires and (c.expires-GetTime())*1000)
      if ms and ms > 0 then
        pcall(GroupLootFrame_OpenNewFrame, c.id, ms)
        for j=1,4 do
          local frame=_G["GroupLootFrame"..j]
          if frame and frame:IsShown() and frame.rollID==c.id then removeCard(c.id,true);break end
        end
      end
    end
  end
end
local function replaced(f)
  local id = f.rollID
  return notSecret(id) and id and cardOf(id) ~= nil
end

local function releaseSlot(f)
  if not ns.GroupLootOn() or not replaced(f) then return end
  local box = _G.GroupLootContainer
  local remove = _G.GroupLootContainer_RemoveFrame
  -- Dejar que el juego recalcule los índices y la altura. También puede haber
  -- avisos de recompensa en este contenedor, que deben conservar su sitio.
  if box and type(remove) == "function" and type(box.rollFrames) == "table" then
    for _, item in pairs(box.rollFrames) do
      if item == f then
        if pcall(remove, box, f) then return end
        break
      end
    end
  end
  if f:IsShown() then f:Hide() end
end

-- Compatibilidad con clientes sin la función de retirada. No cambiar anclajes
-- ni tocar un contenedor compartido si no podemos identificar sus ocupantes.
local function releaseContainer(box)
  if not ns.GroupLootOn() or not box.IsShown or not box:IsShown() then return end
  if type(box.rollFrames) ~= "table" or not next(box.rollFrames) or not box.Hide then return end
  for _, item in pairs(box.rollFrames) do
    if not hooked[item] or not replaced(item) then return end
  end
  box:Hide()
end

local function hideBlizzard()
  if not ns.GroupLootOn() then return end
  for i = 1, 4 do
    local f = _G["GroupLootFrame" .. i]
    if f and not hooked[f] and f.HookScript then
      hooked[f] = true
      f:HookScript("OnShow", function(self)
        if not ns.GroupLootOn() or not replaced(self) then return end
        pcall(releaseSlot, self)
        if _G.GroupLootContainer then pcall(releaseContainer, _G.GroupLootContainer) end
      end)
    end
    if f and f.IsShown and f:IsShown() then pcall(releaseSlot, f) end
  end
  local box = _G.GroupLootContainer
  if not box then return end
  if type(box.rollFrames) == "table" then
    releaseContainer(box)
    if not hooked[box] and box.HookScript then
      hooked[box] = true
      box:HookScript("OnShow", function(self) pcall(releaseContainer, self) end)
    end
  elseif box.EnableMouse then
    -- Clientes antiguos sin lista de ocupantes.
    pcall(box.EnableMouse, box, false)
    if box.SetMouseClickEnabled then pcall(box.SetMouseClickEnabled, box, false) end
    if box.SetMouseMotionEnabled then pcall(box.SetMouseMotionEnabled, box, false) end
  end
end
ns.GLHideBlizzard = hideBlizzard

-- Sólo reconstruir una tarjeta interrumpida si WoW vuelve a ofrecer la
-- misma tirada con tiempo positivo. No enviar nunca una elección al recuperar.
local function restoreState(id, d)
  local c = cardOf(id)
  if not c then return end
  c.guard = d.guard
  if d.manualMini and c.open then ns.GLToggle(id) end
  c.manualMini = d.manualMini
end

local retryDue
local function recheck()
  if retryDue or loading or not next(suspended) or not C_Timer or not C_Timer.After then return end
  retryDue = true
  C_Timer.After(0.5, function()
    retryDue = nil
    if loading then return end
    local now = GetTime()
    for id, d in pairs(suspended) do
      local ms = timeLeft(id)
      local link = safe(GetLootRollItemLink, id)
      if not ns.GroupLootOn() or cardOf(id) or now >= d.expires or now >= d.guard
          or (notSecret(link) and link and link ~= d.link) then
        suspended[id] = nil
      elseif ms and ms > 0 and notSecret(link) and link == d.link then
        suspended[id] = nil
        if pcall(ns.GLAdd, id, math.min(ms, (d.expires - now) * 1000)) then
          restoreState(id, d)
          pcall(hideBlizzard)
        end
      end
    end
    recheck()
  end)
end

local function transition(event)
  if event == "PLAYER_LEAVING_WORLD" or event == "LOADING_SCREEN_ENABLED" then
    loading = true
  elseif event == "PLAYER_ENTERING_WORLD" or event == "LOADING_SCREEN_DISABLED" then
    loading = false
  end
  local now = GetTime()
  for i = #cards, 1, -1 do
    local c = cards[i]
    if c.limit and now >= c.limit then
      ns.GLEnd(c.id)
    else
      c.guard, c.zeroAt = now + RESYNC, nil
      c.recheckUntil = now + CANCEL_WINDOW
      if c.limit and c.left == 0 then c.expires = c.limit end
      if not loading and not c.frame:IsShown() then c.frame:Show() end
    end
  end
  for _, d in ipairs(dismissed) do d.guard = now + RESYNC end
  for _, d in pairs(suspended) do d.guard = now + RESYNC end
  recheck()
end

local ev = CreateFrame and CreateFrame("Frame")
if ev then
  for _, event in ipairs({"PLAYER_DEAD","PLAYER_ALIVE","PLAYER_LEAVING_WORLD","PLAYER_ENTERING_WORLD",
      "LOADING_SCREEN_ENABLED","LOADING_SCREEN_DISABLED"}) do
    pcall(ev.RegisterEvent, ev, event)
  end
  pcall(ev.RegisterEvent, ev, "START_LOOT_ROLL")
  pcall(ev.RegisterEvent, ev, "CANCEL_LOOT_ROLL")
  ev:SetScript("OnEvent", function(_, e, id, secs)
    if not ns.db then return end
    if e ~= "START_LOOT_ROLL" and e ~= "CANCEL_LOOT_ROLL" then transition(e); return end
    if not notSecret(id) then return end
    if e == "START_LOOT_ROLL" then
      if not ns.GroupLootOn() then return end
      local d = suspended[id]
      if d then
        suspended[id] = nil
        local link = safe(GetLootRollItemLink, id)
        if notSecret(link) and (not link or link == d.link) then
          secs = math.min(tonumber(secs) or math.huge, (d.expires - GetTime()) * 1000)
          if secs <= 0 then return end
        else d = nil end
      end
      if not pcall(ns.GLAdd, id, secs) or not cardOf(id) then return end
      if d then restoreState(id, d) end
      pcall(hideBlizzard)
      if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(hideBlizzard) end) end
    else
      local c, now = cardOf(id), GetTime()
      local recover = c and not c.acted and notSecret(c.link) and c.link and c.expires and c.expires > now
          and (loading or (c.recheckUntil and now < c.recheckUntil))
      pcall(ns.GLEnd, id)
      if recover then
        suspended[id] = {link=c.link, expires=c.expires, manualMini=c.manualMini, guard=now+RESYNC}
        recheck()
      end
    end
  end)
end

  function ns.PaintLootControl(rp, i, y, roll)
    local controls = rp.controls
    local pair = controls[i]
    if not pair then
      pair = {}
      controls[i] = pair
      pair.close = ns.LootControl(rp, "x", function()
        if not pair.roll then return end
        pair.roll.uiHidden = true
        ns.UI.RollsPaint(ns.RollsActive())
      end)
      pair.toggle = ns.LootControl(rp, "-", function()
        if not pair.roll then return end
        pair.roll.uiMini = not pair.roll.uiMini
        ns.UI.RollsPaint(ns.RollsActive())
      end)
      pair.toggle:SetPoint("RIGHT", pair.close, "LEFT", -3, 0)
      for _, b in ipairs({pair.close, pair.toggle}) do
        if b.SetFrameLevel then b:SetFrameLevel((rp:GetFrameLevel() or 1) + 10) end
      end
    end
    pair.roll = roll
    pair.close:ClearAllPoints()
    pair.close:SetPoint("TOPRIGHT", rp, "TOPRIGHT", -10, y)
    pair.toggle.tx:SetText(roll.uiMini and "+" or "-")
    pair.close:Show()
    pair.toggle:Show()
  end


-- Orden de las comparaciones exclusivamente en nuestros controles de botín.
-- Mantener las fichas del cliente (también sus líneas de otros addons).
do
  local current
  local function align(owner)
    local main=GameTooltip
    if not owner or current~=owner or not main or not main:IsShown() then return end
    if not main.IsOwned or not main:IsOwned(owner) then return end
    local tips=main.shoppingTooltips or {ShoppingTooltip1,ShoppingTooltip2}
    local shown={}
    local scale=main:GetEffectiveScale()
    if not scale or scale<=0 then return end
    local width=main:GetWidth()*scale
    for i=1,3 do
      local tip=tips[i]
      if tip and tip~=main and tip:IsShown() then
        local w=tip:GetWidth()*tip:GetEffectiveScale()
        if w<=0 then return end
        width=width+w+6
        shown[#shown+1]=tip
      end
    end
    if #shown==0 then return end
    local screen=UIParent:GetWidth()*UIParent:GetEffectiveScale()
    if width>screen-16 then return end
    local right=owner:GetRight()*owner:GetEffectiveScale()+10
    local left=owner:GetLeft()*owner:GetEffectiveScale()-10-width
    local x=right+width<=screen-8 and right or (left>=8 and left or screen-8-width)
    local top=main:GetTop()*scale
    if main.SetAnchorType then main:SetAnchorType("ANCHOR_NONE") end
    main:ClearAllPoints()
    main:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x/scale,top/scale)
    local prev=main
    for _,tip in ipairs(shown) do
      tip:ClearAllPoints()
      tip:SetPoint("TOPLEFT",prev,"TOPRIGHT",6/tip:GetEffectiveScale(),0)
      prev=tip
    end
    return true
  end
  local function later(owner)
    if C_Timer and C_Timer.After then
      C_Timer.After(0,function() pcall(align,owner) end)
      C_Timer.After(0.12,function() pcall(align,owner) end)
    end
  end
  function ns.LootTipLeft(owner)
    current=owner
    pcall(align,owner)
    later(owner)
  end
  function ns.LootTipDone()
    current=nil
    if GameTooltip then GameTooltip:Hide() end
  end
  local f=CreateFrame("Frame")
  f:RegisterEvent("MODIFIER_STATE_CHANGED")
  f:SetScript("OnEvent",function(_,_,key)
    if current and (key=="LSHIFT" or key=="RSHIFT") then later(current) end
  end)
end
