-- Mascota de Guild - interfaz (estilo plano y oscuro)
local ADDON, ns = ...
local C = ns.C
local floor, min, max = math.floor, math.min, math.max

local UI = {}
ns.UI = UI

---------------------------------------------------------------------------
-- Tema
---------------------------------------------------------------------------
local WHITE = "Interface\\Buttons\\WHITE8X8"
local T = {
  bg      = { 0.067, 0.071, 0.090, 0.96 },
  panel   = { 0.105, 0.110, 0.137, 1 },
  panel2  = { 0.135, 0.140, 0.172, 1 },
  border  = { 0.220, 0.225, 0.270, 1 },
  text    = { 0.93, 0.93, 0.95 },
  muted   = { 0.58, 0.60, 0.66 },
  accent  = { 1.00, 0.76, 0.28 },
  purple  = { 0.62, 0.50, 1.00 },
  green   = { 0.35, 0.85, 0.50 },
  red     = { 0.95, 0.35, 0.35 },
  blue    = { 0.35, 0.65, 1.00 },
  hunger  = { 1.00, 0.60, 0.25 },
  joy     = { 1.00, 0.84, 0.30 },
  adv     = { 0.40, 0.70, 1.00 },
}
local HEX = {
  accent = "ffffc247", muted = "ff959aa8", green = "ff59d980", red = "fff25959",
  purple = "ff9e80ff", blue = "ff59a6ff", white = "ffededf2", pink = "ffff80d9",
}
local function c(name, txt) return "|c" .. (HEX[name] or name) .. txt .. "|r" end

local STATUS_TXT = {
  huevo = "Huevo", contenta = "Contenta", euforica = "Eufórica", hambrienta = "Hambrienta",
  aburrida = "Aburrida", descuidada = "Descuidada", enferma = "Enferma", agonizando = "Agonizando",
  dormida = "Dormida", aventura = "De aventura",
}
local STATUS_COL = {
  huevo = T.muted, contenta = T.green, euforica = { 0.3, 1, 0.85 }, hambrienta = T.hunger,
  aburrida = T.joy, descuidada = T.hunger, enferma = T.red, agonizando = T.red,
  dormida = T.purple, aventura = T.blue,
}

local function flat(f, bg, border)
  if not f.SetBackdrop then return end
  f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  bg = bg or T.panel
  border = border or T.border
  f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
  f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
end

local function font(parent, template, col, size)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  col = col or T.text
  fs:SetTextColor(col[1], col[2], col[3])
  fs:SetJustifyH("LEFT")
  return fs
end

local function ItemIcon(id)
  local tex
  if C_Item and C_Item.GetItemIconByID then tex = C_Item.GetItemIconByID(id) end
  if not tex and GetItemIcon then tex = GetItemIcon(id) end
  return tex or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- boton plano: kind = "primary" | "ghost" | "danger" | "success"
local KINDS = {
  primary = { bg = { 1.00, 0.76, 0.28, 1 }, hover = { 1.00, 0.84, 0.45, 1 }, text = { 0.10, 0.08, 0.05 } },
  ghost   = { bg = { 0.17, 0.175, 0.215, 1 }, hover = { 0.23, 0.235, 0.285, 1 }, text = { 0.93, 0.93, 0.95 } },
  danger  = { bg = { 0.55, 0.18, 0.20, 1 }, hover = { 0.70, 0.24, 0.26, 1 }, text = { 1, 0.92, 0.92 } },
  success = { bg = { 0.17, 0.48, 0.30, 1 }, hover = { 0.22, 0.60, 0.38, 1 }, text = { 0.92, 1, 0.94 } },
}
local function setKind(b, kind)
  local k = KINDS[kind] or KINDS.ghost
  b.kind = k
  b:SetBackdropColor(k.bg[1], k.bg[2], k.bg[3], 1)
  b:SetBackdropBorderColor(k.bg[1] * 0.7, k.bg[2] * 0.7, k.bg[3] * 0.7, 1)
  b.label:SetTextColor(k.text[1], k.text[2], k.text[3])
end
local function button(parent, w, h, text, kind, onClick)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w, h)
  b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.label:SetText(text or "")
  setKind(b, kind)
  b:SetScript("OnEnter", function(self) local k = self.kind; self:SetBackdropColor(k.hover[1], k.hover[2], k.hover[3], 1) end)
  b:SetScript("OnLeave", function(self) local k = self.kind; self:SetBackdropColor(k.bg[1], k.bg[2], k.bg[3], 1) end)
  b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
  b.fn = onClick
  b.SetLabel = function(self, t) self.label:SetText(t) end
  b.SetKind = setKind
  return b
end

local function bar(parent, w, h, col)
  local sb = CreateFrame("StatusBar", nil, parent)
  sb:SetSize(w, h)
  sb:SetStatusBarTexture(WHITE)
  sb:SetStatusBarColor(col[1], col[2], col[3])
  sb:SetMinMaxValues(0, 100)
  local bg = sb:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(sb)
  bg:SetColorTexture(1, 1, 1, 0.07)
  return sb
end

local function roundIcon(parent, size)
  local tex = parent:CreateTexture(nil, "ARTWORK")
  tex:SetSize(size, size)
  pcall(function()
    local mask = parent:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
  end)
  return tex
end

local function savePos(f, key)
  local point, _, relPoint, x, y = f:GetPoint()
  ns.db.ui[key] = { point, relPoint, x, y }
end
local function restorePos(f, key, dp, dx, dy)
  local p = ns.db.ui[key]
  f:ClearAllPoints()
  if p and p[1] then f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  else f:SetPoint(dp, UIParent, dp, dx, dy) end
end
local function draggable(f, key)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos(self, key) end)
end

---------------------------------------------------------------------------
-- Datos derivados
---------------------------------------------------------------------------
local function displayStatus(S)
  local st = S.status
  if st == "contenta" then
    local h = tonumber(date("%H", GetServerTime()))
    if h and h >= 3 and h < 8 then st = "dormida" end
  end
  return st
end
local function stageText(S)
  local s = ns.STAGES[S.stage] or "?"
  if S.branch and S.stage >= 3 then s = s .. " " .. ns.BRANCHES[S.branch].name end
  return s
end
local function petName(S)
  if S.name then return S.name end
  return (S.stage == 0) and "Huevo sin nombre" or "Sin nombre"
end
local function stageRange(S)
  if S.stage == 0 then return 0, C.HATCH_XP
  elseif S.stage == 1 then return C.HATCH_XP, C.JOVEN_XP
  elseif S.stage == 2 then return C.JOVEN_XP, C.ADULTA_XP
  elseif S.stage == 3 then return C.ADULTA_XP, C.LEGEND_XP end
  return nil
end
local function caretakerToday(S)
  local best, who = 0, nil
  for a, v in pairs(S.today or {}) do
    if v > best or (v == best and who and a < who) then best, who = v, a end
  end
  return who, best
end

---------------------------------------------------------------------------
-- Marco pequeno
---------------------------------------------------------------------------
local pet, bubble, win, funeral
local inCombat = false
local currentTab = "inicio"
local lastPhraseWindow

function UI.Create()
  if pet then return end
  pet = CreateFrame("Frame", "MascotaGuildPetFrame", UIParent, "BackdropTemplate")
  pet:SetSize(250, 116)
  flat(pet, T.bg, T.border)
  draggable(pet, "pet")
  restorePos(pet, "pet", "RIGHT", -220, 120)
  pet:SetScale(ns.db.ui.petScale or 1)
  -- Ctrl + rueda: cambiar el tamano de la mascota
  pet:EnableMouseWheel(true)
  pet:SetScript("OnMouseWheel", function(self, delta)
    if not IsControlKeyDown() then return end
    UI.SetPetScale((ns.db.ui.petScale or 1) + delta * 0.1)
  end)

  -- franja de color arriba (cambia con el estado)
  pet.strip = pet:CreateTexture(nil, "ARTWORK")
  pet.strip:SetPoint("TOPLEFT", pet, "TOPLEFT", 1, -1)
  pet.strip:SetPoint("TOPRIGHT", pet, "TOPRIGHT", -1, -1)
  pet.strip:SetHeight(2)
  pet.strip:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)

  -- retrato redondo
  local portrait = CreateFrame("Button", nil, pet)
  portrait:SetSize(64, 64)
  portrait:SetPoint("TOPLEFT", pet, "TOPLEFT", 10, -12)
  local ring = portrait:CreateTexture(nil, "BACKGROUND")
  ring:SetSize(70, 70)
  ring:SetPoint("CENTER", portrait, "CENTER", 0, 0)
  ring:SetColorTexture(1, 1, 1, 1)
  pcall(function()
    local m = portrait:CreateMaskTexture()
    m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(ring)
    ring:AddMaskTexture(m)
  end)
  pet.ring = ring
  local icon = roundIcon(portrait, 62)
  icon:SetPoint("CENTER", portrait, "CENTER", 0, 0)
  pet.icon = icon
  pet.badge = roundIcon(portrait, 22)
  pet.badge:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", 4, -2)
  pet.badge:SetDrawLayer("OVERLAY")
  pet.crown = portrait:CreateTexture(nil, "OVERLAY")
  pet.crown:SetSize(18, 18)
  pet.crown:SetPoint("TOPLEFT", portrait, "TOPLEFT", -4, 4)
  pet.crown:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
  pet.crown:Hide()

  local ag = icon:CreateAnimationGroup()
  local up = ag:CreateAnimation("Translation"); up:SetOffset(0, 8); up:SetDuration(0.12); up:SetOrder(1)
  local down = ag:CreateAnimation("Translation"); down:SetOffset(0, -8); down:SetDuration(0.12); down:SetOrder(2)
  pet.bounce = ag

  portrait:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  portrait:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then UI.Toggle() return end
    local S = ns.S
    if S and S.stage == 0 then UI.Say("*el huevo se balancea*"); UI.Bounce(); return end
    if S and S.exp and S.exp.state == "away" then UI.Say("Está de aventura en " .. S.exp.dest .. "."); return end
    ns.Pet()
    local list = ns.PHRASES.contenta
    UI.Say(list[math.random(#list)])
  end)
  portrait:SetScript("OnEnter", function(self) UI.Tooltip(self) end)
  portrait:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- textos
  pet.name = font(pet, "GameFontNormal", T.text)
  pet.name:SetPoint("TOPLEFT", portrait, "TOPRIGHT", 10, -2)
  pet.name:SetWidth(150)
  pet.name:SetWordWrap(false)
  pet.name:SetMaxLines(1)
  pet.sub = font(pet, "GameFontHighlightSmall", T.muted)
  pet.sub:SetPoint("TOPLEFT", pet.name, "BOTTOMLEFT", 0, -3)
  pet.sub:SetWidth(150)
  pet.sub:SetWordWrap(false) -- una sola linea: si no cabe se corta con "..."
  pet.sub:SetMaxLines(1)

  -- pastilla de estado
  pet.pill = CreateFrame("Frame", nil, pet, "BackdropTemplate")
  pet.pill:SetSize(72, 15)
  pet.pill:SetPoint("CENTER", portrait, "BOTTOM", 0, -1) -- etiqueta bajo el retrato
  pet.pill:SetFrameLevel((portrait:GetFrameLevel() or 1) + 2)
  flat(pet.pill, T.panel2, T.panel2)
  pet.pillText = font(pet.pill, "GameFontHighlightSmall", T.text)
  pet.pillText:SetPoint("CENTER", pet.pill, "CENTER", 0, 0)
  pet.pillText:SetJustifyH("CENTER")

  -- barras
  local function row(y, col, label)
    local l = font(pet, "GameFontHighlightSmall", T.muted)
    l:SetPoint("TOPLEFT", portrait, "TOPRIGHT", 10, y)
    l:SetText(label)
    l:SetWidth(52)
    local b = bar(pet, 76, 5, col)
    b:SetPoint("LEFT", l, "RIGHT", 2, 0)
    local v = font(pet, "GameFontHighlightSmall", T.text)
    v:SetPoint("LEFT", b, "RIGHT", 4, 0)
    v:SetWidth(24)
    b.val = v
    return b
  end
  pet.barH = row(-37, T.hunger, "Hambre")
  pet.barF = row(-49, T.joy, "Felicidad")
  pet.barA = row(-61, T.adv, "Aventura")

  -- xp abajo
  pet.xpbar = bar(pet, 230, 4, T.purple)
  pet.xpbar:SetPoint("BOTTOMLEFT", pet, "BOTTOMLEFT", 10, 10)
  pet.xptext = font(pet, "GameFontHighlightSmall", T.muted)
  pet.xptext:SetPoint("BOTTOMLEFT", pet.xpbar, "TOPLEFT", 0, 3)
  pet.xptext:SetWidth(200)

  local open = button(pet, 18, 14, "+", "ghost", function() UI.Toggle() end)
  open:SetPoint("BOTTOMRIGHT", pet.xpbar, "TOPRIGHT", 0, 3)

  -- bocadillo
  bubble = CreateFrame("Frame", nil, pet, "BackdropTemplate")
  bubble:SetSize(250, 36)
  bubble:SetPoint("BOTTOM", pet, "TOP", 0, 6)
  flat(bubble, T.panel2, T.accent)
  bubble.text = font(bubble, "GameFontHighlightSmall", T.text)
  bubble.text:SetPoint("TOPLEFT", bubble, "TOPLEFT", 8, -4)
  bubble.text:SetPoint("BOTTOMRIGHT", bubble, "BOTTOMRIGHT", -8, 4)
  bubble.text:SetJustifyH("CENTER")
  bubble:Hide()

  if ns.db.ui.hidden then pet:Hide() end
  UI.Refresh()
end

function UI.Bounce()
  if pet and pet.bounce then pet.bounce:Stop(); pet.bounce:Play() end
end

local bubbleToken = 0
function UI.Say(text)
  if not bubble or not text then return end
  bubbleToken = bubbleToken + 1
  local my = bubbleToken
  bubble.text:SetText(text)
  bubble:Show()
  C_Timer.After(8, function() if my == bubbleToken then bubble:Hide() end end)
end

function UI.SetCombat(v)
  inCombat = v
  if pet then pet:SetAlpha(v and 0.25 or 1) end
end

function UI.TogglePet()
  if not pet then return end
  if pet:IsShown() then pet:Hide(); ns.db.ui.hidden = true
  else pet:Show(); ns.db.ui.hidden = nil end
end

function UI.Tooltip(owner)
  local S = ns.S
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if not S then
    GameTooltip:AddLine("Mascota de Guild")
    GameTooltip:AddLine("Esperando datos de la guild...", 1, 1, 1)
  else
    GameTooltip:AddLine(petName(S) .. "  ·  gen. " .. S.gen)
    GameTooltip:AddLine(stageText(S), 1, 1, 1)
    if S.padrino then GameTooltip:AddLine("Padrino/Madrina: " .. ns.Short(S.padrino), 0.7, 0.7, 0.75) end
    if S.equipped then GameTooltip:AddLine("Lleva: " .. ns.COSMETICS[S.equipped].name, 0.7, 0.7, 1) end
    if S.scars > 0 then GameTooltip:AddLine("Cicatrices: " .. S.scars, 1, 0.5, 0.5) end
    local who = caretakerToday(S)
    if who then GameTooltip:AddLine("Cuidador del día: " .. ns.Short(who), 1, 0.76, 0.28) end
    if S.exp then
      GameTooltip:AddLine(" ")
      if S.exp.state == "away" then
        GameTooltip:AddLine("De aventura en " .. S.exp.dest .. " · vuelve en " .. ns.FmtTime(S.exp.back - GetServerTime()), 0.4, 0.7, 1, true)
      else
        GameTooltip:AddLine("Votación de aventura en marcha", 0.4, 0.7, 1)
      end
    end
    if S.cap and not S.cap.done then
      local def = ns.CAPRICHOS[S.cap.idx]
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine("Capricho: " .. def.txt .. " (" .. S.cap.prog .. "/" .. def.n .. ")", 1, 0.6, 1, true)
    end
    if S.rescue then
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine("RESCATE: " .. ns.RESCUES[S.rescue.idx].txt, 1, 0.3, 0.3, true)
    end
    GameTooltip:AddLine(" ")
    local pos, n = ns.ChipRank()
    GameTooltip:AddLine("Tus fichas: " .. ns.Chips() .. "  ·  " .. tostring(pos) .. "º de " .. n .. " esta semana", 1, 0.76, 0.28)
    if S.prize then GameTooltip:AddLine("Premio semanal: " .. S.prize, 1, 0.76, 0.28, true) end
  end
  GameTooltip:AddLine("Clic: acariciar · Clic derecho: menú · Arrastrar: mover", 0.5, 0.5, 0.55, true)
  GameTooltip:Show()
end

local function refreshPet()
  if not pet then return end
  local S = ns.S
  if not S then
    pet.icon:SetTexture(ItemIcon(ns.STAGE_ICON[0]))
    pet.name:SetText("Mascota de Guild")
    pet.sub:SetText(IsInGuild() and "Esperando a la guild..." or "No estás en una guild")
    pet.pillText:SetText("-")
    for _, b in ipairs({ pet.barH, pet.barF, pet.barA }) do b:SetValue(0); b.val:SetText("") end
    pet.xpbar:SetValue(0); pet.xptext:SetText("")
    pet.badge:Hide(); pet.crown:Hide()
    return
  end
  local st = displayStatus(S)
  local col = STATUS_COL[st] or T.text
  pet.icon:SetTexture(ItemIcon(ns.STAGE_ICON[S.stage] or ns.STAGE_ICON[0]))
  pet.icon:SetDesaturated(st == "aventura")
  pet.icon:SetAlpha(st == "aventura" and 0.55 or 1)
  pet.ring:SetVertexColor(col[1], col[2], col[3], 1)
  pet.strip:SetColorTexture(col[1], col[2], col[3], 1)
  if S.branch and S.stage >= 3 then pet.badge:SetTexture(ItemIcon(ns.BRANCHES[S.branch].icon)); pet.badge:Show()
  else pet.badge:Hide() end
  local who = caretakerToday(S)
  if who and who == ns.MyKey() then pet.crown:Show() else pet.crown:Hide() end
  pet.name:SetText(petName(S))
  if S.exp and S.exp.state == "away" then
    pet.sub:SetText("En " .. S.exp.dest .. " · vuelve en " .. ns.FmtTime(S.exp.back - GetServerTime()))
  else
    pet.sub:SetText(stageText(S) .. "  ·  gen. " .. S.gen)
  end
  pet.pillText:SetText(STATUS_TXT[st] or st)
  pet.pillText:SetTextColor(col[1], col[2], col[3])
  local egg = S.stage == 0
  for _, pair in ipairs({ { pet.barH, S.H }, { pet.barF, S.F }, { pet.barA, S.A } }) do
    local b, v = pair[1], pair[2]
    if egg then b:SetValue(0); b.val:SetText("-")
    else b:SetValue(v); b.val:SetText(floor(v + 0.5)) end
  end
  local lo, hi = stageRange(S)
  if lo then
    pet.xpbar:SetValue(max(0, min(100, (S.xp - lo) / (hi - lo) * 100)))
    pet.xptext:SetText("XP " .. floor(S.xp) .. " / " .. hi .. "   ·   " .. ns.Chips() .. " fichas")
  else
    pet.xpbar:SetValue(100)
    pet.xptext:SetText("XP " .. floor(S.xp) .. "   ·   " .. ns.Chips() .. " fichas")
  end

  local w = floor(GetServerTime() / 600)
  if w ~= lastPhraseWindow then
    local first = (lastPhraseWindow == nil)
    lastPhraseWindow = w
    if not first and not inCombat then
      local pool = ns.PHRASES[st] or ns.PHRASES.contenta
      if S.phrases and #S.phrases > 0 and st ~= "aventura" and math.random() < 0.35 then pool = S.phrases end
      UI.Say(pool[math.random(#pool)])
    end
  end
end

---------------------------------------------------------------------------
-- Ventana principal
---------------------------------------------------------------------------
-- menu lateral agrupado por secciones
local TABS = {
  { section = "MASCOTA" },
  { key = "inicio", label = "Inicio" },
  { key = "aventuras", label = "Aventuras" },
  { key = "armario", label = "Armario" },
  { section = "GUILD" },
  { key = "votos", label = "Votaciones" },
  { key = "ranking", label = "Ranking" },
  { key = "historia", label = "Historia" },
  { section = "CASINO" },
  { key = "jugar", label = "Jugar" },
  { key = "fichas", label = "Fichas y premio" },
  { section = "TÚ" },
  { key = "perfil", label = "Mi perfil" },
  { key = "ayuda", label = "Ayuda" },
}
local ROW_H = 24
local CONTENT_W = 590 -- se recalcula al cambiar el tamano de la ventana
local MIN_W, MIN_H, MAX_W, MAX_H = 700, 500, 1400, 1000
local rows, inputs = {}, {}
UI._rows = rows
UI._inputs = inputs

local function getRow(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, win.child)
  r:SetSize(CONTENT_W, ROW_H)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints(r)
  r.accent = r:CreateTexture(nil, "ARTWORK")
  r.accent:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
  r.accent:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
  r.accent:SetWidth(2)
  r.text = font(r, "GameFontHighlightSmall", T.text)
  r.text:SetPoint("LEFT", r, "LEFT", 10, 0)
  r.text:SetWordWrap(false)
  r.btn = button(r, 88, 18, "", "ghost")
  r.btn:SetPoint("RIGHT", r, "RIGHT", -6, 0)
  r.btn2 = button(r, 88, 18, "", "ghost")
  r.btn2:SetPoint("RIGHT", r.btn, "LEFT", -6, 0)
  rows[i] = r
  return r
end

---------------------------------------------------------------------------
-- Desplegable propio
---------------------------------------------------------------------------
local popup
local POP_ROWS = 10
local function closePopup() if popup then popup:Hide() end end
UI.ClosePopup = closePopup

local function openPopup(anchor, options, onPick)
  if not popup then
    popup = CreateFrame("Frame", "MascotaGuildPicker", UIParent, "BackdropTemplate")
    popup:SetFrameStrata("FULLSCREEN_DIALOG")
    flat(popup, T.panel, T.accent)
    popup:EnableMouse(true)
    popup:EnableMouseWheel(true)
    popup.rows = {}
    for i = 1, POP_ROWS do
      local b = CreateFrame("Button", nil, popup, "BackdropTemplate")
      b:SetHeight(24)
      b:SetPoint("TOPLEFT", popup, "TOPLEFT", 1, -1 - (i - 1) * 24)
      b:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -1, -1 - (i - 1) * 24)
      b:SetBackdrop({ bgFile = WHITE })
      b:SetBackdropColor(0, 0, 0, 0)
      b.dot = b:CreateTexture(nil, "ARTWORK")
      b.dot:SetSize(7, 7)
      b.dot:SetPoint("LEFT", b, "LEFT", 10, 0)
      b.text = font(b, "GameFontHighlightSmall", T.text)
      b.text:SetPoint("LEFT", b.dot, "RIGHT", 8, 0)
      b.right = font(b, "GameFontHighlightSmall", T.muted)
      b.right:SetPoint("RIGHT", b, "RIGHT", -10, 0)
      b.right:SetJustifyH("RIGHT")
      b:SetScript("OnEnter", function(self) self:SetBackdropColor(1, 1, 1, 0.08) end)
      b:SetScript("OnLeave", function(self) self:SetBackdropColor(0, 0, 0, 0) end)
      b:SetScript("OnClick", function(self) if self.pick then self.pick() end end)
      popup.rows[i] = b
    end
    popup.empty = font(popup, "GameFontHighlightSmall", T.muted)
    popup.empty:SetPoint("TOPLEFT", popup, "TOPLEFT", 12, -8)
    popup.empty:SetWidth(300)
    popup:SetScript("OnMouseWheel", function(self, delta)
      local maxOff = max(0, #self.options - POP_ROWS)
      self.offset = max(0, min(maxOff, self.offset - delta))
      self.paint()
    end)
    table.insert(UISpecialFrames, "MascotaGuildPicker")
  end
  popup.options, popup.offset = options, 0
  popup.paint = function()
    for i = 1, POP_ROWS do
      local b, o = popup.rows[i], options[i + popup.offset]
      if o then
        b.text:SetText(o.text)
        b.right:SetText(o.right or "")
        local col = o.online and T.green or T.muted
        b.dot:SetColorTexture(col[1], col[2], col[3], 1)
        b.pick = function() closePopup(); onPick(o) end
        b:Show()
      else
        b:Hide()
      end
    end
  end
  popup:ClearAllPoints()
  popup:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  popup:SetWidth(max(220, anchor:GetWidth() or 220))
  local n = min(POP_ROWS, #options)
  popup:SetHeight(max(30, n * 24 + 2))
  if #options == 0 then
    popup.empty:SetText("Nadie más de la guild tiene el addon todavía.")
    popup.empty:Show()
  else
    popup.empty:Hide()
  end
  popup.paint()
  popup:Show()
end

local function makeInput(i)
  local holder = CreateFrame("Frame", nil, win.content)
  holder:SetSize(CONTENT_W, 44)
  holder:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, -(i - 1) * 48)
  local label = font(holder, "GameFontNormalSmall", T.muted)
  label:SetPoint("TOPLEFT", holder, "TOPLEFT", 2, 0)
  local box = CreateFrame("EditBox", nil, holder, "BackdropTemplate")
  box:SetSize(CONTENT_W - 130, 24)
  box:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -16)
  flat(box, T.panel2, T.border)
  box:SetFontObject(ChatFontNormal)
  box:SetTextInsets(8, 8, 0, 0)
  box:SetAutoFocus(false)
  box:SetMaxLetters(80)
  local btn = button(holder, 120, 24, "", "primary")
  btn:SetPoint("LEFT", box, "RIGHT", 10, 0)
  local function submit()
    local txt = box:GetText() or ""
    if box.fn and txt ~= "" then box.fn(txt) end
    box:SetText("")
    box:ClearFocus()
  end
  btn.fn = submit
  box:SetScript("OnEnterPressed", submit)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 1) end)
  box:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(T.border[1], T.border[2], T.border[3], 1) end)
  -- modo desplegable: sustituye a la caja de texto
  local dd = button(holder, CONTENT_W - 130, 24, "", "ghost")
  dd:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -16)
  dd.label:ClearAllPoints()
  dd.label:SetPoint("LEFT", dd, "LEFT", 10, 0)
  dd.arrow = font(dd, "GameFontHighlightSmall", T.muted)
  dd.arrow:SetPoint("RIGHT", dd, "RIGHT", -10, 0)
  dd.arrow:SetText("v")
  dd:Hide()
  local w = { holder = holder, box = box, btn = btn, label = label, dd = dd }
  dd.fn = function()
    if popup and popup:IsShown() then closePopup(); return end
    local def = w.def
    if not def or not def.options then return end
    openPopup(dd, def.options(), function(o)
      w.value = o
      dd:SetLabel(o.text)
      if def.onSelect then def.onSelect(o) end
    end)
  end
  btn.fn = function()
    if w.def and w.def.kind == "picker" then
      if not w.value then ns.Print("Elige primero a alguien en la lista.") return end
      w.def.fn(w.value)
    else
      submit()
    end
  end
  inputs[i] = w
end

function UI.CreateWindow()
  if win then return end
  win = CreateFrame("Frame", "MascotaGuildWindow", UIParent, "BackdropTemplate")
  local sz = ns.db.ui.winSize
  win:SetSize(sz and sz[1] or 820, sz and sz[2] or 560)
  flat(win, T.bg, T.border)
  win:SetFrameStrata("DIALOG")
  draggable(win, "win")
  restorePos(win, "win", "CENTER", 0, 0)
  win:SetScale(ns.db.ui.winScale or 1)
  win:SetResizable(true)
  if win.SetResizeBounds then win:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
  elseif win.SetMinResize then win:SetMinResize(MIN_W, MIN_H); win:SetMaxResize(MAX_W, MAX_H) end
  table.insert(UISpecialFrames, "MascotaGuildWindow")

  -- cabecera
  local head = CreateFrame("Frame", nil, win, "BackdropTemplate")
  head:SetPoint("TOPLEFT", win, "TOPLEFT", 1, -1)
  head:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -1)
  head:SetHeight(56)
  flat(head, T.panel, T.panel)
  local hIcon = roundIcon(head, 40)
  hIcon:SetPoint("LEFT", head, "LEFT", 14, 0)
  win.hIcon = hIcon
  win.title = font(head, "GameFontNormalLarge", T.text)
  win.title:SetPoint("TOPLEFT", hIcon, "TOPRIGHT", 12, -2)
  win.subtitle = font(head, "GameFontHighlightSmall", T.muted)
  win.subtitle:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -4)
  win.chips = font(head, "GameFontNormal", T.accent)
  win.chips:SetPoint("RIGHT", head, "RIGHT", -120, 0)
  win.chips:SetJustifyH("RIGHT")
  local close = button(head, 24, 24, "x", "ghost", function() win:Hide() end)
  close:SetPoint("RIGHT", head, "RIGHT", -12, 0)
  local zoomIn = button(head, 26, 24, "A+", "ghost", function() UI.SetWinScale((ns.db.ui.winScale or 1) + 0.1) end)
  zoomIn:SetPoint("RIGHT", close, "LEFT", -12, 0)
  local zoomOut = button(head, 26, 24, "A-", "ghost", function() UI.SetWinScale((ns.db.ui.winScale or 1) - 0.1) end)
  zoomOut:SetPoint("RIGHT", zoomIn, "LEFT", -4, 0)
  win.chipsAnchor = zoomOut
  local line = head:CreateTexture(nil, "ARTWORK")
  line:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 0, 0)
  line:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 0)
  line:SetHeight(1)
  line:SetColorTexture(T.border[1], T.border[2], T.border[3], 1)

  -- menu lateral
  local side = CreateFrame("Frame", nil, win, "BackdropTemplate")
  side:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 0)
  side:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 1, 1)
  side:SetWidth(150)
  flat(side, T.panel, T.panel)
  win.tabs = {}
  local y = -8
  for _, tab in ipairs(TABS) do
    if tab.section then
      local h = font(side, "GameFontNormalSmall", T.muted)
      h:SetPoint("TOPLEFT", side, "TOPLEFT", 18, y - 8)
      h:SetText(tab.section)
      y = y - 24
    else
    local b = CreateFrame("Button", nil, side, "BackdropTemplate")
    b:SetSize(150, 30)
    b:SetPoint("TOPLEFT", side, "TOPLEFT", 0, y)
    y = y - 30
    b:SetBackdrop({ bgFile = WHITE })
    b:SetBackdropColor(0, 0, 0, 0)
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -6)
    b.mark:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 6)
    b.mark:SetWidth(3)
    b.mark:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)
    b.label = font(b, "GameFontHighlight", T.muted)
    b.label:SetPoint("LEFT", b, "LEFT", 26, 0)
    b.label:SetText(tab.label)
    b.dot = b:CreateTexture(nil, "OVERLAY")
    b.dot:SetSize(6, 6)
    b.dot:SetPoint("RIGHT", b, "RIGHT", -14, 0)
    b.dot:SetColorTexture(T.red[1], T.red[2], T.red[3], 1)
    b.dot:Hide()
    b:SetScript("OnEnter", function(self) if currentTab ~= tab.key then self:SetBackdropColor(1, 1, 1, 0.04) end end)
    b:SetScript("OnLeave", function(self) if currentTab ~= tab.key then self:SetBackdropColor(0, 0, 0, 0) end end)
    b:SetScript("OnClick", function() closePopup(); currentTab = tab.key; win.scroll:SetVerticalScroll(0); UI.RefreshWindow() end)
    win.tabs[tab.key] = b
    end
  end
  local ver = font(side, "GameFontDisableSmall", T.muted)
  ver:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 18, 12)
  ver:SetText("v" .. ns.VERSION .. "  ·  /mascota ayuda")

  -- contenido
  local content = CreateFrame("Frame", nil, win)
  content:SetPoint("TOPLEFT", side, "TOPRIGHT", 18, -14)
  content:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -18, 14)
  win.content = content
  makeInput(1); makeInput(2); makeInput(3)

  local scroll = CreateFrame("ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
  win.scroll = scroll
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(CONTENT_W, 400)
  scroll:SetScrollChild(child)
  win.child = child

  local grip = CreateFrame("Button", nil, win)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function() win:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function()
    win:StopMovingOrSizing()
    ns.db.ui.winSize = { floor((win:GetWidth() or 780) + 0.5), floor((win:GetHeight() or 520) + 0.5) }
    savePos(win, "win")
    UI.RefreshWindow()
  end)
  win:SetScript("OnSizeChanged", function() UI.UpdateWidths() end)
  UI.UpdateWidths()

  win:Hide()
  win:SetScript("OnShow", function() UI.RefreshWindow() end)
  win:SetScript("OnHide", function() closePopup() end)
  C_Timer.NewTicker(5, function()
    if win:IsShown() and (currentTab == "votos" or currentTab == "aventuras" or currentTab == "jugar" or currentTab == "fichas") and not UI.Animating() then UI.RefreshWindow() end
  end)
end

-- ancho del contenido segun el tamano actual de la ventana
function UI.UpdateWidths()
  if not win then return end
  local w = win:GetWidth() or 780
  CONTENT_W = max(400, floor(w - 150 - 36 - 24))
  if win.child then win.child:SetWidth(CONTENT_W) end
  for _, r in ipairs(rows) do r:SetWidth(CONTENT_W) end
  for _, inp in pairs(inputs) do
    inp.holder:SetWidth(CONTENT_W)
    inp.box:SetWidth(CONTENT_W - 130)
    inp.dd:SetWidth(CONTENT_W - 130)
  end
  if win:IsShown() then UI.RefreshWindow() end
end

local function clampScale(s) return max(0.6, min(1.6, floor(s * 10 + 0.5) / 10)) end

function UI.SetWinScale(s)
  s = clampScale(s)
  ns.db.ui.winScale = s
  if win then win:SetScale(s) end
  ns.Print("Tamaño de la ventana: " .. floor(s * 100) .. "%")
end

function UI.SetPetScale(s)
  s = clampScale(s)
  ns.db.ui.petScale = s
  if pet then pet:SetScale(s) end
end

function UI.ResetLayout()
  ns.db.ui.winScale, ns.db.ui.petScale, ns.db.ui.winSize = nil, nil, nil
  ns.db.ui.win, ns.db.ui.pet = nil, nil
  if pet then pet:SetScale(1); restorePos(pet, "pet", "RIGHT", -220, 120) end
  if win then win:SetScale(1); win:SetSize(780, 520); restorePos(win, "win", "CENTER", 0, 0); UI.UpdateWidths() end
  ns.Print("Tamaño y posición restablecidos.")
end

function UI.Toggle()
  UI.CreateWindow()
  if win:IsShown() then win:Hide() else win:Show() end
end

function UI.OpenTab(key)
  UI.CreateWindow()
  currentTab = key
  win:Show()
  UI.RefreshWindow()
end

---------------------------------------------------------------------------
-- Contenido de las pestanas
---------------------------------------------------------------------------
local function add(out, text, btn, fn, kind, btn2, fn2, kind2)
  out[#out + 1] = { text = text, btn = btn, fn = fn, kind = kind, btn2 = btn2, fn2 = fn2, kind2 = kind2 }
end
local function header(out, text) out[#out + 1] = { text = string.upper(text), header = true } end
local function gap(out) out[#out + 1] = { text = "", gap = true } end
local function pct(v) return floor(v + 0.5) end
local casinoBet = 10 -- apuesta elegida (casino y apuestas de aventura)
local function intro(out, text) out[#out + 1] = { text = c("muted", text) } end

local function tabEstado(S, out)
  local st = displayStatus(S)
  intro(out, "Cómo está la mascota y qué necesita. Haced misiones, pescad o jugad juntos para cuidarla.")
  header(out, "Resumen")
  add(out, c("white", petName(S)) .. "   " .. c("muted", stageText(S) .. " · generación " .. S.gen))
  add(out, "Estado: " .. c((st == "enferma" or st == "agonizando") and "red" or "green", STATUS_TXT[st] or st))
  if S.padrino then add(out, "Padrino/Madrina del nombre: " .. ns.Short(S.padrino)) end
  local lo, hi = stageRange(S)
  add(out, "Experiencia: " .. c("purple", floor(S.xp)) .. (hi and c("muted", " / " .. hi .. " para la siguiente fase") or ""))
  if S.stage == 3 and not S.has60 then add(out, c("muted", "Para ser legendaria alguien de la guild tiene que llegar a nivel 60.")) end
  if S.stage > 0 then
    add(out, c("ffff9940", "Hambre " .. pct(S.H)) .. "    " .. c("ffffd64d", "Felicidad " .. pct(S.F)) .. "    " .. c("ff66b3ff", "Aventura " .. pct(S.A)))
  else
    add(out, c("muted", "Es un huevo: no necesita comer. Ganad XP para que se abra."))
  end
  if S.scars > 0 then add(out, "Cicatrices de rescates: " .. S.scars) end
  if S.trauma then add(out, c("muted", "Trauma: la anterior murió de hambre, así que esta come más a menudo.")) end
  if S.equipped then add(out, "Lleva puesto: " .. c("accent", ns.COSMETICS[S.equipped].name)) end
  if S.bdayUntil and S.t < S.bdayUntil then add(out, c("pink", "¡Es su cumplemés! XP doble durante " .. ns.FmtTime(S.bdayUntil - S.t))) end

  local now = GetServerTime()
  if S.rescue then
    local def = ns.RESCUES[S.rescue.idx]
    local parts = {}
    for _, k in ipairs(ns.KEYS) do
      if def.goal[k] then parts[#parts + 1] = k .. " " .. (S.rescue.prog[k] or 0) .. "/" .. def.goal[k] end
    end
    gap(out); header(out, "¡Rescate!")
    add(out, c("red", def.txt .. " - quedan " .. ns.FmtTime(S.rescue.start + C.RESCUE_WINDOW - now)))
    add(out, "Progreso: " .. table.concat(parts, ", ") .. c("muted", "  (q misiones, fi pesca, b jefes, z lugares, l niveles)"))
  elseif S.status == "enferma" and S.zeroSince then
    gap(out)
    add(out, c("red", "Enferma: si no come, agonizará en " .. ns.FmtTime(S.zeroSince + C.AGONY_AFTER - now)))
  end
  if S.cap then
    local def = ns.CAPRICHOS[S.cap.idx]
    gap(out); header(out, "Capricho de ahora")
    if S.cap.done then add(out, c("green", "Cumplido: ") .. def.txt)
    else add(out, def.txt .. c("muted", "  (" .. S.cap.prog .. "/" .. def.n .. ")")) end
  end
  gap(out); header(out, "Cuidarla")
  local me = ns.MyKey()
  add(out, "Tus caricias de hoy: " .. ((S.pets and S.pets[me]) or 0) .. "/" .. C.PETS_PER_DAY, "Acariciar", function() ns.Pet(); UI.RefreshWindow() end, "primary")
  if S.stage > 0 then
    local carrying, untilT = ns.Carrying()
    local wait = ns.CarryWait()
    if carrying then
      add(out, c("ffff9940", "La llevas contigo (modo valiente) " .. ns.FmtTime(untilT - GetServerTime()) .. " más: XP doble, pero puede morir si mueres en una mazmorra."),
        "Soltarla", function() ns.Carry(false) end, "ghost")
    elseif wait > 0 then
      add(out, c("muted", "Modo valiente: podrás llevártela otra vez en " .. ns.FmtTime(wait) .. " (máx. 1 h, una vez cada 4 h)."))
    else
      add(out, "Modo valiente: llévala 1 h a una mazmorra (XP doble, 10% de morir si mueres). Una vez cada 4 h.", "Llevármela", function()
        local ok, err = ns.Carry(true); if not ok then ns.Print(err) end
      end, "danger")
    end
  end
  if ns.PendingCount("q") + ns.PendingCount("fi") + ns.PendingCount("z") + ns.PendingCount("b") + ns.PendingCount("l") > 0 then
    add(out, c("muted", "Tienes aportaciones pendientes (se envían cada 5 min)."), "Enviar ya", function() ns.Flush() end)
  end
  gap(out); header(out, "Esta generación")
  local cn = S.cnt
  add(out, string.format("%d misiones · %d niveles · %d peces · %d lugares · %d jefes · %d muertes · %d caprichos · %d aventuras",
    cn.q, cn.l, cn.fi, cn.z, cn.b, cn.d, cn.cap, cn.exp or 0))
end

local function tabAventuras(S, out, inp)
  local now = GetServerTime()
  local x = S.exp
  local me = ns.MyKey()
  intro(out, "Se propone, se vota 3 minutos y, si sale, se va. Puede volver con XP, herida... o no volver.")
  header(out, "Aventura actual")
  if x and x.state == "away" then
    local tier = ns.ADVENTURES[x.tier]
    add(out, c("blue", petName(S) .. " está en " .. x.dest) .. c("muted", "  (aventura " .. tier.name .. ", la envió " .. ns.Short(x.a) .. ")"))
    add(out, "Vuelve en " .. c("white", ns.FmtTime(x.back - now)) .. ". Puede volver con XP, herida... o no volver.")
  elseif x and x.state == "vote" then
    local tier = ns.ADVENTURES[x.tier]
    add(out, c("accent", ns.Short(x.a) .. " propone ir a " .. x.dest .. " (aventura " .. tier.name .. ")"))
    add(out, "Votos: " .. c("green", x.yes .. " sí") .. " · " .. c("red", x.no .. " no") .. c("muted", "   ·   quedan " .. ns.FmtTime(x.t + C.EXP_VOTE_WINDOW - now) ..
      "   ·   hacen falta " .. C.EXP_MIN_YES .. " sí y más sí que no"))
    if not x.voters[me] then
      add(out, "¿La mandamos?", "Sí", function() ns.VoteAdventure(true) end, "success", "No", function() ns.VoteAdventure(false) end, "danger")
    else
      add(out, c("muted", "Ya has votado (" .. (x.votes[me] and "sí" or "no") .. ")."))
    end
  else
    add(out, c("muted", "La mascota está en casa."))
  end

  -- apuestas a como vuelve
  if x then
    local closeT = (x.state == "away") and (x.back - C.BET_CLOSE) or (x.t + C.EXP_VOTE_WINDOW + ns.ADVENTURES[x.tier].dur - C.BET_CLOSE)
    gap(out); header(out, "Apuesta: ¿cómo vuelve?")
    local mine = x.bets and x.bets[me]
    local names = { bien = "Vuelve bien", herida = "Vuelve herida", muerta = "No vuelve" }
    if mine then
      add(out, "Has apostado " .. c("accent", mine.amt .. " fichas") .. " a " .. c("white", names[mine.o]) .. " (x" .. mine.mult .. ")  ->  si aciertas cobras " .. c("green", floor(mine.amt * mine.mult)))
    elseif now >= closeT then
      add(out, c("muted", "Apuestas cerradas."))
    else
      local odds, prob = ns.Sim.BetOdds(S, x)
      inp[#inp + 1] = { label = "Cuánto apuestas (ahora: " .. casinoBet .. " fichas; tienes " .. ns.Chips() .. ")", btn = "Cambiar", fn = function(txt)
        local n = floor(tonumber(txt) or 0)
        if n >= 1 and n <= C.MAX_BET then casinoBet = n; UI.RefreshWindow() else ns.Print("Entre 1 y " .. C.MAX_BET .. ".") end
      end }
      add(out, c("muted", "Una apuesta por persona. Cierran en " .. ns.FmtTime(closeT - now) .. "."))
      for _, o in ipairs({ "bien", "herida", "muerta" }) do
        if odds[o] then
          local col = (o == "bien") and "green" or (o == "herida") and "ffff9940" or "red"
          add(out, c(col, names[o]) .. "   " .. c("white", "x" .. odds[o]) .. c("muted", "   (" .. prob[o] .. "%)  ·  " .. casinoBet .. " -> " .. floor(casinoBet * odds[o])),
            "Apostar " .. casinoBet, function()
              local ok, err = ns.BetAdventure(o, casinoBet)
              if ok then ns.Print("Apuesta hecha: " .. casinoBet .. " fichas a '" .. names[o] .. "'.") else ns.Print(err) end
            end, o == "muerta" and "danger" or "primary")
        end
      end
    end
    local nb = 0
    for _ in pairs(x.bets or {}) do nb = nb + 1 end
    if nb > 0 then add(out, c("muted", nb .. (nb == 1 and " persona ha apostado." or " personas han apostado."))) end
  end

  gap(out); header(out, "Mandarla de aventura")
  local can = S.stage > 0 and not S.rescue and not x
  if S.stage == 0 then add(out, c("muted", "Un huevo no puede ir de aventura."))
  elseif S.rescue then add(out, c("red", "Está agonizando: primero hay que rescatarla."))
  elseif x then add(out, c("muted", "Espera a que termine la aventura actual.")) end
  for _, key in ipairs(ns.ADVENTURE_ORDER) do
    local tier = ns.ADVENTURES[key]
    local death, hurt = ns.Sim.AdventureRisk(S, { tier = key })
    local txt = c("white", "Aventura " .. tier.name) .. c("muted", string.format("   %d min · +%d XP · %d%% herida · ", floor(tier.dur / 60), tier.xp, hurt)) ..
      c(death >= 10 and "red" or "ffff9940", death .. "% muerte") .. c("muted", " · +" .. tier.chips .. " fichas a quien vote sí")
    if can then
      add(out, txt, "Proponer", function()
        local ok, err = ns.ProposeAdventure(key)
        if not ok then ns.Print(err) end
      end, key == "peligrosa" and "danger" or "primary")
    else
      add(out, txt)
    end
  end
  add(out, c("muted", "Menos riesgo cuanto más mayor es; más si tiene hambre o está triste (barras < 30)."))

  gap(out); header(out, "Últimas aventuras")
  if #S.expLog == 0 then add(out, c("muted", "Todavía ninguna.")) end
  for i = #S.expLog, 1, -1 do
    local e = S.expLog[i]
    local res = (e.result == "bien") and c("green", "volvió bien (+" .. e.xp .. " XP)")
      or (e.result == "herida") and c("ffff9940", "volvió herida (+" .. e.xp .. " XP)")
      or c("red", "no volvió")
    add(out, date("%d/%m %H:%M", e.t) .. "   " .. e.dest .. c("muted", " (" .. ns.ADVENTURES[e.tier].name .. ", " .. ns.Short(e.a) .. ")") .. "  -  " .. res)
  end
end


local function duelRows(S, out, me)
  local any = false
  local ids = {}
  for id in pairs(S.duels) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local d = S.duels[id]
    any = true
    if d.state == "pending" then
      local txt = c("white", ns.Short(d.a)) .. " reta a " .. c("white", ns.Short(d.b)) .. " por " .. c("accent", d.bet .. " fichas") ..
        c("muted", "   (caduca en " .. ns.FmtTime(d.t + C.DR_ACCEPT - GetServerTime()) .. ")")
      if d.b == me and d.a ~= me then
        add(out, c("accent", "¡TE RETAN!  ") .. txt, "Aceptar", function() local ok, e = ns.AcceptDuel(id); if not ok then ns.Print(e) end end, "success")
      else add(out, txt) end
    else
      local last = d.rolls[#d.rolls]
      local txt = c("white", ns.Short(d.a)) .. " vs " .. c("white", ns.Short(d.b)) .. c("muted", "  ·  " .. d.bet * 2 .. " en juego  ·  ") ..
        (last and (ns.Short(last.a) .. " sacó " .. c("accent", last.v) .. "  ·  ") or "") .. "tira " .. c("accent", ns.Short(d.turn)) .. c("muted", " (1-" .. d.cur .. ")")
      if d.turn == me then add(out, c("green", "¡TU TURNO!  ") .. txt, "¡TIRAR!", function() ns.RollDuel(id) end, "primary")
      else add(out, txt) end
    end
  end
  if not any then add(out, c("muted", "Sin duelos ahora. Elige a alguien arriba y pulsa Retar.")) end
end

local function tabJugar(S, out, inp)
  local me = ns.MyKey()
  inp[#inp + 1] = { kind = "picker", label = "Deathroll: elige a quién retar (verde = conectado) · apuestas lo que marques abajo", btn = "Retar",
    placeholder = "Elige a quién retar...",
    options = function()
      local opts = {}
      for _, p in ipairs(ns.AddonPlayers()) do
        opts[#opts + 1] = { value = p.a, text = p.name, right = p.chips .. " fichas" .. (p.online and "" or "  ·  desconectado"), online = p.online }
      end
      return opts
    end,
    fn = function(o)
      local ok, res = ns.Challenge(o.value, casinoBet)
      if ok then ns.Print("Has retado a " .. ns.Short(res) .. " por " .. casinoBet .. " fichas.") else ns.Print(res) end
    end }
  header(out, "Deathroll")
  duelRows(S, out, me)
  gap(out); header(out, "Lo último en el casino")
  if #S.feed == 0 then add(out, c("muted", "Aún nadie ha jugado.")) end
  for i = #S.feed, max(1, #S.feed - 9), -1 do
    local f = S.feed[i]
    add(out, c("muted", date("%H:%M", f.t)) .. "   " .. f.x)
  end
end

local function tabFichas(S, out, inp)
  local me = ns.MyKey()
  local officer = ns.IsOfficer(ns.Me())
  local endT = ns.Sim.WeekStart(S.casinoWeek + 1)
  local pos, n = ns.ChipRank()
  intro(out, "Gana la semana quien tenga más fichas. El lunes todos vuelven a " .. C.CHIPS_START .. ".")
  header(out, "Premio de la semana")
  add(out, S.prize and c("accent", S.prize) or c("muted", "Aún sin premio" .. (officer and ": ponlo en el cuadro de arriba." or ".")))
  add(out, "Acaba el " .. c("white", date("%d/%m a las %H:%M", endT)) .. c("muted", "   (quedan " .. ns.FmtTime(endT - GetServerTime()) .. ")"))
  add(out, "Tienes " .. c("accent", ns.Chips() .. " fichas") .. " y vas " .. c("white", pos .. "º") .. c("muted", " de " .. n))
  gap(out); header(out, "Cómo ganar fichas")
  add(out, c("white", "+" .. C.CHIPS_DAILY) .. "   cada día que juegas")
  add(out, c("white", "+1") .. "   por cada " .. C.CHIPS_PER_XP .. " XP que das a la mascota (misiones, niveles, pesca, jefes...)")
  add(out, c("white", "+" .. C.CAP_CHIPS) .. "   si ayudas a cumplir un capricho")
  add(out, c("white", "+" .. C.RESCUE_CHIPS) .. "   si ayudas a rescatarla cuando agoniza")
  add(out, c("white", "+10 / 25 / 60") .. "   si votaste sí y vuelve bien de una aventura")
  add(out, c("white", "x1,1 a x30") .. "   acertando cómo vuelve de una aventura (pestaña Aventuras)")
  add(out, c("white", "Casino") .. "   tragaperras, dados y deathroll (pestaña Jugar)")
  gap(out); header(out, "Ranking de la semana")
  local list = {}
  for a, v in pairs(S.chips) do list[#list + 1] = { a = a, v = v } end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.a < y.a end)
  if #list == 0 then add(out, c("muted", "Nadie tiene fichas todavía esta semana.")) end
  local medal = { "accent", "ffd9d9e6", "ffd99a59" }
  for i = 1, min(10, #list) do
    local name = ns.Short(list[i].a)
    if list[i].a == me then name = name .. " (tú)" end
    add(out, c(medal[i] or "white", i .. ".  " .. name) .. "   " .. c("accent", list[i].v .. " fichas") ..
      ((i == 1 and S.prize) and c("muted", "   (se lleva el premio si acaba así)") or ""))
  end
  gap(out); header(out, "Ganadores anteriores")
  if #S.seasons == 0 then add(out, c("muted", "Todavía no ha terminado ninguna semana.")) end
  for i = #S.seasons, 1, -1 do
    local se = S.seasons[i]
    local names = {}
    for j, a in ipairs(se.winners) do names[j] = ns.Short(a) end
    local txt = c("muted", "Semana del " .. date("%d/%m", ns.Sim.WeekStart(se.week)) .. ":  ") .. c("accent", table.concat(names, " y ")) ..
      c("muted", " · " .. se.chips .. " fichas") .. (se.prize and (" · " .. se.prize) or "") ..
      (se.delivered and c("green", "  [entregado]") or (se.prize and c("red", "  pendiente de entregar") or ""))
    if officer and se.prize and not se.delivered then
      local wk = se.week
      add(out, txt, "Entregado", function() ns.MarkDelivered(wk) end, "success")
    else
      add(out, txt)
    end
  end
  if officer then
    inp[#inp + 1] = { label = "Oficiales: premio de esta semana (p. ej. 500 de oro, una montura...)", btn = "Poner premio", fn = function(txt)
      local ok, res = ns.SetPrize(txt)
      if ok then ns.Print("Premio de la semana: " .. res) else ns.Print(res) end
    end }
  end
end

local function tabPerfil(S, out, inp)
  local me = ns.MyKey()
  intro(out, "Todos los personajes de tu cuenta son un mismo jugador: comparten fichas, puesto, votos y paga diaria.")
  header(out, "Cómo te ven los demás")
  add(out, "Te llamas " .. c("accent", ns.Short(me)) .. (S.nick[me] and c("muted", "   (apodo)") or c("muted", "   (nombre de tu personaje; ponte un apodo)")))
  local last = S.nickT[me]
  if last and GetServerTime() < last + C.DAY then
    add(out, c("muted", "Podrás cambiar el apodo otra vez en " .. ns.FmtTime(last + C.DAY - GetServerTime()) .. "."))
  else
    inp[#inp + 1] = { label = "Tu apodo (2-16 caracteres, una vez al día)", btn = "Guardar apodo", fn = function(txt)
      local ok, res = ns.SetNick(txt)
      if ok then ns.Print("Ahora te llamas " .. res .. ".") else ns.Print(res) end
    end }
  end
  gap(out); header(out, "Tus personajes")
  local chars = ns.MyChars()
  if #chars == 0 then add(out, c("muted", "Entra con tus personajes de la guild y aparecerán aquí.")) end
  for _, ch in ipairs(chars) do add(out, ch.name .. (ch.isMe and c("green", "   (estás con este)") or "")) end
  gap(out); header(out, "Tus números")
  local pos, n = ns.ChipRank()
  add(out, "Fichas: " .. c("accent", ns.Chips()) .. c("muted", "   ·   puesto " .. tostring(pos) .. "º de " .. n .. " esta semana"))
  add(out, "XP que le has dado a " .. petName(S) .. ": " .. c("purple", floor(S.contrib[me] or 0)) .. c("muted", "   ·   hoy: " .. floor(S.today[me] or 0)))
  add(out, "Caricias de hoy: " .. ((S.pets and S.pets[me]) or 0) .. "/" .. C.PETS_PER_DAY)
  local wait = ns.CarryWait()
  if ns.Carrying() then add(out, c("ffff9940", "Llevas a la mascota contigo (modo valiente)."))
  elseif wait > 0 then add(out, c("muted", "Modo valiente disponible en " .. ns.FmtTime(wait) .. "."))
  else add(out, "Modo valiente disponible (pestaña Inicio).") end
end

local function tabAyuda(S, out)
  intro(out, "Resumen rápido de cada sección. Todo también se puede hacer con /mascota.")
  header(out, "Mascota")
  add(out, c("white", "Inicio") .. "   cómo está, su capricho, rescates y modo valiente")
  add(out, c("white", "Aventuras") .. "   mandarla de aventura (se vota) y apostar a cómo vuelve")
  add(out, c("white", "Armario") .. "   votar qué lleva puesto")
  header(out, "Guild")
  add(out, c("white", "Votaciones") .. "   nombre de la mascota (10 min) y epitafios")
  add(out, c("white", "Ranking") .. "   quién la cuida más")
  add(out, c("white", "Historia") .. "   cementerio y álbum de recuerdos")
  header(out, "Casino")
  add(out, c("white", "Jugar") .. "   tragaperras, dados y deathroll")
  add(out, c("white", "Fichas y premio") .. "   premio semanal, ranking y cómo ganar fichas")
  header(out, "Comandos")
  add(out, "/mascota  ·  /mascota estado  ·  /mascota fichas  ·  /mascota acariciar")
  add(out, "/mascota apodo Nombre  ·  /mascota reto Nombre Apellido 50  ·  /mascota aceptar  ·  /mascota tirar")
  add(out, "/mascota aventura facil|media|peligrosa  ·  /mascota si  ·  /mascota no")
  add(out, "/mascota tamaño ventana 120  ·  /mascota reset  ·  /mascota mostrar")
end

-------------------------------------------------------------------------
-- Escenario visual del casino (tragaperras y dados)
-------------------------------------------------------------------------
UI.STAGE_H = 236
local stage
local anim -- { kind = "slot"|"dice", t0, result, stopAt }
local BETS = { 10, 50, 100, 250, 500 }
local PIPS = {
  [1] = { "c" }, [2] = { "tl", "br" }, [3] = { "tl", "c", "br" }, [4] = { "tl", "tr", "bl", "br" },
  [5] = { "tl", "tr", "c", "bl", "br" }, [6] = { "tl", "tr", "ml", "mr", "bl", "br" },
}
local PIP_POS = { tl = { -14, 14 }, tr = { 14, 14 }, ml = { -14, 0 }, mr = { 14, 0 }, bl = { -14, -14 }, br = { 14, -14 }, c = { 0, 0 } }

function UI.Animating() return anim ~= nil end

local function makeDie(parent)
  local d = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  d:SetSize(58, 58)
  flat(d, { 0.94, 0.92, 0.86, 1 }, { 0.55, 0.5, 0.42, 1 })
  d.pips = {}
  for k, pos in pairs(PIP_POS) do
    local t = d:CreateTexture(nil, "OVERLAY")
    t:SetSize(10, 10)
    t:SetPoint("CENTER", d, "CENTER", pos[1], pos[2])
    t:SetColorTexture(0.12, 0.1, 0.1, 1)
    d.pips[k] = t
  end
  d.SetFace = function(self, n)
    for k, t in pairs(self.pips) do t:Hide() end
    for _, k in ipairs(PIPS[n] or {}) do self.pips[k]:Show() end
  end
  d:SetFace(6)
  return d
end

local function setBetButtons()
  for _, b in ipairs(stage.bets) do b:SetKind(b.value == casinoBet and "primary" or "ghost") end
  stage.chips:SetText(ns.Chips() .. " fichas")
end

local function result(txt, col)
  stage.res:SetText(txt)
  stage.res:SetTextColor(col[1], col[2], col[3])
end

local function startAnim(kind)
  anim = { kind = kind, t0 = GetTime() }
  stage.res:SetText("")
  if kind == "slot" then stage.slotRes:SetText("") else stage.diceRes:SetText("") end
end

local function finishSlot(r)
  local mult = r.win / r.bet
  if r.win > r.bet then
    stage.slotRes:SetText("+" .. r.win)
    stage.slotRes:SetTextColor(T.green[1], T.green[2], T.green[3])
    result(mult >= 10 and ("¡¡JACKPOT x" .. mult .. "!!") or ("¡GANAS x" .. mult .. "!"), T.green)
    pcall(PlaySound, 888)
    UI.Bounce()
  elseif r.win == r.bet then
    stage.slotRes:SetText("=")
    stage.slotRes:SetTextColor(T.joy[1], T.joy[2], T.joy[3])
    result("Recuperas la apuesta", T.joy)
  else
    stage.slotRes:SetText("-" .. r.bet)
    stage.slotRes:SetTextColor(T.red[1], T.red[2], T.red[3])
    result("Sin premio... ¡otra!", T.muted)
  end
end

local function finishDice(r)
  local sum = r.d[1] + r.d[2]
  if r.win > r.bet then
    stage.diceRes:SetText(sum .. "!  +" .. r.win)
    stage.diceRes:SetTextColor(T.green[1], T.green[2], T.green[3])
    result("¡ACIERTAS! x" .. (r.win / r.bet), T.green)
    pcall(PlaySound, 888)
    UI.Bounce()
  else
    stage.diceRes:SetText(sum .. "   -" .. r.bet)
    stage.diceRes:SetTextColor(T.red[1], T.red[2], T.red[3])
    result("Falla... ¡otra!", T.muted)
  end
end

local function stageUpdate()
  if not anim then return end
  local t = GetTime() - anim.t0
  local r = anim.result
  if anim.kind == "slot" then
    for i = 1, 3 do
      local reel = stage.reels[i]
      local stopT = 0.7 + (i - 1) * 0.35
      if r and t >= stopT and r.s then
        reel.icon:SetTexture(ns.SLOT_ICONS[r.s[i]])
        reel:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 1)
      else
        reel.icon:SetTexture(ns.SLOT_ICONS[math.random(#ns.SLOT_ICONS)])
      end
    end
    if r and t >= 0.7 + 2 * 0.35 then anim = nil; finishSlot(r); UI.RefreshWindow() end
  else
    if r and t >= 0.8 and r.d then
      stage.dice[1]:SetFace(r.d[1]); stage.dice[2]:SetFace(r.d[2])
      anim = nil; finishDice(r); UI.RefreshWindow()
    else
      stage.dice[1]:SetFace(math.random(6)); stage.dice[2]:SetFace(math.random(6))
    end
  end
  if anim and t > 6 then anim = nil; result("Sin respuesta... prueba otra vez", T.muted) end
end

local function card(parent, w, title)
  local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  f:SetSize(w, 182)
  flat(f, T.panel, T.border)
  f.title = font(f, "GameFontNormal", T.accent)
  f.title:SetPoint("TOP", f, "TOP", 0, -10)
  f.title:SetJustifyH("CENTER")
  f.title:SetText(title)
  return f
end

local function createStage()
  stage = CreateFrame("Frame", nil, win.content)
  stage:SetHeight(UI.STAGE_H)
  stage:SetScript("OnUpdate", stageUpdate)

  -- tragaperras
  local slot = card(stage, 290, "TRAGAPERRAS")
  slot:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
  stage.slot = slot
  stage.reels = {}
  for i = 1, 3 do
    local reel = CreateFrame("Frame", nil, slot, "BackdropTemplate")
    reel:SetSize(66, 66)
    reel:SetPoint("TOP", slot, "TOP", (i - 2) * 76, -34)
    flat(reel, T.bg, T.border)
    reel.icon = reel:CreateTexture(nil, "ARTWORK")
    reel.icon:SetPoint("TOPLEFT", reel, "TOPLEFT", 3, -3)
    reel.icon:SetPoint("BOTTOMRIGHT", reel, "BOTTOMRIGHT", -3, 3)
    reel.icon:SetTexture(ns.SLOT_ICONS[({ 5, 6, 2 })[i]])
    stage.reels[i] = reel
  end
  stage.slotRes = font(slot, "GameFontNormalLarge", T.text)
  stage.slotRes:SetPoint("TOP", slot, "TOP", 0, -108)
  stage.slotRes:SetJustifyH("CENTER")
  local spin = button(slot, 150, 30, "TIRAR", "primary", function()
    if anim then return end
    local ok, err = ns.PlaySlots(casinoBet)
    if not ok then result(err or "No se puede", T.red); return end
    for i = 1, 3 do stage.reels[i]:SetBackdropBorderColor(T.border[1], T.border[2], T.border[3], 1) end
    startAnim("slot")
    ns.Recompute()
  end)
  spin:SetPoint("BOTTOM", slot, "BOTTOM", 0, 12)
  spin.label:SetFontObject(GameFontNormal)
  local pay = font(slot, "GameFontHighlightSmall", T.muted)
  pay:SetPoint("BOTTOM", spin, "TOP", 0, 6)
  pay:SetJustifyH("CENTER")
  pay:SetText("3 iguales: x8 a x50  ·  2 iguales: recuperas")

  -- dados
  local dice = card(stage, 290, "DADOS")
  dice:SetPoint("TOPLEFT", slot, "TOPRIGHT", 12, 0)
  stage.diceCard = dice
  stage.dice = { makeDie(dice), makeDie(dice) }
  stage.dice[1]:SetPoint("TOP", dice, "TOP", -36, -36)
  stage.dice[2]:SetPoint("TOP", dice, "TOP", 36, -36)
  stage.diceRes = font(dice, "GameFontNormalLarge", T.text)
  stage.diceRes:SetPoint("TOP", dice, "TOP", 0, -104)
  stage.diceRes:SetJustifyH("CENTER")
  local function diceBtn(label, choice, x, kind)
    local b = button(dice, 84, 30, label, kind, function()
      if anim then return end
      local ok, err = ns.PlayDice(casinoBet, choice)
      if not ok then result(err or "No se puede", T.red); return end
      startAnim("dice")
      ns.Recompute()
    end)
    b:SetPoint("BOTTOM", dice, "BOTTOM", x, 12)
    return b
  end
  diceBtn("BAJO  x2", "bajo", -90, "ghost")
  diceBtn("7  x5", "siete", 0, "primary")
  diceBtn("ALTO  x2", "alto", 90, "ghost")
  local dpay = font(dice, "GameFontHighlightSmall", T.muted)
  dpay:SetPoint("BOTTOM", dice, "BOTTOM", 0, 48)
  dpay:SetJustifyH("CENTER")
  dpay:SetText("Bajo: 2-6   ·   Siete: 7   ·   Alto: 8-12")

  -- fila de apuesta
  local betLabel = font(stage, "GameFontNormal", T.muted)
  betLabel:SetPoint("TOPLEFT", slot, "BOTTOMLEFT", 2, -16)
  betLabel:SetText("APUESTA")
  stage.bets = {}
  for i, v in ipairs(BETS) do
    local b = button(stage, 56, 28, tostring(v), "ghost", function() casinoBet = v; setBetButtons(); UI.RefreshWindow() end)
    b.value = v
    b:SetPoint("LEFT", betLabel, "RIGHT", 12 + (i - 1) * 62, 0)
    stage.bets[i] = b
  end
  stage.chips = font(stage, "GameFontNormalLarge", T.accent)
  stage.chips:SetPoint("LEFT", stage.bets[#BETS], "RIGHT", 18, 0)
  stage.res = font(stage, "GameFontNormalLarge", T.text)
  stage.res:SetPoint("TOPLEFT", dice, "TOPRIGHT", 14, -60)
  stage.res:SetWidth(150)
  stage.res:SetJustifyH("LEFT")
end

function UI.ShowStage(top)
  if not stage then createStage() end
  stage:ClearAllPoints()
  stage:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  stage:SetPoint("RIGHT", win.content, "RIGHT", 0, 0)
  setBetButtons()
  stage:Show()
end

function UI.HideStage()
  if stage then stage:Hide() end
  anim = nil
end

-- resultado de una partida propia: si el escenario esta animando, se lo pasa
function UI.StageResult(r)
  if anim and not anim.result and ((anim.kind == "slot" and r.game == "tragaperras") or (anim.kind == "dice" and r.game == "dados")) then
    anim.result = r
    return true
  end
  return false
end

local function topList(tbl, n)
  local list = {}
  for a, v in pairs(tbl or {}) do list[#list + 1] = { a = a, v = v } end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.a < y.a end)
  local res = {}
  for i = 1, min(n, #list) do res[i] = list[i] end
  return res
end

local function tabRanking(S, out)
  intro(out, "Quién cuida más a la mascota (XP que le da). El primero del día lleva corona.")
  local who, xp = caretakerToday(S)
  header(out, "Cuidador del día")
  if who then add(out, c("accent", ns.Short(who)) .. c("muted", "  ·  " .. floor(xp) .. " XP hoy"))
  else add(out, c("muted", "Hoy nadie ha cuidado aún de la mascota.")) end
  gap(out); header(out, "Hoy")
  for i, e in ipairs(topList(S.today, 10)) do add(out, i .. ".  " .. ns.Short(e.a) .. c("muted", "   " .. floor(e.v) .. " XP")) end
  local week = {}
  for _, day in pairs(S.week or {}) do for a, v in pairs(day) do week[a] = (week[a] or 0) + v end end
  gap(out); header(out, "Últimos 7 días")
  for i, e in ipairs(topList(week, 10)) do add(out, i .. ".  " .. ns.Short(e.a) .. c("muted", "   " .. floor(e.v) .. " XP")) end
  gap(out); header(out, "Toda la vida de " .. petName(S))
  for i, e in ipairs(topList(S.contrib, 10)) do add(out, i .. ".  " .. ns.Short(e.a) .. c("muted", "   " .. floor(e.v) .. " XP")) end
end

local function tabVotos(S, out, inp)
  intro(out, "Aquí se decide el nombre de cada mascota nueva y el epitafio de las que mueren.")
  local now = GetServerTime()
  local e = S.elec
  local me = ns.MyKey()
  local officer = ns.IsOfficer(me)
  if e and not e.done then
    local left = C.MAX_VOTES - ((e.vcount and e.vcount[me]) or 0)
    header(out, "Nombre de la generación " .. S.gen)
    if not e.first then
      add(out, "Aún no hay propuestas. Con el primer nombre empieza una votación de " .. c("accent", floor(C.NAME_VOTE_WINDOW / 60) .. " minutos") .. ".")
      add(out, c("muted", "Si nadie propone nada en " .. ns.FmtTime(e.start + C.NO_NAME_DEFAULT - now) .. ", se elegirá un nombre al azar."))
    else
      add(out, c("accent", "¡Votación abierta! Quedan " .. ns.FmtTime(e.first + C.NAME_VOTE_WINDOW - now)))
      add(out, c("muted", "Puedes proponer " .. C.MAX_PROPOSALS .. " nombres y te quedan " .. left .. " votos."))
    end
    inp[#inp + 1] = { label = "Proponer nombre (2-16 letras)", btn = "Proponer", fn = function(txt)
      local ok, res = ns.ProposeName(txt)
      if ok then ns.Print("Has propuesto: " .. res) else ns.Print("Nombre no válido: " .. tostring(res)) end
    end }
    if officer then add(out, c("muted", "Eres oficial: puedes vetar nombres con el botón Vetar.")) end
    gap(out)
    local best = 0
    for _, p in ipairs(e.props) do best = max(best, e.votes[p.key] or 0) end
    for _, p in ipairs(e.props) do
      local v = e.votes[p.key] or 0
      if e.vetoed[p.key] then
        add(out, c("muted", p.name .. "  (de " .. ns.Short(p.a) .. ")  [vetado]"))
      else
        local txt = ((v > 0 and v == best) and c("accent", p.name) or c("white", p.name)) .. c("muted", "  de " .. ns.Short(p.a)) .. "   " .. v .. (v == 1 and " voto" or " votos")
        add(out, txt, left > 0 and "Votar" or nil, function() ns.VoteName(p.name) end, "primary",
          officer and "Vetar" or nil, function() ns.VetoName(p.name) end, "danger")
      end
    end
  else
    header(out, "Nombre")
    add(out, "El nombre de " .. c("accent", petName(S)) .. " ya está decidido.")
    gap(out); header(out, "Banco de nombres para la próxima")
    inp[#inp + 1] = { label = "Guardar un nombre para la próxima mascota", btn = "Guardar", fn = function(txt)
      local ok, res = ns.ProposeName(txt)
      if ok then ns.Print("Guardado en el banco: " .. res) else ns.Print("Nombre no válido: " .. tostring(res)) end
    end }
    for _, p in ipairs(S.bank) do
      add(out, p.name .. c("muted", "  de " .. ns.Short(p.a)), officer and "Vetar" or nil, function() ns.VetoName(p.name) end, "danger")
    end
    if #S.bank == 0 then add(out, c("muted", "(vacío)")) end
  end

  local epi = S.epi
  if epi then
    gap(out); header(out, "Epitafio para " .. epi.tomb.name)
    add(out, c("muted", "Quedan " .. ns.FmtTime(epi.deadline - now) .. ". Una frase por persona y un voto."))
    if not epi.authors[me] then
      inp[#inp + 1] = { label = "Tu epitafio para " .. epi.tomb.name, btn = "Proponer", fn = function(txt)
        if ns.ProposeEpitaph(txt) then ns.Print("Epitafio propuesto.") end
      end }
    end
    local voted = epi.voted[me]
    for _, p in ipairs(epi.props) do
      add(out, "\"" .. p.text .. "\"" .. c("muted", "  - " .. ns.Short(p.a) .. " · " .. (epi.votes[p.id] or 0)),
        not voted and "Votar" or nil, function() ns.VoteEpitaph(p.id) end, "primary")
    end
    if #epi.props == 0 then add(out, c("muted", "Nadie ha escrito un epitafio todavía.")) end
  end
end

local function tabCosmeticos(S, out)
  intro(out, "Cosas que se desbloquean entre todos. Vota qué lleva puesto.")
  header(out, "Lleva puesto")
  add(out, S.equipped and c("accent", ns.COSMETICS[S.equipped].name) or c("muted", "Nada"))
  add(out, c("muted", "Cada uno vota qué lleva; cuentan los votos de los últimos 7 días."))
  gap(out); header(out, "Armario")
  for _, key in ipairs(ns.COSMETIC_ORDER) do
    local def = ns.COSMETICS[key]
    if S.unlocked[key] then
      local n = (S.cosVotes and S.cosVotes[key]) or 0
      add(out, c("green", def.name) .. c("muted", "   " .. n .. " votos"), "Ponérselo", function() ns.VoteCosmetic(key) end, "primary")
    else
      add(out, c("muted", def.name .. "  ·  " .. def.how))
    end
  end
end

local function tombRows(out, tb, pending)
  local days = floor((tb.died - tb.born) / C.DAY)
  local stage = ns.STAGES[tb.stage] or "?"
  if tb.branch and tb.stage >= 3 then stage = stage .. " " .. ns.BRANCHES[tb.branch].name end
  local cause = ns.CAUSES[tb.cause] or "murió"
  if tb.cause == "valiente" and tb.by then cause = cause .. " junto a " .. ns.Short(tb.by)
  elseif tb.cause == "aventura" and tb.by then cause = cause .. " (la envió " .. ns.Short(tb.by) .. ")" end
  add(out, c("white", tb.name) .. c("muted", "   gen. " .. tb.gen .. " · " .. stage .. " · " .. days .. " días · " .. cause))
  add(out, c("muted", date("%d/%m/%Y", tb.born) .. " - " .. date("%d/%m/%Y", tb.died) ..
    (tb.caretaker and (" · cuidador: " .. ns.Short(tb.caretaker)) or "") ..
    (tb.scars and tb.scars > 0 and (" · " .. tb.scars .. " cicatrices") or "")))
  if pending then add(out, c("purple", "Epitafio en votación..."))
  else add(out, c("purple", "\"" .. (tb.epitaph or "") .. "\"")) end
  gap(out)
end

local function tabCementerio(S, out)
  header(out, "Cementerio")
  if S.epi then tombRows(out, S.epi.tomb, true) end
  for i = #S.cemetery, 1, -1 do tombRows(out, S.cemetery[i], false) end
  if not S.epi and #S.cemetery == 0 then add(out, c("muted", "El cementerio está vacío. Que siga así...")) end
end

local function tabAlbum(S, out)
  header(out, "Álbum")
  for i = #S.album, 1, -1 do
    local e = S.album[i]
    add(out, c("muted", date("%d/%m %H:%M", e.t)) .. "   " .. e.x)
  end
end

local function tabHistoria(S, out)
  intro(out, "Las mascotas que se fueron y los momentos de la guild.")
  tabCementerio(S, out)
  gap(out)
  tabAlbum(S, out)
end

function UI.RefreshWindow()
  if not win or not win:IsShown() then return end
  local S = ns.S
  local me = ns.MyKey()
  for key, b in pairs(win.tabs) do
    local active = (key == currentTab)
    b:SetBackdropColor(1, 1, 1, active and 0.07 or 0)
    if active then b.mark:Show(); b.label:SetTextColor(T.text[1], T.text[2], T.text[3])
    else b.mark:Hide(); b.label:SetTextColor(T.muted[1], T.muted[2], T.muted[3]) end
    b.dot:Hide()
  end
  local out, inp = {}, {}
  if not S then
    win.title:SetText("Mascota de Guild")
    win.subtitle:SetText(IsInGuild() and "Esperando datos de la guild..." or "Tienes que estar en una guild")
    win.chips:SetText("")
    win.hIcon:SetTexture(ItemIcon(ns.STAGE_ICON[0]))
    add(out, c("muted", "Todavía no hay mascota. Haced misiones o pescad para que aparezca el huevo."))
  else
    win.title:SetText(petName(S))
    win.subtitle:SetText(stageText(S) .. "  ·  generación " .. S.gen .. "  ·  " .. (STATUS_TXT[displayStatus(S)] or ""))
    win.chips:SetText(ns.Chips() .. " fichas")
    win.hIcon:SetTexture(ItemIcon(ns.STAGE_ICON[S.stage] or ns.STAGE_ICON[0]))
    -- puntos rojos: cosas que requieren tu atencion
    if S.exp and S.exp.state == "vote" and not S.exp.voters[me] then win.tabs.aventuras.dot:Show() end
    if (S.elec and not S.elec.done and S.elec.first) or (S.epi and not S.epi.voted[me]) then win.tabs.votos.dot:Show() end
    if ns.IsOfficer(me) then
      for _, se in ipairs(S.seasons) do if se.prize and not se.delivered then win.tabs.fichas.dot:Show() end end
    end
    for _, d in pairs(S.duels) do
      if (d.state == "pending" and ns.SamePlayer(d.b, me) and not ns.SamePlayer(d.a, me)) or (d.state == "playing" and ns.SamePlayer(d.turn, me)) then win.tabs.jugar.dot:Show() end
    end
    if currentTab == "inicio" then tabEstado(S, out)
    elseif currentTab == "aventuras" then tabAventuras(S, out, inp)
    elseif currentTab == "armario" then tabCosmeticos(S, out)
    elseif currentTab == "votos" then tabVotos(S, out, inp)
    elseif currentTab == "ranking" then tabRanking(S, out)
    elseif currentTab == "historia" then tabHistoria(S, out)
    elseif currentTab == "jugar" then tabJugar(S, out, inp)
    elseif currentTab == "fichas" then tabFichas(S, out, inp)
    elseif currentTab == "perfil" then tabPerfil(S, out, inp)
    elseif currentTab == "ayuda" then tabAyuda(S, out) end
  end
  for i = 1, 3 do
    local w, def = inputs[i], inp[i]
    if def then
      w.label:SetText(def.label); w.btn:SetLabel(def.btn); w.box.fn = def.fn
      if def.kind == "picker" then
        if w.def ~= nil and w.def.kind ~= "picker" then w.value = nil end
        w.box:Hide(); w.dd:Show()
        w.dd:SetLabel(w.value and w.value.text or def.placeholder or "Elige...")
      else
        w.value = nil
        w.dd:Hide(); w.box:Show()
      end
      w.def = def
      w.holder:Show()
    else
      w.def, w.value = nil, nil
      w.holder:Hide()
    end
  end
  local top = -(#inp * 48) - (#inp > 0 and 6 or 0)
  if currentTab == "jugar" and S then
    UI.ShowStage(top)
    top = top - UI.STAGE_H - 10
  else
    UI.HideStage()
  end
  win.scroll:ClearAllPoints()
  win.scroll:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  win.scroll:SetPoint("BOTTOMRIGHT", win.content, "BOTTOMRIGHT", -22, 0)
  local y, zebra = 0, false
  for i, def in ipairs(out) do
    local r = getRow(i)
    r:ClearAllPoints()
    local h = def.gap and 10 or (def.header and 26 or ROW_H)
    r:SetHeight(h)
    r:SetPoint("TOPLEFT", win.child, "TOPLEFT", 0, -y)
    y = y + h
    r.text:SetText(def.text)
    r.accent:Hide()
    if def.header then
      r.bg:SetColorTexture(0, 0, 0, 0)
      r.text:SetFontObject(GameFontNormalSmall)
      r.text:SetTextColor(T.accent[1], T.accent[2], T.accent[3])
      r.text:ClearAllPoints(); r.text:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 2, 4)
      zebra = false
    elseif def.gap then
      r.bg:SetColorTexture(0, 0, 0, 0)
    else
      zebra = not zebra
      r.bg:SetColorTexture(1, 1, 1, zebra and 0.035 or 0.015)
      r.text:SetFontObject(GameFontHighlightSmall)
      r.text:SetTextColor(T.text[1], T.text[2], T.text[3])
      r.text:ClearAllPoints(); r.text:SetPoint("LEFT", r, "LEFT", 10, 0)
    end
    local nb = (def.btn and 1 or 0) + (def.btn2 and 1 or 0)
    r.text:SetWidth(CONTENT_W - 20 - nb * 94)
    if def.btn then r.btn:SetLabel(def.btn); r.btn:SetKind(def.kind or "ghost"); r.btn.fn = def.fn; r.btn:Show()
    else r.btn:Hide(); r.btn.fn = nil end
    if def.btn2 then
      r.btn2:ClearAllPoints()
      if def.btn then r.btn2:SetPoint("RIGHT", r.btn, "LEFT", -6, 0) else r.btn2:SetPoint("RIGHT", r, "RIGHT", -6, 0) end
      r.btn2:SetLabel(def.btn2); r.btn2:SetKind(def.kind2 or "ghost"); r.btn2.fn = def.fn2; r.btn2:Show()
    else r.btn2:Hide(); r.btn2.fn = nil end
    r:Show()
  end
  for i = #out + 1, #rows do rows[i]:Hide() end
  win.child:SetHeight(max(1, y))
end

---------------------------------------------------------------------------
-- Avisos, resultados y funeral
---------------------------------------------------------------------------
-- big = true: tambien en el centro de la pantalla (retos, tu turno)
function UI.Notify(text, big)
  ns.Print("|cffffc247" .. text .. "|r")
  UI.Say(text)
  pcall(PlaySound, 8959)
  if big and RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, "Casino: " .. text, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.8, b = 0 })
  end
  if win and win:IsShown() then UI.RefreshWindow() end
end

function UI.GameResult(r)
  if r.rejected then ns.Print("Apuesta rechazada: no tenías fichas suficientes.") return end
  if UI.StageResult(r) then return end -- lo enseña la animacion del casino
  local txt = r.roll .. "   ·   " .. ((r.win > r.bet) and ("¡ganas " .. r.win .. " fichas!") or (r.win == r.bet) and "recuperas la apuesta" or ("pierdes " .. r.bet))
  ns.Print(((r.game == "dados") and "Dados: " or "Tragaperras: ") .. txt)
  UI.Say(txt)
  if r.win > r.bet then pcall(PlaySound, 888); UI.Bounce() end
  if win and win:IsShown() then UI.RefreshWindow() end
end

local function showFuneral()
  local S = ns.S
  if not S then return end
  local tb = (S.epi and S.epi.tomb) or S.cemetery[#S.cemetery]
  if not tb then return end
  if not funeral then
    funeral = CreateFrame("Frame", "MascotaGuildFuneral", UIParent, "BackdropTemplate")
    funeral:SetSize(420, 220)
    funeral:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    funeral:SetFrameStrata("DIALOG")
    flat(funeral, T.bg, T.purple)
    funeral.icon = roundIcon(funeral, 48)
    funeral.icon:SetPoint("TOP", funeral, "TOP", 0, -16)
    funeral.icon:SetDesaturated(true)
    funeral.title = font(funeral, "GameFontNormalLarge", T.text)
    funeral.title:SetPoint("TOP", funeral.icon, "BOTTOM", 0, -8)
    funeral.title:SetJustifyH("CENTER")
    funeral.body = font(funeral, "GameFontHighlight", T.muted)
    funeral.body:SetPoint("TOPLEFT", funeral, "TOPLEFT", 20, -100)
    funeral.body:SetPoint("BOTTOMRIGHT", funeral, "BOTTOMRIGHT", -20, 48)
    funeral.body:SetJustifyH("CENTER")
    local b1 = button(funeral, 170, 26, "Escribir epitafio", "primary", function() funeral:Hide(); UI.OpenTab("votos") end)
    b1:SetPoint("BOTTOMLEFT", funeral, "BOTTOMLEFT", 24, 14)
    local b2 = button(funeral, 170, 26, "Adiós...", "ghost", function() funeral:Hide() end)
    b2:SetPoint("BOTTOMRIGHT", funeral, "BOTTOMRIGHT", -24, 14)
  end
  local days = floor((tb.died - tb.born) / C.DAY)
  local cause = ns.CAUSES[tb.cause] or "murió"
  if tb.cause == "valiente" and tb.by then cause = cause .. " junto a " .. ns.Short(tb.by)
  elseif tb.cause == "aventura" and tb.by then cause = cause .. " (la envió " .. ns.Short(tb.by) .. ")" end
  funeral.icon:SetTexture(ItemIcon(ns.STAGE_ICON[tb.stage] or ns.STAGE_ICON[0]))
  funeral.title:SetText("Descanse en paz, " .. tb.name)
  funeral.body:SetText("Generación " .. tb.gen .. " · vivió " .. days .. " días\n" .. cause ..
    (tb.caretaker and ("\nSu mejor cuidador fue " .. ns.Short(tb.caretaker) .. ".") or "") ..
    "\n\nHa aparecido un huevo nuevo. ¡Proponed nombres!")
  funeral:Show()
  pcall(PlaySound, 8959)
end

function UI.Alert(e)
  ns.Print(e.x)
  if e.k == "death" then showFuneral(); return end
  if RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, "Mascota: " .. e.x, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.8, b = 0 })
  end
  if e.k == "hatch" or e.k == "stage" or e.k == "branch" or e.k == "legend" or e.k == "rescued" or e.k == "exp_back" then
    pcall(PlaySound, 888)
    UI.Bounce()
  elseif e.k == "sick" or e.k == "rescue_start" or e.k == "exp_vote" then
    pcall(PlaySound, 8959)
  end
  if e.k == "exp_vote" then UI.Say("¿Me mandáis de aventura? ¡Votad en la pestaña Aventuras!") end
end

function UI.Refresh()
  refreshPet()
  UI.RefreshWindow()
end
