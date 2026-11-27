-- Guild Helper - interfaz (estilo plano y oscuro)
local ADDON, ns = ...
local C = ns.C
local L = ns.L
local casinoMsgUntil = 0 -- hasta cuando se ve el aviso rojo del casino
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
-- nombre de un jugador para mostrar (nunca "?")
local function nm(a)
  local n = ns.Short(a)
  return (n and n ~= "?") and n or L("alguien")
end
-- plurales y multiplicadores en el idioma elegido
local function plural(n, a, b) return ns.Plural(n, L(a), L(b)) end
local function mult(v, d)
  local s = ns.Mult(v, d)
  if ns.lang == "en" then s = string.gsub(s, ",", ".") end
  return s
end
-- sonidos, si no estan apagados en Ajustes
local function snd(id) if ns.Notif().sound then pcall(PlaySound, id) end end
local function realPlaySound(id) return PlaySound(id) end
-- sonido de los juegos: nivel 2 = normal, 1 = bajo (solo lo importante), 0 = mudo.
-- (WoW no deja bajar el volumen de un sonido suelto por API, asi que "bajo" suena menos cosas.)
-- sonidos propios en sound/*.ogg, reproducidos con PlaySoundFile (suenan igual en
-- cualquier cliente, a diferencia de los IDs internos). Son cortos y ligeros (~5 KB).
local SND = { win = "win", jackpot = "jackpot", coin = "coin", lose = "lose", spin = "spin",
  zap = "zap", fire = "fire", hit = "hit", click = "click", start = "start" }
-- "Bajo" suena todo, pero con copias a menos volumen (sound/<nombre>_low.ogg): PlaySoundFile no tiene volumen
local function sfx(key)
  local n = ns.Notif()
  if not n.sound then return end
  local lvl = n.gsnd or 2
  if lvl <= 0 then return end
  local f = SND[key]
  if f then pcall(PlaySoundFile, "Interface\\AddOns\\MascotaGuild\\sound\\" .. f .. (lvl == 1 and "_low" or "") .. ".ogg", "SFX") end
end
ns.Sfx = sfx
-- mayusculas tambien para las letras con tilde (string.upper no las cambia)
local UP = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ", ["ü"] = "Ü" }
local function upper(t)
  t = string.upper(t)
  for lo, up in pairs(UP) do t = string.gsub(t, lo, up) end
  return t
end

local STATUS_TXT = {
  huevo = "Huevo", contenta = "Contenta", euforica = "Eufórica", hambrienta = "Hambrienta",
  aburrida = "Aburrida", descuidada = "Descuidada", enferma = "Enferma", agonizando = "Agonizando",
  dormida = "Dormida", aventura = "De aventura", luchando = "¡Luchando!",
}
local STATUS_COL = {
  huevo = T.muted, contenta = T.green, euforica = { 0.3, 1, 0.85 }, hambrienta = T.hunger,
  aburrida = T.joy, descuidada = T.hunger, enferma = T.red, agonizando = T.red,
  dormida = T.purple, aventura = T.blue, luchando = T.red,
}

local RART_HUB = "Interface\\AddOns\\MascotaGuild\\art\\"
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

-- icono de un accesorio del armario: el primer candidato que el cliente reconozca (ns.COSMETIC_ICON).
-- Si el cliente no sabe comprobarlo, se usa el ultimo de la lista, que es siempre uno seguro.
UI.accCache = {}
function UI.AccPath(key)
  local hit = UI.accCache[key]
  if hit then return hit end
  local list = ns.COSMETIC_ICON[key] or { "INV_Misc_Gem_Diamond_01" }
  local pre = "Interface\\Icons\\"
  local function known(p)
    if not GetFileIDFromPath then return false end
    for _, q in ipairs({ pre .. p, pre .. p .. ".blp" }) do
      local ok, id = pcall(GetFileIDFromPath, q)
      if ok and id then return true end
    end
    return false
  end
  if UI.accCheck == nil then UI.accCheck = known("INV_Misc_Gem_Diamond_01") end -- solo si la comprobacion funciona
  local path
  if UI.accCheck then for _, p in ipairs(list) do if known(p) then path = pre .. p; break end end end
  path = path or (pre .. list[#list])
  UI.accCache[key] = path
  return path
end
function UI.AccTag(key) return "|T" .. UI.AccPath(key) .. ":16|t " end

-- aspecto de la mascota: icono segun especie y fase, tono segun el estado y dorado si es brillante
UI.lookW = setmetatable({}, { __mode = "k" }) -- tamano base de cada icono (la fase lo escala)
function UI.ApplyLook(tex, S, st, ring)
  local id, sp, shiny, art = ns.PetLook(S)
  pcall(tex.SetTexture, tex, type(id) == "number" and ItemIcon(id) or id)
  -- la fase se nota en el tamano (el icono "completo" es el de la fase legendaria)
  local w = UI.lookW[tex]
  if not w then
    local ok, v = pcall(tex.GetWidth, tex)
    w = (ok and type(v) == "number" and v > 0) and v or nil
    UI.lookW[tex] = w
  end
  local k = art and 1 or (ns.STAGE_SCALE[S.stage or 0] or 1) -- el arte propio ya trae el tamano de cada fase
  if w then pcall(tex.SetSize, tex, w * k, w * k) end
  -- el anillo del estado se escala igual: asi el borde conserva siempre el mismo grosor
  if ring then
    local rw = UI.lookW[ring]
    if not rw then
      local ok, v = pcall(ring.GetWidth, ring)
      rw = (ok and type(v) == "number" and v > 0) and v or nil
      UI.lookW[ring] = rw
    end
    if rw then pcall(ring.SetSize, ring, rw * k, rw * k) end
  end
  local r, g, b = 1, 1, 1
  if not art and (S.stage or 0) == 0 then r, g, b = sp.egg[1], sp.egg[2], sp.egg[3] end
  if st == "enferma" then r, b = r * 0.7, b * 0.7
  elseif st == "descuidada" then r, g, b = r * 0.78, g * 0.78, b * 0.88 end
  if shiny then g, b = g * 0.93, b * 0.72 end
  pcall(tex.SetVertexColor, tex, r, g, b, 1)
  return sp, shiny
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

-- botoncito de sonido de los juegos (cicla Son. -> Bajo -> Mudo)
local function gsndLbl(v)
  if v == 0 then return L("Mudo") elseif v == 1 then return L("Bajo") else return L("Son.") end
end
local function addSoundBtn(parent, w)
  local b
  b = button(parent, w or 44, 22, gsndLbl(ns.Notif().gsnd or 2), "ghost", function()
    local n = ns.Notif()
    n.gsnd = ((n.gsnd or 2) + 2) % 3
    b:SetLabel(gsndLbl(n.gsnd))
    if n.gsnd > 0 then sfx("click") end
  end)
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
  -- si la posicion guardada esta mal, vuelve a la de por defecto
  local ok = type(p) == "table" and p[1] and pcall(f.SetPoint, f, p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
  if not ok then
    ns.db.ui[key] = nil
    f:ClearAllPoints()
    f:SetPoint(dp, UIParent, dp, dx, dy)
  end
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
  if S.stage >= 1 then
    local _, sp, shiny = ns.PetLook(S)
    s = s .. " (" .. L(sp.name) .. (shiny and (", " .. L("brillante")) or "") .. ")"
  end
  return s
end
local function petName(S)
  if S.name then return S.name end
  return (S.stage == 0) and L("El huevo") or L("La mascota")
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
local pet, bubble, win, funeral, mini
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
  pet.portrait = portrait
  local icon = roundIcon(portrait, 62)
  icon:SetPoint("CENTER", portrait, "CENTER", 0, 0)
  pet.icon = icon
  pet.badge = roundIcon(portrait, 22)
  pet.badge:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", 4, -2)
  pet.badge:SetDrawLayer("OVERLAY")
  -- insignia del accesorio puesto (arriba a la derecha; el brillo se nota en el tono y en el texto)
  pet.acc = roundIcon(portrait, 26)
  pet.acc:SetPoint("TOPRIGHT", portrait, "TOPRIGHT", 6, 6)
  pet.acc:SetDrawLayer("OVERLAY", 7)
  pet.acc:Hide()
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
    if S and S.stage == 0 then UI.Say(L("*el huevo se balancea*")); UI.Bounce(); return end
    if S and S.exp and S.exp.state == "away" then UI.Say(L("Está de aventura en ") .. ns.TrName(S.exp.dest) .. "."); return end
    ns.Pet()
    local list = ns.PHRASES.contenta
    UI.Say(list[math.random(#list)])
  end)
  portrait:SetScript("OnEnter", function(self) UI.Tooltip(self) end)
  portrait:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- textos
  pet.name = font(pet, "GameFontNormal", T.text)
  pet.name:SetPoint("TOPLEFT", portrait, "TOPRIGHT", 10, -2)
  pet.name:SetWidth(134)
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
    b.lbl = l
    return b
  end
  pet.barH = row(-37, T.hunger, L("Hambre"))
  pet.barF = row(-49, T.joy, L("Felicidad"))
  pet.barA = row(-61, T.adv, L("Aventura"))

  -- xp abajo
  pet.xpbar = bar(pet, 230, 4, T.purple)
  pet.xpbar:SetPoint("BOTTOMLEFT", pet, "BOTTOMLEFT", 10, 10)
  pet.xptext = font(pet, "GameFontHighlightSmall", T.muted)
  pet.xptext:SetPoint("BOTTOMLEFT", pet.xpbar, "TOPLEFT", 0, 3)
  pet.xptext:SetWidth(200)

  local open = button(pet, 18, 14, "+", "ghost", function() UI.Toggle() end)
  pet.openBtn = open
  open:SetPoint("BOTTOMRIGHT", pet.xpbar, "TOPRIGHT", 0, 3)
  -- minimizar a un icono
  local minBtn = button(pet, 18, 14, "-", "ghost", function() UI.SetMini(true) end)
  minBtn:SetPoint("TOPRIGHT", pet, "TOPRIGHT", -6, -6)
  pet.minBtn = minBtn
  minBtn:SetScript("OnEnter", function(self)
    local k = self.kind; self:SetBackdropColor(k.hover[1], k.hover[2], k.hover[3], 1)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(L("Minimizar")); GameTooltip:Show()
  end)
  minBtn:SetScript("OnLeave", function(self)
    local k = self.kind; self:SetBackdropColor(k.bg[1], k.bg[2], k.bg[3], 1); GameTooltip:Hide()
  end)

  -- icono minimizado
  mini = CreateFrame("Button", "MascotaGuildMini", UIParent)
  mini:SetSize(48, 48)
  mini:SetFrameStrata("MEDIUM")
  mini:SetMovable(true)
  mini:EnableMouse(true)
  mini:SetClampedToScreen(true)
  mini:RegisterForDrag("LeftButton")
  mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mini:SetScript("OnDragStart", function(self) self:StartMoving() end)
  mini:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos(self, "miniPos") end)
  restorePos(mini, "miniPos", "RIGHT", -260, 160)
  mini.ring = mini:CreateTexture(nil, "BACKGROUND")
  mini.ring:SetSize(52, 52)
  mini.ring:SetPoint("CENTER", mini, "CENTER", 0, 0)
  mini.ring:SetColorTexture(1, 1, 1, 1)
  pcall(function()
    local m = mini:CreateMaskTexture()
    m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(mini.ring)
    mini.ring:AddMaskTexture(m)
  end)
  mini.icon = roundIcon(mini, 44)
  mini.icon:SetPoint("CENTER", mini, "CENTER", 0, 0)
  mini.dot = mini:CreateTexture(nil, "OVERLAY")
  mini.dot:SetSize(10, 10)
  mini.dot:SetPoint("TOPRIGHT", mini, "TOPRIGHT", -2, -2)
  mini.dot:SetColorTexture(T.red[1], T.red[2], T.red[3], 1)
  mini.dot:Hide()
  mini:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then UI.Toggle() else UI.SetMini(false) end
  end)
  mini:SetScript("OnEnter", function(self)
    UI.Tooltip(self)
    GameTooltip:AddLine(L("Clic: desplegar  ·  Clic derecho: menú"), 0.5, 0.5, 0.55)
    GameTooltip:Show()
  end)
  mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
  mini:Hide()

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

  UI.ApplyPetLayout()
  if ns.db.ui.hidden then pet:Hide()
  elseif ns.db.ui.mini then pet:Hide(); mini:Show() end
  UI.Refresh()
end

do
-- cuadro de la mascota: completo (250x116) o compacto (180x64, fondo al 55% que se solidifica con el raton)
local PET_FADE = 0.55
local function petAlpha(a)
  pet.alphaNow = a
  local bg, br = T.bg, T.border
  pet:SetBackdropColor(bg[1], bg[2], bg[3], (bg[4] or 1) * a)
  pet:SetBackdropBorderColor(br[1], br[2], br[3], (br[4] or 1) * a)
end
function UI.ApplyPetLayout()
  if not pet or not pet.portrait then return end
  local p = pet.portrait
  local compact = UI.PetCompact()
  if compact then
    pet:SetSize(180, 64)
    p:SetSize(40, 40); p:ClearAllPoints(); p:SetPoint("LEFT", pet, "LEFT", 9, 1)
    pet.ring:SetSize(44, 44); pet.icon:SetSize(38, 38)
    UI.lookW[pet.ring], UI.lookW[pet.icon] = 44, 38
    pet.badge:SetSize(14, 14); pet.acc:SetSize(16, 16); pet.crown:SetSize(12, 12)
    pet.name:ClearAllPoints(); pet.name:SetPoint("TOPLEFT", p, "TOPRIGHT", 8, 2); pet.name:SetWidth(104)
    pet.sub:Hide(); pet.pill:Hide(); pet.xptext:Hide(); pet.openBtn:Hide()
    pet.minBtn:SetSize(14, 12); pet.minBtn:ClearAllPoints(); pet.minBtn:SetPoint("TOPRIGHT", pet, "TOPRIGHT", -4, -4)
    local y = -20
    for _, b in ipairs({ pet.barH, pet.barF, pet.barA }) do
      b.lbl:Hide(); b.val:Hide()
      b:SetSize(112, 4); b:ClearAllPoints(); b:SetPoint("TOPLEFT", p, "TOPRIGHT", 8, y + 20 - 14)
      y = y - 8
    end
    pet.xpbar:SetSize(176, 2); pet.xpbar:ClearAllPoints(); pet.xpbar:SetPoint("BOTTOMLEFT", pet, "BOTTOMLEFT", 2, 2)
    pet.xpbar:SetPoint("BOTTOMRIGHT", pet, "BOTTOMRIGHT", -2, 2)
    petAlpha(PET_FADE)
  else
    pet:SetSize(250, 116)
    p:SetSize(64, 64); p:ClearAllPoints(); p:SetPoint("TOPLEFT", pet, "TOPLEFT", 10, -12)
    pet.ring:SetSize(70, 70); pet.icon:SetSize(62, 62)
    UI.lookW[pet.ring], UI.lookW[pet.icon] = 70, 62
    pet.badge:SetSize(22, 22); pet.acc:SetSize(26, 26); pet.crown:SetSize(18, 18)
    pet.name:ClearAllPoints(); pet.name:SetPoint("TOPLEFT", p, "TOPRIGHT", 10, -2); pet.name:SetWidth(134)
    pet.sub:Show(); pet.pill:Show(); pet.xptext:Show(); pet.openBtn:Show()
    pet.minBtn:SetSize(18, 14); pet.minBtn:ClearAllPoints(); pet.minBtn:SetPoint("TOPRIGHT", pet, "TOPRIGHT", -6, -6)
    local ys = { -37, -49, -61 }
    for i, b in ipairs({ pet.barH, pet.barF, pet.barA }) do
      b.lbl:Show(); b.val:Show()
      b.lbl:ClearAllPoints(); b.lbl:SetPoint("TOPLEFT", p, "TOPRIGHT", 10, ys[i])
      b:SetSize(76, 5); b:ClearAllPoints(); b:SetPoint("LEFT", b.lbl, "RIGHT", 2, 0)
    end
    pet.xpbar:ClearAllPoints(); pet.xpbar:SetSize(230, 4); pet.xpbar:SetPoint("BOTTOMLEFT", pet, "BOTTOMLEFT", 10, 10)
    petAlpha(1)
  end
  if not pet.fadeHooked then
    pet.fadeHooked = true
    local acc = 0
    pet:SetScript("OnUpdate", function(self, el)
      acc = acc + (el or 0)
      if acc < 0.1 then return end
      acc = 0
      if not UI.PetCompact() then if self.alphaNow ~= 1 then petAlpha(1) end return end
      local a = self:IsMouseOver() and 1 or PET_FADE
      if self.alphaNow ~= a then petAlpha(a) end
    end)
  end
end

function UI.PetCompact() return ns.db.ui.petCompact ~= false end -- por defecto, compacto
function UI.SetPetCompact(on)
  ns.db.ui.petCompact = on and true or false
  UI.ApplyPetLayout()
  UI.Refresh()
end

end

do -- en modo compacto los numeros salen en el tooltip
local baseTip = UI.Tooltip
function UI.Tooltip(owner)
  baseTip(owner)
  local S = ns.S
  if UI.PetCompact() and S and S.stage and S.stage >= 1 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L("Hambre ") .. floor(S.H + 0.5) .. "  ·  " .. L("Felicidad ") .. floor(S.F + 0.5) .. "  ·  " .. L("Aventura ") .. floor(S.A + 0.5), 1, 1, 1)
    if pet and pet.xptext then GameTooltip:AddLine(pet.xptext:GetText() or "", 0.7, 0.7, 0.75) end
    GameTooltip:Show()
  end
end
end

function UI.Bounce()
  if pet and pet.bounce then pet.bounce:Stop(); pet.bounce:Play() end
end

local bubbleToken = 0
function UI.Say(text)
  if not bubble or not text then return end
  text = ns.TS(text)
  if not ns.Notif().bubble then return end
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
  if pet:IsShown() or mini:IsShown() then pet:Hide(); mini:Hide(); ns.db.ui.hidden = true
  else ns.db.ui.hidden = nil; UI.SetMini(ns.db.ui.mini) end
end

-- minimizar la mascota a un icono redondo (y volver a desplegarla)
function UI.SetMini(on)
  if not pet then return end
  ns.db.ui.mini = on and true or nil
  ns.db.ui.hidden = nil
  if on then pet:Hide(); mini:Show() else mini:Hide(); pet:Show() end
  UI.Refresh()
end

function UI.Tooltip(owner)
  local S = ns.S
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if not S then
    GameTooltip:AddLine("Guild Helper")
    GameTooltip:AddLine(L("Esperando datos de la guild..."), 1, 1, 1)
  else
    GameTooltip:AddLine(petName(S) .. "  ·  gen. " .. S.gen)
    GameTooltip:AddLine(stageText(S), 1, 1, 1)
    if S.padrino then GameTooltip:AddLine(L("Padrino/Madrina: ") .. nm(S.padrino), 0.7, 0.7, 0.75) end
    local evk, costume = ns.Sim.Costume(S, GetServerTime())
    if evk then GameTooltip:AddLine(ns.EVENTS[evk].name .. L(": lleva ") .. costume, 1, 0.6, 0.8)
    elseif S.equipped then GameTooltip:AddLine(L("Lleva: ") .. ns.COSMETICS[S.equipped].name, 0.7, 0.7, 1) end
    if S.scars > 0 then GameTooltip:AddLine(L("Cicatrices: ") .. S.scars, 1, 0.5, 0.5) end
    local who = caretakerToday(S)
    if who then GameTooltip:AddLine(L("Cuidador del día: ") .. nm(who), 1, 0.76, 0.28) end
    if S.exp then
      GameTooltip:AddLine(" ")
      if S.exp.state == "away" then
        GameTooltip:AddLine(L("De aventura en ") .. ns.TrName(S.exp.dest) .. L(" · vuelve en ") .. ns.FmtTime(S.exp.back - GetServerTime()), 0.4, 0.7, 1, true)
      else
        GameTooltip:AddLine(L("Votación de aventura en marcha"), 0.4, 0.7, 1)
      end
    end
    if S.cap and not S.cap.done then
      local def = ns.CAPRICHOS[S.cap.idx]
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(L("Capricho: ") .. def.txt .. " (" .. S.cap.prog .. "/" .. def.n .. ")", 1, 0.6, 1, true)
    end
    if S.rescue then
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(L("RESCATE: ") .. ns.RESCUES[S.rescue.idx].txt, 1, 0.3, 0.3, true)
    end
    GameTooltip:AddLine(" ")
    local pos, n = ns.ChipRank()
    GameTooltip:AddLine(L("Tus fichas: ") .. ns.Chips() .. "  ·  " .. ns.Ord(pos) .. L(" de ") .. n .. L(" esta semana"), 1, 0.76, 0.28)
    if S.prize then GameTooltip:AddLine(L("Premio semanal: ") .. S.prize, 1, 0.76, 0.28, true) end
  end
  GameTooltip:AddLine(L("Clic: acariciar · Clic derecho: menú · Arrastrar: mover"), 0.5, 0.5, 0.55, true)
  GameTooltip:Show()
end

local function refreshMini(S)
  if not (mini and mini.icon and mini.ring and mini.dot) then return end
  if not S then
    mini.icon:SetTexture(ItemIcon(ns.STAGE_ICON[0])); mini.ring:SetVertexColor(T.muted[1], T.muted[2], T.muted[3], 1); mini.dot:Hide()
    return
  end
  local st = displayStatus(S)
  local col = STATUS_COL[st] or T.text
  UI.ApplyLook(mini.icon, S, st, mini.ring)
  mini.icon:SetDesaturated(st == "aventura")
  mini.ring:SetVertexColor(col[1], col[2], col[3], 1)
  -- punto rojo si algo necesita atencion (agoniza, te retan, te toca, votacion)
  local me, alert = ns.MyKey(), (st == "agonizando" or st == "enferma")
  for _, d in pairs(S.duels or {}) do
    if (d.state == "pending" and d.b == me) or (d.state == "playing" and d.turn == me) then alert = true end
  end
  if S.exp and S.exp.state == "vote" and not S.exp.voters[me] then alert = true end
  if alert then mini.dot:Show() else mini.dot:Hide() end
end

local function refreshPet()
  if not pet then return end
  local S = ns.S
  refreshMini(S)
  local syncing, smiss, _, sunk = ns.Comm.Syncing()
  -- con pocos registros pendientes la mascota se ve (el estado es determinista: al llegar lo que falta se corrige
  -- solo); se tapa solo si aun no se sabe que tienen los demas o falta mucho (vuelves tras dias sin jugar)
  local softSync = syncing and not sunk and (smiss or 0) < C.CATCHUP_MIN
  if softSync then syncing = false end
  if not S or syncing then
    pet.icon:SetTexture(ItemIcon(ns.STAGE_ICON[0]))
    pcall(pet.icon.SetVertexColor, pet.icon, 1, 1, 1, 1)
    if pet.acc then pet.acc:Hide() end
    pet.icon:SetDesaturated(false); pet.icon:SetAlpha(1)
    -- en el cuadro compacto el nombre lleva el avance (el subtitulo no se ve)
    local calc = ns.RecomputePct and ns.RecomputePct()
    local pc0 = syncing and ns.Comm.SyncPct()
    if UI.PetCompact() and syncing then pet.name:SetText(L("Sincronizando") .. " " .. (pc0 and (pc0 .. "%") or "..."))
    elseif UI.PetCompact() and calc then pet.name:SetText(L("Calculando") .. " " .. calc .. "%")
    else pet.name:SetText("Guild Helper") end
    if syncing then
      local pc = ns.Comm.SyncPct()
      pet.sub:SetText(L("Sincronizando con la guild...") .. (pc and (" " .. pc .. "%") or ""))
      pet.pillText:SetText(pc and (pc .. "%") or "...")
    else
      pet.sub:SetText(IsInGuild() and L("Esperando a la guild...") or L("No estás en una guild"))
    end
    if not syncing then pet.pillText:SetText("-") end
    for _, b in ipairs({ pet.barH, pet.barF, pet.barA }) do b:SetValue(0); b.val:SetText("") end
    pet.xpbar:SetValue(0); pet.xptext:SetText("")
    pet.badge:Hide(); pet.crown:Hide()
    return
  end
  local st = displayStatus(S)
  local col = STATUS_COL[st] or T.text
  UI.ApplyLook(pet.icon, S, st, pet.ring)
  -- accesorio puesto: el del evento si lo hay y, si no, el mas votado del armario
  local evNow = ns.Sim.Costume(S, GetServerTime())
  local accKey = (evNow and ns.EVENTS[evNow] and ns.EVENTS[evNow].costume) or S.equipped
  if pet.acc then
    if accKey and ns.COSMETICS[accKey] and S.stage >= 1 then pet.acc:SetTexture(UI.AccPath(accKey)); pet.acc:Show() else pet.acc:Hide() end
  end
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
    pet.sub:SetText(L("En ") .. ns.TrName(S.exp.dest) .. L(" · vuelve en ") .. ns.FmtTime(S.exp.back - GetServerTime()))
  else
    pet.sub:SetText(stageText(S) .. "  ·  gen. " .. S.gen)
  end
  if softSync then
    local pc = ns.Comm.SyncPct()
    pet.sub:SetText(L("Sincronizando") .. (pc and (" " .. pc .. "%") or "...") .. "  ·  gen. " .. S.gen)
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
    pet.xptext:SetText("XP " .. floor(S.xp) .. " / " .. hi .. "   ·   " .. ns.Chips() .. L(" fichas"))
  else
    pet.xpbar:SetValue(100)
    pet.xptext:SetText("XP " .. floor(S.xp) .. "   ·   " .. ns.Chips() .. L(" fichas"))
  end

  local w = floor(GetServerTime() / 600)
  if w ~= lastPhraseWindow then
    local first = (lastPhraseWindow == nil)
    lastPhraseWindow = w
    if not first and not inCombat then
      local pool = ns.PHRASES[st] or ns.PHRASES.contenta
      if S.phrases and #S.phrases > 0 and st ~= "aventura" and math.random() < 0.35 then pool = S.phrases
      elseif S.persona and ns.PERSONAS[S.persona] and st ~= "aventura" and math.random() < 0.4 then pool = ns.PERSONAS[S.persona].lines end
      local evk = ns.Sim.Costume(S, GetServerTime())
      if evk and st ~= "aventura" and math.random() < 0.5 then pool = ns.EVENTS[evk].lines end
      UI.Say(pool[math.random(#pool)])
    end
  end
end

---------------------------------------------------------------------------
-- Ventana principal
---------------------------------------------------------------------------
-- menu en dos niveles: secciones a la izquierda y sus pestanas en una barra arriba
local SECTIONS = {
  { key = "mascota", label = "Mascota", tabs = { "inicio", "votos", "aventuras", "armario", "diario", "historia" } },
  { key = "guild", label = "Guild", tabs = { "roster", "personajes", "profesiones", "bis", "prep", "tareas", "ranking", "reclutar" } },
  { key = "juegos", label = "Juegos", tabs = { "hub", "jugar", "gemas", "huida", "torneo", "fichas", "wowdle", "grindr", "cluewow" } },
  { key = "tu", label = "Tú", tabs = { "perfil", "logros", "ajustes", "ayuda" } },
}
local TAB_LABEL = {
  inicio = "Inicio", votos = "Votaciones", aventuras = "Aventuras y jefes", armario = "Armario", diario = "Diario", historia = "Historia",
  roster = "Roster", personajes = "Personajes", profesiones = "Profesiones", bis = "BiS", prep = "Preparación", tareas = "Tareas", ranking = "Ranking", reclutar = "Reclutar",
  hub = "Todos los juegos", jugar = "Casino", gemas = "Gemas", huida = "La Huida", torneo = "Torneo", fichas = "Fichas y premio", wowdle = "Wowdle", grindr = "Grindr", cluewow = "ClueWoW",
  perfil = "Mi perfil", logros = "Logros", ajustes = "Ajustes", ayuda = "Ayuda",
}
local SEC_OF = {}
for _, sec in ipairs(SECTIONS) do for _, t in ipairs(sec.tabs) do SEC_OF[t] = sec end end
UI.SECTIONS, UI.SEC_OF = SECTIONS, SEC_OF

-- fila de botones (pestanas de la barra de arriba, tipos de ranking...): se reparte en varias lineas si no cabe
local function segBar(parent, onPick)
  local sb = CreateFrame("Frame", nil, parent)
  sb:SetHeight(24)
  sb.btns = {}
  function sb:Set(opts, active, maxW)
    local x, y, rowH = 0, 0, 24
    for i, o in ipairs(opts) do
      local b = self.btns[i]
      if not b then
        b = button(self, 80, rowH, "", "ghost", nil)
        b.dot = b:CreateTexture(nil, "OVERLAY")
        b.dot:SetSize(6, 6)
        b.dot:SetPoint("TOPRIGHT", b, "TOPRIGHT", -3, -3)
        b.dot:SetColorTexture(T.red[1], T.red[2], T.red[3], 1)
        self.btns[i] = b
      end
      local key = o.key
      b.fn = function() onPick(key) end
      b:SetLabel(o.label)
      b:SetKind(o.key == active and "primary" or "ghost")
      local w = floor((b.label:GetStringWidth() or (#o.label * 6)) + 24)
      if maxW and x > 0 and x + w > maxW then x = 0; y = y + rowH + 4 end
      b:SetWidth(w)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
      x = x + w + 4
      if o.dot then b.dot:Show() else b.dot:Hide() end
      b:Show()
    end
    for i = #opts + 1, #self.btns do self.btns[i]:Hide() end
    self:SetHeight(y + rowH)
    return y + rowH
  end
  return sb
end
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
  r.btn3 = button(r, 88, 18, "", "ghost")
  r.btn3:SetPoint("RIGHT", r.btn2, "LEFT", -6, 0)
  r.btn3:Hide()
  r:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    if self.itemId then
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.itemId)
    elseif self.enchId then
      -- hechizo de un encantamiento: mismo orden que en la pestana de profesiones
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "enchant:" .. self.enchId)
      if not ok or (GameTooltip.NumLines and GameTooltip:NumLines() == 0) then
        ok = GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, self.enchId)
        if not ok or (GameTooltip.NumLines and GameTooltip:NumLines() == 0) then
          pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. self.enchId)
        end
      end
    else
      return
    end
    if self.tipNote and GameTooltip.AddLine then GameTooltip:AddLine(self.tipNote, 0.7, 0.7, 0.7, true) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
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
    popup.empty:SetText(L("Nadie más de la guild tiene el addon todavía."))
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
  box:SetScript("OnTextChanged", function(self) if self.onChange then self.onChange(self:GetText() or "") end end)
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
      if not w.value then ns.Print(L("Elige primero a alguien en la lista.")) return end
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
  win.chips:SetJustifyH("RIGHT")
  -- el titulo y el subtitulo se cortan antes de llegar a las fichas y a los botones de la derecha
  win.title:SetPoint("TOPRIGHT", head, "TOPRIGHT", -300, -10)
  win.title:SetWordWrap(false)
  win.subtitle:SetPoint("TOPRIGHT", win.title, "BOTTOMRIGHT", 0, -4)
  win.subtitle:SetWordWrap(false)
  local close = button(head, 24, 24, "x", "ghost", function() win:Hide() end)
  close:SetPoint("RIGHT", head, "RIGHT", -12, 0)
  local zoomIn = button(head, 26, 24, "A+", "ghost", function() UI.SetWinScale((ns.db.ui.winScale or 1) + 0.1) end)
  zoomIn:SetPoint("RIGHT", close, "LEFT", -12, 0)
  local zoomOut = button(head, 26, 24, "A-", "ghost", function() UI.SetWinScale((ns.db.ui.winScale or 1) - 0.1) end)
  zoomOut:SetPoint("RIGHT", zoomIn, "LEFT", -4, 0)
  local sndBtn = addSoundBtn(head, 44)
  sndBtn:SetPoint("RIGHT", zoomOut, "LEFT", -8, 0)
  win.chipsAnchor = sndBtn
  -- las fichas van pegadas a la izquierda del boton de sonido (nunca debajo de los botones)
  win.chips:SetPoint("RIGHT", sndBtn, "LEFT", -14, 0)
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
  win.side = side
  -- los botones van dentro de un marco desplazable: si la ventana es baja se mueve con la rueda o la barra
  local sscroll = CreateFrame("ScrollFrame", nil, side)
  sscroll:SetPoint("TOPLEFT", side, "TOPLEFT", 0, 0)
  sscroll:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", 0, 30)
  local sinner = CreateFrame("Frame", nil, sscroll)
  sinner:SetSize(150, 600)
  sscroll:SetScrollChild(sinner)
  win.sideScroll, win.sideInner = sscroll, sinner
  local sbar = CreateFrame("Slider", nil, side)
  sbar:SetOrientation("VERTICAL")
  sbar:SetWidth(5)
  sbar:SetPoint("TOPRIGHT", sscroll, "TOPRIGHT", -2, -4)
  sbar:SetPoint("BOTTOMRIGHT", sscroll, "BOTTOMRIGHT", -2, 4)
  local strack = sbar:CreateTexture(nil, "BACKGROUND")
  strack:SetAllPoints(sbar)
  strack:SetColorTexture(1, 1, 1, 0.05)
  local sthumb = sbar:CreateTexture(nil, "OVERLAY")
  sthumb:SetSize(5, 40)
  sthumb:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 0.7)
  sbar:SetThumbTexture(sthumb)
  sbar:SetMinMaxValues(0, 0)
  sbar:SetValueStep(1)
  sbar:SetValue(0)
  sbar:SetScript("OnValueChanged", function(_, v) sscroll:SetVerticalScroll(v or 0) end)
  win.sideBar = sbar
  local function wheel(_, delta)
    local lo, hi = sbar:GetMinMaxValues()
    sbar:SetValue(max(lo or 0, min(hi or 0, (sbar:GetValue() or 0) - delta * 30)))
  end
  sscroll:EnableMouseWheel(true)
  sscroll:SetScript("OnMouseWheel", wheel)
  side:EnableMouseWheel(true)
  side:SetScript("OnMouseWheel", wheel)
  side = sinner
  win.secs = {}
  local y = -10
  for _, sec in ipairs(SECTIONS) do
    local b = CreateFrame("Button", nil, side, "BackdropTemplate")
    b:SetSize(150, 36)
    b:SetPoint("TOPLEFT", side, "TOPLEFT", 0, y)
    y = y - 38
    b:SetBackdrop({ bgFile = WHITE })
    b:SetBackdropColor(0, 0, 0, 0)
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -7)
    b.mark:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 7)
    b.mark:SetWidth(3)
    b.mark:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)
    b.label = font(b, "GameFontNormal", T.muted)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(20, 20)
    b.icon:SetPoint("LEFT", b, "LEFT", 14, 0)
    b.icon:SetTexture(RART_HUB .. "sec_" .. sec.key)
    b.label:SetPoint("LEFT", b, "LEFT", 42, 0)
    b.label:SetText(sec.label)
    b.dot = b:CreateTexture(nil, "OVERLAY")
    b.dot:SetSize(7, 7)
    b.dot:SetPoint("RIGHT", b, "RIGHT", -16, 0)
    b.dot:SetColorTexture(T.red[1], T.red[2], T.red[3], 1)
    b.dot:Hide()
    b:SetScript("OnEnter", function(self) if SEC_OF[currentTab] ~= sec then self:SetBackdropColor(1, 1, 1, 0.04) end end)
    b:SetScript("OnLeave", function(self) if SEC_OF[currentTab] ~= sec then self:SetBackdropColor(0, 0, 0, 0) end end)
    b:SetScript("OnClick", function()
      closePopup()
      local last = ns.db.ui.sub and ns.db.ui.sub[sec.key]
      currentTab = (last and SEC_OF[last] == sec) and last or sec.tabs[1]
      win.scroll:SetVerticalScroll(0)
      UI.RefreshWindow()
    end)
    win.secs[sec.key] = b
  end
  sinner:SetHeight(-y + 8)
  win.sideH = -y + 8
  side = win.side
  local ver = font(side, "GameFontDisableSmall", T.muted)
  ver:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 18, 12)
  ver:SetText("v" .. ns.VERSION .. L("  ·  /mascota ayuda"))
  win.verLabel = ver

  -- contenido
  local subbar = segBar(win, function(key)
    closePopup(); currentTab = key; win.scroll:SetVerticalScroll(0); UI.RefreshWindow()
  end)
  subbar:SetPoint("TOPLEFT", side, "TOPRIGHT", 18, -10)
  subbar:SetPoint("RIGHT", win, "RIGHT", -18, 0)
  win.subbar = subbar
  local content = CreateFrame("Frame", nil, win)
  content:SetPoint("TOPLEFT", side, "TOPRIGHT", 18, -44)
  content:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -18, 14)
  win.content = content
  makeInput(1); makeInput(2); makeInput(3)

  -- plantilla clasica de desplazamiento; si no existe en este cliente, una sin barra con la rueda del raton
  local okT, scroll = pcall(CreateFrame, "ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
  if not okT or not scroll then
    scroll = CreateFrame("ScrollFrame", nil, content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
      local cur = self:GetVerticalScroll() or 0
      local maxS = max(0, (win.child:GetHeight() or 0) - (self:GetHeight() or 0))
      self:SetVerticalScroll(max(0, min(maxS, cur - delta * 40)))
    end)
  end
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
  win:SetScript("OnShow", function()
    if ns.RaidLocked() then win:Hide(); ns.Print(L("Un oficial ha cerrado el addon durante la banda. Se abre al salir de la banda.")); return end
    UI.UpdateSideScroll()
    UI.RefreshWindow()
  end)
  win:SetScript("OnHide", function() closePopup() end)
  C_Timer.NewTicker(2, UI.CheckRaid)
  C_Timer.NewTicker(0.5, UI.UvasTick)
  C_Timer.NewTicker(60, UI.InocentadaTick)
  C_Timer.NewTicker(5, UI.RecruitTick)
  -- solo sirve para los contadores de tiempo (los datos nuevos ya repintan al rehacer la partida):
  -- cada 15 s basta
  C_Timer.NewTicker(15, function()
    if win:IsShown() and (currentTab == "votos" or currentTab == "aventuras" or currentTab == "jugar" or currentTab == "fichas" or currentTab == "torneo") and not UI.Animating() then UI.RefreshWindow() end
  end)
end

-- ancho del contenido segun el tamano actual de la ventana
-- barra del menu lateral: solo aparece si los botones no caben
function UI.UpdateSideScroll()
  if not (win and win.sideBar) then return end
  local vis = win.sideScroll:GetHeight() or 0
  local extra = max(0, floor((win.sideH or 0) - vis + 0.5))
  if vis <= 0 then extra = 0 end
  win.sideBar:SetMinMaxValues(0, extra)
  if extra > 0 then
    win.sideBar:Show()
    if (win.sideBar:GetValue() or 0) > extra then win.sideBar:SetValue(extra) end
  else
    win.sideBar:SetValue(0)
    win.sideBar:Hide()
    win.sideScroll:SetVerticalScroll(0)
  end
end

function UI.UpdateWidths()
  if not win then return end
  UI.UpdateSideScroll()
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
  ns.Print(L("Tamaño de la ventana: ") .. floor(s * 100) .. "%")
end

function UI.SetPetScale(s)
  s = clampScale(s)
  ns.db.ui.petScale = s
  if pet then pet:SetScale(s) end
end

function UI.ResetLayout()
  ns.db.ui.winScale, ns.db.ui.petScale, ns.db.ui.winSize = nil, nil, nil
  ns.db.ui.win, ns.db.ui.pet, ns.db.ui.mini, ns.db.ui.miniPos = nil, nil, nil, nil
  if mini then mini:Hide(); ns.db.ui.mini = nil end
  ns.db.ui.petCompact = nil
  UI.ApplyPetLayout()
  if pet then pet:SetScale(1); pet:Show(); restorePos(pet, "pet", "RIGHT", -220, 120) end
  if win then win:SetScale(1); win:SetSize(780, 520); restorePos(win, "win", "CENTER", 0, 0); UI.UpdateWidths() end
  ns.Print(L("Tamaño y posición restablecidos."))
end

-- en banda el addon se puede abrir y usar como siempre (solo los juegos y el anuncio de reclutar siguen parados)
function UI.InRaid() return (IsInRaid and IsInRaid()) and true or false end

-- si un oficial ha cerrado el addon para la banda (boton en Ajustes), ventana y mascota se esconden mientras se esta en banda
local raidHidden = false
function UI.CheckRaid()
  local locked = ns.RaidLocked()
  if locked and not raidHidden then
    raidHidden = true
    if win and win:IsShown() then win:Hide() end
    if pet then pet:Hide() end
    if mini then mini:Hide() end
  elseif not locked and raidHidden then
    raidHidden = false
    if pet and not ns.db.ui.hidden then UI.SetMini(ns.db.ui.mini) end
  end
end

-- prueba de modelos 3D de razas (para el juego de perfiles): /mascota modelos [zoom]
-- Cada recuadro lleva el displayID y el nombre; se ven los que el cliente sabe pintar.
UI.MODEL_TEST = {
  -- numeros de apariencia sacados de fichas de NPC de Wowhead Forever (el sexo sale del nombre del NPC)
  { "Humano M: Guardia", 3167 },
  { "Humano M: Bolvar", 5566 },
  { "Humano M: Harry Burlguard", 4996 },
  { "Humano M: Baros Alexston", 1357 },
  { "Humano M: Thurman Mullby", 1434 },
  { "Humano M: Owen Vaughn", 1494 },
  { "Humana F: Allison", 5444 },
  { "Humana F: Olivia Burnside", 1450 },
  { "Humana F: Theresa Moulaine", 1498 },
  { "Humana F: Miss Danna", 1526 },
  { "Humana F: Nurse Lillian", 2993 },
  { "Elfo noche M: Chardryn", 2245 },
  { "Elfo noche M: Cyroen", 2247 },
  { "Elfo noche M: Andrus", 2249 },
  { "Elfo noche M: Telonis", 2270 },
  { "Elfo noche M: Mardant", 1732 },
  { "Elfa noche F: Cylania", 2199 },
  { "Elfa noche F: Me'lynn", 2213 },
  { "Elfa noche F: Jaeana", 2217 },
  { "Elfa noche F: Saelienne", 5439 },
  { "Elfa noche F: Dalia Sunblade", 7602 },
  { "Elfa noche F: Laurna", 1708 },
  { "Enano M: Mangorn", 3045 },
  { "Enano M: Theodrus", 3086 },
  { "Enano M: Hjoldir", 3103 },
  { "Enano M: Beldruk", 3088 },
  { "Enano M: Tormus", 4950 },
  { "Enana F: Lyesa", 2999 },
  { "Enana F: Mistina", 14754 },
  { "Enana F: Nurse Stonefield", 15455 },
  { "Gnomo M: gnome.m2", 352 },
  { "Gnomo M: Bilban", 3055 },
  { "Gnomo M: Lissyphus", 3106 },
  { "Gnomo M: Dink", 6072 },
  { "Gnomo M: Wizbang", 7331 },
  { "Gnoma F: Tansy", 3121 },
  { "Gnoma F: Soolie", 3125 },
  { "Gnoma F: Macey", 13350 },
  { "No-muerto M: Christoph", 2620 },
  { "No-muerto M: Daniel", 2622 },
  { "No-muerto M: Salazar", 2648 },
  { "No-muerto M: Lexington", 2810 },
  { "No-muerto M: Richard V.B.", 3862 },
  { "No-muerto M: Richard Kerwin", 2646 },
  { "No-muerta F: Anastasia", 2657 },
  { "No-muerta F: Eleanor", 2660 },
  { "No-muerta F: Elizabeth", 2661 },
  { "No-muerta F: Lizbeth", 2667 },
  { "Orco/troll ?: Nazgrel", 1872 },
  { "Orco/troll ?: Kildar", 4464 },
  { "Orco/troll ?: Eitrigg", 1619 },
  { "Orco/troll ?: Makaru", 1379 },
  { "Orco/troll ?: Tamaro", 1393 },
  { "Orco/troll ?: Kor'jus", 1329 },
  { "Orco/troll ?: Tor'phan", 1315 },
  { "Orco/troll ?: Kaja", 1322 },
  { "Orco/troll ?: Shan'ti", 1358 },
  { "Orco/troll ?: Borya", 1386 },
  { "Orco/troll ?: Jin'sora", 4359 },
  { "Orco/troll ?: Kzan", 1883 },
  { "Orco/troll ?: troll.m2", 42 },
  { "Orco/troll ?: troll lucha", 298 },
  { "Tauren ?: Cairne", 4307 },
  { "Tauren ?: Skorn", 3823 },
  { "Tauren ?: Synge", 7219 },
  { "Tauren ?: Maur", 1678 },
  { "Taurena F: Gennia Runetotem", 3820 },
  { "Trolla F: Vehena", 14759 },
  { "Orco/troll ?: Gazz'uz", 240 },
  { "Orco/troll ?: Lieutenant Benedict", 1276 },
  { "Orco/troll ?: Captain Flat Tusk", 1346 },
  { "Orco/troll ?: Ophek", 1654 },
  { "Orco/troll ?: Huklah", 1881 },
  { "Orco/troll ?: Kzan Thornslash", 1883 },
  { "Orco/troll ?: Tai'jin", 1897 },
  { "Orco/troll ?: Hana'zua", 2025 },
  { "Orco/troll ?: Darmak Bloodhowl", 2890 },
  { "Orco/troll ?: Misha Tor'kren", 3750 },
  { "Orco/troll ?: Cook Torka", 3751 },
  { "Orco/troll ?: Margoz", 3752 },
  { "Orco/troll ?: Zlagk", 3753 },
  { "Orco/troll ?: Grimtak", 3755 },
  { "Orco/troll ?: Takrin Pathseeker", 3884 },
  { "Orco/troll ?: Ken'jai", 4068 },
  { "Orco/troll ?: Master Gadrin", 4072 },
  { "Orco/troll ?: Vel'rin Fang", 4074 },
  { "Orco/troll ?: Rhinag", 4075 },
  { "Orco/troll ?: Zalazane", 4078 },
  { "Orco/troll ?: Hai'zan", 4082 },
  { "Orco/troll ?: Sen'jin Watcher", 4083 },
  { "Orco/troll ?: Master Vornal", 4086 },
  { "Orco/troll ?: Ruzan", 4209 },
  { "Orco/troll ?: Ba'so", 4228 },
  { "Orco/troll ?: Orgrimmar Grunt", 4259 },
  { "Orco/troll ?: Harruk", 4296 },
  { "Orco/troll ?: Holgar Stormaxe", 4515 },
  { "Orco/troll ?: Mai'ah", 4526 },
  { "Orco/troll ?: Canaga Earthcaller", 4532 },
  { "Orco/troll ?: Telf Joolam", 4537 },
  { "Orco/troll ?: Razzil", 4577 },
  { "Orco/troll ?: Watch Commander Zalaph", 4592 },
  { "Orco/troll ?: Lau'Tiki", 4609 },
  { "Orco/troll ?: Zansoa", 4610 },
  { "Orco/troll ?: Rawrk", 4611 },
  { "Orco/troll ?: Kitha", 4728 },
  { "Orco/troll ?: Rokar Bladeshadow", 5307 },
  { "Orco/troll ?: Ula'elek", 5370 },
  { "Orco/troll ?: Frostmane Novice", 5605 },
  { "Orco/troll ?: Frostmane Troll", 5608 },
  { "Orco/troll ?: Frostmane Seer", 5610 },
  { "Orco/troll ?: Frostmane Hideskinner", 5612 },
  { "Orco/troll ?: Frostmane Shadowcaster", 5613 },
  { "Orco/troll ?: Frostmane Headhunter", 5626 },
  { "Orco/troll ?: Innkeeper Grosk", 5705 },
  { "Orco/troll ?: Ukor", 5729 },
  { "Orco/troll ?: Yelnagi Blackarm", 5730 },
  { "Orco/troll ?: Geolord Mottle", 6113 },
  { "Orco/troll ?: Zjolnir", 7037 },
  { "Orco/troll ?: Xar'Ti", 7040 },
  { "Orco/troll ?: Fizzle Darkstorm", 7128 },
  { "Orco/troll ?: Rezlak", 7129 },
  { "Orco/troll ?: Frezza", 8848 },
  { "Orco/troll ?: Galgar", 9151 },
  { "Orco/troll ?: Harroc", 9213 },
  { "Orco/troll ?: Shoja'my", 9262 },
  { "Orco/troll ?: Warlord Kolkanis", 9444 },
  { "Orco/troll ?: Kaltunk", 9470 },
  { "Orco/troll ?: Trayexir", 9768 },
  { "Orco/troll ?: Den Grunt", 9794 },
  { "Orco/troll ?: Razor Hill Grunt", 9798 },
  { "Orco/troll ?: Bom'bay", 9911 },
  { "Orco/troll ?: Raider Jhash", 10009 },
  { "Orco/troll ?: Raider Kerr", 10010 },
  { "Orco/troll ?: Lazy Peon", 10038 },
  { "Orco/troll ?: Herald of Thrall", 10071 },
  { "Orco/troll ?: Un'Thuwa", 10171 },
  { "Orco/troll ?: Mukdrak", 10570 },
  { "Orco/troll ?: Kali Remik", 11734 },
  { "Orco/troll ?: Vahi Bonesplitter", 11871 },
  { "Orco/troll ?: Magga", 11901 },
  { "Orco/troll ?: Foreman Thazz'ril", 12089 },
  { "Orco/troll ?: Snurk Bucksquick", 12229 },
  { "Orco/troll ?: Grunt Kor'ja", 12477 },
  { "Orco/troll ?: Makasgar", 13089 },
  { "Orco/troll ?: Hraug", 14371 },
  { "Orco/troll ?: Javnir Nashak", 15139 },
  { "Orco/troll ?: Elder Runetotem", 15631 },
  { "Orco/troll ?: Gurgthock", 117369 },
  { "Orco/troll ?: Brakk", 144648 },
  { "Orco/troll ?: Pa'zula", 144913 },
  { "Orco/troll ?: Turroc", 144933 },
  { "Orco/troll ?: Thedda", 145031 },
  { "Orco/troll ?: Kagil", 145036 },
  { "Orco/troll ?: Norzsh", 145037 },
  { "Orco/troll ?: Zor'la", 145038 },
  { "Orco/troll ?: Heglan Shadeeye", 148335 },
  { "Orco/troll ?: Pal'juh", 148391 },
  { "Orco/troll ?: Slizzy Kreeg", 148947 },
  { "Enano/gnomo ?: Grelin Whitebeard", 1354 },
  { "Enano/gnomo ?: Balir Frosthammer", 1355 },
  { "Enano/gnomo ?: Sten Stoutarm", 1362 },
  { "Enano/gnomo ?: Talin Keeneye", 1363 },
  { "Enano/gnomo ?: Senir Whitebeard", 1376 },
  { "Enano/gnomo ?: Mountaineer Thalos", 1567 },
  { "Enano/gnomo ?: Foreman Stonebrow", 1569 },
  { "Enano/gnomo ?: Senator Mehr Stonehall", 1570 },
  { "Enano/gnomo ?: Ironforge Mountaineer", 1598 },
  { "Enano/gnomo ?: Azar Stronghammer", 1622 },
  { "Enano/gnomo ?: Prospector Gehn", 1623 },
  { "Enano/gnomo ?: Rudra Amberstill", 1651 },
  { "Enano/gnomo ?: Tundra MacGrann", 1683 },
  { "Enano/gnomo ?: Ragnar Thunderbrew", 1684 },
  { "Enano/gnomo ?: Mountaineer Barleybrew", 1891 },
  { "Enano/gnomo ?: Alamar Grimm", 1930 },
  { "Enano/gnomo ?: Yarlyn Amberstill", 1981 },
  { "Enano/gnomo ?: Veron Amberstill", 2790 },
  { "Enano/gnomo ?: Gaklik Voidtwist", 2891 },
  { "Enano/gnomo ?: Adlin Pridedrift", 3388 },
  { "Enano/gnomo ?: Beldin Steelgrill", 3389 },
  { "Enano/gnomo ?: Rybrad Coldbank", 3391 },
  { "Enano/gnomo ?: Loslor Rudge", 3392 },
  { "Enano/gnomo ?: Bromos Grummner", 3393 },
  { "Enano/gnomo ?: Bronk Guzzlegear", 3394 },
  { "Enano/gnomo ?: Thorgas Grimson", 3395 },
  { "Enano/gnomo ?: Yarr Hammerstone", 3396 },
  { "Enano/gnomo ?: Grundel Harkin", 3397 },
  { "Enano/gnomo ?: Rejold Barleybrew", 3398 },
  { "Enano/gnomo ?: Thran Khorman", 3399 },
  { "Enano/gnomo ?: Paxton Ganter", 3400 },
  { "Enano/gnomo ?: Branstock Khalder", 3401 },
  { "Enano/gnomo ?: Marleth Barleybrew", 3405 },
  { "Enano/gnomo ?: Durnan Furcutter", 3406 },
  { "Enano/gnomo ?: Solm Hargrin", 3407 },
  { "Enano/gnomo ?: Burdrak Harglhelm", 3408 },
  { "Enano/gnomo ?: Keeg Gibn", 3409 },
  { "Enano/gnomo ?: Ultham Ironhorn", 3410 },
  { "Enano/gnomo ?: Turuk Amberstill", 3411 },
  { "Enano/gnomo ?: Hegnar Rumbleshot", 3412 },
  { "Enano/gnomo ?: Avarus Kharag", 3413 },
  { "Enano/gnomo ?: Golorn Frostbeard", 3414 },
  { "Enano/gnomo ?: Tharek Blackstone", 3415 },
  { "Enano/gnomo ?: Cook Ghilm", 3416 },
  { "Enano/gnomo ?: Grawn Thromwyn", 3417 },
  { "Enano/gnomo ?: Kazan Mogosh", 3418 },
  { "Enano/gnomo ?: Miner Grothor", 3419 },
  { "Enano/gnomo ?: Gamili Frosthide", 3420 },
  { "Enano/gnomo ?: Miner Grumnal", 3421 },
  { "Enano/gnomo ?: Tognus Flintfire", 3422 },
  { "Enano/gnomo ?: Quarrymaster Thesten", 3423 },
  { "Enano/gnomo ?: Dank Drizzlecut", 3424 },
  { "Enano/gnomo ?: Boran Ironclink", 3425 },
  { "Enano/gnomo ?: Frast Dokner", 3426 },
  { "Enano/gnomo ?: Thrawn Boltar", 3427 },
  { "Enano/gnomo ?: Grund Drokda", 3428 },
  { "Enano/gnomo ?: Maxan Anvol", 3429 },
  { "Enano/gnomo ?: Kreg Bilmn", 3430 },
  { "Enano/gnomo ?: Granis Swiftaxe", 3431 },
  { "Enano/gnomo ?: Thamner Pol", 3433 },
  { "Enano/gnomo ?: Innkeeper Belm", 3434 },
  { "Enano/gnomo ?: Gremlock Pilsnor", 3435 },
  { "Enano/gnomo ?: Hogral Bakkan", 3436 },
  { "Enano/gnomo ?: Jarven Thunderbrew", 3438 },
  { "Enano/gnomo ?: Razzle Sprysprocket", 3440 },
  { "Enano/gnomo ?: Ozzie Togglevolt", 3441 },
  { "Enano/gnomo ?: Kogan Forgestone", 3513 },
  { "Enano/gnomo ?: Grif Wildheart", 3558 },
  { "Enano/gnomo ?: Gimrizz Shadowcog", 3607 },
  { "Enano/gnomo ?: Junni Steelpass", 3838 },
  { "Enano/gnomo ?: Gozwin Halfsprocket", 4775 },
  { "Enano/gnomo ?: Tog Rustsprocket", 4864 },
  { "Enano/gnomo ?: Narm Faulk", 4890 },
  { "Enano/gnomo ?: Jordan Stilwell", 4893 },
  { "Enano/gnomo ?: Captain Beld", 4957 },
  { "Enano/gnomo ?: Peria Lamenur", 5040 },
  { "Enano/gnomo ?: Wren Darkspring", 5093 },
  { "Enano/gnomo ?: Pilot Bellowfiz", 5105 },
  { "Enano/gnomo ?: Pilot Stonegear", 5106 },
  { "Enano/gnomo ?: Pilot Hammerfoot", 5131 },
  { "Enano/gnomo ?: Vejrek", 5611 },
  { "Enano/gnomo ?: Onin MacHammar", 5648 },
  { "Enano/gnomo ?: Gnomeregan Evacuee", 6973 },
  { "Enano/gnomo ?: Binjy Featherwhistle", 7038 },
  { "Enano/gnomo ?: Milli Featherwhistle", 7039 },
  { "Enano/gnomo ?: Gibblewilt", 7807 },
  { "Enano/gnomo ?: Gretta Ganter", 7808 },
  { "Enano/gnomo ?: Felix Whindlebolt", 7852 },
  { "Enano/gnomo ?: Hands Springsprocket", 9211 },
  { "Enano/gnomo ?: Shelby Stoneflint", 9253 },
  { "Enano/gnomo ?: Spotter Klemmy", 10109 },
  { "Enano/gnomo ?: Rifleman Middlecamp", 10110 },
  { "Enano/gnomo ?: Rifleman Wheeler", 10111 },
  { "Enano/gnomo ?: Magis Sparkmantle", 10215 },
  { "Enano/gnomo ?: Marryk Nurribit", 10216 },
  { "Enano/gnomo ?: Tristane Shadowstone", 11752 },
  { "Enano/gnomo ?: Yori Crackhelm", 11899 },
  { "Enano/gnomo ?: Stormpike Mountaineer", 12065 },
  { "Enano/gnomo ?: Mountaineer Dolf", 12474 },
  { "Enano/gnomo ?: Gnome Engineer", 12940 },
  { "Enano/gnomo ?: Nori Pridedrift", 12967 },
  { "Enano/gnomo ?: Seasoned Coldmine Expl", 13891 },
  { "Enano/gnomo ?: Coldmine Explorer", 13895 },
  { "Enano/gnomo ?: Wagner Hammerstrike", 15134 },
  { "Enano/gnomo ?: Elder Goldwell", 15611 },
  { "Enano/gnomo ?: Teo Hammerstorm", 126743 },
  { "Enano/gnomo ?: Ingrid Dunwald", 140654 },
  { "Enano/gnomo ?: Bruegs Kindleborn", 143532 },
  { "Enano/gnomo ?: Earthseer Farsen", 144321 },
  { "Enano/gnomo ?: Eric Brighthammer", 144653 },
  { "Enano/gnomo ?: Cadoc Winterheart", 145018 },
  { "Enano/gnomo ?: Brighid Stormflayer", 145046 },
  { "Enano/gnomo ?: Sally Swiftwrench", 145047 },
  { "Enano/gnomo ?: Emrys Flintbeard", 145048 },
  { "Enano/gnomo ?: Mountaineer Gretchen", 146689 },
  { "Enano/gnomo ?: Mountaineer Coalbeard", 148468 },
  { "Enano/gnomo ?: Mountaineer Sunhammer", 148470 },
  { "Enano/gnomo ?: Mountaineer Stoneanvil", 148471 },
  { "Enano/gnomo ?: Mountaineer Cornelius", 149207 },
  { "Orco/troll ?: Furl Scornbrow", 1275 },
  { "Orco/troll ?: Gornek", 1653 },
  { "Orco/troll ?: Zureetha", 1875 },
  { "Orco/troll ?: Yarrog", 1876 },
  { "Orco/troll ?: Orgnil", 1877 },
  { "Orco/troll ?: Shikrik", 1878 },
  { "Orco/troll ?: Duokna", 1879 },
  { "Orco/troll ?: Frang", 1880 },
  { "Orco/troll ?: Huklah", 1881 },
  { "Orco/troll ?: Jen'shan", 1882 },
  { "Orco/troll ?: Nartok", 1884 },
  { "Orco/troll ?: Rarc", 1885 },
  { "Orco/troll ?: Rwag", 1886 },
  { "Orco/troll ?: Gar'Thok", 3736 },
  { "Orco/troll ?: Jark", 3737 },
  { "Orco/troll ?: Uhgar", 3738 },
  { "Orco/troll ?: Ghrawt", 3739 },
  { "Orco/troll ?: Cutac", 3740 },
  { "Orco/troll ?: Flakk", 3741 },
  { "Orco/troll ?: Wuark", 3742 },
  { "Orco/troll ?: Tarshaw", 3743 },
  { "Orco/troll ?: Thotar", 3744 },
  { "Orco/troll ?: Dhugru", 3745 },
  { "Orco/troll ?: Swart", 3746 },
  { "Orco/troll ?: Dwukk", 3747 },
  { "Orco/troll ?: Krunn", 3748 },
  { "Orco/troll ?: Kaplak", 3749 },
  { "Orco/troll ?: Lar Prowltusk", 4070 },
  { "Orco/troll ?: Miao'zan", 4071 },
  { "Orco/troll ?: Mishiki", 4085 },
  { "Orco/troll ?: Tai'tasi", 4087 },
  { "Orco/troll ?: K'waii", 4089 },
  { "Humano ?: Lisa", 252 },
  { "Humano ?: John", 338 },
  { "Humano ?: Gunther Weller", 1429 },
  { "Humano ?: Keldric Boucher", 1431 },
  { "Humano ?: Roberto Pupellyverbos", 1433 },
  { "Humano ?: Edna Mullby", 1440 },
  { "Humano ?: Kyra Boucher", 1444 },
  { "Humano ?: Marda Weller", 1448 },
  { "Humano ?: Demisette Cloyce", 1469 },
  { "Humano ?: Maginor Dumas", 1484 },
  { "Humano ?: Laurena", 1495 },
  { "Humano ?: Grayson Shadowbreaker", 1499 },
  { "Humano ?: Ander Germaine", 1504 },
  { "Humano ?: Osborne", 1507 },
  { "Humano ?: Marcus Jonathan", 1688 },
  { "Humano ?: Mathias Shaw", 1736 },
  { "Humano ?: Folsom", 1756 },
  { "Humano ?: Wilder Thistlenettle", 2363 },
  { "Humano ?: Elling Trias", 3246 },
  { "Humano ?: Dane Lindgren", 3354 },
  { "Humano ?: Benedictus", 5072 },
  { "Humano ?: Angus Stern", 5073 },
  { "Humano ?: Mazen Mac'Nadir", 5080 },
  { "Humano ?: Morgan Pestle", 5082 },
  { "Humano ?: Dungar Longdrink", 5128 },
  { "Humano ?: Elaine Trias", 5546 },
  { "Humano ?: Bishop Farthing", 5548 },
  { "Humano ?: Kendor Kabonka", 5728 },
  { "Tauren ?: Tal", 2098 },
  { "Tauren ?: Torn", 2104 },
  { "Tauren ?: Jyn", 2110 },
  { "Tauren ?: Karn", 2090 },
  { "Tauren ?: Taur", 2100 },
  { "Tauren ?: Brek", 2083 },
  { "Tauren ?: Kurm", 2092 },
  { "Tauren ?: Fyr", 2109 },
  { "Tauren ?: Tepa", 2126 },
  { "Tauren ?: Mahu", 2093 },
  { "Tauren ?: Una", 2127 },
  { "Tauren ?: Mak", 2094 },
  { "Tauren ?: Bena", 2108 },
  { "Tauren ?: Mani", 2116 },
  { "Tauren ?: Teg", 2101 },
  { "Tauren ?: Nata", 2118 },
  { "Tauren ?: Komin", 2091 },
  { "Tauren ?: Nida", 2119 },
  { "Tauren ?: Kuna", 2114 },
  { "Tauren ?: Tand", 2099 },
  { "Tauren ?: Nan", 2117 },
  { "Tauren ?: Hogor", 2086 },
  { "Tauren ?: Delgo", 2084 },
  { "Tauren ?: Etu", 2085 },
  { "Tauren ?: Kard", 2089 },
  { "Tauren ?: Sunn", 2124 },
  { "Tauren ?: Sura", 2125 },
  { "Tauren ?: Tah", 2097 },
  { "Tauren ?: Kaga", 2111 },
  { "Tauren ?: Aska", 2107 },
  { "Tauren ?: Naal", 2095 },
  { "Otros ?: huargen", 202 },
  { "Otros ?: huargen", 203 },
  { "Otros ?: humano guerrero", 104 },
  { "Otros ?: no-muerto guerrero", 158 },
  { "Humana F: 176", 176 },
  { "Humana F: 1441", 1441 },
  { "Humana F: 1449", 1449 },
  { "Humana F: 1482", 1482 },
  { "Humana F: 1523", 1523 },
  { "Humana F: 1692", 1692 },
  { "Humana F: 1856", 1856 },
  { "Humana F: 2375", 2375 },
  { "Humana F: 2400", 2400 },
  { "Humana F: 2481", 2481 },
  { "Humana F: 2521", 2521 },
  { "Humana F: 3133", 3133 },
  { "Humana F: 3270", 3270 },
  { "Humana F: 3330", 3330 },
  { "Humana F: 3367", 3367 },
  { "Humana F: 3463", 3463 },
  { "Humana F: 3630", 3630 },
  { "Elfo noche M: 1285", 1285 },
  { "Elfo noche M: 1706", 1706 },
  { "Elfo noche M: 1722", 1722 },
  { "Elfo noche M: 1770", 1770 },
  { "Elfo noche M: 1956", 1956 },
  { "Elfo noche M: 2063", 2063 },
  { "Elfo noche M: 2192", 2192 },
  { "Elfo noche M: 2257", 2257 },
  { "Elfo noche M: 2263", 2263 },
  { "Elfo noche M: 2267", 2267 },
  { "Elfo noche M: 2273", 2273 },
  { "Elfo noche M: 2277", 2277 },
  { "Elfo noche M: 3131", 3131 },
  { "Elfo noche M: 3444", 3444 },
  { "Elfo noche M: 4160", 4160 },
  { "Elfo noche M: 4172", 4172 },
  { "Elfo noche M: 4201", 4201 },
  { "Elfo noche M: 4237", 4237 },
  { "Elfo noche M: 4271", 4271 },
  { "Elfo noche M: 4401", 4401 },
  { "Elfo noche M: 4415", 4415 },
  { "Elfo noche M: 4485", 4485 },
  { "Elfo noche M: 5440", 5440 },
  { "Elfa noche F: 1700", 1700 },
  { "Elfa noche F: 1719", 1719 },
  { "Elfa noche F: 1914", 1914 },
  { "Elfa noche F: 2058", 2058 },
  { "Elfa noche F: 2209", 2209 },
  { "Elfa noche F: 2224", 2224 },
  { "Enana F: 1286", 1286 },
  { "Enana F: 1404", 1404 },
  { "Enana F: 1839", 1839 },
  { "Enana F: 1850", 1850 },
  { "Enana F: 1927", 1927 },
  { "Enana F: 2036", 2036 },
  { "Enana F: 3049", 3049 },
  { "Enana F: 3051", 3051 },
  { "Enana F: 3060", 3060 },
  { "Enana F: 3063", 3063 },
  { "Enana F: 3066", 3066 },
  { "Enana F: 3071", 3071 },
  { "Enana F: 3764", 3764 },
  { "Enana F: 3840", 3840 },
  { "Enana F: 4965", 4965 },
  { "Enana F: 7754", 7754 },
  { "Gnomo M: 1832", 1832 },
  { "Gnomo M: 2071", 2071 },
  { "Gnomo M: 2872", 2872 },
  { "Gnomo M: 3040", 3040 },
  { "Gnomo M: 3105", 3105 },
  { "Gnomo M: 3110", 3110 },
  { "Gnomo M: 3113", 3113 },
  { "Gnomo M: 3116", 3116 },
  { "Gnomo M: 3314", 3314 },
  { "Gnomo M: 3403", 3403 },
  { "Gnomo M: 3469", 3469 },
  { "Gnomo M: 3568", 3568 },
  { "Gnomo M: 3733", 3733 },
  { "Gnomo M: 4316", 4316 },
  { "Gnoma F: 3106", 3106 },
  { "Gnoma F: 3108", 3108 },
  { "Gnoma F: 3119", 3119 },
  { "Gnoma F: 3120", 3120 },
  { "Gnoma F: 3124", 3124 },
  { "Gnoma F: 3562", 3562 },
  { "Gnoma F: 3569", 3569 },
  { "Gnoma F: 3584", 3584 },
  { "Gnoma F: 5017", 5017 },
  { "Gnoma F: 5018", 5018 },
  { "Gnoma F: 5033", 5033 },
  { "Gnoma F: 5042", 5042 },
  { "Gnoma F: 6975", 6975 },
  { "Gnoma F: 6976", 6976 },
  { "Gnoma F: 7119", 7119 },
  { "Gnoma F: 8478", 8478 },
  { "Gnoma F: 9131", 9131 },
  { "Gnoma F: 9331", 9331 },
  { "Gnoma F: 9818", 9818 },
  { "Gnoma F: 10569", 10569 },
  { "Gnoma F: 10571", 10571 },
  { "Gnoma F: 10575", 10575 },
  { "Gnoma F: 10620", 10620 },
  { "Gnoma F: 10722", 10722 },
  { "No-muerto M: 1027", 1027 },
  { "No-muerto M: 1577", 1577 },
  { "No-muerto M: 1584", 1584 },
  { "No-muerto M: 1590", 1590 },
  { "No-muerto M: 1606", 1606 },
  { "No-muerto M: 1660", 1660 },
  { "No-muerto M: 1838", 1838 },
  { "No-muerto M: 2137", 2137 },
  { "No-muerto M: 2612", 2612 },
  { "No-muerto M: 2619", 2619 },
  { "No-muerto M: 2628", 2628 },
  { "No-muerto M: 2635", 2635 },
  { "No-muerto M: 2643", 2643 },
  { "No-muerto M: 2650", 2650 },
  { "No-muerto M: 2655", 2655 },
  { "No-muerto M: 2852", 2852 },
  { "No-muerto M: 2859", 2859 },
  { "No-muerto M: 3516", 3516 },
  { "No-muerto M: 3533", 3533 },
  { "No-muerto M: 3548", 3548 },
  { "No-muerto M: 3674", 3674 },
  { "No-muerto M: 3680", 3680 },
  { "No-muerto M: 3864", 3864 },
  { "No-muerto M: 4006", 4006 },
  { "No-muerta F: 1029", 1029 },
  { "No-muerta F: 1592", 1592 },
  { "No-muerta F: 1601", 1601 },
  { "No-muerta F: 1633", 1633 },
  { "No-muerta F: 1637", 1637 },
  { "No-muerta F: 1814", 1814 },
  { "No-muerta F: 2656", 2656 },
  { "No-muerta F: 2663", 2663 },
  { "No-muerta F: 2666", 2666 },
  { "No-muerta F: 2671", 2671 },
  { "No-muerta F: 2674", 2674 },
  { "No-muerta F: 2858", 2858 },
  { "No-muerta F: 3130", 3130 },
  { "No-muerta F: 3520", 3520 },
  { "No-muerta F: 3540", 3540 },
  { "No-muerta F: 3544", 3544 },
  { "No-muerta F: 3650", 3650 },
  { "No-muerta F: 3657", 3657 },
  { "No-muerta F: 3677", 3677 },
  { "No-muerta F: 3883", 3883 },
  { "No-muerta F: 4009", 4009 },
  { "No-muerta F: 4041", 4041 },
  { "No-muerta F: 4053", 4053 },
  { "No-muerta F: 4058", 4058 },
  { "No-muerta F: 4108", 4108 },
  { "No-muerta F: 4122", 4122 },
  { "No-muerta F: 4129", 4129 },
  { "Orca F: 1312", 1312 },
  { "Orca F: 1333", 1333 },
  { "Orca F: 1378", 1378 },
  { "Orca F: 1389", 1389 },
  { "Orca F: 2577", 2577 },
  { "Orca F: 3850", 3850 },
  { "Orca F: 3953", 3953 },
  { "Orca F: 4046", 4046 },
  { "Orca F: 4191", 4191 },
  { "Orca F: 4196", 4196 },
  { "Orca F: 4352", 4352 },
  { "Orca F: 4356", 4356 },
  { "Orca F: 4496", 4496 },
  { "Orca F: 4502", 4502 },
  { "Orca F: 4702", 4702 },
  { "Orca F: 4706", 4706 },
  { "Orca F: 4964", 4964 },
  { "Orca F: 6005", 6005 },
  { "Orca F: 6392", 6392 },
  { "Tauren M: 1624", 1624 },
  { "Tauren M: 2578", 2578 },
  { "Tauren M: 3129", 3129 },
  { "Tauren M: 3776", 3776 },
  { "Tauren M: 3795", 3795 },
  { "Tauren M: 3810", 3810 },
  { "Tauren M: 3818", 3818 },
  { "Tauren M: 3845", 3845 },
  { "Tauren M: 4289", 4289 },
  { "Tauren M: 4517", 4517 },
  { "Tauren M: 4952", 4952 },
  { "Taurenesa F: 1322", 1322 },
  { "Taurenesa F: 2123", 2123 },
  { "Taurenesa F: 2579", 2579 },
  { "Taurenesa F: 3779", 3779 },
  { "Taurenesa F: 3797", 3797 },
  { "Taurenesa F: 3807", 3807 },
  { "Taurenesa F: 3867", 3867 },
  { "Taurenesa F: 4375", 4375 },
  { "Taurenesa F: 4529", 4529 },
  { "Taurenesa F: 5487", 5487 },
  { "Taurenesa F: 6831", 6831 },
  { "Taurenesa F: 7376", 7376 },
  { "Taurenesa F: 7625", 7625 },
  { "Taurenesa F: 8356", 8356 },
  { "Troll M: 1976", 1976 },
  { "Troll M: 4001", 4001 },
  { "Trolla F: 2734", 2734 },
  { "Trolla F: 3992", 3992 },
  { "Trolla F: 4002", 4002 },
  { "Trolla F: 4357", 4357 },
  { "Trolla F: 4362", 4362 },
  { "Trolla F: 4770", 4770 },
  { "Trolla F: 4780", 4780 },
  { "Trolla F: 6414", 6414 },
  { "Trolla F: 6484", 6484 },
  { "Trolla F: 6498", 6498 },
  { "Trolla F: 6536", 6536 },
  { "Trolla F: 6679", 6679 },
  { "Trolla F: 6998", 6998 },
  { "Trolla F: 9677", 9677 },
  { "Trolla F: 10249", 10249 },
  { "Trolla F: 10663", 10663 },
  { "Trolla F: 11204", 11204 },
  { "Trolla F: 11442", 11442 },
}
UI.MODEL_PAGE = 20
function UI.ModelTest(page, zoom)
  page = math.max(1, math.floor(tonumber(page) or 1))
  local pages = math.ceil(#UI.MODEL_TEST / UI.MODEL_PAGE)
  if page > pages then page = pages end
  local f = UI.modelTest
  if not f then
    f = CreateFrame("Frame", "MascotaGuildModelTest", UIParent, "BackdropTemplate")
    UI.modelTest = f
    f:SetSize(5 * 112 + 20, 4 * 132 + 40)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    flat(f, T.bg, T.border)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 10, -8)
    f.cells, f.lbls = {}, {}
    for i = 1, UI.MODEL_PAGE do
      local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
      local m = CreateFrame("PlayerModel", nil, f)
      m:SetSize(104, 104)
      m:SetPoint("TOPLEFT", 10 + col * 112, -26 - row * 132)
      local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      lbl:SetPoint("TOP", m, "BOTTOM", 0, -2)
      lbl:SetWidth(108); lbl:SetHeight(24)
      f.cells[i], f.lbls[i] = m, lbl
    end
  end
  f.title:SetText("Modelos " .. page .. "/" .. pages .. "  (/mascota modelos <pagina> [zoom])")
  for i = 1, UI.MODEL_PAGE do
    local e = UI.MODEL_TEST[(page - 1) * UI.MODEL_PAGE + i]
    local m = f.cells[i]
    if e then
      m:Show(); f.lbls[i]:SetText(e[1] .. " " .. e[2])
      local ok = pcall(m.SetDisplayInfo, m, e[2])
      if ok and m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, tonumber(zoom) or 1) end
      if ok and m.SetRotation then pcall(m.SetRotation, m, 0) end
    else
      m:Hide(); f.lbls[i]:SetText("")
    end
  end
  f:Show()
end

function UI.Toggle()
  UI.CreateWindow()
  if win:IsShown() then win:Hide() else win:Show() end
end

function UI.OpenTab(key)
  UI.CreateWindow()
  if key == "prep" then UI.prepRetry = 0 end
  if key == "bis" then UI.bisRetry, UI.bisRetryMain = 0, 0 end -- (los reintentos de carga de objetos empiezan de nuevo)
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
local function header(out, text) out[#out + 1] = { text = upper(text), header = true } end
local function gap(out) out[#out + 1] = { text = "", gap = true } end

-- Guild > Tareas: diarias y semanales (todo local a tu personaje)
function UI.TabTareas(S, out, inp)
  add(out, c("muted", L("Recordatorio de tus tareas diarias y semanales. Solo lo ves tú: no se comparte con nadie. Pulsa una tarea para marcarla o desmarcarla.")))
  local function fmt(sec) return ns.FmtTime(sec) end
  header(out, L("Diarias"))
  for _, it in ipairs(ns.TODO_ITEMS) do
    if it.period == "d" then
      local done = ns.TodoDone(it.key)
      local st = done and (c("green", L("hecha")) .. c("muted", "  (" .. L("se reinicia en") .. " " .. fmt(ns.TodoLeft(it.key)) .. ")")) or c("red", L("pendiente"))
      add(out, c("white", L(it.label)) .. "   " .. st, done and L("Desmarcar") or L("Marcar"), function() ns.TodoToggle(it.key, it.period); UI.RefreshWindow() end, "ghost")
    end
  end
  local ds = ns.TodoDedicatedStudy()
  if ds then
    local st = (ds <= 0) and c("green", L("disponible")) or (c("accent", L("en cooldown")) .. c("muted", "  (" .. fmt(ds) .. ")"))
    add(out, c("white", L("Estudio dedicado (Legacy)")) .. "   " .. st)
  end
  local pc = ns.TodoProfCooldowns(ns.ReadProfessions and ns.ReadProfessions() or {})
  for _, e in ipairs(pc) do
    local st = (e.left <= 0) and c("green", L("listo")) or (c("accent", L("en cooldown")) .. c("muted", "  (" .. fmt(e.left) .. ")"))
    add(out, c("white", e.name) .. c("muted", "  [" .. e.prof .. "]") .. "   " .. st)
  end
  if #pc == 0 then
    add(out, c("muted", L("Los cooldowns de profesión aparecen aquí después de abrir la ventana de cada profesión una vez.")))
  end
  gap(out)
  header(out, L("Semanales"))
  local anyW = false
  for _, it in ipairs(ns.TODO_ITEMS) do
    if it.period == "w" and ns.TodoAvailable(it) then
      anyW = true
      local done = ns.TodoDone(it.key)
      local st = done and (c("green", L("hecha")) .. c("muted", "  (" .. L("se reinicia en") .. " " .. fmt(ns.TodoLeft(it.key)) .. ")")) or c("red", L("pendiente"))
      add(out, c("white", L(it.label)) .. "   " .. st, done and L("Desmarcar") or L("Marcar"), function() ns.TodoToggle(it.key, it.period); UI.RefreshWindow() end, "ghost")
    end
  end
  if not anyW then
    add(out, c("muted", L("Las tareas semanales son para personajes de nivel 60.")))
  end
  if anyW and ns.TodoData().wkApprox then
    add(out, c("muted", L("Tu cliente no da la hora del reset semanal: el aviso semanal es aproximado. Desmarca la tarea cuando se reinicie.")))
  end
  add(out, c("muted", L("La writ se marca sola al entregar una orden (si no, márcala tú). Cada orden se puede entregar una vez al día.")))
end

---------------------------------------------------------------------------
-- Barra de trinkets (estilo TrinketMenu): los dos trinkets que llevas con su cooldown y, con clic derecho, un menu
-- con los de la mochila para cambiarlos. Clic izquierdo = usar. Se mueve arrastrando el asa de la izquierda.
---------------------------------------------------------------------------
do -- bloque propio: UI.lua ya esta cerca del limite de 200 variables locales
local tbar, tmenu
local menuRows = {}
local TRINKET_NONE_ICON = 134400

local function tipOn(owner, fn)
  pcall(function() GameTooltip:SetOwner(owner, "ANCHOR_RIGHT"); fn(); GameTooltip:AddLine(" "); GameTooltip:Show() end)
end

local function setCd(cd, s, d)
  if not cd then return end
  if (d or 0) > 1.5 and (s or 0) > 0 then pcall(cd.SetCooldown, cd, s, d) else pcall(cd.Clear, cd) end
end

function UI.TrinketMenuFill()
  if not tmenu then return end
  local list = ns.TrinketBagList()
  for i, e in ipairs(list) do
    local r = menuRows[i]
    if not r then
      r = CreateFrame("Button", nil, tmenu)
      r:SetSize(210, 24)
      r:SetPoint("TOPLEFT", tmenu, "TOPLEFT", 6, -6 - (i - 1) * 26)
      r:RegisterForClicks("LeftButtonUp")
      r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
      r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
      r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(r); r.hl:SetColorTexture(1, 1, 1, 0.12)
      pcall(function() r.cd = CreateFrame("Cooldown", nil, r, "CooldownFrameTemplate"); r.cd:SetAllPoints(r.icon) end)
      r:SetScript("OnClick", function(self)
        local ok, why = ns.TrinketEquip(self.entry, tmenu.slot)
        if not ok and why then ns.Print(why) end
        tmenu:Hide()
        UI.TrinketRefresh()
      end)
      r:SetScript("OnEnter", function(self)
        tipOn(self, function()
          if C_Container and C_Container.GetContainerItemLink and GameTooltip.SetBagItem then GameTooltip:SetBagItem(self.entry.bag, self.entry.slot)
          elseif self.entry.link then GameTooltip:SetHyperlink(self.entry.link) end
        end)
      end)
      r:SetScript("OnLeave", function() pcall(GameTooltip.Hide, GameTooltip) end)
      menuRows[i] = r
    end
    r.entry = e
    r.icon:SetTexture(e.icon or TRINKET_NONE_ICON)
    r.text:SetText(e.name)
    setCd(r.cd, ns.TrinketBagCooldown(e))
    r:Show()
  end
  for i = #list + 1, #menuRows do menuRows[i]:Hide() end
  if #list == 0 then
    tmenu.empty:SetText(L("No tienes trinkets en la mochila.")); tmenu.empty:Show()
  else tmenu.empty:Hide() end
  tmenu:SetSize(222, math.max(1, #list) * 26 + 12)
end

function UI.TrinketToggleMenu(slot)
  if not tbar then return end
  if not tmenu then
    tmenu = CreateFrame("Frame", "MascotaGuildTrinketMenu", UIParent, "BackdropTemplate")
    tmenu:SetFrameStrata("DIALOG")
    tmenu:SetClampedToScreen(true)
    tmenu:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    tmenu:SetBackdropColor(0.05, 0.05, 0.07, 0.95); tmenu:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
    tmenu.empty = tmenu:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    tmenu.empty:SetPoint("TOPLEFT", tmenu, "TOPLEFT", 10, -10)
    tmenu:EnableMouse(true)
    -- se cierra solo si el raton lleva un par de segundos lejos de la barra y del menu
    local away = 0
    tmenu:SetScript("OnUpdate", function(self, el)
      local over = (MouseIsOver and (MouseIsOver(self) or MouseIsOver(tbar)))
      if over then away = 0 else away = away + (el or 0); if away > 2 then self:Hide() end end
    end)
  end
  if tmenu:IsShown() and tmenu.slot == slot then tmenu:Hide(); return end
  tmenu.slot = slot
  tmenu:ClearAllPoints()
  tmenu:SetPoint("TOPLEFT", tbar, "BOTTOMLEFT", 0, -2)
  UI.TrinketMenuFill()
  tmenu:Show()
end

function UI.TrinketRefresh()
  if not tbar or not tbar:IsShown() then return end
  for _, b in ipairs(tbar.slots) do
    local e = ns.TrinketEquipped(b.slotId)
    b.item = e
    b.icon:SetTexture(e and e.icon or TRINKET_NONE_ICON)
    setCd(b.cd, ns.TrinketEquippedCooldown(b.slotId))
  end
  if tmenu and tmenu:IsShown() then UI.TrinketMenuFill() end
end

local trinketDue
function UI.QueueTrinketRefresh()
  if trinketDue or not tbar then return end
  trinketDue = true
  C_Timer.After(0.3, function() trinketDue = nil; pcall(UI.TrinketRefresh) end)
end

local function buildTrinketBar()
  if tbar then return true end
  if InCombatLockdown and InCombatLockdown() then return false end -- los botones seguros no se crean en combate
  tbar = CreateFrame("Frame", "MascotaGuildTrinketBar", UIParent, "BackdropTemplate")
  tbar:SetSize(102, 44)
  tbar:SetFrameStrata("MEDIUM")
  tbar:SetMovable(true)
  tbar:SetClampedToScreen(true)
  tbar:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  tbar:SetBackdropColor(0.05, 0.05, 0.07, 0.8); tbar:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)
  restorePos(tbar, "trinketPos", "CENTER", 0, -200)
  -- se arrastra desde cualquier sitio de la barra (el fondo, el asa de la izquierda o los propios trinkets); en combate no
  -- se puede mover porque los botones de usar son seguros
  -- StartMoving/StopMovingOrSizing estan bloqueadas en combate en una barra con botones seguros: solo se para si se
  -- empezo, y si el combate empieza a mitad de arrastre se espera a salir de el (si no, ADDON_ACTION_BLOCKED)
  local moving, waitEnd = false, nil
  local function inCombat() return InCombatLockdown and InCombatLockdown() end
  local function finishMove()
    moving = false
    tbar:StopMovingOrSizing(); savePos(tbar, "trinketPos")
  end
  local function startMove()
    if moving or inCombat() then return end
    moving = true
    tbar:StartMoving()
  end
  local function stopMove()
    if not moving then return end
    if not inCombat() then finishMove(); return end
    if not waitEnd then
      waitEnd = CreateFrame("Frame")
      waitEnd:RegisterEvent("PLAYER_REGEN_ENABLED")
      waitEnd:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents(); waitEnd = nil
        if moving then finishMove() end
      end)
    end
  end
  tbar:EnableMouse(true); tbar:RegisterForDrag("LeftButton")
  tbar:SetScript("OnDragStart", startMove); tbar:SetScript("OnDragStop", stopMove)
  local grip = CreateFrame("Frame", nil, tbar)
  grip:SetSize(14, 44); grip:SetPoint("LEFT", tbar, "LEFT", 0, 0)
  grip:EnableMouse(true); grip:RegisterForDrag("LeftButton")
  grip.t = grip:CreateTexture(nil, "ARTWORK"); grip.t:SetAllPoints(grip); grip.t:SetColorTexture(1, 0.78, 0.28, 0.35)
  grip.dots = grip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  grip.dots:SetPoint("CENTER", grip, "CENTER", 0, 0); grip.dots:SetText(":")
  grip:SetScript("OnDragStart", startMove); grip:SetScript("OnDragStop", stopMove)
  grip:SetScript("OnEnter", function(self) tipOn(self, function() GameTooltip:AddLine(L("Arrastra para mover la barra de trinkets")) end) end)
  grip:SetScript("OnLeave", function() pcall(GameTooltip.Hide, GameTooltip) end)
  tbar.slots = {}
  for i, slot in ipairs(ns.TRINKET_SLOTS) do
    local b = CreateFrame("Button", "MascotaGuildTrinket" .. slot, tbar, "SecureActionButtonTemplate")
    b:SetSize(36, 36)
    b:SetPoint("LEFT", tbar, "LEFT", 18 + (i - 1) * 40, 0)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", startMove); b:SetScript("OnDragStop", stopMove)
    b.slotId = slot
    pcall(function()
      b:SetAttribute("type1", "macro")
      b:SetAttribute("macrotext1", "/use " .. slot)
    end)
    b:RegisterForClicks("AnyUp")
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(b)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(b); b.hl:SetColorTexture(1, 1, 1, 0.15)
    pcall(function() b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints(b) end)
    b:SetScript("PostClick", function(self, btn) if btn == "RightButton" then UI.TrinketToggleMenu(self.slotId) end end)
    b:SetScript("OnEnter", function(self)
      tipOn(self, function()
        if self.item then GameTooltip:SetInventoryItem("player", self.slotId) else GameTooltip:AddLine(L("Hueco de trinket vacío")) end
        GameTooltip:AddLine(L("Clic: usar  ·  Clic derecho: cambiar"), 0.6, 0.6, 0.6)
      end)
    end)
    b:SetScript("OnLeave", function() pcall(GameTooltip.Hide, GameTooltip) end)
    tbar.slots[i] = b
  end
  return true
end

-- encender o apagar la barra (ns.db.ui.trinkets); en combate espera a salir de el
function UI.TrinketInit(forceOn)
  if forceOn ~= nil then ns.db.ui.trinkets = forceOn and true or nil end
  if not ns.db.ui.trinkets then
    if tbar then tbar:Hide() end
    if tmenu then tmenu:Hide() end
    return
  end
  if not buildTrinketBar() then
    C_Timer.After(3, function() UI.TrinketInit() end)
    return
  end
  tbar:Show()
  UI.TrinketRefresh()
end

function UI.TrinketResetPos()
  ns.db.ui.trinketPos = nil
  if tbar and not (InCombatLockdown and InCombatLockdown()) then restorePos(tbar, "trinketPos", "CENTER", 0, -200) end
end

function UI.TrinketShown() return ns.db and ns.db.ui and ns.db.ui.trinkets and true or false end
end -- do trinkets

-- Guild > Preparación: que consumibles, encantamientos y durabilidad te faltan para la raid (todo local a tu personaje)
function UI.TabPrep(S, out, inp)
  local me = ns.Me()
  local cls = ns.MyClassLevel()
  local e = S and me and S.roster and S.roster[me]
  local spec = ns.MySpec()
  local role = UI.prepRole or ns.PrepRole(cls, spec, e and e.role)
  add(out, c("muted", L("Comprueba tus buffs, la mochila, los encantamientos y la durabilidad. Solo lo ves tú: no se comparte con nadie.")))
  header(out, L("Preparación de raid"))
  -- rol (por defecto el de tu clase y spec; se puede cambiar)
  local labels = {}
  for i, r in ipairs(ns.PREP_ROLES) do labels[i] = r end
  for row = 0, 1 do
    local def = { text = (row == 0) and L("Rol:") or "" }
    local slots = { { "btn", "fn", "kind" }, { "btn2", "fn2", "kind2" }, { "btn3", "fn3", "kind3" } }
    for i = 1, 3 do
      local r = labels[row * 3 + (4 - i)] -- de derecha a izquierda
      local sl = slots[i]
      def[sl[1]], def[sl[2]], def[sl[3]] = L(ns.PREP_ROLE_NAMES[r]), function() UI.prepRole = r; UI.RefreshWindow() end, (r == role) and "primary" or "ghost"
    end
    out[#out + 1] = def
  end
  local rows = ns.PrepRows(cls, spec, role)
  local res = ns.PrepScan(rows)
  local pending, okCount, total = false, 0, 0
  for i, r in ipairs(rows) do
    local st = res[i]
    local id = st.id
    local nameTxt, loaded = ns.PrepName(id)
    if not loaded then pending = true end
    local ic = ns.ItemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
    local q = ns.ItemQuality(id)
    local col = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] and ITEM_QUALITY_COLORS[q].hex or nil
    local itx = "|T" .. ic .. ":16:16|t " .. (col and (col .. nameTxt .. "|r") or nameTxt)
    local stTxt
    if st.status == "active" then stTxt = c("green", L("puesto"))
    elseif st.status == "bag" then stTxt = c("accent", L("en la mochila") .. " x" .. st.count)
    else stTxt = c("red", L("falta")) end
    if not r.opt then total = total + 1; if st.status == "active" then okCount = okCount + 1 end end
    local label = c("white", L(r.label)) .. (r.opt and c("muted", L("  (opcional)")) or "")
    out[#out + 1] = { text = label .. "   " .. itx .. "   " .. stTxt, item = id }
  end
  add(out, c("muted", L("Puestos: ") .. okCount .. L(" de ") .. total .. L(" imprescindibles.")), L("Actualizar"), function() UI.RefreshWindow() end, "ghost")
  gap(out)
  header(out, L("Equipo"))
  local noEnch, lowest, lowSlot = ns.PrepGear()
  local recEnch = ns.PREP_ENCH[cls or ""] and ns.PREP_ENCH[cls][spec]
  if recEnch then
    add(out, c("muted", L("Encantamientos recomendados para tu spec (pasa el ratón por encima para ver el tooltip):")))
    for _, k in ipairs(ns.PREP_ENCH_ORDER) do
      local en = recEnch[k]
      if en then
        local slot = ns.PREP_ENCH_SLOT[k]
        local done = ns.PrepSlotEnchanted(slot)
        local st = (done == nil) and c("muted", L("sin objeto")) or (done and c("green", L("encantado")) or c("red", L("falta")))
        local info = ns.PrepEnchInfo(en)
        local what, item, ench, note = en, nil, nil, nil
        if info then
          if not info.loaded then pending = true end
          local col = info.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality] and ITEM_QUALITY_COLORS[info.quality].hex
          what = (info.icon and ("|T" .. info.icon .. ":16:16|t ") or "") .. (col and (col .. info.name .. "|r") or c("accent", info.name))
          item, ench = info.item, info.ench
          if info.note then note = L("Hay 5 variantes de este arcano, una por estadística: elige la que necesites.") end
        end
        out[#out + 1] = { text = c("white", L(ns.SLOT_NAMES[slot] or "?")) .. "   " .. what .. "   " .. st, item = item, ench = ench, note = note }
      end
    end
    add(out, c("muted", L("Los kits de armadura y los arcanos de cabeza y piernas cuentan como encantamiento.")))
  end
  if noEnch and not recEnch then
    if #noEnch == 0 then
      add(out, c("green", L("Todos los huecos habituales llevan encantamiento.")))
    else
      local names = {}
      for _, slot in ipairs(noEnch) do names[#names + 1] = L(ns.SLOT_NAMES[slot] or "?") end
      add(out, c("red", L("Sin encantar: ")) .. table.concat(names, ", "))
      add(out, c("muted", L("Algunos objetos no se pueden encantar: si es tu caso, ignora ese hueco.")))
    end
  end
  if lowest then
    local colr = (lowest < 25) and "red" or ((lowest < 50) and "accent" or "green")
    add(out, c(colr, L("Durabilidad más baja: ") .. lowest .. "%") .. c("muted", "  (" .. L(ns.SLOT_NAMES[lowSlot] or "?") .. ")"))
  elseif not noEnch then
    add(out, c("muted", L("No se puede leer el equipo ahora.")))
  end
  if pending and (UI.prepRetry or 0) < 4 then
    UI.prepRetry = (UI.prepRetry or 0) + 1
    if C_Timer and C_Timer.After then C_Timer.After(1.5, function() if UI.RefreshWindow and currentTab == "prep" then UI.RefreshWindow() end end) end
  elseif not pending then
    UI.prepRetry = 0
  end
end
local function pct(v) return floor(v + 0.5) end
local casinoBet = 10 -- apuesta elegida (casino y apuestas de aventura)
local function intro(out, text) out[#out + 1] = { text = c("muted", text) } end
local function para(out, text) out[#out + 1] = { text = text, wrap = true } end -- texto de varias lineas

local function dayLabel(day)
  local t = day * 86400
  if date then
    local ok, v = pcall(date, "%d/%m", t)
    if ok and v then return v end
  end
  return L("día ") .. day
end

local function tabDiario(S, out)
  intro(out, petName(S) .. L(" escribe cada noche lo que ha pasado en la guild. Sin filtro."))
  local pages = {}
  for _, e in ipairs(S.diary or {}) do if e.gen == S.gen then pages[#pages + 1] = e end end
  header(out, L("Diario de ") .. petName(S))
  if #pages == 0 then
    add(out, c("muted", L("Todavía no ha escrito nada. La primera página llega esta noche (al cambiar el día).")))
  end
  for i = #pages, max(1, #pages - 29), -1 do
    local e = pages[i]
    add(out, c("accent", dayLabel(e.day)) .. c("muted", "  ·  " .. e.pet))
    para(out, e.text)
  end
  -- diarios de las anteriores
  local tb = S.cemetery and S.cemetery[#S.cemetery]
  if S.epi then tb = S.epi.tomb end
  if tb and tb.diary and #tb.diary > 0 then
    gap(out); header(out, L("Últimas páginas de ") .. tb.name .. L(" (q.e.p.d.)"))
    for i = #tb.diary, max(1, #tb.diary - 2), -1 do
      local e = tb.diary[i]
      add(out, c("muted", dayLabel(e.day)))
      para(out, c("muted", e.text))
    end
  end
end

local function tabLogros(S, out)
  local me = ns.MyKey()
  local got = (S.ach and S.ach[me]) or {}
  local ps = (S.ps and S.ps[me]) or {}
  local n, xp = 0, 0
  for _, a in ipairs(ns.ACHIEVEMENTS) do if got[a.key] then n = n + 1; xp = xp + a.xp end end
  intro(out, L("Son tuyos para siempre (de todos tus personajes). Cada logro da XP a la mascota y, con la XP, fichas."))
  add(out, L("Conseguidos: ") .. c("white", n .. "/" .. #ns.ACHIEVEMENTS) .. c("muted", "   ·   " .. xp .. L(" XP para la mascota gracias a ti")))
  for _, cat in ipairs(ns.ACH_CATS) do
    gap(out); header(out, cat.name)
    for _, a in ipairs(ns.ACHIEVEMENTS) do
      if a.cat == cat.key then
        local left
        if got[a.key] then
          left = c("green", L("Conseguido: ") .. a.name)
        else
          left = c("white", a.name)
        end
        local prog = ""
        if not got[a.key] and a.stat then
          local v = min(a.goal, ps[a.stat] or 0)
          prog = "   " .. c("accent", v .. "/" .. a.goal)
        end
        add(out, left .. c("muted", "  -  " .. a.desc) .. prog .. "   " .. c("purple", "+" .. a.xp .. " XP"))
      end
    end
  end
  -- quien tiene mas logros
  local list = {}
  for _, k in ipairs((function() local t = {} for a in pairs(S.ach or {}) do t[#t + 1] = a end table.sort(t) return t end)()) do
    local cnt = 0
    for _ in pairs(S.ach[k]) do cnt = cnt + 1 end
    list[#list + 1] = { a = k, n = cnt }
  end
  table.sort(list, function(x, y) if x.n ~= y.n then return x.n > y.n end return x.a < y.a end)
  if #list > 0 then
    gap(out); header(out, L("Cazadores de logros"))
    for i = 1, min(5, #list) do add(out, i .. ". " .. nm(list[i].a) .. c("muted", "  " .. list[i].n .. L(" logros"))) end
  end
end

local loveTarget
local function eventSection(S, out, inp)
  local now = GetServerTime()
  local list = ns.Sim.EventsAt(S, now)
  if #list == 0 then return end
  for _, key in ipairs(list) do
    local ev = ns.EVENTS[key]
    gap(out); header(out, ev.name)
    add(out, c("muted", ev.desc))
    if key == ns.Sim.EventsAt(S, now)[1] then
      local _, costume = ns.Sim.Costume(S, now)
      add(out, L("Hoy lleva puesto: ") .. c("pink", costume))
    end
    if key == "invierno" then
      if ns.EventDoneToday("advent") then add(out, c("muted", L("Ya has abierto el regalo de hoy. Mañana, otro.")))
      else add(out, L("Calendario de adviento: tu regalo de hoy está sin abrir."), L("Abrir regalo"), function() local ok, e = ns.EventAction("advent"); if not ok then ns.Print(e) end end, "success") end
    elseif key == "halloween" then
      if ns.EventDoneToday("trato") then add(out, c("muted", L("Ya has pedido truco o trato hoy.")))
      else add(out, L("¿Truco o trato? (caramelos en fichas... o un susto para ella)"), L("Truco o trato"), function() local ok, e = ns.EventAction("trato"); if not ok then ns.Print(e) end end, "primary") end
    elseif key == "solsticio" then
      if ns.EventDoneToday("hoguera") then add(out, c("muted", L("Ya habéis saltado la hoguera hoy.")))
      elseif S.stage > 0 and not S.rescue then add(out, L("Saltar la hoguera con ella: +40 XP y +10 fichas (15% de que se chamusque)."), L("Saltar"), function() local ok, e = ns.EventAction("hoguera"); if not ok then ns.Print(e) end end, "primary") end
    elseif key == "amor" then
      if S.crush then add(out, L("Hoy está enamorada de ") .. c("pink", nm(S.crush)) .. L(". *suspira*")) end
      if ns.EventDoneToday("carta") then add(out, c("muted", L("Ya has mandado tu carta de hoy.")))
      elseif inp then
        inp[#inp + 1] = { kind = "picker", label = L("Carta de amor anónima: elige a quién"), btn = L("Elegir"), placeholder = L("Elige a quién..."),
          options = function()
            local opts = {}
            for _, p in ipairs(ns.AddonPlayers()) do opts[#opts + 1] = { value = p.a, text = p.name, online = p.online } end
            return opts
          end,
          onSelect = function(o) loveTarget = o end,
          fn = function(o) loveTarget = o; ns.Print(L("Ahora escribe la carta para ") .. o.text .. L(" y pulsa Enviar.")) end }
        inp[#inp + 1] = { label = L("Tu carta (anónima, máx. 80 letras; saldrá en el diario)"), btn = L("Enviar"), fn = function(txt)
          local ok, e = ns.SendLetter(loveTarget and loveTarget.value, txt)
          if ok then ns.Print(L("Carta enviada. Nadie sabrá que has sido tú (shhh).")) else ns.Print(e) end
          return ok
        end }
      end
    elseif key == "nochevieja" then
      add(out, c("muted", L("A las 00:00 sale la ventana de las campanadas. Pulsa «¡Uva!» con cada campanada (una cada 3 s).")))
    elseif key == "reyes" then
      add(out, c("muted", L("Esta noche los Reyes han repasado el año. Mira el álbum en Historia.")))
    elseif key == "inocentes" then
      add(out, c("muted", L("Hoy no te creas ningún aviso a la primera.")))
    end
  end
end

---------------------------------------------------------------------------
-- Roster de la guild
---------------------------------------------------------------------------
local function charName(S, c)
  local n = (S.names and S.names[c]) or ns.names[c]
  if (not n or n == "") and ns.rosterInfo and ns.rosterInfo[c] then n = ns.rosterInfo[c].name end
  return n or "?"
end
local function className(cls)
  local d = ns.CLASSES[cls or ""]
  return d and d.name or L("Clase desconocida")
end
local function classColor(cls, txt)
  local d = ns.CLASSES[cls or ""]
  return d and ("|c" .. d.color .. txt .. "|r") or txt
end

local fichaChar, profFilter -- ficha abierta y filtro de profesiones (solo en esta pantalla)
UI.FICHA_H = 132

local function gearOf(S, c) return S.gear and S.gear[c] and S.gear[c].s end
local function ilvlTxt(S, c)
  local avg = ns.GearAvg(gearOf(S, c))
  return avg and (L(" · equipo ") .. avg) or ""
end

local function tabRoster(S, out, inp)
  local roster = S.roster or {}
  local me = ns.Me()
  local mine = roster[me]
  local cls, lvl = ns.MyClassLevel()
  intro(out, L("Apunta cada personaje: su rol y si es tu main o un alter. La clase y el nivel se ponen solos."))
  if ns.AmOfficer() then
    header(out, L("Oficiales"))
    local mv = ns.MinVerActive()
    add(out, L("Versión mínima del addon ") .. c("muted", L("(quien tenga una más vieja no juega y guarda sus aportaciones hasta actualizar)")) ..
      "  " .. c(mv and "accent" or "muted", mv or L("ninguna")),
      L("Pedir la mía (") .. ns.VERSION .. ")", function()
        local ok, err = ns.SetMinVer(ns.VERSION)
        if not ok then ns.Print(err) end
        UI.RefreshWindow()
      end, "primary",
      mv and L("Quitar") or nil, function()
        local ok, err = ns.SetMinVer(nil)
        if not ok then ns.Print(err) end
        UI.RefreshWindow()
      end, "ghost")
    local list, rn = ns.RaiderInviteList()
    if list then
      add(out, L("Invitar al grupo a los conectados con rango ") .. c("white", rn) .. L(" o superior ") .. c("muted", "(" .. #list .. ")"),
        L("Invitar"), function()
          local ok, a1, a2 = ns.InviteRaiders()
          if ok then ns.Print(L("Invitando a ") .. a1 .. L(" personas (rango ") .. a2 .. L(" o superior).")) else ns.Print(a1) end
        end, (#list > 0) and "primary" or "ghost")
    else
      add(out, c("muted", rn))
    end
    gap(out)
  end
  header(out, L("Este personaje"))
  add(out, classColor(cls, ns.MyName() or "?") .. c("muted", "  ·  " .. className(cls) .. L("  ·  nivel ") .. lvl) ..
    (mine and ("  ·  " .. c("accent", ns.ROLES[mine.role].name) .. c("muted", mine.main and "  ·  main" or L("  ·  alter"))) or c("muted", L("  ·  sin apuntar"))))
  local myAvg = ns.GearAvg(gearOf(S, me))
  if gearOf(S, me) then
    add(out, L("Nivel medio de equipo: ") .. c("white", myAvg or "?"), L("Mi ficha"), function() fichaChar = me; UI.OpenTab("personajes") end, "ghost")
  else
    add(out, c("muted", L("Tus profesiones y tu equipo se comparten solos al rato de entrar (y cuando cambian).")))
  end
  local function setRole(role) return function() local ok, e = ns.SetRoster(role); if not ok then ns.Print(e) end end end
  local function kindFor(role) return (mine and mine.role == role) and "primary" or "ghost" end
  -- solo los roles que puede hacer su clase
  local roles = {}
  for _, r in ipairs(ns.ROLE_ORDER) do if ns.ClassCanRole(cls, r) then roles[#roles + 1] = r end end
  if #roles == 1 then
    local r = roles[1]
    if mine then add(out, L("Rol: ") .. c("accent", ns.ROLES[r].name) .. c("muted", L("  (el único de ") .. className(cls) .. ")"))
    else add(out, L("Rol: ") .. ns.ROLES[r].name .. c("muted", L("  (el único de ") .. className(cls) .. ")"), L("Apuntarme"), setRole(r), "primary") end
  else
    -- los botones se colocan de derecha a izquierda: el ultimo rol va en el primer boton
    local def = { text = L("Rol:") }
    local slots = { { "btn", "fn", "kind" }, { "btn2", "fn2", "kind2" }, { "btn3", "fn3", "kind3" } }
    for i = 1, #roles do
      local r = roles[#roles + 1 - i]
      local sl = slots[i]
      def[sl[1]], def[sl[2]], def[sl[3]] = ns.ROLES[r].name, setRole(r), kindFor(r)
    end
    out[#out + 1] = def
  end
  if mine then
    add(out, mine.main and L("Es tu main.") or L("Es un alter."),
      mine.main and L("Hacer alter") or L("Hacer main"), function() ns.SetRoster(mine.role, not mine.main) end, "ghost",
      L("Quitarme"), function() ns.LeaveRoster() end, "danger")
  end

  -- personajes apuntados
  local list = {}
  for _, c2 in ipairs((function() local t = {} for k in pairs(roster) do t[#t + 1] = k end table.sort(t) return t end)()) do
    local e = roster[c2]
    local online = (ns.rosterOnline and ns.rosterOnline[c2]) or c2 == me
    list[#list + 1] = { c = c2, e = e, name = charName(S, c2), online = online }
  end
  local byRole, mainsByRole, byClass = {}, {}, {}
  for _, it in ipairs(list) do
    byRole[it.e.role] = (byRole[it.e.role] or 0) + 1
    if it.e.main then mainsByRole[it.e.role] = (mainsByRole[it.e.role] or 0) + 1 end
    byClass[it.e.class] = (byClass[it.e.class] or 0) + 1
  end
  gap(out); header(out, L("Resumen de la guild (") .. plural(#list, L("personaje apuntado"), L("personajes apuntados")) .. ")")
  if #list == 0 then
    add(out, c("muted", L("Todavía no se ha apuntado nadie. ¡Empieza tú!")))
  else
    local parts, mparts = {}, {}
    for _, r in ipairs(ns.ROLE_ORDER) do
      parts[#parts + 1] = c("white", (byRole[r] or 0)) .. " " .. ns.ROLES[r].plural
      mparts[#mparts + 1] = (mainsByRole[r] or 0) .. " " .. string.lower(ns.ROLES[r].plural)
    end
    add(out, table.concat(parts, c("muted", "   ·   ")))
    add(out, c("muted", L("Solo mains: ") .. table.concat(mparts, " · ")))
    local cparts = {}
    local order = {}
    for _, k in ipairs(ns.CLASS_ORDER) do order[#order + 1] = k end
    for k in pairs(byClass) do if not ns.CLASSES[k] then order[#order + 1] = k end end
    for _, k in ipairs(order) do
      if byClass[k] then cparts[#cparts + 1] = classColor(k, className(k)) .. " " .. byClass[k] end
    end
    para(out, table.concat(cparts, c("muted", "  ·  ")))
  end
  -- por rol y clase
  for _, r in ipairs(ns.ROLE_ORDER) do
    if (byRole[r] or 0) > 0 then
      gap(out); header(out, ns.ROLES[r].plural .. " (" .. byRole[r] .. ")")
      local order = {}
      for _, k in ipairs(ns.CLASS_ORDER) do order[#order + 1] = k end
      local extra = {}
      for _, it in ipairs(list) do if not ns.CLASSES[it.e.class] and not extra[it.e.class] then extra[it.e.class] = true; order[#order + 1] = it.e.class end end
      for _, k in ipairs(order) do
        local here = {}
        for _, it in ipairs(list) do if it.e.role == r and it.e.class == k then here[#here + 1] = it end end
        if #here > 0 then
          table.sort(here, function(x, y)
            if x.e.main ~= y.e.main then return x.e.main end
            if x.e.lvl ~= y.e.lvl then return x.e.lvl > y.e.lvl end
            return x.name < y.name
          end)
          local names = {}
          for _, it in ipairs(here) do
            names[#names + 1] = (it.online and c("green", "* ") or "") .. c("white", it.name) .. c("muted", " " .. it.e.lvl .. ilvlTxt(S, it.c) .. (it.e.main and "" or L(" (alter)")))
          end
          para(out, classColor(k, className(k)) .. c("muted", " (" .. #here .. "):  ") .. table.concat(names, c("muted", ",  ")))
        end
      end
    end
  end
  -- miembros de la guild que aun no se han apuntado (segun la lista de la guild del juego)
  local missing = {}
  for guid, inf in pairs(ns.rosterInfo or {}) do
    if not roster[guid] then missing[#missing + 1] = inf end
  end
  if #missing > 0 then
    table.sort(missing, function(x, y) if (x.level or 0) ~= (y.level or 0) then return (x.level or 0) > (y.level or 0) end return (x.name or "") < (y.name or "") end)
    gap(out); header(out, L("Sin apuntar (") .. #missing .. ")")
    local names = {}
    for i = 1, math.min(40, #missing) do
      local inf = missing[i]
      names[i] = classColor(inf.class, inf.name or "?") .. c("muted", " " .. (inf.level or "?"))
    end
    para(out, table.concat(names, c("muted", ",  ")) .. ((#missing > 40) and c("muted", L("  y ") .. (#missing - 40) .. L(" más")) or ""))
    add(out, c("muted", L("Solo pueden apuntarse quienes tengan el addon. Un * verde = conectado.")))
  end
end

-- Personajes: todos los que tienen el addon, con su ficha de equipo
local function tabPersonajes(S, out)
  local roster = S.roster or {}
  local me = ns.Me()
  if fichaChar and S.gear and S.gear[fichaChar] then
    add(out, L("Ficha de ") .. c("white", charName(S, fichaChar)) .. c("muted", L("  (pasa el ratón por los objetos para verlos)")),
      L("Cerrar ficha"), function() fichaChar = nil; UI.RefreshWindow() end, "ghost")
    gap(out)
  end
  intro(out, L("Los personajes de la guild que tienen el addon. Pulsa Ficha para ver su equipo arriba."))
  local seen, list = {}, {}
  local function addChar(c2)
    if seen[c2] then return end
    seen[c2] = true
    local e = roster[c2]
    local inf = ns.rosterInfo and ns.rosterInfo[c2]
    list[#list + 1] = {
      c = c2, e = e, name = charName(S, c2),
      class = (e and e.class) or (inf and inf.class), lvl = (e and e.lvl) or (inf and inf.level),
      online = (ns.rosterOnline and ns.rosterOnline[c2]) or c2 == me,
    }
  end
  for c2 in pairs(roster) do addChar(c2) end
  for c2 in pairs(S.gear or {}) do addChar(c2) end
  for c2 in pairs(S.prof or {}) do addChar(c2) end
  table.sort(list, function(x, y)
    if x.online ~= y.online then return x.online and true or false end
    return x.name < y.name
  end)
  header(out, L("Personajes (") .. #list .. ")")
  if #list == 0 then add(out, c("muted", L("Aún no hay ninguno. Se añaden solos al rato de entrar con el addon."))) end
  for _, it in ipairs(list) do
    local txt = (it.online and c("green", "* ") or "") .. classColor(it.class, it.name) ..
      c("muted", "  " .. (it.lvl or "?") .. (it.e and ("  ·  " .. ns.ROLES[it.e.role].name .. (it.e.main and "  ·  main" or L("  ·  alter"))) or L("  ·  sin apuntar")) .. ilvlTxt(S, it.c))
    if gearOf(S, it.c) then
      local cc = it.c
      add(out, txt, (fichaChar == cc) and L("Cerrar") or L("Ficha"), function()
        fichaChar = (fichaChar ~= cc) and cc or nil
        win.scroll:SetVerticalScroll(0)
        UI.RefreshWindow()
      end, (fichaChar == cc) and "primary" or "ghost")
    else
      add(out, txt)
    end
  end
  add(out, c("muted", L("Un * verde = conectado. El equipo y las profesiones se comparten solos.")))
end

-- Profesiones: las de cada uno, leidas del juego
local function tabProfesiones(S, out, inp)
  local me = ns.Me()
  if inp then
    inp[#inp + 1] = { label = L("Buscar profesión o receta (p. ej. herrería; vacío = todas)"), btn = L("Buscar"), fn = function(txt)
      profFilter = (txt and txt ~= "") and string.lower(txt) or nil
      UI.RefreshWindow()
      return true
    end }
  end
  intro(out, L("Se leen solas del juego. Busca quién tiene una profesión o sabe una receta, y pulsa Recetas para ver las de cada uno."))
  intro(out, L("Las recetas se comparten al abrir la ventana de tu profesión en el juego."))

  -- recetas de una persona (se abre con el boton Recetas de cada una)
  local rv = UI.recipeView
  if rv and not (S.rcp and S.rcp[rv.c] and S.rcp[rv.c][rv.code]) then rv = nil; UI.recipeView = nil end
  if rv then
    gap(out)
    add(out, L("Recetas de ") .. c("white", charName(S, rv.c)) .. c("muted", "  -  " .. L(ns.RECIPE_PROFS[rv.code]) .. L("  (arriba; pasa el ratón por un icono para ver el objeto y los materiales)")),
      L("Cerrar"), function() UI.recipeView = nil; UI.RefreshWindow() end, "ghost")
    gap(out)
  end

  local myProf = S.prof and S.prof[me]
  header(out, L("Las tuyas"))
  if myProf then
    local parts = {}
    for _, p in ipairs(ns.ParseProf(myProf.s)) do parts[#parts + 1] = L(p.name) .. " " .. p.lv .. "/" .. p.mx end
    add(out, #parts > 0 and c("white", table.concat(parts, "  ·  ")) or c("muted", L("Este personaje no tiene profesiones.")))
  else
    add(out, c("muted", L("Se comparten solas al rato de entrar (y cuando suben).")))
  end

  -- quien sabe una receta (cuando lo escrito coincide con alguna)
  local hitOrder, hits = {}, {}
  if profFilter then
    -- la busqueda recorre las recetas de todos: se guardan las listas ya leidas y los nombres en minusculas
    -- para que cada letra que se escribe no repita todo el trabajo
    UI.rcpParsed, UI.rcpLower = UI.rcpParsed or {}, UI.rcpLower or {}
    local nParsed = 0
    for _ in pairs(UI.rcpParsed) do nParsed = nParsed + 1 end
    if nParsed > 400 then UI.rcpParsed = {} end
    for ch, byCode in pairs(S.rcp or {}) do
      for _, e in pairs(byCode) do
        local pe = UI.rcpParsed[e.s]
        if not pe then
          local a, b = ns.ParseRecipes(e.s)
          pe = { a, b }
          UI.rcpParsed[e.s] = pe
        end
        local ids2, imap2 = pe[1], pe[2]
        for _, id in ipairs(ids2) do
          local nm = ns.RecipeName(id, imap2[id])
          local lw = UI.rcpLower[nm]
          if not lw then lw = string.lower(nm); UI.rcpLower[nm] = lw end
          if string.find(lw, profFilter, 1, true) then
            local h = hits[id]
            if not h then h = { name = nm, who = {} }; hits[id] = h; hitOrder[#hitOrder + 1] = id end
            h.who[#h.who + 1] = charName(S, ch)
          end
        end
      end
    end
    table.sort(hitOrder, function(x, y) if hits[x].name ~= hits[y].name then return hits[x].name < hits[y].name end return x < y end)
    if #hitOrder > 0 then
      gap(out); header(out, L("Recetas: «") .. profFilter .. "»")
      for i = 1, math.min(30, #hitOrder) do
        local h = hits[hitOrder[i]]
        table.sort(h.who)
        para(out, c("accent", h.name) .. c("muted", ":  ") .. table.concat(h.who, c("muted", ",  ")))
      end
      if #hitOrder > 30 then add(out, c("muted", L("Hay más: escribe algo más concreto."))) end
    end
  end

  -- profesiones de la guild
  local byProf, profNames = {}, {}
  for c2, e in pairs(S.prof or {}) do
    for _, p in ipairs(ns.ParseProf(e.s)) do
      if not profFilter or string.find(string.lower(p.name), profFilter, 1, true) or string.find(string.lower(L(p.name)), profFilter, 1, true) then
        if not byProf[p.name] then byProf[p.name] = {}; profNames[#profNames + 1] = p.name end
        local list2 = byProf[p.name]
        list2[#list2 + 1] = { c = c2, name = charName(S, c2), lv = p.lv, mx = p.mx }
      end
    end
  end
  table.sort(profNames)
  gap(out); header(out, profFilter and (L("Profesiones: «") .. profFilter .. "»") or L("Profesiones de la guild"))
  if #profNames == 0 and #hitOrder == 0 then
    add(out, c("muted", profFilter and L("Nadie tiene esa profesión ni receta (de quienes tienen el addon).") or L("Todavía no ha compartido nadie sus profesiones.")))
  end
  for _, pn in ipairs(profNames) do
    local l2 = byProf[pn]
    table.sort(l2, function(x, y) if x.lv ~= y.lv then return x.lv > y.lv end return x.name < y.name end)
    local code = ns.RecipeProfCode(pn)
    add(out, c("accent", L(pn)) .. c("muted", " (" .. #l2 .. ")"))
    for _, it in ipairs(l2) do
      local e = code and S.rcp and S.rcp[it.c] and S.rcp[it.c][code]
      local txt = "   " .. c("white", it.name) .. c("muted", " " .. it.lv .. "/" .. it.mx .. (e and ("  ·  " .. #ns.ParseRecipes(e.s) .. L(" recetas")) or ""))
      if e then
        local on = rv and rv.c == it.c and rv.code == code
        add(out, txt, L("Recetas"), function()
          UI.recipeView = (not on) and { c = it.c, code = code } or nil
          win.scroll:SetVerticalScroll(0)
          UI.RefreshWindow()
        end, on and "primary" or "ghost")
      else
        add(out, txt)
      end
    end
  end
end

---------------------------------------------------------------------------
-- BiS: lista de mejor equipo por personaje y spec (base del addon + cambios de cada jugador)
---------------------------------------------------------------------------
do
  local hooked = false
  -- Mayus+clic en un objeto con el cuadro de BiS activo: pone el enlace en el cuadro
  local function installHook()
    if hooked or not hooksecurefunc or not ChatEdit_InsertLink then return end
    hooked = true
    pcall(hooksecurefunc, "ChatEdit_InsertLink", function(link)
      local f = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
      if f and f.mgBis and type(link) == "string" then f:SetText(link) end
    end)
  end

  function UI.TabBis(S, out, inp)
    installHook()
    local me = ns.Me()
    local ch = UI.bisChar or me
    if not (S.roster[ch] or (ns.rosterInfo and ns.rosterInfo[ch]) or (S.gear and S.gear[ch]) or ch == me) then ch = me; UI.bisChar = nil end
    local mineChar = (ch == me)
    local e, inf = S.roster[ch], ns.rosterInfo and ns.rosterInfo[ch]
    local cls = (e and e.class) or (inf and inf.class)
    if mineChar then cls = ns.MyClassLevel() or cls end
    local names = ns.SPEC_NAMES[cls or ""] or {}
    local spec = UI.bisSpec or (mineChar and ns.MySpec() or 1)
    if spec < 1 or spec > 4 or (spec == 4 and not names[4]) then spec = 1 end
    local function specName(i) return names[i] and L(names[i]) or (L("Spec ") .. i) end

    inp[#inp + 1] = { kind = "picker", label = L("Ver el BiS de otro personaje"), btn = L("Ver"), placeholder = L("Elige un personaje..."),
      options = function()
        local opts, seen = {}, {}
        local function addc(c2)
          if seen[c2] then return end
          seen[c2] = true
          opts[#opts + 1] = { value = c2, text = charName(S, c2) }
        end
        addc(me)
        for c2 in pairs(S.roster or {}) do addc(c2) end
        for c2 in pairs(S.gear or {}) do addc(c2) end
        table.sort(opts, function(x, y) if x.text ~= y.text then return x.text < y.text end return tostring(x.value) < tostring(y.value) end)
        return opts
      end,
      fn = function(o) UI.bisChar = o.value; UI.bisSpec = nil; UI.bisSlot = nil; UI.RefreshWindow() end }
    if mineChar then
      inp[#inp + 1] = { bis = true, label = L("Objeto para el hueco elegido (Mayús+clic en un objeto, o su número)"), btn = L("Poner"), maxLetters = 200, fn = function(txt)
        local id = ns.ParseItemId(txt)
        if not id then ns.Print(L("Pon un enlace de objeto (Mayús+clic) o su número.")); return false end
        if not UI.bisSlot then ns.Print(L("Elige antes el hueco (botón Elegir).")); return false end
        local ok, err = ns.SetBis(spec, UI.bisSlot, id)
        if not ok then ns.Print(err) return false end
        UI.RefreshWindow()
        return true
      end }
    end

    intro(out, L("Lista de mejor equipo (BiS) de cada personaje y spec. Parte de la lista base del addon y cada jugador puede cambiar sus huecos."))
    header(out, L("BiS de ") .. charName(S, ch) .. (cls and ("  -  " .. className(cls)) or ""))
    local def = { text = L("Spec:") }
    local slots = { { "btn", "fn", "kind" }, { "btn2", "fn2", "kind2" }, { "btn3", "fn3", "kind3" } }
    for i = 1, 3 do
      local sp = 4 - i -- los botones se colocan de derecha a izquierda
      local sl = slots[i]
      def[sl[1]], def[sl[2]], def[sl[3]] = specName(sp), function() UI.bisSpec = sp; UI.RefreshWindow() end, (sp == spec) and "primary" or "ghost"
    end
    out[#out + 1] = def
    if names[4] then -- variante extra (Shockadin, Feral tanque, Supervivencia cuerpo a cuerpo)
      out[#out + 1] = { text = L("Variante:"), btn = specName(4), fn = function() UI.bisSpec = 4; UI.RefreshWindow() end, kind = (spec == 4) and "primary" or "ghost" }
    end

    local have, total = 0, 0
    local rows = {}
    local pendingMain = false
    for _, slot in ipairs(ns.GEAR_SLOTS) do
      local id, src = ns.BisItem(S, ch, cls, spec, slot)
      local owned = id and ns.EquippedHas(S, ch, slot, id) or false
      if id then total = total + 1; if owned then have = have + 1 end end
      local txt = c("white", L(ns.SLOT_NAMES[slot])) .. "   "
      if id then
        local itx, itPending = ns.ItemText(id)
        if itPending then pendingMain = true end
        txt = txt .. itx .. c("muted", (src == "mine") and L("  (elegido)") or L("  (base)")) ..
          (S.gear and S.gear[ch] and (owned and c("green", L("   lo lleva")) or c("red", L("   le falta"))) or "")
      else
        txt = txt .. c("muted", L("(sin definir)"))
      end
      local row = { text = txt, item = id }
      if mineChar then
        local sel = (UI.bisSlot == slot)
        row.btn, row.kind = sel and L("Elegido") or L("Elegir"), sel and "primary" or "ghost"
        row.fn = function() UI.bisSlot = (UI.bisSlot ~= slot) and slot or nil; UI.bisRetry = 0; UI.RefreshWindow() end
        row.btn2, row.kind2 = L("Llevo"), "ghost"
        row.fn2 = function()
          local eq = ns.EquippedIn(S, ch, slot)
          if not eq then ns.Print(L("Ese hueco está vacío o aún no se ha compartido tu equipo.")); return end
          ns.SetBis(spec, slot, eq)
          UI.RefreshWindow()
        end
        if src == "mine" then
          row.btn3, row.kind3 = L("Base"), "ghost"
          row.fn3 = function() ns.SetBis(spec, slot, 0); UI.RefreshWindow() end
        end
      end
      rows[#rows + 1] = row
      if mineChar and UI.bisSlot == slot then -- selector: el BiS y sus alternativas, agrupadas por origen
        local opts = ns.BisOptions(cls, spec, slot)
        if #opts == 0 then
          rows[#rows + 1] = { text = c("muted", L("   No hay alternativas en el addon para este hueco: usa Mayús+clic en un objeto o su número.")) }
        else
          local pending, lastKind = false, "-"
          for _, o in ipairs(opts) do
            local grp = o.bis and "B" or (o.kind or "O")
            if grp ~= lastKind then
              lastKind = grp
              local label = (grp == "B") and L("Recomendado (BiS)") or (grp == "D") and L("Mazmorra") or (grp == "Q") and L("Misión") or
                (grp == "P") and L("Oficio") or (grp == "J") and L("JcJ") or (grp == "S") and L("Conjunto") or
                (grp == "W") and L("Mundo") or L("Otros (origen desconocido)")
              rows[#rows + 1] = { text = c("accent", "   " .. label) }
            end
            local itx, itPending = ns.ItemText(o.id)
            if itPending then pending = true end
            local t = "   " .. itx
            if o.src then t = t .. c("muted", "   " .. o.src) end
            local cur = (id == o.id)
            rows[#rows + 1] = { text = t, item = o.id, btn = cur and L("Elegido") or L("Poner"), kind = cur and "primary" or "ghost",
              fn = function() ns.SetBis(spec, slot, o.id); UI.RefreshWindow() end }
          end
          rows[#rows + 1] = { text = c("muted", L("   ¿Otro objeto que no está en la lista? Escribe su número o pega su enlace (Mayús+clic) en la caja de arriba.")),
            btn = L("Escribir id"), kind = "ghost", fn = function()
              local f = UI.bisBox
              if f and f.SetFocus then f:SetFocus() end
            end }
          if pending and (UI.bisRetry or 0) < 4 then
            UI.bisRetry = (UI.bisRetry or 0) + 1
            if C_Timer and C_Timer.After then C_Timer.After(1.5, function() if UI.bisSlot == slot then UI.RefreshWindow() end end) end
          end
        end
      end
    end
    if pendingMain and (UI.bisRetryMain or 0) < 5 then
      UI.bisRetryMain = (UI.bisRetryMain or 0) + 1
      if C_Timer and C_Timer.After then C_Timer.After(1.5, function() if UI.RefreshWindow then UI.RefreshWindow() end end) end
    elseif not pendingMain then
      UI.bisRetryMain = 0
    end
    if total > 0 then add(out, c("muted", L("Tiene ") .. have .. L(" de ") .. total .. L(" objetos de la lista."))) end
    if next(ns.BIS_BASE) == nil and total == 0 then
      add(out, c("muted", L("Aún no hay lista base en el addon: elige tus objetos con Elegir y Llevo.")))
    end
    for _, r in ipairs(rows) do out[#out + 1] = r end
  end
end

---------------------------------------------------------------------------
-- Reclutar: anuncio en el canal (con un clic, que es lo que permite WoW)
---------------------------------------------------------------------------
UI.RECRUIT_H = 58
local function tabReclutar(S, out, inp)
  local cfg = ns.RecruitCfg()
  intro(out, L("WoW no deja que un addon escriba solo en los canales públicos: hace falta un clic tuyo. ") ..
    L("Cuando toque, te sale una ventanita con el botón «Enviar anuncio»."))
  inp[#inp + 1] = { label = L("Tu anuncio (máx. 255 letras)"), btn = L("Guardar"), maxLetters = 255, fn = function(txt)
    txt = ns.SanitizeText(txt or "", 255)
    if txt == "" then ns.Print(L("Escribe el anuncio primero.")) return false end
    cfg.msg = txt
    ns.Print(L("Anuncio guardado."))
    UI.RefreshWindow()
    return true
  end }
  inp[#inp + 1] = { kind = "picker", label = L("Canal donde se publica"), btn = L("Usar este"), placeholder = L("Elige un canal..."),
    options = function()
      local opts = {}
      for _, ch in ipairs(ns.RecruitChannels()) do opts[#opts + 1] = { value = ch.name, text = ch.id .. ". " .. ch.name } end
      return opts
    end,
    fn = function(o) cfg.chan = o.value; ns.Print(L("Canal: ") .. o.value); UI.RefreshWindow() end }
  header(out, L("Estado"))
  if cfg.on then
    local due = ns.RecruitDue()
    add(out, c("green", L("Activado")) .. c("muted", L("  ·  cada ") .. cfg.every .. L(" min  ·  próximo aviso ") .. ((due > 0) and (L("en ") .. ns.FmtTime(due)) or "ya")),
      L("Desactivar"), function() cfg.on = false; UI.RefreshWindow() end, "danger")
  else
    add(out, c("muted", L("Desactivado")), L("Activar"), function()
      cfg.on = true
      if cfg.last == 0 then cfg.last = GetServerTime() - cfg.every * 60 + 10 end -- el primer aviso, enseguida
      UI.RefreshWindow()
    end, "success")
  end
  local ch = ns.RecruitChannel()
  add(out, L("Canal: ") .. (ch and c("white", ch.name) or c("red", L("no estás en ningún canal"))) .. c("muted", cfg.chan and "" or L("  (elegido solo; puedes cambiarlo arriba)")))
  gap(out); header(out, L("Anuncio"))
  para(out, c("white", cfg.msg))
  add(out, c("muted", #cfg.msg .. L(" letras")), L("Enviar ahora"), function()
    local ok, res = ns.RecruitSend()
    ns.Print(ok and (L("Anuncio enviado a ") .. res .. ".") or res)
    UI.RefreshWindow()
  end, "primary", (cfg.msg ~= ns.RECRUIT_DEFAULT) and L("Restaurar") or nil, function() cfg.msg = ns.RECRUIT_DEFAULT; UI.RefreshWindow() end, "ghost")
  if cfg.last > 0 then add(out, c("muted", L("Último anuncio: ") .. date("%d/%m %H:%M", cfg.last))) end
end

---------------------------------------------------------------------------
-- Ajustes: que avisos ver y como
---------------------------------------------------------------------------
local function tabAjustes(S, out)
  local n = ns.Notif()
  local function yesno(v) return v and L("Sí") or "No" end
  local function kind(v) return v and "primary" or "ghost" end
  if ns.AmOfficer() then
    header(out, L("Oficiales"))
    local locked = S and S.raidLock
    add(out, L("Cerrar el addon en banda para los demás ") .. c("muted", L("(que nadie se distraiga; los oficiales lo siguen pudiendo abrir)")),
      locked and L("Activado") or L("Desactivado"), function()
        local ok, err = ns.SetRaidLock(not locked)
        if not ok then ns.Print(err) end
        UI.RefreshWindow()
      end, locked and "danger" or "ghost")
    gap(out)
  end
  -- idioma: cambia toda la interfaz (hace falta recargarla)
  header(out, "Idioma / Language")
  local function setLang(l)
    return function()
      if ns.lang == l and ns.db.lang == l then return end
      ns.db.lang = l
      ReloadUI()
    end
  end
  out[#out + 1] = { text = L("Idioma del addon") .. c("muted", ns.db.lang and "" or L("  (ahora, el del juego)")),
    btn = "English", fn = setLang("en"), kind = (ns.lang == "en") and "primary" or "ghost",
    btn2 = "Español", fn2 = setLang("es"), kind2 = (ns.lang == "es") and "primary" or "ghost" }
  add(out, c("muted", L("Al cambiarlo se recarga la interfaz. Lo que escribe la mascota (diario, actividad...) también se traduce.")))
  gap(out)
  intro(out, L("Elige qué avisos quieres y cómo. Solo cambia en tu PC; a los demás les sigue llegando todo."))
  header(out, "General")
  add(out, L("Cuadro de la mascota compacto ") .. c("muted", L("(más pequeño y transparente hasta que pasas el ratón)")),
    yesno(UI.PetCompact()), function() UI.SetPetCompact(not UI.PetCompact()); UI.RefreshWindow() end, kind(UI.PetCompact()))
  add(out, L("Avisos grandes en pantalla ") .. c("muted", L("(los de en medio, como los de banda)")),
    yesno(n.screenAll), function() n.screenAll = not n.screenAll; UI.RefreshWindow() end, kind(n.screenAll))
  add(out, L("Barra de trinkets ") .. c("muted", L("(cambio rápido de trinkets; también /mascota trinkets)")),
    yesno(UI.TrinketShown()), function() UI.TrinketInit(not UI.TrinketShown()); UI.RefreshWindow() end, kind(UI.TrinketShown()))
  add(out, L("Sonidos"), yesno(n.sound), function() n.sound = not n.sound; UI.RefreshWindow() end, kind(n.sound))
  add(out, L("Bocadillos de la mascota ") .. c("muted", L("(lo que dice encima de su icono)")),
    yesno(n.bubble), function() n.bubble = not n.bubble; UI.RefreshWindow() end, kind(n.bubble))
  gap(out); header(out, L("Por tipo de aviso"))
  add(out, c("muted", L("«Pantalla» = aviso grande en medio (y bocadillo y sonido)  ·  «Chat» = mensaje en el chat")))
  for _, cat in ipairs(ns.NOTIF_CATS) do
    local scr, cht = n.screen[cat.key] ~= false, n.chat[cat.key] ~= false
    add(out, c("white", cat.name) .. c("muted", "  -  " .. cat.desc),
      "Chat: " .. yesno(cht), function() n.chat[cat.key] = not cht; UI.RefreshWindow() end, kind(cht),
      L("Pantalla: ") .. yesno(scr), function() n.screen[cat.key] = not scr; UI.RefreshWindow() end, (scr and n.screenAll) and "primary" or "ghost")
  end
  if not n.screenAll then add(out, c("accent", L("Los avisos grandes están apagados del todo (arriba), aunque aquí ponga «Sí»."))) end
  gap(out)
  add(out, c("muted", L("Volver a dejarlo todo activado")), L("Restablecer"), function()
    ns.db.notif = nil
    UI.RefreshWindow()
  end, "ghost")
end

local function tabEstado(S, out, inp)
  local st = displayStatus(S)
  intro(out, L("Cómo está la mascota y qué necesita. Haced misiones, pescad o jugad juntos para cuidarla."))
  header(out, L("Resumen"))
  add(out, c("white", petName(S)) .. "   " .. c("muted", stageText(S) .. L(" · generación ") .. S.gen))
  add(out, L("Estado: ") .. c((st == "enferma" or st == "agonizando") and "red" or "green", STATUS_TXT[st] or st))
  if S.padrino then add(out, L("Padrino/Madrina del nombre: ") .. nm(S.padrino)) end
  local lo, hi = stageRange(S)
  add(out, L("Experiencia: ") .. c("purple", floor(S.xp)) .. (hi and c("muted", " / " .. hi .. L(" para la siguiente fase")) or ""))
  if S.stage == 3 and not S.has60 then add(out, c("muted", L("Para ser legendaria alguien de la guild tiene que llegar a nivel 60."))) end
  if S.stage > 0 then
    add(out, c("ffff9940", L("Hambre ") .. pct(S.H)) .. "    " .. c("ffffd64d", L("Felicidad ") .. pct(S.F)) .. "    " .. c("ff66b3ff", L("Aventura ") .. pct(S.A)))
  else
    add(out, c("muted", L("Es un huevo: no necesita comer. Ganad XP para que se abra.")))
  end
  if S.persona then
    local pd = ns.PERSONAS[S.persona]
    add(out, L("Personalidad: ") .. c("pink", pd.name) .. c("muted", "  -  " .. pd.effect))
  elseif S.stage < 2 then
    local best, key = -1, nil
    for _, k in ipairs(ns.PERSONA_ORDER) do
      local v = (S.pers and S.pers[k]) or 0
      if v > best then best, key = v, k end
    end
    add(out, L("Personalidad: ") .. c("muted", L("se decide cuando sea joven") .. ((best and best > 0) and (L(" (ahora va ganando: ") .. ns.PERSONAS[key].name .. ")") or "")))
  end
  if S.scars > 0 then add(out, L("Cicatrices de rescates: ") .. S.scars) end
  if S.trauma then add(out, c("muted", L("Trauma: la anterior murió de hambre, así que esta come más a menudo."))) end
  if S.equipped and not ns.Sim.Costume(S, GetServerTime()) then add(out, L("Lleva puesto: ") .. c("accent", ns.COSMETICS[S.equipped].name)) end
  if S.bdayUntil and S.t < S.bdayUntil then add(out, c("pink", L("¡Es su cumplemés! XP doble durante ") .. ns.FmtTime(S.bdayUntil - S.t))) end
  eventSection(S, out, inp)

  local now = GetServerTime()
  if S.rescue then
    local def = ns.RESCUES[S.rescue.idx]
    local parts = {}
    for _, k in ipairs(ns.KEYS) do
      if def.goal[k] then parts[#parts + 1] = k .. " " .. (S.rescue.prog[k] or 0) .. "/" .. def.goal[k] end
    end
    gap(out); header(out, L("¡Rescate!"))
    add(out, c("red", def.txt .. L(" - quedan ") .. ns.FmtTime(S.rescue.start + C.RESCUE_WINDOW - now)))
    add(out, L("Progreso: ") .. table.concat(parts, ", ") .. c("muted", L("  (q misiones, fi pesca, b jefes, z lugares, l niveles)")))
  elseif S.status == "enferma" and S.zeroSince then
    gap(out)
    add(out, c("red", L("Enferma: si no come, agonizará en ") .. ns.FmtTime(S.zeroSince + C.AGONY_AFTER - now)))
  end
  if S.cap then
    local def = ns.CAPRICHOS[S.cap.idx]
    gap(out); header(out, L("Capricho actual"))
    if S.cap.done then add(out, c("green", L("Cumplido: ")) .. def.txt)
    else add(out, def.txt .. c("muted", "  (" .. S.cap.prog .. "/" .. def.n .. ")")) end
  end
  gap(out); header(out, L("Cuidarla"))
  local me = ns.MyKey()
  add(out, L("Tus caricias de hoy: ") .. ((S.pets and S.pets[me]) or 0) .. "/" .. C.PETS_PER_DAY, L("Acariciar"), function() ns.Pet(); UI.RefreshWindow() end, "primary")
  if S.stage > 0 then
    local carrying, untilT = ns.Carrying()
    local wait, ban = ns.CarryWait(), ns.CarryBan()
    if carrying then
      add(out, c("ffff9940", L("La llevas contigo (modo valiente) ") .. ns.FmtTime(untilT - GetServerTime()) .. L(" más: XP doble. Si mueres (donde sea), 10% de que muera contigo y pierdes ") .. C.BRAVE_FINE .. L(" fichas.")),
        L("Soltarla"), function() ns.Carry(false) end, "ghost")
    elseif ban > 0 then
      add(out, c("ffff6060", L("Vetado: mataste a una mascota en modo valiente. Podrás llevarte otra en ") .. ns.FmtTime(ban) .. "."))
    elseif wait > 0 then
      add(out, c("muted", L("Modo valiente: podrás llevártela otra vez en ") .. ns.FmtTime(wait) .. L(" (máx. 1 h, una vez cada 4 h).")))
    else
      add(out, L("Modo valiente: llévala contigo 1 h (XP doble). Cada muerte tuya: 10% de que muera y pierdas ") .. C.BRAVE_FINE .. L(" fichas. Una vez cada 4 h."), L("Llevármela"), function()
        local ok, err = ns.Carry(true); if not ok then ns.Print(err) end
      end, "danger")
    end
  end
  if ns.PendingCount("q") + ns.PendingCount("fi") + ns.PendingCount("z") + ns.PendingCount("b") + ns.PendingCount("l") > 0 then
    add(out, c("muted", L("Tienes aportaciones pendientes (se envían cada 5 min).")), L("Enviar ya"), function() ns.Flush() end)
  end
  gap(out); header(out, L("Lo que lleváis con ella"))
  local cn = S.cnt
  add(out, table.concat({ plural(cn.q, L("misión"), "misiones"), plural(cn.l, "nivel", "niveles"), plural(cn.fi, "pez", "peces"),
    plural(cn.z, "lugar", "lugares"), plural(cn.b, "jefe", "jefes"), plural(cn.d, "muerte", "muertes"),
    plural(cn.cap, "capricho", "caprichos"), plural(cn.exp or 0, "aventura", "aventuras") }, " · "))
end

local function tabAventuras(S, out, inp)
  local now = GetServerTime()
  local x = S.exp
  local me = ns.MyKey()
  intro(out, L("Las dos cosas se proponen y se votan. La aventura la hace ella sola; contra el jefe lucháis en directo."))
  local b = S.boss
  header(out, L("Jefes"))
  if b and b.state == "vote" then
    local def = ns.BOSSES[b.key]
    add(out, c("accent", nm(b.a) .. L(" quiere luchar contra ") .. def.name .. " (" .. def.diff .. ")") ..
      c("muted", "   ·   " .. b.yes .. L(" sí · ") .. b.no .. L(" no · quedan ") .. ns.FmtTime(b.t + C.BOSS_VOTE - now)))
    if not b.voters[me] then
      add(out, L("¿Luchamos? Empieza 2 min después de la votación."), L("Sí"), function() ns.VoteBoss(true); UI.RefreshWindow() end, "success",
        "No", function() ns.VoteBoss(false); UI.RefreshWindow() end, "danger")
    else add(out, c("muted", L("Ya has votado."))) end
  elseif b then
    add(out, c("muted", L("Cada turno (30 s) elige una acción. El jefe avisa un turno antes de su golpe fuerte: ¡defended!")))
    add(out, c("muted", L("Atacar quita vida · Curar la cura · Defender para el golpe · Animar multiplica el daño de quienes atacan.")))
  else
    local today = ns.Sim.DayIndex(now)
    local busy = (S.stage == 0 and L("Un huevo no puede luchar.")) or (S.rescue and L("Está agonizando.")) or (x and L("Está de aventura."))
      or (S.bossDay == today and L("Ya ha luchado hoy. Mañana más."))
    if busy then add(out, c("muted", busy)) end
    local power = ns.Sim.PetPower(S)
    for _, key in ipairs(ns.BOSS_ORDER) do
      local def = ns.BOSSES[key]
      if def.event and not ns.Sim.EventActive(S, now, def.event) then def = nil end
      if def then
      local txt = c("white", def.name) .. c("muted", "   " .. def.diff .. " · +" .. def.xp .. " XP · +" .. def.chips .. L(" fichas a cada participante"))
      if (S.bossWins or {})[key] then txt = txt .. c("green", L("  ·  ganado ") .. S.bossWins[key] .. "x") end
      if S.stage < def.minStage then
        add(out, txt .. c("red", L("  ·  necesita ser ") .. string.lower(ns.STAGES[def.minStage])))
      elseif busy then add(out, txt)
      else
        add(out, txt, L("Proponer"), function() local ok, err = ns.ProposeBoss(key); if not ok then ns.Print(err) end end, def.lethal > 0 and "danger" or "primary")
      end
      end
    end
    if S.stage > 0 then add(out, c("muted", L("Su fuerza ahora: ") .. floor(power + 0.5) .. L(". Sube al crecer y baja si tiene hambre o está triste. Contra Onyxia, si perdéis, puede morir."))) end
  end
  if S.bossLog and #S.bossLog > 0 then
    local parts = {}
    for i = #S.bossLog, max(1, #S.bossLog - 3), -1 do
      local l = S.bossLog[i]
      parts[#parts + 1] = ns.BOSSES[l.key].name .. (l.won and c("green", L(" ganado")) or c("red", L(" perdido")))
    end
    add(out, c("muted", L("Últimos: ")) .. table.concat(parts, c("muted", " · ")))
  end
  gap(out)
  header(out, L("Aventura actual"))
  if x and x.state == "away" then
    local tier = ns.ADVENTURES[x.tier]
    add(out, c("blue", petName(S) .. L(" está en ") .. x.dest) .. c("muted", L("  (aventura ") .. tier.name .. L(", la envió ") .. nm(x.a) .. ")"))
    add(out, L("Vuelve en ") .. c("white", ns.FmtTime(x.back - now)) .. L(". Puede volver con XP, herida... o no volver."))
  elseif x and x.state == "vote" then
    local tier = ns.ADVENTURES[x.tier]
    add(out, c("accent", nm(x.a) .. L(" propone ir a ") .. x.dest .. L(" (aventura ") .. tier.name .. ")"))
    add(out, L("Votos: ") .. c("green", x.yes .. L(" sí")) .. " · " .. c("red", x.no .. " no") .. c("muted", L("   ·   quedan ") .. ns.FmtTime(x.t + C.EXP_VOTE_WINDOW - now) ..
      L("   ·   hacen falta ") .. C.EXP_MIN_YES .. L(" sí y más sí que no")))
    if not x.voters[me] then
      add(out, L("¿La mandamos?"), L("Sí"), function() ns.VoteAdventure(true) end, "success", "No", function() ns.VoteAdventure(false) end, "danger")
    else
      add(out, c("muted", L("Ya has votado (") .. (x.votes[me] and L("sí") or "no") .. ")."))
    end
  else
    add(out, c("muted", L("La mascota está en casa.")))
  end

  -- apuestas a como vuelve
  if x then
    local closeT = (x.state == "away") and (x.back - C.BET_CLOSE) or (x.t + C.EXP_VOTE_WINDOW + ns.ADVENTURES[x.tier].dur - C.BET_CLOSE)
    gap(out); header(out, L("Apuesta: ¿cómo vuelve?"))
    local mine = x.bets and x.bets[me]
    local names = { bien = L("Vuelve bien"), herida = L("Vuelve herida"), muerta = L("No vuelve") }
    if mine then
      add(out, L("Has apostado ") .. c("accent", mine.amt .. L(" fichas")) .. L(" a ") .. c("white", names[mine.o]) .. " (x" .. mine.mult .. L(")  ->  si aciertas cobras ") .. c("green", floor(mine.amt * mine.mult)))
    elseif now >= closeT then
      add(out, c("muted", L("Apuestas cerradas.")))
    else
      local odds, prob = ns.Sim.BetOdds(S, x)
      inp[#inp + 1] = { label = L("Cuánto apuestas (ahora: ") .. casinoBet .. L(" fichas; tienes ") .. ns.Chips() .. ")", btn = L("Cambiar"), fn = function(txt)
        local n = floor(tonumber(txt) or 0)
        if n >= 1 and n <= C.MAX_BET then casinoBet = n; UI.RefreshWindow() else ns.Print(L("Entre 1 y ") .. C.MAX_BET .. ".") end
      end }
      add(out, c("muted", L("Una apuesta por persona. Cierran en ") .. ns.FmtTime(closeT - now) .. "."))
      for _, o in ipairs({ "bien", "herida", "muerta" }) do
        if odds[o] then
          local col = (o == "bien") and "green" or (o == "herida") and "ffff9940" or "red"
          add(out, c(col, names[o]) .. "   " .. c("white", mult(odds[o])) .. c("muted", "   (" .. prob[o] .. "%)  ·  " .. casinoBet .. " -> " .. floor(casinoBet * odds[o])),
            L("Apostar ") .. casinoBet, function()
              local ok, err = ns.BetAdventure(o, casinoBet)
              if ok then ns.Print(L("Apuesta hecha: ") .. casinoBet .. L(" fichas a '") .. names[o] .. "'.") else ns.Print(err) end
            end, o == "muerta" and "danger" or "primary")
        end
      end
    end
    local nb = 0
    for _ in pairs(x.bets or {}) do nb = nb + 1 end
    if nb > 0 then add(out, c("muted", nb .. (nb == 1 and L(" persona ha apostado.") or L(" personas han apostado.")))) end
  end

  gap(out); header(out, L("Mandarla de aventura"))
  local can = S.stage > 0 and not S.rescue and not x and not S.boss
  if S.stage == 0 then add(out, c("muted", L("Un huevo no puede ir de aventura.")))
  elseif S.rescue then add(out, c("red", L("Está agonizando: primero hay que rescatarla.")))
  elseif x then add(out, c("muted", L("Espera a que termine la aventura actual."))) end
  for _, key in ipairs(ns.ADVENTURE_ORDER) do
    local tier = ns.ADVENTURES[key]
    local death, hurt = ns.Sim.AdventureRisk(S, { tier = key })
    local txt = c("white", L("Aventura %s", tier.name)) .. c("muted", string.format(L("   %d min · +%d XP · %d%% herida · "), floor(tier.dur / 60), tier.xp, hurt)) ..
      c(death >= 10 and "red" or "ffff9940", death .. L("% muerte")) .. c("muted", " · +" .. tier.chips .. L(" fichas a quien vote sí"))
    if can then
      add(out, txt, L("Proponer"), function()
        local ok, err = ns.ProposeAdventure(key)
        if not ok then ns.Print(err) end
      end, key == "peligrosa" and "danger" or "primary")
    else
      add(out, txt)
    end
  end
  add(out, c("muted", L("El riesgo baja cuanto más mayor es, y sube si tiene hambre o está triste (barras por debajo de 30).")))

  gap(out); header(out, L("Últimas aventuras"))
  if #S.expLog == 0 then add(out, c("muted", L("Todavía ninguna."))) end
  for i = #S.expLog, 1, -1 do
    local e = S.expLog[i]
    local res = (e.result == "bien") and c("green", L("volvió bien (+") .. e.xp .. " XP)")
      or (e.result == "herida") and c("ffff9940", L("volvió herida (+") .. e.xp .. " XP)")
      or c("red", L("no volvió"))
    add(out, date("%d/%m %H:%M", e.t) .. "   " .. e.dest .. c("muted", " (" .. ns.ADVENTURES[e.tier].name .. ", " .. nm(e.a) .. ")") .. "  -  " .. res)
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
      local txt = c("white", nm(d.a)) .. L(" reta a ") .. c("white", nm(d.b)) .. L(" por ") .. c("accent", d.bet .. L(" fichas")) ..
        c("muted", L("   (caduca en ") .. ns.FmtTime(d.t + C.DR_ACCEPT - GetServerTime()) .. ")")
      if d.b == me and d.a ~= me then
        add(out, c("accent", L("¡TE RETAN!  ")) .. txt, L("Aceptar"), function() local ok, e = ns.AcceptDuel(id); if not ok then ns.Print(e) end end, "success")
      elseif d.a == me then
        add(out, txt, L("Cancelar"), function() local ok, e = ns.CancelDuel(id); if not ok then ns.Print(e) end end, "ghost")
      else add(out, txt) end
    else
      local last = d.rolls[#d.rolls]
      local txt = c("white", nm(d.a)) .. " vs " .. c("white", nm(d.b)) .. c("muted", "  ·  " .. (d.tour and "torneo" or (d.bet * 2 .. L(" en juego"))) .. "  ·  ") ..
        (last and (nm(last.a) .. L(" sacó ") .. c("accent", last.v) .. "  ·  ") or "") .. L("tira ") .. c("accent", nm(d.turn)) .. c("muted", " (1-" .. d.cur .. ")")
      if d.turn == me then add(out, c("green", L("¡TU TURNO!  ")) .. txt, L("¡TIRAR!"), function() ns.RollDuel(id) end, "primary")
      else add(out, txt) end
    end
  end
  if not any then add(out, c("muted", L("Sin duelos ahora. Elige a alguien arriba y pulsa Retar."))) end
end

local DAYNAME = { [0] = "lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo" }
local function tabTorneo(S, out)
  local me, now = ns.MyKey(), GetServerTime()
  local w = ns.Sim.WeekIndex(now)
  local ws = ns.Sim.WeekStart(w)
  local t = S.tour
  if t and t.week ~= w then t = nil end
  intro(out, L("Apúntate de lunes a miércoles (") .. C.TOUR_FEE .. L(" fichas, que van al premio). El jueves se sortea el cuadro; hay una ronda al día y la final es el domingo. Un combate sin jugar se tira solo a medianoche."))
  header(out, L("Torneo de esta semana"))
  if not t or t.state == "signup" then
    local n = t and #t.players or 0
    local pot = t and t.pot or 0
    add(out, L("Inscritos: ") .. c("white", n .. "/" .. C.TOUR_MAX) .. L("   ·   bote: ") .. c("accent", pot .. L(" fichas")) ..
      c("muted", L("   ·   sorteo el jueves (") .. ns.FmtTime(max(0, ws + C.TOUR_DRAW - now)) .. ")"))
    add(out, c("muted", L("Premios: 70% para el campeón y 30% para el finalista. Hacen falta ") .. C.TOUR_MIN .. L(" jugadores.")))
    if now < ws + C.TOUR_DRAW then
      if t and t.inscr[me] then add(out, c("green", L("Estás apuntado. ¡Suerte!")))
      else add(out, L("¿Te apuntas?"), L("Apuntarme"), function() local ok, err = ns.TourSignup(); if not ok then ns.Print(err) end end, "primary") end
    end
    if t and n > 0 then
      local names = {}
      for _, a in ipairs(t.players) do names[#names + 1] = nm(a) end
      add(out, c("muted", table.concat(names, ", ")))
    end
  elseif t.state == "cancel" then
    add(out, c("muted", L("Esta semana no hubo jugadores suficientes. Se devolvieron las entradas.")))
  else
    add(out, c("white", #t.players .. L(" jugadores")) .. L("   ·   bote: ") .. c("accent", t.pot .. L(" fichas")))
    if t.state == "done" then
      add(out, c("accent", L("Campeón: ") .. nm(t.champ)) .. c("muted", " (+" .. (t.prize1 or 0) .. ")") ..
        (t.second and c("muted", L("   ·   finalista: ") .. nm(t.second) .. " (+" .. (t.prize2 or 0) .. ")") or ""))
    end
    local m = ns.MyTourMatch()
    if m and t.state == "running" then
      gap(out); header(out, L("Tu combate de hoy"))
      local rival = (m.a == me) and m.b or m.a
      local d = S.duels[m.id]
      if m.w then
        add(out, (m.w == me) and c("green", L("Ganaste: pasas de ronda.")) or c("red", L("Te eliminaron. Para la semana que viene.")))
      elseif not rival then
        add(out, c("green", L("Pasas sin jugar (no tienes rival).")))
      elseif d then
        local last = d.rolls[#d.rolls]
        local txt = L("Contra ") .. c("white", nm(rival)) .. c("muted", "  ·  ") .. (last and (nm(last.a) .. L(" sacó ") .. c("accent", last.v) .. "  ·  ") or "") ..
          L("tira ") .. c("accent", nm(d.turn)) .. c("muted", " (1-" .. d.cur .. ")")
        if d.turn == me then add(out, c("green", L("¡TU TURNO!  ")) .. txt, L("¡TIRAR!"), function() ns.RollDuel(m.id) end, "primary")
        else add(out, txt) end
      else
        local on = false
        for _, e in ipairs(ns.AddonPlayers(false)) do if e.a == rival and e.online then on = true end end
        local txt = L("Contra ") .. c("white", nm(rival)) .. (on and c("green", L("  (conectado)")) or c("muted", L("  (desconectado)"))) ..
          c("muted", L("  ·  se tira solo en ") .. ns.FmtTime(ns.Sim.TourRoundEnd(t, t.open) - now))
        if m.ready[me] then add(out, txt .. c("muted", L("  ·  esperando a tu rival")))
        else add(out, txt, L("Estoy listo"), function() local ok, err = ns.TourReady(); if not ok then ns.Print(err) end; UI.RefreshWindow() end, "success") end
      end
    end
    for r = 1, t.R do
      local label = (r == t.R) and "Final" or (r == t.R - 1) and L("Semifinales") or (L("Ronda ") .. r)
      gap(out); header(out, label .. " (" .. DAYNAME[ns.Sim.TourRoundDay(t, r)] .. ")")
      local round = t.rounds[r]
      if #round == 0 then add(out, c("muted", L("Por decidir."))) end
      for _, m2 in ipairs(round) do
        local A = nm(m2.a)
        local B = m2.b and nm(m2.b) or c("muted", L("(libre)"))
        local res
        if m2.w then res = c("green", nm(m2.w)) .. (m2.auto and c("muted", L(" (automático)")) or "") .. (m2.bye and c("muted", L(" (pasa sin jugar)")) or "")
        elseif S.duels[m2.id] then res = c("accent", L("jugando..."))
        else res = c("muted", "pendiente") end
        local mine = (m2.a == me or m2.b == me)
        add(out, (mine and c("accent", "> ") or "") .. A .. c("muted", " vs ") .. B .. c("muted", "   ->   ") .. res)
      end
    end
  end
  if S.tourLog and #S.tourLog > 0 then
    gap(out); header(out, L("Campeones"))
    for i = #S.tourLog, max(1, #S.tourLog - 5), -1 do
      local l = S.tourLog[i]
      add(out, c("muted", date("%d/%m", ns.Sim.WeekStart(l.week) + 6 * C.DAY)) .. "   " .. c("accent", nm(l.champ)) ..
        c("muted", "   " .. l.n .. L(" jugadores · bote de ") .. l.pot .. L(" fichas")))
    end
  end
end

local function tabJugar(S, out, inp)
  local me = ns.MyKey()
  if (ns.db.ui.game or "dr") ~= "dr" then
    add(out, c("accent", L("Bote común: ") .. ns.Sim.Pot(S) .. L(" fichas")) .. c("muted", L("   para quien saque tres Oros en la tragaperras apostando ") .. C.POT_MIN_BET .. L(" o más")))
    header(out, L("Actividad reciente"))
    if #S.feed == 0 then add(out, c("muted", L("Aún nadie ha jugado."))) end
    for i = #S.feed, max(1, #S.feed - 9), -1 do
      local f = S.feed[i]
      add(out, c("muted", date("%H:%M", f.t)) .. "   " .. f.x)
    end
    return
  end
  inp[#inp + 1] = { kind = "picker", label = L("Deathroll: elige a quién retar (verde = conectado) · apuestas lo que marques abajo"), btn = L("Retar"),
    placeholder = L("Elige a quién retar..."),
    options = function()
      local opts = {}
      for _, p in ipairs(ns.AddonPlayers()) do
        opts[#opts + 1] = { value = p.a, text = p.name, right = p.chips .. L(" fichas") .. (p.online and "" or L("  ·  desconectado")), online = p.online }
      end
      return opts
    end,
    fn = function(o)
      local ok, res = ns.Challenge(o.value, casinoBet)
      if ok then ns.Print(L("Has retado a ") .. nm(res) .. L(" por ") .. casinoBet .. L(" fichas.")) else ns.Print(res) end
    end }
  header(out, "Deathroll")
  duelRows(S, out, me)
  add(out, c("accent", L("Bote común: ") .. ns.Sim.Pot(S) .. L(" fichas")) .. c("muted", L("   para quien saque tres Oros en la tragaperras apostando ") .. C.POT_MIN_BET .. L(" o más")))
  gap(out); header(out, L("Actividad reciente"))
  if #S.feed == 0 then add(out, c("muted", L("Aún nadie ha jugado."))) end
  for i = #S.feed, max(1, #S.feed - 9), -1 do
    local f = S.feed[i]
    add(out, c("muted", date("%H:%M", f.t)) .. "   " .. f.x)
  end
end

local function tabFichas(S, out, inp)
  local me = ns.MyKey()
  local officer = ns.AmOfficer()
  local endT = ns.Sim.WeekStart(S.casinoWeek + 1)
  local pos, n = ns.ChipRank()
  intro(out, L("Gana la semana quien tenga más fichas. El lunes todos vuelven a ") .. C.CHIPS_START .. ".")
  header(out, L("Premio de la semana"))
  add(out, S.prize and c("accent", S.prize) or c("muted", L("Aún sin premio") .. (officer and L(": ponlo en el cuadro de arriba.") or ".")))
  add(out, L("Acaba el ") .. c("white", date(L("%d/%m a las %H:%M"), endT)) .. c("muted", L("   (quedan ") .. ns.FmtTime(endT - GetServerTime()) .. ")"))
  add(out, L("Tienes ") .. c("accent", ns.Chips() .. L(" fichas")) .. L(" y vas ") .. c("white", ns.Ord(pos)) .. c("muted", L(" de ") .. n))
  local lastT = S.tourLog and S.tourLog[#S.tourLog]
  if lastT and lastT.week >= S.casinoWeek - 1 then
    add(out, c("accent", L("Campeón del deathroll: ")) .. c("white", nm(lastT.champ)) .. c("muted", lastT.week == S.casinoWeek and L("  (esta semana)") or L("  (la semana pasada)")))
  end
  gap(out); header(out, L("Cómo ganar fichas"))
  add(out, c("white", "+" .. C.CHIPS_DAILY) .. L("   cada día que juegas"))
  add(out, c("white", "+1") .. L("   por cada ") .. C.CHIPS_PER_XP .. L(" XP que das a la mascota (misiones, niveles, pesca, jefes...)"))
  add(out, c("white", "+" .. C.CAP_CHIPS) .. L("   si ayudas a cumplir un capricho"))
  add(out, c("white", "+" .. C.RESCUE_CHIPS) .. L("   si ayudas a rescatarla cuando agoniza"))
  add(out, c("white", "+10 / 25 / 60") .. L("   si votaste sí y vuelve bien de una aventura"))
  add(out, c("white", L("x1,1 a ") .. mult(C.BET_MAX_ODDS)) .. L("   si aciertas cómo vuelve de una aventura"))
  add(out, c("white", L("+20 a +120")) .. L("   si resuelves el Wowdle del día"))
  add(out, c("white", L("+10 a +50")) .. L("   si participas en un combate contra un jefe y ganáis"))
  add(out, c("white", L("Logros")) .. L("   cada logro da 1 ficha por cada ") .. C.CHIPS_PER_XP .. " XP")
  add(out, c("white", "Casino") .. L("   tragaperras, dados, crash, deathroll, torneo y el bote común"))
  gap(out); header(out, L("Ranking de la semana"))
  local list = {}
  for a, v in pairs(S.chips) do list[#list + 1] = { a = a, v = v } end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.a < y.a end)
  if #list == 0 then add(out, c("muted", L("Nadie tiene fichas todavía esta semana."))) end
  local medal = { "accent", "ffd9d9e6", "ffd99a59" }
  for i = 1, min(10, #list) do
    local name = nm(list[i].a)
    if list[i].a == me then name = name .. L(" (tú)") end
    add(out, c(medal[i] or "white", i .. ".  " .. name) .. "   " .. c("accent", list[i].v .. L(" fichas")) ..
      ((i == 1 and S.prize) and c("muted", L("   (se lleva el premio si acaba así)")) or ""))
  end
  gap(out); header(out, L("Ganadores anteriores"))
  if #S.seasons == 0 then add(out, c("muted", L("Todavía no ha terminado ninguna semana."))) end
  for i = #S.seasons, 1, -1 do
    local se = S.seasons[i]
    local names = {}
    for j, a in ipairs(se.winners) do names[j] = nm(a) end
    local txt = c("muted", L("Semana del ") .. date("%d/%m", ns.Sim.WeekStart(se.week)) .. ":  ") .. c("accent", table.concat(names, L(" y "))) ..
      c("muted", " · " .. se.chips .. L(" fichas")) .. (se.prize and (" · " .. se.prize) or "") ..
      (se.delivered and c("green", L("  ·  premio entregado")) or (se.prize and c("red", L("  ·  premio pendiente")) or ""))
    if officer and se.prize and not se.delivered then
      local wk = se.week
      add(out, txt, L("Entregado"), function() ns.MarkDelivered(wk) end, "success")
    else
      add(out, txt)
    end
  end
  if officer and S.prize then
    add(out, c("muted", L("Oficiales: el premio se borra solo al empezar la semana. También puedes quitarlo ahora.")), L("Quitar premio"), function()
      local ok, err = ns.ClearPrize()
      if not ok and err then ns.Print(err) end
      UI.RefreshWindow()
    end, "danger")
  end
  if officer then
    inp[#inp + 1] = { label = L("Oficiales: premio de esta semana (p. ej. 500 de oro, una montura...)"), btn = L("Poner premio"), fn = function(txt)
      local ok, res = ns.SetPrize(txt)
      if ok then ns.Print(L("Premio de la semana: ") .. res) else ns.Print(res) end
    end }
    -- comprobador de suerte (solo oficiales)
    gap(out); header(out, L("Comprobador de suerte (oficiales)"))
    add(out, c("muted", L("Marca a quien apuesta mucho más cuando gana que cuando pierde, o tiene resultados que por pura suerte saldrían una vez entre un millón (ganar demasiado en dados y tragaperras, retirarse siempre justo antes de que explote el crash, ganar demasiadas manos de blackjack). Solo cuenta desde esta versión. Es una pista, no una prueba.")))
    local function oneIn(p)
      if not p or p <= 0 then return L("menos de 1 entre mil millones") end
      local n = 1 / p
      if n >= 1e9 then return L("menos de 1 entre mil millones") end
      if n >= 1e6 then return L("1 entre ") .. string.format("%.1f", n / 1e6) .. L(" millones") end
      return L("1 entre ") .. floor(n + 0.5)
    end
    local why = {
      bet = function(st) return L("apuesta mucho más al ganar (t ") .. string.format("%.1f", st.t) .. ")" end,
      zd = function(st) return L("gana demasiado en dados y tragaperras (") .. oneIn(ns.Sim.NormTail(st.zd)) .. ")" end,
      zc = function(st) return L("se retira siempre justo antes del crash (") .. oneIn(ns.Sim.NormTail(st.zc)) .. ")" end,
      zb = function(st) return L("gana demasiadas manos de blackjack (") .. oneIn(ns.Sim.NormTail(st.zb)) .. ")" end,
    }
    local rows = {}
    for a2 in pairs(S.luck or {}) do
      local st = ns.Sim.LuckStats(S, a2)
      if st and st.n > 0 then st.a = a2; rows[#rows + 1] = st end
    end
    table.sort(rows, function(x, y)
      if x.flag ~= y.flag then return x.flag end
      local px, py = x.p or 1, y.p or 1
      if px ~= py then return px < py end
      if x.t ~= y.t then return x.t > y.t end
      return x.a < y.a
    end)
    if #rows == 0 then add(out, c("muted", L("Todavía no hay partidas registradas."))) end
    for i = 1, min(12, #rows) do
      local st = rows[i]
      local rtp = st.wag > 0 and floor(st.ret * 100 / st.wag + 0.5) or 0
      add(out, c(st.flag and "red" or "white", nm(st.a)) .. c("muted", "   " .. st.n .. L(" partidas · apuesta media al ganar ") ..
        floor((st.avgW or 0) + 0.5) .. L(" / al perder ") .. floor((st.avgL or 0) + 0.5) .. L(" · devuelve el ") .. rtp .. "%"))
      if st.flag then
        local parts = {}
        for _, k in ipairs(st.reasons) do parts[#parts + 1] = why[k](st) end
        add(out, c("red", L("   SOSPECHOSO: ")) .. c("muted", table.concat(parts, "; ")))
      elseif st.p and st.zmax >= 3 then
        add(out, c("muted", L("   mucha suerte, pero dentro de lo posible (") .. oneIn(st.p) .. ")"))
      end
    end
  end
end

local function tabPerfil(S, out, inp)
  local me = ns.MyKey()
  intro(out, L("Todos los personajes de tu cuenta son un mismo jugador: comparten fichas, puesto, votos y paga diaria."))
  header(out, L("Cómo te ven los demás"))
  add(out, L("Apareces como ") .. c("accent", nm(me)) .. (S.nick[me] and c("muted", L("   (tu apodo)")) or c("muted", L("   (el nombre de tu personaje; arriba puedes ponerte un apodo)"))))
  local last = S.nickT[me]
  if last and GetServerTime() < last + C.DAY then
    add(out, c("muted", L("Podrás cambiar el apodo otra vez en ") .. ns.FmtTime(last + C.DAY - GetServerTime()) .. "."))
  else
    inp[#inp + 1] = { label = L("Tu apodo (2-16 caracteres, una vez al día)"), btn = L("Guardar apodo"), fn = function(txt)
      local ok, res = ns.SetNick(txt)
      if ok then ns.Print(L("Ahora te llamas ") .. res .. ".") else ns.Print(res) end
    end }
  end
  gap(out); header(out, L("Tus personajes"))
  local chars = ns.MyChars()
  if #chars == 0 then add(out, c("muted", L("Entra con tus personajes de la guild y aparecerán aquí."))) end
  for _, ch in ipairs(chars) do add(out, ch.name .. (ch.isMe and c("green", L("   (el que usas ahora)")) or "")) end
  gap(out); header(out, L("Tus números"))
  local pos, n = ns.ChipRank()
  add(out, L("Fichas: ") .. c("accent", ns.Chips()) .. c("muted", L("   ·   puesto ") .. ns.Ord(pos) .. L(" de ") .. n .. L(" esta semana")))
  add(out, L("XP que le has dado: ") .. c("purple", floor(S.contrib[me] or 0)) .. c("muted", L("   ·   hoy: ") .. floor(S.today[me] or 0)))
  add(out, L("Caricias de hoy: ") .. ((S.pets and S.pets[me]) or 0) .. "/" .. C.PETS_PER_DAY)
  local wait = ns.CarryWait()
  if ns.Carrying() then add(out, c("ffff9940", L("Llevas a la mascota contigo (modo valiente).")))
  elseif wait > 0 then add(out, c("muted", L("Modo valiente disponible en ") .. ns.FmtTime(wait) .. "."))
  else add(out, L("Modo valiente disponible (pestaña Inicio).")) end
  -- con quien coincides: version, registros y como ve la mascota cada uno
  gap(out); header(out, L("Sincronización con la guild"))
  local myAt, myRecs, myPet = string.match(ns.Comm.MyPrint(), "^(%d+):(%d+):(%d+)$")
  myAt, myRecs = tonumber(myAt), tonumber(myRecs)
  local syncing = ns.Comm.Syncing()
  add(out, c("muted", L("Tú: versión ") .. ns.VERSION .. " · " .. ns.Comm.RecCount() .. L(" registros") .. (syncing and L(" · sincronizando...") or "")))
  local rows = {}
  local now = GetTime()
  for guid, p in pairs(ns.Comm.peers) do
    if now - p.t < C.SUMMARY_EVERY * 2 + 60 and guid ~= ns.Me() then rows[#rows + 1] = { guid = guid, p = p } end
  end
  table.sort(rows, function(x, y) return nm(x.guid) < nm(y.guid) end)
  if #rows == 0 then add(out, c("muted", L("Ahora mismo no hay nadie más conectado con el addon."))) end
  for _, r in ipairs(rows) do
    local p, st = r.p
    if p.old or p.proto ~= ns.PROTO then
      st = c("red", L("tiene la versión ") .. tostring(p.ver) .. L(": tiene que actualizar"))
    elseif p.ver ~= ns.VERSION then
      st = c("accent", L("versión ") .. tostring(p.ver) .. L(" (conviene actualizar)"))
    elseif not p.recs or p.at ~= myAt then st = c("muted", L("comprobando..."))
    elseif p.recs == myRecs and p.pet == myPet then st = c("green", L("coincide contigo"))
    elseif p.recs < myRecs then st = c("muted", L("le faltan ") .. (myRecs - p.recs) .. L(" registros (se está poniendo al día)"))
    elseif p.recs > myRecs then st = c("muted", L("te faltan ") .. (p.recs - myRecs) .. L(" registros (te estás poniendo al día)"))
    else st = c("red", L("mismos datos pero ve otra mascota (avísame)")) end
    add(out, nm(r.guid) .. "   " .. st)
  end
  if ns.Comm.whisperOK then
    add(out, c("muted", L("Mensajes privados entre addons: funcionan (la puesta al día va rápida).")))
  elseif ns.Comm.whisperBad then
    add(out, c("accent", L("Mensajes privados entre addons: no llegan. Se usa el canal de la guild, que es más lento.")))
  end
  local strictMiss = ns.Comm.SyncMissing(true)
  if not syncing and strictMiss > 0 then
    add(out, c("muted", L("Te faltan ") .. strictMiss .. L(" registros que solo tiene alguien con otra versión o desconectado. Llegarán solos cuando se conecte al día; mientras, puedes jugar con normalidad.")))
  end
  add(out, c("muted", L("Se comprueba cada 3 minutos. Si alguien sale con otra versión, que actualice en CurseForge.")))
  add(out, c("muted", L("¿No terminas de cuadrar con los demás? Borra los datos de este PC y vuelve a pedirlos (no pierdes nada tuyo).")),
    L("Resincronizar"), function()
      local ok, err = ns.Resync()
      ns.Print(ok and L("Pidiéndolo todo a la guild otra vez (tarda unos minutos)...") or err)
    end, "ghost")
end

local function tabAyuda(S, out)
  intro(out, L("Resumen rápido de cada sección. Todo también se puede hacer con /mascota."))
  header(out, L("Mascota"))
  add(out, c("white", L("Inicio")) .. L("   cómo está, su personalidad, su capricho, rescates y modo valiente"))
  add(out, c("white", L("Votaciones")) .. L("   nombre de la mascota (10 min) y epitafios"))
  add(out, c("white", L("Aventuras y jefes")) .. L("   aventuras (se votan), apuestas y combates en directo contra jefes"))
  add(out, c("white", L("Armario")) .. L("   votar qué lleva puesto"))
  add(out, c("white", L("Diario")) .. L("   lo que escribe cada noche (sin filtro)"))
  add(out, c("white", L("Historia")) .. L("   cementerio y álbum de recuerdos"))
  header(out, "Guild")
  add(out, c("white", "Roster") .. L("   apunta tu personaje (rol, main o alter) y resumen por roles y clases"))
  add(out, c("white", L("Personajes")) .. L("   todos los personajes con el addon y su ficha de equipo"))
  add(out, c("white", L("Profesiones")) .. L("   quién tiene cada profesión y a qué nivel, con buscador"))
  add(out, c("white", L("Ranking")) .. L("   XP a la mascota, fichas, logros, misiones, pesca, deathroll, equipo..."))
  add(out, c("white", L("Reclutar")) .. L("   anuncio de reclutamiento cada cierto tiempo (con un clic)"))
  header(out, L("Juegos"))
  add(out, c("white", "Casino") .. L("   deathroll, blackjack, crash, tragaperras y dados"))
  add(out, c("white", L("Gemas")) .. L("   junta 3 o más iguales; fichas según los puntos"))
  add(out, c("white", L("La Huida")) .. L("   corre y esquiva huyendo de Hogger; Modo TikTok para dejarlo de fondo"))
  add(out, c("white", L("Torneo")) .. L("   torneo semanal de deathroll (inscripción de lunes a miércoles)"))
  add(out, c("white", L("Fichas y premio")) .. L("   premio semanal, ganadores y cómo ganar fichas"))
  add(out, c("white", "Wowdle") .. L("   la palabra de WoW del día"))
  header(out, L("Tú"))
  add(out, c("white", L("Mi perfil")) .. L("   tu apodo, tus personajes y tus números"))
  add(out, c("white", L("Logros")) .. L("   lo que has conseguido y lo que te falta"))
  add(out, c("white", L("Ajustes")) .. L("   qué avisos ver (en pantalla o en el chat), sonidos y bocadillos"))
  header(out, L("Comandos"))
  add(out, L("/mascota  ·  /mascota estado  ·  /mascota fichas  ·  /mascota acariciar"))
  add(out, L("/mascota apodo Nombre  ·  /mascota reto Nombre Apellido 50  ·  /mascota aceptar  ·  /mascota tirar  ·  /mascota cancelar"))
  add(out, L("/mascota aventura facil|media|peligrosa  ·  /mascota si  ·  /mascota no"))
  add(out, L("/mascota jefe hogger  ·  /mascota jefe si  ·  /mascota luchar atacar|curar|defender|animar"))
  add(out, L("/mascota torneo  ·  /mascota torneo listo"))
  add(out, L("Eventos: /mascota regalo  ·  /mascota trato  ·  /mascota hoguera  ·  /mascota uva"))
  add(out, L("Oficiales: /mascota cumpleguild 15/3 (fecha del cumpleaños de la guild)"))
  add(out, L("/mascota tamaño ventana 120  ·  /mascota reset  ·  /mascota mostrar  ·  /mascota resincronizar"))
end

-------------------------------------------------------------------------
-- Escenario visual del casino: un juego a pantalla completa
-------------------------------------------------------------------------
UI.STAGE_H = 314
local stage
local anim -- animacion de tragaperras/dados: { kind, t0, result }
local drAnim -- animacion del deathroll: { id, t0, v, max, roller, final }
local drShown = {} -- tiradas ya animadas por duelo
local BETS = { 10, 50, 100, 250, 500 }
local GAMES = {
  { key = "dr", label = "DEATHROLL" },
  { key = "bj", label = "BLACKJACK" },
  { key = "crash", label = "CRASH" },
  { key = "slot", label = "TRAGAPERRAS" },
  { key = "dice", label = "DADOS" },
}
local PIPS = {
  [1] = { "c" }, [2] = { "tl", "br" }, [3] = { "tl", "c", "br" }, [4] = { "tl", "tr", "bl", "br" },
  [5] = { "tl", "tr", "c", "bl", "br" }, [6] = { "tl", "tr", "ml", "mr", "bl", "br" },
}
local PIP_POS = { tl = { -16, 16 }, tr = { 16, 16 }, ml = { -16, 0 }, mr = { 16, 0 }, bl = { -16, -16 }, br = { 16, -16 }, c = { 0, 0 } }

local function selGame() return (ns.db and ns.db.ui.game) or "dr" end
function UI.Animating() return anim ~= nil or drAnim ~= nil end

local function makeDie(parent)
  local d = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  d:SetSize(66, 66)
  flat(d, { 0.94, 0.92, 0.86, 1 }, { 0.55, 0.5, 0.42, 1 })
  d.pips = {}
  for k, pos in pairs(PIP_POS) do
    local t = d:CreateTexture(nil, "OVERLAY")
    t:SetSize(11, 11)
    t:SetPoint("CENTER", d, "CENTER", pos[1], pos[2])
    t:SetColorTexture(0.12, 0.1, 0.1, 1)
    d.pips[k] = t
  end
  d.SetFace = function(self, n)
    for _, t in pairs(self.pips) do t:Hide() end
    for _, k in ipairs(PIPS[n] or {}) do self.pips[k]:Show() end
  end
  d:SetFace(6)
  return d
end

local function big(parent, col)
  local f = font(parent, "GameFontNormalHuge", col or T.text)
  f:SetJustifyH("CENTER")
  return f
end

local function setRes(fs, txt, col)
  fs:SetText(txt)
  fs:SetTextColor(col[1], col[2], col[3])
end

local function refreshBets()
  local preset = false
  for _, b in ipairs(stage.bets) do
    b:SetKind(b.value == casinoBet and "primary" or "ghost")
    if b.value == casinoBet then preset = true end
  end
  local eb = stage.betBox
  if eb then
    if preset then
      if not eb:HasFocus() then eb:SetText("") end
      eb:SetBackdropBorderColor(T.border[1], T.border[2], T.border[3], 1)
    else
      if not eb:HasFocus() then eb:SetText(tostring(casinoBet)) end
      eb:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 1) -- la apuesta elegida es la escrita
    end
    eb.hint:SetShown(eb:GetText() == "" and not eb:HasFocus())
  end
  stage.chips:SetText(L("Tienes ") .. ns.Chips() .. L(" fichas"))
end

-- cantidad escrita a mano (cualquier numero entre 1 y el maximo)
function UI.SetBet(n)
  n = math.floor(tonumber(n) or 0)
  if n < 1 or n > C.MAX_BET then ns.Print(L("La apuesta tiene que ser entre 1 y ") .. C.MAX_BET .. L(" fichas.")) return false end
  casinoBet = n
  if stage then refreshBets() end
  UI.RefreshWindow()
  return true
end
function UI.GetBet() return casinoBet end

local function showGame()
  local g = selGame()
  for _, b in ipairs(stage.sel) do b:SetKind(b.key == g and "primary" or "ghost") end
  for key, f in pairs(stage.games) do if key == g then f:Show() else f:Hide() end end
  if UI.RefreshCrashAuto then UI.RefreshCrashAuto() end
end

-- ---------- tragaperras ----------
local function buildSlot(card)
  card.reels = {}
  for i = 1, 3 do
    local reel = CreateFrame("Frame", nil, card, "BackdropTemplate")
    reel:SetSize(84, 84)
    reel:SetPoint("TOP", card, "TOP", (i - 2) * 96, -20)
    flat(reel, T.bg, T.border)
    reel.icon = reel:CreateTexture(nil, "ARTWORK")
    reel.icon:SetPoint("TOPLEFT", reel, "TOPLEFT", 4, -4)
    reel.icon:SetPoint("BOTTOMRIGHT", reel, "BOTTOMRIGHT", -4, 4)
    reel.icon:SetTexture(ns.SLOT_ICONS[({ 5, 6, 2 })[i]])
    card.reels[i] = reel
  end
  -- destello dorado al ganar
  card.flash = card:CreateTexture(nil, "OVERLAY")
  card.flash:SetPoint("TOPLEFT", card.reels[1], "TOPLEFT", -12, 12)
  card.flash:SetPoint("BOTTOMRIGHT", card.reels[3], "BOTTOMRIGHT", 12, -12)
  card.flash:SetColorTexture(1, 0.86, 0.38, 1)
  pcall(card.flash.SetBlendMode, card.flash, "ADD")
  card.flash:SetAlpha(0)
  card.res = big(card, T.text)
  card.res:SetPoint("TOP", card, "TOP", 0, -116)
  local spin = button(card, 200, 36, L("TIRAR"), "primary", function()
    if anim then UI.CasinoMsg(L("Espera a que termine la jugada anterior.")); return end
    local ok, err = ns.PlaySlots(casinoBet)
    if not ok then UI.CasinoMsg(err or L("No se puede")); return end
    for i = 1, 3 do card.reels[i]:SetBackdropBorderColor(T.border[1], T.border[2], T.border[3], 1) end
    anim = { kind = "slot", t0 = GetTime(), lock = {} }
    card.res:SetText("")
    sfx("spin")
    ns.Recompute()
  end)
  spin:SetPoint("BOTTOM", card, "BOTTOM", 0, 14)
  spin.label:SetFontObject(GameFontNormalLarge)
  local pay = font(card, "GameFontHighlightSmall", T.muted)
  pay:SetPoint("BOTTOM", spin, "TOP", 0, 6)
  pay:SetJustifyH("CENTER")
  pay:SetText(L("3 iguales: x8 a x20   ·   2 iguales: x1,5   ·   3 Oros (apuesta 50+): BOTE"))
  stage.slotPay = pay
end

local function finishSlot(card, r)
  local mult = r.win / r.bet
  if r.win > r.bet then
    setRes(card.res, (mult >= 10 and L("¡JACKPOT! ") or L("¡GANAS! ")) .. "+" .. r.win, T.green)
    card.winT = GetTime(); card.winBig = (mult >= 10)
    sfx(mult >= 10 and "jackpot" or "win"); UI.Bounce()
  elseif r.win == r.bet then setRes(card.res, L("Recuperas ") .. r.bet, T.joy)
  else setRes(card.res, "-" .. r.bet, T.red) end
end

-- ---------- dados ----------
local function buildDice(card)
  card.dice = { makeDie(card), makeDie(card) }
  card.dice[1]:SetPoint("TOP", card, "TOP", -44, -26)
  card.dice[2]:SetPoint("TOP", card, "TOP", 44, -26)
  card.res = big(card, T.text)
  card.res:SetPoint("TOP", card, "TOP", 0, -112)
  local function diceBtn(label, choice, x, kind)
    local b = button(card, 120, 36, label, kind, function()
      if anim then return end
      if anim then UI.CasinoMsg(L("Espera a que termine la jugada anterior.")); return end
      local ok, err = ns.PlayDice(casinoBet, choice)
      if not ok then UI.CasinoMsg(err or L("No se puede")); return end
      anim = { kind = "dice", t0 = GetTime() }
      card.res:SetText("")
      sfx("spin")
      ns.Recompute()
    end)
    b:SetPoint("BOTTOM", card, "BOTTOM", x, 14)
    b.label:SetFontObject(GameFontNormal)
  end
  diceBtn(L("BAJO  x2"), "bajo", -130, "ghost")
  diceBtn(L("SIETE  x5"), "siete", 0, "primary")
  diceBtn(L("ALTO  x2"), "alto", 130, "ghost")
  local pay = font(card, "GameFontHighlightSmall", T.muted)
  pay:SetPoint("BOTTOM", card, "BOTTOM", 0, 56)
  pay:SetJustifyH("CENTER")
  pay:SetText(L("Bajo: 2-6   ·   Siete: 7   ·   Alto: 8-12"))
end

local function finishDice(card, r)
  local sum = r.d[1] + r.d[2]
  if r.win > r.bet then setRes(card.res, sum .. L("  ¡GANAS! +") .. r.win, T.green); sfx("win"); UI.Bounce()
  else setRes(card.res, sum .. "   -" .. r.bet, T.red) end
end

-- ---------- crash ----------
-- texto y botones de la retirada automatica del crash
function UI.RefreshCrashAuto()
  local card = UI._crashCard
  if not card then return end
  local v = ns.db.crashAutoV or 200
  local on = (ns.db.crashAuto or 0) > 0
  card.autoTxt:SetText((on and L("Retirarse solo en ") or L("Retirada automática: ")) .. c(on and "accent" or "muted", mult(v / 100, 2)))
  card.autoOn:SetLabel(on and "On" or "Off")
  card.autoOn:SetKind(on and "primary" or "ghost")
end

UI.CRASH_INFO = L("Sube un 8% cada segundo y puede explotar en cualquier momento.")
local function buildCrash(card)
  card.mult = big(card, T.text)
  card.mult:SetPoint("TOP", card, "TOP", 0, -34)
  card.mult:SetText("x1.00")
  -- destello rojo al explotar
  card.flash = card:CreateTexture(nil, "OVERLAY")
  card.flash:SetAllPoints(card)
  card.flash:SetColorTexture(1, 0.2, 0.15, 1)
  pcall(card.flash.SetBlendMode, card.flash, "ADD")
  card.flash:SetAlpha(0)
  card.barBg = card:CreateTexture(nil, "ARTWORK")
  card.barBg:SetPoint("TOPLEFT", card, "TOPLEFT", 40, -90)
  card.barBg:SetPoint("TOPRIGHT", card, "TOPRIGHT", -40, -90)
  card.barBg:SetHeight(10)
  card.barBg:SetColorTexture(1, 1, 1, 0.07)
  card.bar = card:CreateTexture(nil, "OVERLAY")
  card.bar:SetPoint("TOPLEFT", card.barBg, "TOPLEFT", 0, 0)
  card.bar:SetHeight(10)
  card.bar:SetWidth(1)
  card.bar:SetColorTexture(T.green[1], T.green[2], T.green[3], 1)
  card.info = font(card, "GameFontHighlight", T.muted)
  card.info:SetPoint("TOP", card, "TOP", 0, -108)
  card.info:SetJustifyH("CENTER")
  card.info:SetText(UI.CRASH_INFO)
  card.btn = button(card, 240, 40, L("APOSTAR"), "primary", function()
    local g = ns.MyCrash()
    local err
    if g then
      local dt = GetServerTime() - g.t
      if dt >= g.ct or (g.at and g.at < g.ct and dt >= g.at) then
        -- ya ha terminado (explotó o se retiró solo): solo falta apuntarlo
        err = L("Un momento: cerrando la partida anterior...")
      else
        local ok, e = ns.CrashCashOut()
        if not ok then err = e or "" else sfx("win") end
      end
    else
      local ok, e = ns.CrashBet(casinoBet)
      if not ok then err = e or L("No se puede") else sfx("start") end
    end
    if err then UI.CasinoMsg(err) end
    ns.Recompute()
  end)
  card.btn:SetPoint("BOTTOM", card, "BOTTOM", 0, 14)
  card.btn.label:SetFontObject(GameFontNormalLarge)
  -- retirada automatica: objetivo con botones - y +, y activarla o no
  card.autoTxt = font(card, "GameFontHighlight", T.text)
  card.autoTxt:SetPoint("TOP", card, "TOP", -20, -130)
  card.autoTxt:SetJustifyH("CENTER")
  local function stepAuto(dir)
    local v = ns.db.crashAutoV or 200
    local st = (v < 300) and 10 or (v < 1000) and 50 or 100
    if dir < 0 and v > 300 and v - st < 300 then st = 50 end
    if dir < 0 and v > 1000 and v - st < 1000 then st = 50 end
    v = math.max(C.CRASH_AUTO_MIN, math.min(C.CRASH_AUTO_MAX, v + dir * st))
    ns.db.crashAutoV = v
    if (ns.db.crashAuto or 0) > 0 then ns.db.crashAuto = v end
    UI.RefreshCrashAuto()
  end
  card.autoMinus = button(card, 24, 20, "-", "ghost", function() stepAuto(-1) end)
  card.autoMinus:SetPoint("RIGHT", card.autoTxt, "LEFT", -8, 0)
  card.autoPlus = button(card, 24, 20, "+", "ghost", function() stepAuto(1) end)
  card.autoPlus:SetPoint("LEFT", card.autoTxt, "RIGHT", 8, 0)
  card.autoOn = button(card, 56, 20, "Off", "ghost", function()
    if (ns.db.crashAuto or 0) > 0 then ns.db.crashAuto = 0 else ns.db.crashAuto = ns.db.crashAutoV or 200 end
    UI.RefreshCrashAuto()
  end)
  card.autoOn:SetPoint("LEFT", card.autoPlus, "RIGHT", 8, 0)
  UI._crashCard = card
end

local function updateCrash(card)
  local g = ns.MyCrash()
  local barW = max(1, (card.barBg:GetWidth() or 400))
  if g then
    local dt = GetServerTime() - g.t
    if g.at and g.at < g.ct and dt >= g.at then
      -- ya se ha retirado solo (el resultado llega en un segundo)
      card.bustT = nil
      if card.flash then card.flash:SetAlpha(0) end
      local win = floor(g.bet * g.auto / 100)
      setRes(card.mult, mult(g.auto / 100, 2) .. "  +" .. win, T.green)
      card.bar:SetColorTexture(T.green[1], T.green[2], T.green[3], 1)
      card.info:SetText(L("Retirada automática en ") .. mult(g.auto / 100, 2))
      card.btn:SetLabel(L("APOSTAR ") .. casinoBet); card.btn:SetKind("primary")
      return
    end
    if dt >= g.ct then
      if not card.bustT then card.bustT = GetTime(); sfx("lose") end
      local fd = GetTime() - card.bustT
      if card.flash then card.flash:SetAlpha(fd < 0.6 and 0.55 * (1 - fd / 0.6) or 0) end
      setRes(card.mult, L("¡CRASH! ") .. mult(g.cp / 100, 2), T.red)
      card.bar:SetColorTexture(T.red[1], T.red[2], T.red[3], 1)
      card.info:SetText(L("Has perdido ") .. g.bet .. L(" fichas"))
      card.btn:SetLabel(L("APOSTAR ") .. casinoBet); card.btn:SetKind("primary")
      return
    end
    local m = ns.Sim.CrashMult(dt)
    local col = (m < 200 and T.green) or (m < 400 and T.joy) or T.accent -- verde -> amarillo -> naranja segun sube
    card.bustT = nil
    if card.flash then card.flash:SetAlpha(0) end
    setRes(card.mult, mult(m / 100, 2), col)
    card.bar:SetColorTexture(col[1], col[2], col[3], 1)
    card.bar:SetWidth(max(1, min(1, dt / 30) * barW))
    card.info:SetText(L("Si te retiras ahora: ") .. floor(g.bet * m / 100) .. L(" fichas") ..
      (g.auto and c("muted", L("   ·   se retira solo en ") .. mult(g.auto / 100, 2)) or ""))
    card.btn:SetLabel(L("¡RETIRAR!  +") .. floor(g.bet * m / 100)); card.btn:SetKind("success")
  else
    card.bustT = nil
    if card.flash then card.flash:SetAlpha(0) end
    local last = ns.LastCrash()
    if last and GetServerTime() - (last.ended or 0) < 15 then
      if last.state == "cash" then
        setRes(card.mult, mult(last.m / 100, 2) .. "  +" .. last.win, T.green)
        card.info:SetText(L("Te retiraste a tiempo. Explotaba en ") .. mult(last.cp / 100, 2))
      else
        setRes(card.mult, L("¡CRASH! ") .. mult(last.cp / 100, 2), T.red)
        card.info:SetText(L("Has perdido ") .. last.bet .. L(" fichas"))
      end
    else
      setRes(card.mult, "x1.00", T.text)
      card.info:SetText(UI.CRASH_INFO)
      card.bar:SetWidth(1)
    end
    card.btn:SetLabel(L("APOSTAR ") .. casinoBet); card.btn:SetKind("primary")
  end
end

-- ---------- deathroll ----------
local function watchedDuel()
  local S, me = ns.S, ns.MyKey()
  if not S then return nil end
  local mine, other
  for _, d in pairs(S.duels) do
    if d.a == me or d.b == me then
      if not mine or d.state == "playing" then mine = d end
    elseif d.state == "playing" and (not other or d.last > other.last) then other = d end
  end
  if mine or other then return mine or other end
  local log = S.duelLog
  local d = log[#log]
  if d and d.winner and GetServerTime() - (d.ended or 0) < 20 then return d end
  return nil
end

local function buildDR(card)
  card.left = font(card, "GameFontNormalLarge", T.text)
  card.left:SetPoint("TOPLEFT", card, "TOPLEFT", 30, -24)
  card.right = font(card, "GameFontNormalLarge", T.text)
  card.right:SetPoint("TOPRIGHT", card, "TOPRIGHT", -30, -24)
  card.right:SetJustifyH("RIGHT")
  card.vs = font(card, "GameFontHighlight", T.muted)
  card.vs:SetPoint("TOP", card, "TOP", 0, -28)
  card.vs:SetJustifyH("CENTER")
  card.num = big(card, T.accent)
  card.num:SetPoint("TOP", card, "TOP", 0, -64)
  card.info = font(card, "GameFontHighlight", T.muted)
  card.info:SetPoint("TOP", card, "TOP", 0, -112)
  card.info:SetJustifyH("CENTER")
  card.btn = button(card, 220, 40, L("¡TIRAR!"), "primary", function()
    local d = watchedDuel()
    if not d then return end
    local me = ns.MyKey()
    if d.state == "pending" and d.b == me then
      local ok, e = ns.AcceptDuel(d.id); if not ok then card.info:SetText(e or "") end
    elseif d.state == "playing" and d.turn == me then
      ns.RollDuel(d.id)
    end
    ns.Recompute()
  end)
  card.btn:SetPoint("BOTTOM", card, "BOTTOM", 0, 14)
  card.btn.label:SetFontObject(GameFontNormalLarge)
end

local function updateDR(card)
  local d = watchedDuel()
  local me = ns.MyKey()
  if not d then
    card.left:SetText(""); card.right:SetText(""); card.vs:SetText("")
    setRes(card.num, "1 - " .. C.DR_START, T.muted)
    card.info:SetText(L("Elige rival arriba y pulsa Retar. Por turnos: quien saque un 1, pierde."))
    card.btn:Hide()
    return
  end
  card.left:SetText(nm(d.a)); card.right:SetText(nm(d.b))
  card.vs:SetText(d.bet * 2 .. L(" fichas en juego"))
  local n = #d.rolls
  -- al ver un duelo por primera vez no se repiten las tiradas antiguas
  if drShown[d.id] == nil then drShown[d.id] = n end
  local seen = drShown[d.id]
  -- nueva tirada: animarla (para los dos jugadores y para quien mire)
  if n > seen and not drAnim then
    local r = d.rolls[seen + 1]
    drAnim = { id = d.id, t0 = GetTime(), v = r.v, max = r.max, roller = r.a, idx = seen + 1 }
  end
  if drAnim and drAnim.id == d.id then
    local t = GetTime() - drAnim.t0
    if t < 1.1 then
      setRes(card.num, tostring(math.random(drAnim.max)), T.text)
      card.info:SetText(nm(drAnim.roller) .. L(" tira 1-") .. drAnim.max .. "...")
      card.btn:Hide()
      return
    end
    drShown[d.id] = drAnim.idx
    local v, roller = drAnim.v, drAnim.roller
    drAnim = nil
    if v == 1 then
      setRes(card.num, "¡1!", T.red)
      card.info:SetText(nm(roller) .. L(" saca un 1 y PIERDE"))
      sfx("coin")
    else
      setRes(card.num, tostring(v), T.accent)
      card.info:SetText(nm(roller) .. L(" saca ") .. v)
    end
    if #d.rolls > (drShown[d.id] or 0) then return end -- quedan tiradas por animar
  end
  if d.state == "pending" then
    setRes(card.num, d.bet .. L(" fichas"), T.accent)
    if d.b == me then
      card.info:SetText(nm(d.a) .. L(" te reta. ¿Aceptas?"))
      card.btn:SetLabel(L("ACEPTAR")); card.btn:SetKind("success"); card.btn:Show()
    else
      card.info:SetText(L("Esperando a que ") .. nm(d.b) .. L(" acepte..."))
      card.btn:Hide()
    end
  elseif d.state == "playing" then
    if n == 0 then setRes(card.num, "1 - " .. d.cur, T.muted) end
    if d.turn == me then
      card.btn:SetLabel(L("¡TIRAR!  (1-") .. d.cur .. ")"); card.btn:SetKind("primary"); card.btn:Show()
      if n == 0 then card.info:SetText(L("¡Empiezas tú!")) end
    else
      card.btn:Hide()
      if n == 0 then card.info:SetText(L("Empieza ") .. nm(d.turn)) end
    end
  else
    setRes(card.num, "¡" .. nm(d.winner) .. L(" gana!"), T.green)
    card.info:SetText(L("Se lleva ") .. d.bet * 2 .. L(" fichas"))
    card.btn:Hide()
  end
end

-- ---------- blackjack ----------
local updateBJ
local CARD_TXT = { [1] = "A", [11] = "J", [12] = "Q", [13] = "K" }
local function makeCardRow(card, y, label)
  local row = { cards = {} }
  row.label = font(card, "GameFontHighlightSmall", T.muted)
  row.label:SetPoint("TOPLEFT", card, "TOPLEFT", 16, y)
  row.label:SetText(label)
  row.total = font(card, "GameFontNormalLarge", T.text)
  row.total:SetPoint("TOPLEFT", card, "TOPLEFT", 16, y - 18)
  for i = 1, 8 do
    local f = CreateFrame("Frame", nil, card, "BackdropTemplate")
    f:SetSize(34, 46)
    f:SetPoint("TOPLEFT", card, "TOPLEFT", 80 + (i - 1) * 40, y + 4)
    flat(f, { 0.95, 0.94, 0.9, 1 }, { 0.55, 0.5, 0.42, 1 })
    f.txt = font(f, "GameFontNormalLarge", { 0.12, 0.1, 0.1 })
    f.txt:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.txt:SetJustifyH("CENTER")
    f:Hide()
    row.cards[i] = f
  end
  return row
end
local function paintCards(row, cards, hideSecond)
  for i = 1, 8 do
    local f, c2 = row.cards[i], cards and cards[i]
    if c2 then
      if hideSecond and i == 2 then
        f:SetBackdropColor(0.25, 0.18, 0.35, 1)
        f.txt:SetText("?")
        f.txt:SetTextColor(0.9, 0.85, 1)
      else
        f:SetBackdropColor(0.95, 0.94, 0.9, 1)
        f.txt:SetText(CARD_TXT[c2] or tostring(c2))
        if i % 2 == 0 then f.txt:SetTextColor(0.7, 0.12, 0.12) else f.txt:SetTextColor(0.12, 0.1, 0.1) end
      end
      f:Show()
    else
      f:Hide()
    end
  end
end

local function buildBJ(card)
  card.dealer = makeCardRow(card, -14, L("BANCA"))
  card.player = makeCardRow(card, -78, L("TÚ"))
  card.info = font(card, "GameFontHighlight", T.muted)
  card.info:SetPoint("TOP", card, "TOP", 0, -136)
  card.info:SetJustifyH("CENTER")
  card.info:SetText("")
  local function act(a)
    return function()
      local ok, err = ns.BJAct(a)
      if not ok and err then card.info:SetText(err) end
      ns.Recompute()
      updateBJ(card)
    end
  end
  card.deal = button(card, 240, 36, L("REPARTIR"), "primary", function()
    local ok, err = ns.BJStart(casinoBet)
    if not ok then UI.CasinoMsg(err or L("No se puede")) end
    ns.Recompute()
    updateBJ(card)
  end)
  card.deal:SetPoint("BOTTOM", card, "BOTTOM", 0, 14)
  card.deal.label:SetFontObject(GameFontNormalLarge)
  card.hit = button(card, 110, 32, L("PEDIR"), "primary", act("h"))
  card.hit:SetPoint("BOTTOM", card, "BOTTOM", -116, 16)
  card.stand = button(card, 110, 32, L("PLANTARSE"), "ghost", act("s"))
  card.stand:SetPoint("BOTTOM", card, "BOTTOM", 0, 16)
  card.double = button(card, 110, 32, L("DOBLAR"), "ghost", act("d"))
  card.double:SetPoint("BOTTOM", card, "BOTTOM", 116, 16)
end

local BJ_OUT = { bj = "¡BLACKJACK!", win = "¡Ganas!", push = "Empate", lose = "Pierdes", bust = "Te has pasado", dbj = "Blackjack de la banca" }
updateBJ = function(card)
  local g = ns.MyBJ()
  local playing = false
  if g then
    local acts = ns.BJActs(g.id)
    local v = ns.Sim.BJPlay(g.seed, acts, false)
    paintCards(card.player, v.p)
    if v.done then
      paintCards(card.dealer, v.d)
      card.player.total:SetText(tostring(v.pv))
      card.dealer.total:SetText(tostring(v.dv or ""))
      card.info:SetText(c(v.m2 > 2 and "green" or (v.m2 == 2 and "white" or "red"), BJ_OUT[v.out] or "") .. c("muted", L("   (la banca lo confirma en un momento)")))
    else
      playing = true
      paintCards(card.dealer, v.d, true)
      card.player.total:SetText(tostring(v.pv))
      card.dealer.total:SetText(tostring(ns.Sim.BJVal({ v.d[1] })))
      card.info:SetText(L("Apuesta ") .. g.bet .. L(". ¿Pides carta o te plantas?") .. c("muted", L("  (si no juegas en 5 min, te plantas solo)")))
      if #acts == 0 and ns.Chips() >= g.bet then card.double:Show() else card.double:Hide() end
    end
  else
    local last = ns.LastBJ()
    if last and GetServerTime() - (last.ended or 0) < 20 then
      local v = ns.Sim.BJPlay(last.seed, last.acts or "", true)
      paintCards(card.player, v.p)
      paintCards(card.dealer, v.d)
      card.player.total:SetText(tostring(v.pv))
      card.dealer.total:SetText(tostring(v.dv or ""))
      local stake = last.bet * (last.doubled and 2 or 1)
      local col = (last.win > stake) and "green" or ((last.win == stake) and "white" or "red")
      card.info:SetText(c(col, (BJ_OUT[last.out] or "") .. ((last.win > stake) and ("  +" .. last.win) or ((last.win < stake) and ("  -" .. stake) or ""))))
    else
      paintCards(card.player, nil); paintCards(card.dealer, nil)
      card.player.total:SetText(""); card.dealer.total:SetText("")
      card.info:SetText(L("Llega a 21 sin pasarte. La banca se planta en 17. Blackjack paga 3 a 2."))
    end
  end
  if playing then
    card.deal:Hide(); card.hit:Show(); card.stand:Show()
  else
    card.deal:Show(); card.hit:Hide(); card.stand:Hide(); card.double:Hide()
    card.deal:SetLabel(L("REPARTIR  (") .. casinoBet .. ")")
  end
end

-- ---------- bucle de animacion ----------
local function stageUpdate()
  if not stage or not stage:IsShown() then return end
  local g = selGame()
  if anim then
    local t = GetTime() - anim.t0
    local r = anim.result
    if anim.kind == "slot" then
      local card = stage.games.slot
      for i = 1, 3 do
        local reel = card.reels[i]
        if r and r.s and t >= 0.7 + (i - 1) * 0.35 then
          reel.icon:SetTexture(ns.SLOT_ICONS[r.s[i]])
          reel:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 1)
          if anim.lock and not anim.lock[i] then anim.lock[i] = true; sfx("spin") end
        else
          reel.icon:SetTexture(ns.SLOT_ICONS[math.random(#ns.SLOT_ICONS)])
        end
      end
      if r and t >= 1.4 then anim = nil; finishSlot(card, r); refreshBets() end
    else
      local card = stage.games.dice
      if r and r.d and t >= 0.8 then
        card.dice[1]:SetFace(r.d[1]); card.dice[2]:SetFace(r.d[2])
        anim = nil; finishDice(card, r); refreshBets()
      else
        card.dice[1]:SetFace(math.random(6)); card.dice[2]:SetFace(math.random(6))
      end
    end
    if anim and t > 6 then anim = nil end
  end
  -- destello de la tragaperras al ganar (parpadeo del borde y brillo dorado)
  local sc = stage.games and stage.games.slot
  if sc and sc.winT then
    local dt = GetTime() - sc.winT
    if dt > 1.3 then
      sc.winT = nil; sc.flash:SetAlpha(0)
      for i = 1, 3 do sc.reels[i]:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 1) end
    else
      local pulse = 0.5 + 0.5 * math.sin(dt * 20)
      local fade = 1 - dt / 1.3
      sc.flash:SetAlpha((sc.winBig and 0.5 or 0.3) * fade * pulse)
      for i = 1, 3 do sc.reels[i]:SetBackdropBorderColor(1, 0.8 + 0.2 * pulse, 0.3 + 0.4 * pulse, 1) end
    end
  end
  if stage.msg and casinoMsgUntil > 0 and GetTime() > casinoMsgUntil then
    casinoMsgUntil = 0; stage.msg:SetText("")
  end
  stage.tick = (stage.tick or 0) + 1
  if g == "crash" and stage.tick % 6 == 0 then updateCrash(stage.games.crash); refreshBets() end
  if g == "dr" and stage.tick % 3 == 0 then updateDR(stage.games.dr) end
  if g == "bj" and stage.tick % 6 == 0 then updateBJ(stage.games.bj); refreshBets() end
end

local function createStage()
  stage = CreateFrame("Frame", nil, win.child) -- dentro del desplazamiento: todo el casino baja con la rueda
  stage:SetHeight(UI.STAGE_H)
  stage:SetScript("OnUpdate", stageUpdate)
  -- selector de juego
  stage.sel = {}
  for i, gdef in ipairs(GAMES) do
    local b = button(stage, 94, 30, gdef.label, "ghost", function()
      ns.db.ui.game = gdef.key
      showGame()
      UI.RefreshWindow()
    end)
    b.key = gdef.key
    b:SetPoint("TOPLEFT", stage, "TOPLEFT", (i - 1) * 98, 0)
    stage.sel[i] = b
  end
  -- tarjeta del juego
  stage.games = {}
  local builders = { slot = buildSlot, dice = buildDice, crash = buildCrash, dr = buildDR, bj = buildBJ }
  for _, gdef in ipairs(GAMES) do
    local card = CreateFrame("Frame", nil, stage, "BackdropTemplate")
    card:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, -40)
    card:SetPoint("RIGHT", stage, "RIGHT", 0, 0)
    card:SetHeight(206)
    flat(card, T.panel, T.border)
    builders[gdef.key](card)
    stage.games[gdef.key] = card
  end
  -- fila de apuesta
  local betLabel = font(stage, "GameFontNormal", T.muted)
  betLabel:SetPoint("TOPLEFT", stage, "TOPLEFT", 2, -262)
  betLabel:SetText(L("APUESTA"))
  stage.bets = {}
  for i, v in ipairs(BETS) do
    local b = button(stage, 58, 30, tostring(v), "ghost", function() casinoBet = v; refreshBets(); UI.RefreshWindow() end)
    b.value = v
    b:SetPoint("LEFT", betLabel, "RIGHT", 12 + (i - 1) * 64, 0)
    stage.bets[i] = b
  end
  -- casilla para escribir otra cantidad
  local eb = CreateFrame("EditBox", nil, stage, "BackdropTemplate")
  eb:SetSize(64, 30)
  eb:SetPoint("LEFT", stage.bets[#BETS], "RIGHT", 6, 0)
  flat(eb, T.panel, T.border)
  eb:SetFontObject("GameFontHighlight")
  eb:SetAutoFocus(false)
  eb:SetNumeric(true)
  eb:SetMaxLetters(4)
  eb:SetJustifyH("CENTER")
  eb:SetTextInsets(4, 4, 0, 0)
  eb.hint = font(eb, "GameFontHighlightSmall", T.muted)
  eb.hint:SetPoint("CENTER", eb, "CENTER", 0, 0)
  eb.hint:SetText(L("Otra"))
  local function apply(self)
    local t = self:GetText()
    if t ~= "" and tonumber(t) then UI.SetBet(t) end
    self:ClearFocus()
    refreshBets()
  end
  eb:SetScript("OnEnterPressed", apply)
  eb:SetScript("OnEditFocusLost", function(self) if self:GetText() ~= "" and tonumber(self:GetText()) ~= casinoBet then apply(self) else refreshBets() end end)
  eb:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
  eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); refreshBets() end)
  stage.betBox = eb
  UI._betBox = eb
  stage.chips = font(stage, "GameFontNormal", T.accent)
  stage.chips:SetPoint("TOPLEFT", betLabel, "BOTTOMLEFT", 0, -10)
  -- aviso comun (por que no se puede apostar): se queda unos segundos y ningun juego lo pisa
  stage.msg = font(stage, "GameFontHighlight", T.red)
  stage.msg:SetPoint("TOPLEFT", stage.chips, "BOTTOMLEFT", 0, -8)
  stage.msg:SetPoint("RIGHT", stage, "RIGHT", -8, 0)
  stage.msg:SetJustifyH("LEFT")
  stage.msg:SetText("")
end

-- muestra en rojo por que no se puede apostar (vale para todos los juegos del casino)
function UI.CasinoMsg(err)
  casinoMsgUntil = GetTime() + 5
  if stage and stage.msg then
    stage.msg:SetText(err and c("red", err) or "")
  end
end
function UI.CasinoMsgText() return stage and stage.msg and (stage.msg._text or stage.msg:GetText()) or "" end

function UI.ShowStage(top)
  if not stage then createStage() end
  stage:ClearAllPoints()
  stage:SetPoint("TOPLEFT", win.child, "TOPLEFT", 0, top)
  stage:SetPoint("RIGHT", win.child, "RIGHT", 0, 0)
  showGame()
  refreshBets()
  if selGame() == "crash" then updateCrash(stage.games.crash) end
  if selGame() == "dr" then updateDR(stage.games.dr) end
  if selGame() == "bj" then updateBJ(stage.games.bj) end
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
UI.SelectedGame = selGame

local function topList(tbl, n)
  local list = {}
  for a, v in pairs(tbl or {}) do list[#list + 1] = { a = a, v = v } end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.a < y.a end)
  local res = {}
  for i = 1, min(n, #list) do res[i] = list[i] end
  return res
end

local RANKS = {
  { key = "xp", label = "XP a la mascota" },
  { key = "fichas", label = "Fichas" },
  { key = "logros", label = "Logros" },
  { key = "q", label = "Misiones", stat = "q", unit = "misiones", intro = "Misiones entregadas con el addon puesto." },
  { key = "fi", label = "Pesca", stat = "fi", unit = "capturas", intro = "Peces y cosas sacadas del agua." },
  { key = "b", label = "Mazmorras", stat = "b", unit = "jefes", intro = "Jefes de mazmorra y banda derrotados." },
  { key = "boss", label = "Jefes de la mascota", stat = "boss", unit = "victorias", intro = "Combates ganados contra los jefes de la mascota." },
  { key = "drw", label = "Deathroll", stat = "drw", unit = "ganados", intro = "Deathrolls ganados (también los del torneo)." },
  { key = "wdl", label = "Wowdle", stat = "wdl", unit = "resueltos", intro = "Wowdles del día resueltos." },
  { key = "gpts", label = "Gemas", stat = "gpts", unit = "puntos", intro = "Puntos hechos en las gemas." },
  { key = "rmax", label = "La Huida", stat = "rmax", unit = "puntos", intro = "La mejor marca de cada uno en La Huida." },
  { key = "bjw", label = "Blackjack", stat = "bjw", unit = "manos ganadas", intro = "Manos de blackjack ganadas a la banca." },
  { key = "z", label = "Exploración", stat = "z", unit = "lugares", intro = "Lugares descubiertos." },
  { key = "equipo", label = "Equipo" },
  { key = "d", label = "Muertes", stat = "d", unit = "muertes", intro = "Quién besa más el suelo. Un honor dudoso." },
}
local rankKind = "xp"
local rankBar
UI.RANKS = RANKS
function UI.SetRankKind(k) rankKind = k end

local function rankList(out, list, unit, me)
  if #list == 0 then add(out, c("muted", L("Todavía no hay nadie en este ranking."))); return end
  local medal = { "accent", "ffd9d9e6", "ffd99a59" }
  local mine
  for i, e in ipairs(list) do if e.me then mine = i end end
  for i = 1, min(15, #list) do
    local e = list[i]
    add(out, c(medal[i] or "white", i .. ".  " .. e.name .. (e.me and L(" (tú)") or "")) .. "   " .. c("muted", e.v .. " " .. unit))
  end
  if mine and mine > 15 then add(out, c("muted", "...  ") .. c("white", mine .. ".  " .. list[mine].name .. L(" (tú)")) .. "   " .. c("muted", list[mine].v .. " " .. unit)) end
end

local function sortedFrom(tbl, me, nameFn, valFn)
  local list = {}
  for a, v in pairs(tbl or {}) do
    local val
    if valFn then val = valFn(v) else val = v end
    if type(val) == "number" and val > 0 then list[#list + 1] = { a = a, v = floor(val), name = nameFn(a), me = ns.SamePlayer and ns.SamePlayer(a, me) or a == me } end
  end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.name < y.name end)
  return list
end

local function tabRanking(S, out)
  local me = ns.MyKey()
  local def
  for _, rk in ipairs(RANKS) do if rk.key == rankKind then def = rk end end
  def = def or RANKS[1]
  if def.key == "xp" then
    intro(out, L("Quién cuida más a la mascota (XP que le da). El primero del día lleva corona."))
    local who, xp = caretakerToday(S)
    header(out, L("Cuidador del día"))
    if who then add(out, c("accent", nm(who)) .. c("muted", "  ·  " .. floor(xp) .. L(" XP hoy")))
    else add(out, c("muted", L("Hoy nadie ha cuidado aún de la mascota."))) end
    gap(out); header(out, L("Hoy"))
    rankList(out, sortedFrom(S.today, me, nm), "XP", me)
    local week = {}
    for _, day in pairs(S.week or {}) do for a, v in pairs(day) do week[a] = (week[a] or 0) + v end end
    gap(out); header(out, L("Últimos 7 días"))
    rankList(out, sortedFrom(week, me, nm), "XP", me)
    gap(out); header(out, L("Desde que nació"))
    rankList(out, sortedFrom(S.contrib, me, nm), "XP", me)
  elseif def.key == "fichas" then
    intro(out, L("Fichas de esta semana. El lunes todos vuelven a ") .. C.CHIPS_START .. L(" (el premio está en Juegos > Fichas y premio)."))
    header(out, L("Esta semana"))
    local list = {}
    for a, v in pairs(S.chips or {}) do list[#list + 1] = { a = a, v = v, name = nm(a), me = ns.SamePlayer(a, me) } end
    table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.name < y.name end)
    rankList(out, list, L("fichas"), me)
  elseif def.key == "logros" then
    intro(out, L("Logros conseguidos por cada jugador (y la XP que han dado a las mascotas)."))
    header(out, L("Logros"))
    local list = {}
    for a, got in pairs(S.ach or {}) do
      local n, pts = 0, 0
      for k in pairs(got) do n = n + 1; pts = pts + ((ns.ACH[k] and ns.ACH[k].xp) or 0) end
      if n > 0 then list[#list + 1] = { a = a, v = n, pts = pts, name = nm(a), me = ns.SamePlayer(a, me) } end
    end
    table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end if x.pts ~= y.pts then return x.pts > y.pts end return x.name < y.name end)
    for _, e in ipairs(list) do e.v = e.v .. c("muted", L(" logros  ·  ") .. e.pts .. " XP") end
    rankList(out, list, "", me)
  elseif def.key == "equipo" then
    intro(out, L("Nivel medio del equipo de cada personaje (de quienes tienen el addon)."))
    header(out, L("Equipo"))
    local list = {}
    for ch, e in pairs(S.gear or {}) do
      local avg = tonumber(ns.GearAvg(e.s))
      if avg and avg > 0 then list[#list + 1] = { v = avg, name = classColor(S.roster and S.roster[ch] and S.roster[ch].class, charName(S, ch)), sort = charName(S, ch), me = ch == ns.Me() } end
    end
    table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.sort < y.sort end)
    rankList(out, list, L("de nivel medio"), me)
  else
    intro(out, def.intro .. L(" Cuenta desde que tienes el addon."))
    header(out, def.label)
    rankList(out, sortedFrom(S.ps, me, nm, function(ps) return ps[def.stat] end), def.unit, me)
  end
end

local function tabVotos(S, out, inp)
  intro(out, L("Aquí se decide el nombre de cada mascota nueva y el epitafio de las que mueren."))
  local now = GetServerTime()
  local e = S.elec
  local me = ns.MyKey()
  local officer = ns.AmOfficer()
  if e and not e.done then
    local left = C.MAX_VOTES - ((e.vcount and e.vcount[me]) or 0)
    header(out, L("Nombre de la generación ") .. S.gen)
    if not e.first then
      add(out, L("Aún no hay propuestas. Con el primer nombre empieza una votación de ") .. c("accent", floor(C.NAME_VOTE_WINDOW / 60) .. L(" minutos")) .. ".")
      add(out, c("muted", L("Si nadie propone nada en ") .. ns.FmtTime(e.start + C.NO_NAME_DEFAULT - now) .. L(", se elegirá un nombre al azar.")))
    else
      add(out, c("accent", L("¡Votación abierta! Quedan ") .. ns.FmtTime(e.first + C.NAME_VOTE_WINDOW - now)))
      add(out, c("muted", L("Puedes proponer ") .. C.MAX_PROPOSALS .. L(" nombres y te quedan ") .. left .. L(" votos.")))
    end
    inp[#inp + 1] = { label = L("Proponer nombre (2-16 letras)"), btn = L("Proponer"), fn = function(txt)
      local ok, res = ns.ProposeName(txt)
      if ok then ns.Print(L("Has propuesto: ") .. res) else ns.Print(L("Nombre no válido: ") .. tostring(res)) end
    end }
    if officer then add(out, c("muted", L("Eres oficial: puedes vetar nombres con el botón Vetar."))) end
    gap(out)
    local best = 0
    for _, p in ipairs(e.props) do best = max(best, e.votes[p.key] or 0) end
    for _, p in ipairs(e.props) do
      local v = e.votes[p.key] or 0
      if e.vetoed[p.key] then
        add(out, c("muted", p.name .. L("  (de ") .. nm(p.a) .. L(")  [vetado]")))
      else
        local txt = ((v > 0 and v == best) and c("accent", p.name) or c("white", p.name)) .. c("muted", L("  de ") .. nm(p.a)) .. "   " .. v .. (v == 1 and L(" voto") or L(" votos"))
        add(out, txt, left > 0 and L("Votar") or nil, function() ns.VoteName(p.name) end, "primary",
          officer and L("Vetar") or nil, function() ns.VetoName(p.name) end, "danger")
      end
    end
  else
    header(out, L("Nombre"))
    add(out, L("El nombre de ") .. c("accent", petName(S)) .. L(" ya está decidido."))
    gap(out); header(out, L("Banco de nombres para la próxima"))
    inp[#inp + 1] = { label = L("Guardar un nombre para la próxima mascota"), btn = L("Guardar"), fn = function(txt)
      local ok, res = ns.ProposeName(txt)
      if ok then ns.Print(L("Guardado en el banco: ") .. res) else ns.Print(L("Nombre no válido: ") .. tostring(res)) end
    end }
    for _, p in ipairs(S.bank) do
      add(out, p.name .. c("muted", L("  de ") .. nm(p.a)), officer and L("Vetar") or nil, function() ns.VetoName(p.name) end, "danger")
    end
    if #S.bank == 0 then add(out, c("muted", L("(vacío)"))) end
  end

  local epi = S.epi
  if epi then
    gap(out); header(out, L("Epitafio para ") .. epi.tomb.name)
    add(out, c("muted", L("Quedan ") .. ns.FmtTime(epi.deadline - now) .. L(". Una frase por persona y un voto.")))
    if not epi.authors[me] then
      inp[#inp + 1] = { label = L("Tu epitafio para ") .. epi.tomb.name, btn = L("Proponer"), fn = function(txt)
        if ns.ProposeEpitaph(txt) then ns.Print(L("Epitafio propuesto.")) end
      end }
    end
    local voted = epi.voted[me]
    for _, p in ipairs(epi.props) do
      add(out, "\"" .. p.text .. "\"" .. c("muted", "  - " .. nm(p.a) .. " · " .. (epi.votes[p.id] or 0)),
        not voted and L("Votar") or nil, function() ns.VoteEpitaph(p.id) end, "primary")
    end
    if #epi.props == 0 then add(out, c("muted", L("Nadie ha escrito un epitafio todavía."))) end
  end
end

local function tabCosmeticos(S, out)
  intro(out, L("Lo que desbloqueáis entre todos. Lleva puesto lo más votado de los últimos 7 días."))
  header(out, L("Lleva puesto"))
  add(out, S.equipped and (UI.AccTag(S.equipped) .. c("accent", ns.COSMETICS[S.equipped].name)) or c("muted", L("Nada")))
  gap(out); header(out, L("Armario"))
  for _, key in ipairs(ns.COSMETIC_ORDER) do
    local def = ns.COSMETICS[key]
    if S.unlocked[key] then
      local n = (S.cosVotes and S.cosVotes[key]) or 0
      add(out, UI.AccTag(key) .. c("green", def.name) .. c("muted", "   " .. plural(n, "voto", "votos")), L("Votar"), function() ns.VoteCosmetic(key) end, "primary")
    else
      add(out, c("muted", def.name .. L("  ·  se desbloquea: ") .. string.lower(string.sub(def.how, 1, 1)) .. string.sub(def.how, 2)))
    end
  end
end

local function tombRows(out, tb, pending)
  local days = floor((tb.died - tb.born) / C.DAY)
  local stage = ns.STAGES[tb.stage] or "?"
  if tb.branch and tb.stage >= 3 then stage = stage .. " " .. ns.BRANCHES[tb.branch].name end
  local cause = ns.CAUSES[tb.cause] or L("murió")
  if tb.cause == "valiente" and tb.by then cause = L("murió estando a cargo de ") .. nm(tb.by)
  elseif tb.cause == "aventura" and tb.by then cause = cause .. L(" (la envió ") .. nm(tb.by) .. ")" end
  add(out, c("white", tb.name) .. c("muted", L("   generación ") .. tb.gen .. " · " .. stage .. " · " .. ((days < 1) and L("menos de un día") or plural(days, L("día"), L("días"))) .. " · " .. cause))
  add(out, c("muted", date("%d/%m/%Y", tb.born) .. " - " .. date("%d/%m/%Y", tb.died) ..
    (tb.caretaker and (L(" · cuidador: ") .. nm(tb.caretaker)) or "") ..
    (tb.scars and tb.scars > 0 and (" · " .. plural(tb.scars, "cicatriz", "cicatrices")) or "")))
  if tb.persona and ns.PERSONAS[tb.persona] then add(out, c("muted", L("Fue ") .. ns.PERSONAS[tb.persona].name .. L(" hasta el final."))) end
  if pending then add(out, c("purple", L("Epitafio en votación...")))
  else add(out, c("purple", "\"" .. (tb.epitaph or "") .. "\"")) end
  gap(out)
end

local function tabCementerio(S, out)
  header(out, L("Cementerio"))
  if S.epi then tombRows(out, S.epi.tomb, true) end
  for i = #S.cemetery, 1, -1 do tombRows(out, S.cemetery[i], false) end
  if not S.epi and #S.cemetery == 0 then add(out, c("muted", L("El cementerio está vacío. Que siga así..."))) end
end

local function tabAlbum(S, out)
  header(out, L("Álbum"))
  for i = #S.album, 1, -1 do
    local e = S.album[i]
    add(out, c("muted", date("%d/%m %H:%M", e.t)) .. "   " .. e.x)
  end
end

-------------------------------------------------------------------------
-- Wowdle: cuadricula de letras y teclado en pantalla
-------------------------------------------------------------------------
UI.WORDLE_H = 342
local wpanel
local wTyped = ""
local WCOL = { g = { 0.25, 0.62, 0.32 }, y = { 0.80, 0.66, 0.18 }, x = { 0.22, 0.23, 0.27 } }
local KB = { "QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM" }

local function wordleInput() return inputs[1] and inputs[1].box end

local function paintWordle()
  if not wpanel then return end
  local w, word = ns.WordleState()
  if not w then return end
  local WL = #word
  local size, gap = 36, 4
  local x0 = -((WL * (size + gap)) - gap) / 2
  for r = 1, ns.WOWDLE_TRIES do
    local g = w.guesses[r]
    local cols = g and ns.WordleColors(g, word)
    local typing = (not g) and (r == #w.guesses + 1) and not w.done
    for i = 1, 8 do
      local t = wpanel.tiles[r][i]
      if i > WL then t:Hide() else
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", wpanel, "TOP", x0 + (i - 1) * (size + gap), -8 - (r - 1) * (size + gap))
        local letter = g and string.sub(g, i, i) or (typing and string.sub(wTyped, i, i)) or ""
        t.txt:SetText(letter)
        if cols then
          local c = WCOL[cols[i]]
          t:SetBackdropColor(c[1], c[2], c[3], 1); t:SetBackdropBorderColor(c[1], c[2], c[3], 1)
        else
          t:SetBackdropColor(T.bg[1], T.bg[2], T.bg[3], 1)
          if letter ~= "" then t:SetBackdropBorderColor(T.muted[1], T.muted[2], T.muted[3], 1)
          else t:SetBackdropBorderColor(T.border[1], T.border[2], T.border[3], 1) end
        end
        t:Show()
      end
    end
  end
  local keys = ns.WordleKeys()
  for l, b in pairs(wpanel.keys) do
    local st = keys[l]
    local c = st and WCOL[st] or { 0.30, 0.31, 0.36 }
    b:SetBackdropColor(c[1], c[2], c[3], 1)
    b.kind = { bg = { c[1], c[2], c[3], 1 }, hover = { c[1] + 0.1, c[2] + 0.1, c[3] + 0.1, 1 }, text = { 1, 1, 1 } }
  end
end
UI.PaintWordle = paintWordle

local function typeKey(k)
  local box = wordleInput()
  local w, word = ns.WordleState()
  if not box or not w or w.done then return end
  local cur = ns.WordleNorm(box:GetText() or "")
  if k == "DEL" then cur = string.sub(cur, 1, #cur - 1)
  elseif k == "OK" then
    if box.fn then box.fn(cur) end
    return
  elseif #cur < #word then cur = cur .. k end
  box:SetText(cur)
end

local function createWordle()
  wpanel = CreateFrame("Frame", nil, win.content)
  wpanel:SetHeight(UI.WORDLE_H)
  wpanel.tiles = {}
  for r = 1, ns.WOWDLE_TRIES do
    wpanel.tiles[r] = {}
    for i = 1, 8 do
      local t = CreateFrame("Frame", nil, wpanel, "BackdropTemplate")
      t:SetSize(36, 36)
      flat(t, T.bg, T.border)
      t.txt = font(t, "GameFontNormalLarge", T.text)
      t.txt:SetPoint("CENTER", t, "CENTER", 0, 0)
      t.txt:SetJustifyH("CENTER")
      wpanel.tiles[r][i] = t
    end
  end
  wpanel.keys = {}
  local ky = -8 - ns.WOWDLE_TRIES * 40 - 6
  for row, letters in ipairs(KB) do
    local n = #letters + ((row == 3) and 2 or 0)
    local width = n * 31 + ((row == 3) and 40 or 0)
    local x = -width / 2
    if row == 3 then
      local del = button(wpanel, 50, 24, L("BORRAR"), "ghost", function() typeKey("DEL") end)
      del:SetPoint("TOPLEFT", wpanel, "TOP", x, ky - (row - 1) * 27)
      x = x + 54
    end
    for i = 1, #letters do
      local l = string.sub(letters, i, i)
      local b = button(wpanel, 28, 24, l, "ghost", function() typeKey(l) end)
      b:SetPoint("TOPLEFT", wpanel, "TOP", x, ky - (row - 1) * 27)
      wpanel.keys[l] = b
      x = x + 31
    end
    if row == 3 then
      local ok = button(wpanel, 60, 24, L("ENVIAR"), "primary", function() typeKey("OK") end)
      ok:SetPoint("TOPLEFT", wpanel, "TOP", x + 4, ky - (row - 1) * 27)
    end
  end
end

---------------------------------------------------------------------------
-- Deslizador del intervalo del anuncio y ventanita de aviso
---------------------------------------------------------------------------
local rpanel
local function createRecruitSlider()
  rpanel = CreateFrame("Frame", nil, win.content, "BackdropTemplate")
  rpanel:SetHeight(UI.RECRUIT_H)
  flat(rpanel, T.panel2, T.border)
  rpanel.label = font(rpanel, "GameFontHighlight", T.text)
  rpanel.label:SetPoint("TOPLEFT", rpanel, "TOPLEFT", 12, -10)
  local sl = CreateFrame("Slider", nil, rpanel, "BackdropTemplate")
  sl:SetOrientation("HORIZONTAL")
  sl:SetHeight(14)
  sl:SetPoint("TOPLEFT", rpanel, "TOPLEFT", 12, -32)
  sl:SetPoint("RIGHT", rpanel, "RIGHT", -60, 0)
  flat(sl, T.panel, T.border)
  sl:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
  sl:SetMinMaxValues(ns.RECRUIT_MIN, ns.RECRUIT_MAX)
  sl:SetValueStep(1)
  if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
  rpanel.min = font(rpanel, "GameFontHighlightSmall", T.muted)
  rpanel.min:SetPoint("TOPLEFT", sl, "BOTTOMLEFT", 0, -1)
  rpanel.max = font(rpanel, "GameFontHighlightSmall", T.muted)
  rpanel.max:SetPoint("LEFT", sl, "RIGHT", 8, 0)
  rpanel.max:SetText("1 h")
  sl:SetScript("OnValueChanged", function(_, v)
    v = math.floor((v or ns.RECRUIT_EVERY) + 0.5)
    local cfg = ns.RecruitCfg()
    cfg.every = math.max(ns.RECRUIT_MIN, math.min(ns.RECRUIT_MAX, v))
    rpanel.label:SetText(L("Avisarme cada ") .. c("accent", cfg.every .. L(" minutos")) .. c("muted", L("  (de 3 min a 1 h)")))
  end)
  rpanel.slider = sl
end

function UI.ShowRecruitSlider(top)
  if not rpanel then createRecruitSlider() end
  rpanel:ClearAllPoints()
  rpanel:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  rpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  local cfg = ns.RecruitCfg()
  rpanel.slider:SetValue(cfg.every)
  rpanel.label:SetText(L("Avisarme cada ") .. c("accent", cfg.every .. L(" minutos")) .. c("muted", L("  (de 3 min a 1 h)")))
  rpanel:Show()
end
function UI.HideRecruitSlider() if rpanel then rpanel:Hide() end end
UI.RecruitSliderSet = function(v) if rpanel then rpanel.slider:GetScript("OnValueChanged")(rpanel.slider, v) end end

local rpop
local function createRecruitPopup()
  rpop = CreateFrame("Frame", "MascotaGuildRecluta", UIParent, "BackdropTemplate")
  rpop:SetSize(380, 150)
  rpop:SetPoint("TOP", UIParent, "TOP", 0, -180)
  rpop:SetFrameStrata("DIALOG")
  flat(rpop, T.panel, T.border)
  rpop.title = font(rpop, "GameFontNormal", T.accent)
  rpop.title:SetPoint("TOP", rpop, "TOP", 0, -12)
  rpop.title:SetText(L("Toca anunciar el reclutamiento"))
  rpop.msg = font(rpop, "GameFontHighlightSmall", T.text)
  rpop.msg:SetPoint("TOPLEFT", rpop, "TOPLEFT", 14, -34)
  rpop.msg:SetPoint("TOPRIGHT", rpop, "TOPRIGHT", -14, -34)
  rpop.msg:SetWordWrap(true)
  local send = button(rpop, 140, 28, L("Enviar anuncio"), "primary", function()
    local ok, res = ns.RecruitSend()
    ns.Print(ok and (L("Anuncio enviado a ") .. res .. ".") or res)
    rpop:Hide()
  end)
  send:SetPoint("BOTTOMLEFT", rpop, "BOTTOMLEFT", 14, 12)
  local skip = button(rpop, 100, 28, L("Ahora no"), "ghost", function()
    ns.RecruitCfg().last = GetServerTime() -- el siguiente, dentro del intervalo
    rpop:Hide()
  end)
  skip:SetPoint("LEFT", send, "RIGHT", 8, 0)
  local off = button(rpop, 92, 28, L("Desactivar"), "danger", function()
    ns.RecruitCfg().on = false
    rpop:Hide()
    ns.Print(L("Anuncio de reclutamiento desactivado (puedes volver a activarlo en Guild > Reclutar)."))
  end)
  off:SetPoint("LEFT", skip, "RIGHT", 8, 0)
  rpop.send = send
end

function UI.RecruitTick()
  local cfg = ns.RecruitCfg()
  if not cfg.on or ns.RecruitDue() > 0 then return end
  if rpop and rpop:IsShown() then return end
  if InCombatLockdown() or UI.InRaid() then return end
  local ok, inInst = pcall(IsInInstance)
  if ok and inInst then return end
  if not rpop then createRecruitPopup() end
  local ch = ns.RecruitChannel()
  rpop.msg:SetText(c("muted", L("Canal: ") .. (ch and ch.name or L("ninguno")) .. "\n") .. cfg.msg)
  rpop:Show()
  sfx("coin")
end
UI.RecruitPopup = function() return rpop end

---------------------------------------------------------------------------
-- Ficha de personaje: iconos del equipo con su calidad y tooltip
---------------------------------------------------------------------------
local fpanel
local function hexRGB(h)
  return tonumber(string.sub(h, 3, 4), 16) / 255, tonumber(string.sub(h, 5, 6), 16) / 255, tonumber(string.sub(h, 7, 8), 16) / 255
end

local function createFicha()
  fpanel = CreateFrame("Frame", nil, win.content, "BackdropTemplate")
  fpanel:SetHeight(UI.FICHA_H)
  flat(fpanel, T.panel2, T.border)
  fpanel.title = font(fpanel, "GameFontNormal", T.text)
  fpanel.title:SetPoint("TOPLEFT", fpanel, "TOPLEFT", 12, -10)
  fpanel.sub = font(fpanel, "GameFontHighlightSmall", T.muted)
  fpanel.sub:SetPoint("LEFT", fpanel.title, "RIGHT", 10, 0)
  fpanel.slots = {}
  local size, gapx = 36, 6
  for i = 1, #ns.GEAR_SLOTS do
    local b = CreateFrame("Button", nil, fpanel, "BackdropTemplate")
    b:SetSize(size, size)
    local row = (i <= 9) and 0 or 1
    local col = (i <= 9) and (i - 1) or (i - 10)
    b:SetPoint("TOPLEFT", fpanel, "TOPLEFT", 12 + col * (size + gapx), -34 - row * (size + gapx))
    flat(b, T.panel, T.border)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    b.lvl = font(b, "GameFontHighlightSmall", T.text)
    b.lvl:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    b:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      local it = self.item
      if it and it.id > 0 then
        local ok = false
        if GameTooltip.SetItemByID then ok = pcall(GameTooltip.SetItemByID, GameTooltip, it.id) end
        if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. it.id) end
      else
        GameTooltip:SetText((self.slotName or L("Hueco")) .. L(": vacío"))
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    fpanel.slots[i] = b
  end
end

function UI.ShowFicha(top, c)
  local S = ns.S
  if not S then return end
  if not fpanel then createFicha() end
  fpanel:ClearAllPoints()
  fpanel:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  fpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  local e = S.roster and S.roster[c]
  local inf = ns.rosterInfo and ns.rosterInfo[c]
  local cls = (e and e.class) or (inf and inf.class)
  local lvl = (e and e.lvl) or (inf and inf.level)
  fpanel.title:SetText(classColor(cls, charName(S, c)))
  local gs = gearOf(S, c)
  local avg = ns.GearAvg(gs)
  fpanel.sub:SetText((cls and className(cls) or "") .. (lvl and (L("  ·  nivel ") .. lvl) or "") .. (avg and (L("  ·  nivel medio de equipo ") .. avg) or "") ..
    (S.gear and S.gear[c] and (L("  ·  visto el ") .. date("%d/%m", S.gear[c].t)) or ""))
  local items = ns.ParseGear(gs)
  for i, b in ipairs(fpanel.slots) do
    local it = items[i] or { id = 0, q = 1, il = 0 }
    b.item, b.slotName = it, ns.SLOT_NAMES[ns.GEAR_SLOTS[i]]
    if it.id > 0 then
      b.icon:SetTexture(ItemIcon(it.id)); b.icon:SetAlpha(1)
      local r, g, bl = hexRGB(ns.QUALITY_COLORS[it.q] or "ffffffff")
      b:SetBackdropBorderColor(r, g, bl, 1)
      b.lvl:SetText(it.il > 0 and it.il or "")
    else
      b.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot"); b.icon:SetAlpha(0.4)
      b:SetBackdropBorderColor(T.border[1], T.border[2], T.border[3], 1)
      b.lvl:SetText("")
    end
  end
  fpanel:Show()
end

function UI.HideFicha() if fpanel then fpanel:Hide() end end
function UI.FichaChar() return fichaChar end

---------------------------------------------------------------------------
-- Recetas de una persona: cuadricula de iconos; al pasar el raton sale la receta (objeto y materiales)
---------------------------------------------------------------------------
do
  local rpanel
  local ICON, ROWH, CELLGAP = 26, 30, 6
  local itemCache = {} -- id de objeto -> { icon, name, link, lvl } (solo cuando el juego ya sabe su nombre)

  -- datos del objeto que fabrica la receta: icono (siempre), nombre y nivel (cuando el juego ya lo tiene en cache)
  local function itemData(id)
    if not id then return nil end
    local c0 = itemCache[id]
    if c0 then return c0 end
    local icon
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end -- pide los datos al juego
    if C_Item and C_Item.GetItemIconByID then local ok, v = pcall(C_Item.GetItemIconByID, id); if ok then icon = v end end
    if not icon and type(GetItemIcon) == "function" then local ok, v = pcall(GetItemIcon, id); if ok then icon = v end end
    if not icon and type(GetItemInfoInstant) == "function" then local ok, _, _, _, _, ic = pcall(GetItemInfoInstant, id); if ok then icon = ic end end
    local d = { icon = icon }
    if type(GetItemInfo) == "function" then
      local ok, n, link, _, _, minLvl = pcall(GetItemInfo, id)
      if ok and n then d.name, d.link, d.lvl = n, link, tonumber(minLvl); itemCache[id] = d end
    end
    return d
  end

  -- el icono de "no se sabe" que da el juego (el logo de WoW o la interrogacion) no vale como icono real
  local function isPlaceholder(tex)
    if not tex then return true end
    if tex == 134400 or tex == 136235 then return true end
    return type(tex) == "string" and (string.find(string.lower(tex), "questionmark", 1, true) or string.find(string.lower(tex), "icons\\temp", 1, true)) and true or false
  end
  local function spellIcon(id, orNil)
    local tex
    if C_Spell and C_Spell.GetSpellTexture then local ok, v = pcall(C_Spell.GetSpellTexture, id); if ok then tex = v end end
    if not tex and type(GetSpellTexture) == "function" then local ok, v = pcall(GetSpellTexture, id); if ok then tex = v end end
    if orNil then return (not isPlaceholder(tex)) and tex or nil end
    return tex or "Interface\\Icons\\INV_Misc_QuestionMark"
  end
  -- enlace de la receta para el chat: |Henchant:id| es el que usa el cliente clasico
  local function recipeLink(id, name)
    return "|cffffd000|Henchant:" .. id .. "|h[" .. name .. "]|h|r"
  end

  local function showTip(self)
    if not GameTooltip or not self.rid then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "enchant:" .. self.rid)
    if not ok or (GameTooltip.NumLines and GameTooltip:NumLines() == 0) then
      ok = GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, self.rid)
      if not ok or (GameTooltip.NumLines and GameTooltip:NumLines() == 0) then
        pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. self.rid)
      end
    end
    -- si el juego no sabe enseñar la receta, se enseña el objeto que fabrica
    if GameTooltip.NumLines and GameTooltip:NumLines() == 0 then
      if self.ritem then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.ritem) end
    end
    if GameTooltip.NumLines and GameTooltip:NumLines() == 0 then GameTooltip:SetText(self.rname or "?") end
    GameTooltip:Show()
  end

  local function makeSlot(i)
    local b = CreateFrame("Button", nil, rpanel, "BackdropTemplate")
    b:SetHeight(ROWH - 2)
    flat(b, T.panel, T.border)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ICON, ICON)
    b.icon:SetPoint("LEFT", b, "LEFT", 3, 0)
    b.label = font(b, "GameFontHighlightSmall", T.text)
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.label:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    if b.label.SetJustifyH then b.label:SetJustifyH("LEFT") end
    if b.label.SetWordWrap then b.label:SetWordWrap(false) end
    b:SetScript("OnEnter", showTip)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    -- Mayus + clic pone la receta en el chat
    b:SetScript("OnClick", function(self)
      if self.rid and IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then
        pcall(ChatEdit_InsertLink, recipeLink(self.rid, self.rname or "?"))
      end
    end)
    rpanel.slots[i] = b
    return b
  end

  -- devuelve el alto del panel
  function UI.ShowRecipes(top, rv)
    local S = ns.S
    local e = S and S.rcp and S.rcp[rv.c] and S.rcp[rv.c][rv.code]
    if not e then UI.HideRecipes(); return 0 end
    if not rpanel then
      rpanel = CreateFrame("Frame", nil, win.child, "BackdropTemplate") -- dentro del desplazamiento: con muchas recetas se baja con la rueda
      flat(rpanel, T.panel2, T.border)
      rpanel.title = font(rpanel, "GameFontNormal", T.text)
      rpanel.title:SetPoint("TOPLEFT", rpanel, "TOPLEFT", 12, -10)
      rpanel.sub = font(rpanel, "GameFontHighlightSmall", T.muted)
      rpanel.sub:SetPoint("LEFT", rpanel.title, "RIGHT", 10, 0)
      rpanel.slots = {}
    end
    local list = {}
    local ids, imap = ns.ParseRecipes(e.s)
    -- el objeto que fabrica cada receta lo manda cada cliente en su lista y a veces a uno le falta: se completa
    -- con lo que mandaron los demas (si hay varios, el de menor numero, para que salga igual siempre)
    local known = {}
    UI.rcpParsed = UI.rcpParsed or {}
    for _, byCode in pairs(S.rcp or {}) do
      for _, e2 in pairs(byCode) do
        local pe = UI.rcpParsed[e2.s]
        if not pe then
          local a2, b2 = ns.ParseRecipes(e2.s)
          pe = { a2, b2 }
          UI.rcpParsed[e2.s] = pe
        end
        for rid, it in pairs(pe[2]) do
          if it > 0 and (not known[rid] or it < known[rid]) then known[rid] = it end
        end
      end
    end
    for _, id in ipairs(ids) do if not (imap[id] and imap[id] > 0) and known[id] then imap[id] = known[id] end end
    for _, id in ipairs(ids) do
      local nm = ns.RecipeName(id, imap[id])
      if not profFilter or string.find(string.lower(nm), profFilter, 1, true) then list[#list + 1] = { id = id, item = imap[id], name = nm } end
    end
    table.sort(list, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
    rpanel.list = {}
    for i, it in ipairs(list) do rpanel.list[i] = it.name end
    rpanel.title:SetText(c("white", charName(S, rv.c)))
    rpanel.sub:SetText(L(ns.RECIPE_PROFS[rv.code]) .. "  ·  " .. #list .. L(" recetas") ..
      (profFilter and L("  (filtradas por la búsqueda)") or "") .. L("  ·  pasa el ratón por una receta"))
    local w = (win.content.GetWidth and win.content:GetWidth()) or 540
    if w < 200 then w = 540 end
    local inner = w - 22 - 24
    local cols = math.max(1, math.floor(inner / 230))
    local cellW = math.floor((inner - (cols - 1) * CELLGAP) / cols)
    local rows = math.max(1, math.ceil(#list / cols))
    local h = 36 + rows * ROWH + 6
    rpanel:ClearAllPoints()
    rpanel:SetPoint("TOPLEFT", win.child, "TOPLEFT", 0, top)
    rpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
    rpanel:SetHeight(h)
    local key = rv.c .. ":" .. rv.code
    if rpanel.key ~= key then rpanel.key, rpanel.tries = key, 0 end
    local pending = false
    for i, it in ipairs(list) do
      local b = rpanel.slots[i] or makeSlot(i)
      local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
      b:ClearAllPoints()
      b:SetWidth(cellW)
      b:SetPoint("TOPLEFT", rpanel, "TOPLEFT", 12 + col * (cellW + CELLGAP), -34 - row * ROWH)
      b.rid, b.rname = it.id, it.name
      b.ritem = it.item
      local d = itemData(it.item)
      if d and not d.name then pending = true end
      -- el icono del objeto si el juego ya lo da de verdad; si no, el del hechizo de la receta (suele ser el mismo)
      local ico = d and d.icon
      if isPlaceholder(ico) then ico = spellIcon(it.id, true) or ico end
      b.icon:SetTexture(ico or spellIcon(it.id))
      b.label:SetText(it.name)
      b:Show()
    end
    for i = #list + 1, #rpanel.slots do rpanel.slots[i].rid = nil; rpanel.slots[i]:Hide() end
    rpanel:Show()
    -- el juego tarda un momento en dar el nombre y el nivel de los objetos que no conoce: se repinta unas veces
    if pending and (rpanel.tries or 0) < 4 and C_Timer then
      rpanel.tries = (rpanel.tries or 0) + 1
      C_Timer.After(1.5, function() if UI.recipeView then UI.RefreshWindow() end end)
    end
    return h
  end

  function UI.HideRecipes() if rpanel then rpanel:Hide() end end
  function UI.RecipeList() return rpanel and rpanel:IsShown() and rpanel.list or nil end
end

---------------------------------------------------------------------------
-- Combate contra un jefe: escenario con barras y botones de accion
---------------------------------------------------------------------------
UI.BOSS_H = 196
local bpanel

local function setIcon(tex, path)
  local ok = pcall(tex.SetTexture, tex, path)
  if not ok or (tex.GetTexture and not tex:GetTexture()) then tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end
end

local function paintBoss()
  if not bpanel then return end
  local S = ns.S
  local b = S and S.boss
  if not b or b.state == "vote" then return end
  local def = ns.BOSSES[b.key]
  local turn, left = ns.BossTurnNow()
  bpanel.petName:SetText(petName(S))
  bpanel.bossName:SetText(def.name)
  UI.ApplyLook(bpanel.petIcon, S, S.status)
  setIcon(bpanel.bossIcon, def.icon)
  local php = (b.state == "fight") and b.php or 100
  local bhp = (b.state == "fight") and b.bhp or 100
  bpanel.petBar:SetValue(php); bpanel.petHp:SetText(floor(php + 0.5) .. "%")
  bpanel.bossBar:SetValue(bhp); bpanel.bossHp:SetText(floor(bhp + 0.5) .. "%")
  if b.state == "prep" then
    bpanel.turn:SetText(L("Empieza en ") .. ns.FmtTime(max(0, b.start - GetServerTime())))
    bpanel.warn:SetText(c("muted", L("Avisad a la guild: cuantos más, más fácil.")))
  else
    local tshow = min(C.BOSS_TURNS, turn or 1)
    bpanel.turn:SetText(L("Turno ") .. tshow .. "/" .. C.BOSS_TURNS .. "   ·   " .. max(0, floor(left or 0)) .. " s")
    if b.heavy then bpanel.warn:SetText(c("red", def.name .. L(" prepara ") .. def.big .. L(" ¡Defended!")))
    else bpanel.warn:SetText(c("muted", def.name .. L(" prepara ") .. def.hit .. ".")) end
  end
  local mine = ns.MyBossAct()
  for _, key in ipairs(ns.BOSS_ACTION_ORDER) do
    local btn = bpanel.btns[key]
    btn:SetKind(mine == key and "primary" or (key == "def" and b.heavy) and "danger" or "ghost")
  end
  local l = b.log and b.log[#b.log]
  if l then
    bpanel.last:SetText(c("muted", L("Turno ") .. l.turn .. ": ") .. l.n .. (l.n == 1 and L(" persona") or L(" personas")) ..
      c("muted", " (" .. l.atk .. L(" atacan, ") .. l.cur .. L(" curan, ") .. l.def .. L(" defienden, ") .. l.ani .. L(" animan)")) ..
      "  ·  " .. c("green", "-" .. floor(l.dmg + 0.5) .. L("% al jefe")) .. "  ·  " .. c("red", "-" .. floor(l.hit + 0.5) .. L(" a ") .. petName(S)) ..
      (l.heal > 0 and ("  ·  " .. c("green", "+" .. floor(l.heal + 0.5) .. L(" curación"))) or ""))
  else
    bpanel.last:SetText(c("muted", L("Elige una acción por turno. Si nadie hace nada, ella pega sola (y flojito).")))
  end
  bpanel.paintedTurn = turn
end
UI.PaintBoss = paintBoss

local function createBoss()
  bpanel = CreateFrame("Frame", nil, win.content, "BackdropTemplate")
  bpanel:SetHeight(UI.BOSS_H)
  flat(bpanel, T.panel2, T.border)
  local function side(isBoss)
    local icon = roundIcon(bpanel, 56)
    if isBoss then icon:SetPoint("TOPRIGHT", bpanel, "TOPRIGHT", -16, -14) else icon:SetPoint("TOPLEFT", bpanel, "TOPLEFT", 16, -14) end
    local name = font(bpanel, "GameFontNormal", isBoss and T.red or T.green)
    local barW = 140
    local sb = bar(bpanel, barW, 14, isBoss and T.red or T.green)
    -- la vida va dentro de la barra: asi nunca se junta con la del otro en el centro
    local hp = font(sb, "GameFontHighlightSmall", T.text)
    hp:SetPoint("CENTER", sb, "CENTER", 0, 0)
    hp:SetJustifyH("CENTER")
    if hp.SetDrawLayer then hp:SetDrawLayer("OVERLAY", 7) end
    if isBoss then
      name:SetPoint("TOPRIGHT", icon, "TOPLEFT", -10, -6); name:SetJustifyH("RIGHT")
      sb:SetPoint("TOPRIGHT", name, "BOTTOMRIGHT", 0, -8)
    else
      name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -6)
      sb:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -8)
    end
    return icon, name, sb, hp
  end
  bpanel.petIcon, bpanel.petName, bpanel.petBar, bpanel.petHp = side(false)
  bpanel.bossIcon, bpanel.bossName, bpanel.bossBar, bpanel.bossHp = side(true)
  bpanel.vs = font(bpanel, "GameFontNormalLarge", T.accent)
  bpanel.vs:SetPoint("TOP", bpanel, "TOP", 0, -18); bpanel.vs:SetText("VS"); bpanel.vs:SetJustifyH("CENTER")
  -- el turno, debajo de las barras (no entre ellas)
  bpanel.turn = font(bpanel, "GameFontHighlight", T.text)
  bpanel.turn:SetPoint("TOP", bpanel, "TOP", 0, -66); bpanel.turn:SetJustifyH("CENTER")
  bpanel.warn = font(bpanel, "GameFontHighlight", T.text)
  bpanel.warn:SetPoint("TOP", bpanel, "TOP", 0, -88); bpanel.warn:SetJustifyH("CENTER")
  bpanel.btns = {}
  local bw, gapx = 104, 8
  local x0 = -((4 * bw + 3 * gapx) / 2)
  for i, key in ipairs(ns.BOSS_ACTION_ORDER) do
    local a = ns.BOSS_ACTIONS[key]
    local btn = button(bpanel, bw, 30, a.name, "ghost", function()
      local ok, err = ns.BossAction(key)
      if not ok then ns.Print(err) end
      paintBoss()
    end)
    btn:SetPoint("TOPLEFT", bpanel, "TOP", x0 + (i - 1) * (bw + gapx), -112)
    btn:SetScript("OnEnter", function(self)
      local k = self.kind; self:SetBackdropColor(k.hover[1], k.hover[2], k.hover[3], 1)
      if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(a.name); GameTooltip:AddLine(a.desc, 1, 1, 1); GameTooltip:Show() end
    end)
    btn:SetScript("OnLeave", function(self) local k = self.kind; self:SetBackdropColor(k.bg[1], k.bg[2], k.bg[3], 1); if GameTooltip then GameTooltip:Hide() end end)
    bpanel.btns[key] = btn
  end
  bpanel.last = font(bpanel, "GameFontHighlightSmall", T.text)
  bpanel.last:SetPoint("BOTTOMLEFT", bpanel, "BOTTOMLEFT", 14, 14)
  bpanel.last:SetPoint("BOTTOMRIGHT", bpanel, "BOTTOMRIGHT", -14, 14)
  bpanel.last:SetWordWrap(true)
  local acc = 0
  bpanel:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc < 0.25 then return end
    acc = 0
    paintBoss()
  end)
end

function UI.ShowBoss(top)
  if not bpanel then createBoss() end
  bpanel:ClearAllPoints()
  bpanel:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  bpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  paintBoss()
  bpanel:Show()
end

function UI.HideBoss()
  if bpanel then bpanel:Hide() end
end

function UI.ShowWordle(top)
  if not wpanel then createWordle() end
  wpanel:ClearAllPoints()
  wpanel:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  wpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  paintWordle()
  wpanel:Show()
end

function UI.HideWordle()
  if wpanel then wpanel:Hide() end
end

---------------------------------------------------------------------------
-- Grindr: foto de un NPC, nombre inventado, edad y descripcion; like (derecha) o nope (izquierda)
---------------------------------------------------------------------------
UI.GRINDR_H = 330
do -- (en un bloque aparte: UI.lua esta cerca del limite de 200 variables locales)
local gpanel
local gMode = "daily"
local gFb -- ultimo comentario { ok, key, seed, i }

local function grindrWho()
  local g = ns.GrindrState()
  if not g then return end
  if gMode == "inf" and ns.GrindrInf() then
    local p, crit, idx = ns.GrindrInfCurrent()
    return p, crit, idx, g, true
  end
  if g.done then return nil, g.crit, nil, g, false end
  return ns.GrindrProfile(g.seed, g.crit, g.i), g.crit, g.i, g, false
end

local function paintGrindr()
  if not gpanel then return end
  local p, crit, idx, g, inf = grindrWho()
  if not g then return end
  local critTxt = ""
  if crit then
    local what, age = ns.GrindrCriterionParts(crit)
    critTxt = (inf and L("Ahora buscas: ") or L("Hoy buscas: ")) .. c("accent", L(what)) .. (age and (" " .. c("accent", L(age))) or "")
  end
  gpanel.crit:SetText(ns.TS(critTxt))
  local last = (inf and ns.GrindrInf() and ns.GrindrInf().last) or gFb
  if p then
    gpanel.mf:Show()
    local ok = pcall(gpanel.model.SetDisplayInfo, gpanel.model, p.photo)
    if ok then
      if gpanel.model.SetPortraitZoom then pcall(gpanel.model.SetPortraitZoom, gpanel.model, 1) end
      if gpanel.model.SetRotation then pcall(gpanel.model.SetRotation, gpanel.model, 0) end
      if gpanel.model.SetAnimation then pcall(gpanel.model.SetAnimation, gpanel.model, 0) end
    end
    gpanel.name:SetText(p.name)
    gpanel.sub:SetText(c("muted", L("Soy: ")) .. L(p.decl == "M" and "hombre" or "mujer") .. c("muted", "   -   ") .. p.age .. L(" años"))
    gpanel.bio:SetText(L(p.bio))
    gpanel.nope:Show(); gpanel.like:Show()
    if inf then
      local st = ns.GrindrInf()
      gpanel.prog:SetText(c("muted", L("Modo infinito (sin fichas)   Aciertos: ")) .. st.ok .. "/" .. st.n .. c("muted", L("   Racha: ")) .. st.streak .. c("muted", L("   Mejor: ")) .. st.best)
    else
      gpanel.prog:SetText(c("muted", L("Perfil ")) .. idx .. "/" .. ns.GRINDR_N .. c("muted", L("   Aciertos: ")) .. g.score)
    end
    gpanel.toggle:SetText(inf and L("Volver al diario") or L("Modo infinito"))
  else
    gpanel.mf:Hide()
    gpanel.nope:Hide(); gpanel.like:Hide()
    gpanel.name:SetText(c("accent", L("Baraja de hoy terminada")))
    gpanel.sub:SetText(g.score .. "/" .. ns.GRINDR_N .. c("muted", L("   -   fichas: ")) .. ns.GrindrChips(g.score))
    gpanel.bio:SetText(L("Mañana, otra baraja con otros perfiles. Mientras tanto, puedes seguir en el modo infinito (sin fichas)."))
    gpanel.prog:SetText("")
    gpanel.toggle:SetText(L("Modo infinito"))
  end
  if last and last.key then
    gpanel.fb:SetText(c(last.ok and "green" or "red", ns.TS(L(ns.GrindrFeedback(last.key, last.seed, last.i)))))
  else
    gpanel.fb:SetText(c("muted", L("Like si encaja con lo que buscas. Nope si no. Ojo con los catfish: si la foto y lo que dice el perfil no cuadran, nope.")))
  end
end

local function grindrSwipe(like)
  local ok, res, key
  if gMode == "inf" and ns.GrindrInf() then
    ok, res, key = ns.GrindrInfSwipe(like)
  else
    ok, res, key = ns.GrindrSwipe(like)
    if not ok then ns.Print(res); return end
    local g = ns.GrindrState()
    gFb = { ok = res, key = key, seed = g.last and g.last.seed or g.seed, i = g.last and g.last.i or 1 }
    if g.done then
      ns.Print(L("Grindr de hoy: ") .. g.score .. "/" .. ns.GRINDR_N .. L(" (+") .. ns.GrindrChips(g.score) .. L(" fichas)."))
      if g.score >= ns.GRINDR_N then UI.Bounce() end
    end
  end
  sfx(res and "coin" or "lose")
  UI.RefreshWindow()
end

local function createGrindr()
  gpanel = CreateFrame("Frame", nil, win.content, "BackdropTemplate")
  gpanel:SetHeight(UI.GRINDR_H)
  flat(gpanel, T.panel2, T.border)
  gpanel.crit = font(gpanel, "GameFontNormal", T.text)
  gpanel.crit:SetPoint("TOPLEFT", gpanel, "TOPLEFT", 12, -10)
  gpanel.crit:SetPoint("RIGHT", gpanel, "RIGHT", -12, 0)
  gpanel.crit:SetJustifyH("LEFT")
  gpanel.mf = CreateFrame("Frame", nil, gpanel, "BackdropTemplate")
  gpanel.mf:SetSize(192, 232)
  gpanel.mf:SetPoint("TOPLEFT", gpanel, "TOPLEFT", 12, -34)
  flat(gpanel.mf, T.bg, T.border)
  gpanel.model = CreateFrame("PlayerModel", nil, gpanel.mf)
  gpanel.model:SetPoint("TOPLEFT", gpanel.mf, "TOPLEFT", 2, -2)
  gpanel.model:SetPoint("BOTTOMRIGHT", gpanel.mf, "BOTTOMRIGHT", -2, 2)
  gpanel.name = font(gpanel, "GameFontNormalLarge", T.text)
  gpanel.name:SetPoint("TOPLEFT", gpanel.mf, "TOPRIGHT", 16, -4)
  gpanel.name:SetPoint("RIGHT", gpanel, "RIGHT", -12, 0)
  gpanel.name:SetJustifyH("LEFT")
  gpanel.sub = font(gpanel, "GameFontHighlight", T.text)
  gpanel.sub:SetPoint("TOPLEFT", gpanel.name, "BOTTOMLEFT", 0, -6)
  gpanel.sub:SetJustifyH("LEFT")
  gpanel.bio = font(gpanel, "GameFontHighlight", T.text)
  gpanel.bio:SetPoint("TOPLEFT", gpanel.sub, "BOTTOMLEFT", 0, -12)
  gpanel.bio:SetPoint("RIGHT", gpanel, "RIGHT", -12, 0)
  gpanel.bio:SetJustifyH("LEFT"); gpanel.bio:SetWordWrap(true); gpanel.bio:SetHeight(76)
  gpanel.bio:SetJustifyV("TOP")
  gpanel.fb = font(gpanel, "GameFontHighlight", T.text)
  gpanel.fb:SetPoint("TOPLEFT", gpanel.bio, "BOTTOMLEFT", 0, -10)
  gpanel.fb:SetPoint("RIGHT", gpanel, "RIGHT", -12, 0)
  gpanel.fb:SetJustifyH("LEFT"); gpanel.fb:SetWordWrap(true); gpanel.fb:SetHeight(48)
  gpanel.fb:SetJustifyV("TOP")
  gpanel.prog = font(gpanel, "GameFontHighlightSmall", T.muted)
  gpanel.prog:SetPoint("BOTTOMLEFT", gpanel.mf, "BOTTOMRIGHT", 16, 4)
  gpanel.nope = button(gpanel, 92, 30, "NOPE", "danger", function() grindrSwipe(false) end)
  gpanel.nope:SetPoint("TOPLEFT", gpanel.mf, "BOTTOMLEFT", 0, -8)
  gpanel.like = button(gpanel, 92, 30, "LIKE", "success", function() grindrSwipe(true) end)
  gpanel.like:SetPoint("TOPRIGHT", gpanel.mf, "BOTTOMRIGHT", 0, -8)
  gpanel.toggle = button(gpanel, 140, 26, L("Modo infinito"), "ghost", function()
    if gMode == "inf" then gMode = "daily"; ns.GrindrInfStop()
    else gMode = "inf"; ns.GrindrInfStart() end
    gFb = nil
    UI.RefreshWindow()
  end)
  gpanel.toggle:SetPoint("BOTTOMRIGHT", gpanel, "BOTTOMRIGHT", -12, 8)
end

function UI.ShowGrindr(top)
  if not gpanel then createGrindr() end
  gpanel:ClearAllPoints()
  gpanel:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  gpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  paintGrindr()
  gpanel:Show()
end
function UI.HideGrindr() if gpanel then gpanel:Hide() end end
end

do -- tarjetas de los juegos (pestana "Todos los juegos")
local hpanel
UI.HUB_H = 250
local CARDS = {
  { "jugar", "g_jugar", "Casino", "Fichas y mesas" },
  { "gemas", "g_gemas", "Gemas", "Tope diario 100" },
  { "huida", "g_huida", "La Huida", "Tope diario 100" },
  { "torneo", "g_torneo", "Torneo", "Premios de la guild" },
  { "fichas", "g_fichas", "Fichas y premio", "Tu cartera" },
  { "wowdle", "g_wowdle", "Wowdle", "Hasta 120 fichas" },
  { "grindr", "g_grindr", "Grindr", "Hasta 120 fichas" },
  { "cluewow", "g_cluewow", "ClueWoW", "Hasta 100 fichas" },
}
local function cardStatus(key)
  -- solo lee la simulacion compartida: no toca el estado local de los juegos
  local S, me = ns.S, ns.MyKey()
  if not S or not me then return "Abrir", "gray" end
  local day = ns.Sim.WordleDay(GetServerTime())
  if key == "cluewow" then
    local cu = S.clu and S.clu[day]
    local acc = cu and cu.acc and cu.acc[me]
    if acc then return ((cu.res and cu.res[me]) and "Resuelto" or "Fallado"), "green" end
    return "Disponible", "gold"
  elseif key == "grindr" then
    if S.grd and S.grd[day] and S.grd[day][me] ~= nil then return "Hecho hoy", "green" end
    return "Disponible", "gold"
  elseif key == "wowdle" then
    local fin = S.wdl and S.wdl[day] and S.wdl[day][me]
    if fin ~= nil then return (fin > 0 and "Resuelto" or "Fallado"), "green" end
    return "Disponible", "gold"
  end
  return "Abrir", "gray"
end
local function layoutHub(self)
  local w = ((self:GetWidth() or 540) - 24)
  local cw = math.max(110, floor((w - 30) / 4))
  for i, card in ipairs(self.cards) do
    local col, row = (i - 1) % 4, floor((i - 1) / 4)
    card:SetSize(cw, 104)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", self, "TOPLEFT", 12 + col * (cw + 10), -12 - row * 114)
  end
end
local function createHub()
  hpanel = CreateFrame("Frame", nil, win.content, "BackdropTemplate")
  hpanel:SetHeight(UI.HUB_H)
  flat(hpanel, T.panel, T.border)
  hpanel.cards = {}
  for i, def in ipairs(CARDS) do
    local card = CreateFrame("Button", nil, hpanel, "BackdropTemplate")
    flat(card, T.panel2, T.border)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(40, 40)
    card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -10)
    card.icon:SetTexture(RART_HUB .. def[2])
    card.title = font(card, "GameFontNormal", T.text)
    card.title:SetPoint("TOPLEFT", card.icon, "BOTTOMLEFT", 0, -6)
    card.title:SetText(L(def[3]))
    card.sub = font(card, "GameFontDisableSmall", T.muted)
    card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -2)
    card.sub:SetText(L(def[4]))
    card.pill = card:CreateTexture(nil, "ARTWORK")
    card.pill:SetSize(78, 20)
    card.pill:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -10)
    card.pt = font(card, "GameFontDisableSmall", T.text)
    card.pt:SetPoint("CENTER", card.pill, "CENTER", 0, 0)
    card:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 1) end)
    card:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(T.border[1], T.border[2], T.border[3], 1) end)
    card:SetScript("OnClick", function() ns.Sfx("click"); UI.OpenTab(def[1]) end)
    hpanel.cards[i] = card
  end
  hpanel:SetScript("OnSizeChanged", layoutHub)
end
local PILL = { gold = "pill_gold", green = "pill_green", gray = "pill_gray" }
local PCOL = { gold = T.accent, green = T.green, gray = T.muted }
function UI.ShowHub(top)
  if not hpanel then createHub() end
  hpanel:ClearAllPoints()
  hpanel:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  hpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  for i, def in ipairs(CARDS) do
    local card = hpanel.cards[i]
    local txt, kind = cardStatus(def[1])
    card.pill:SetTexture(RART_HUB .. PILL[kind])
    card.pt:SetText(L(txt))
    card.pt:SetTextColor(PCOL[kind][1], PCOL[kind][2], PCOL[kind][3])
  end
  layoutHub(hpanel)
  hpanel:Show()
end
function UI.HideHub() if hpanel then hpanel:Hide() end end
UI.CardStatus = cardStatus
end

do -- "Lo de hoy": fichas, juegos diarios y lo ultimo de la guild (arriba de Inicio)
local tpanel
UI.TODAY_H = 206
local ROWS = {
  { "cluewow", "g_cluewow", "ClueWoW" },
  { "grindr", "g_grindr", "Grindr" },
  { "wowdle", "g_wowdle", "Wowdle" },
  { "gemas", "g_gemas", "Gemas" },
  { "huida", "g_huida", "La Huida" },
}
local function todayUsed(S, me, key)
  local day = ns.Sim.DayIndex(GetServerTime())
  local t = (key == "gemas") and S.gemc or S.runc
  local cap = (key == "gemas") and ns.C.GEM_DAY_CAP or ns.C.RUN_DAY_CAP
  local used = (t and t.d == day and t.u and t.u[me]) or 0
  return min(used, cap), cap
end
local function createToday()
  tpanel = CreateFrame("Frame", nil, win.content, "BackdropTemplate")
  tpanel:SetHeight(UI.TODAY_H)
  flat(tpanel, T.panel, T.border)
  tpanel.hi = font(tpanel, "GameFontNormalLarge", T.text)
  tpanel.hi:SetPoint("TOPLEFT", tpanel, "TOPLEFT", 12, -10)
  tpanel.sub = font(tpanel, "GameFontDisableSmall", T.muted)
  tpanel.sub:SetPoint("TOPLEFT", tpanel.hi, "BOTTOMLEFT", 0, -2)
  tpanel.chips = font(tpanel, "GameFontNormalLarge", T.accent)
  tpanel.chips:SetPoint("TOPRIGHT", tpanel, "TOPRIGHT", -12, -10)
  tpanel.rows = {}
  for i, def in ipairs(ROWS) do
    local r = CreateFrame("Button", nil, tpanel, "BackdropTemplate")
    r:SetHeight(22)
    r:SetPoint("TOPLEFT", tpanel, "TOPLEFT", 10, -48 - (i - 1) * 24)
    r:SetPoint("RIGHT", tpanel, "RIGHT", -10, 0)
    r:SetBackdrop({ bgFile = WHITE })
    r:SetBackdropColor(1, 1, 1, 0.03)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT", r, "LEFT", 4, 0)
    r.icon:SetTexture(RART_HUB .. def[2])
    r.name = font(r, "GameFontHighlightSmall", T.text)
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.name:SetText(L(def[3]))
    r.val = font(r, "GameFontHighlightSmall", T.muted)
    r.val:SetPoint("RIGHT", r, "RIGHT", -8, 0)
    r.val:SetJustifyH("RIGHT")
    r.back = r:CreateTexture(nil, "BORDER")
    r.back:SetColorTexture(1, 1, 1, 0.08)
    r.back:SetHeight(6)
    r.back:SetPoint("LEFT", r, "LEFT", 150, 0)
    r.back:SetPoint("RIGHT", r, "RIGHT", -90, 0)
    r.fill = r:CreateTexture(nil, "ARTWORK")
    r.fill:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)
    r.fill:SetHeight(6)
    r.fill:SetPoint("LEFT", r.back, "LEFT", 0, 0)
    r:SetScript("OnEnter", function(self) self:SetBackdropColor(1, 1, 1, 0.08) end)
    r:SetScript("OnLeave", function(self) self:SetBackdropColor(1, 1, 1, 0.03) end)
    r:SetScript("OnClick", function() ns.Sfx("click"); UI.OpenTab(def[1]) end)
    tpanel.rows[i] = r
  end
  tpanel.news = font(tpanel, "GameFontDisableSmall", T.muted)
  tpanel.news:SetPoint("BOTTOMLEFT", tpanel, "BOTTOMLEFT", 12, 10)
  tpanel.news:SetPoint("RIGHT", tpanel, "RIGHT", -12, 0)
  tpanel.news:SetJustifyH("LEFT")
  tpanel.news:SetWordWrap(false)
end
function UI.ShowToday(top, S)
  if not tpanel then createToday() end
  tpanel:ClearAllPoints()
  tpanel:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  tpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  local me = ns.MyKey()
  tpanel.hi:SetText(L("Lo de hoy"))
  local done = 0
  for i, def in ipairs(ROWS) do
    local r = tpanel.rows[i]
    local frac, txt
    if def[1] == "gemas" or def[1] == "huida" then
      local used, cap = todayUsed(S, me, def[1])
      frac, txt = used / cap, used .. " / " .. cap
    else
      local st = UI.CardStatus(def[1])
      local fin = (st ~= "Disponible")
      if fin then done = done + 1 end
      frac, txt = fin and 1 or 0, L(st)
    end
    r.val:SetText(txt)
    local w = r.back:GetWidth() or 0
    r.fill:SetWidth(max(1, w * min(1, frac)))
    if frac >= 1 then r.fill:SetColorTexture(T.green[1], T.green[2], T.green[3], 1)
    else r.fill:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1) end
    r.fill:SetShown(frac > 0)
    r.frac = frac
  end
  local function refit()
    for _, r in ipairs(tpanel.rows) do
      local w = r.back:GetWidth() or 0
      if w > 0 then r.fill:SetWidth(max(1, w * min(1, r.frac or 0))) end
    end
  end
  tpanel:SetScript("OnSizeChanged", refit)
  if C_Timer and C_Timer.After then C_Timer.After(0, refit) end
  tpanel.sub:SetText(L("Juegos diarios hechos: ") .. done .. " / 3")
  tpanel.chips:SetText(ns.Chips() .. L(" fichas"))
  local f = S.feed and S.feed[#S.feed]
  tpanel.news:SetText(f and (L("Última hora: ") .. ns.TS(f.x)) or "")
  tpanel:Show()
end
function UI.HideToday() if tpanel then tpanel:Hide() end end
end

---------------------------------------------------------------------------
-- Gemas: juntar 3 o mas iguales (tableros al azar, se puede repetir)
---------------------------------------------------------------------------
UI.GEMS_H = 8 * 34 + 44
local GEM_ICONS = {
  "Interface\\Icons\\INV_Misc_Gem_Ruby_01", "Interface\\Icons\\INV_Misc_Gem_Sapphire_01", "Interface\\Icons\\INV_Misc_Gem_Emerald_01",
  "Interface\\Icons\\INV_Misc_Gem_Topaz_01", "Interface\\Icons\\INV_Misc_Gem_Amethyst_01", "Interface\\Icons\\INV_Misc_Gem_Diamond_01",
}
local GEM_COL = { { 0.9, 0.2, 0.2 }, { 0.25, 0.45, 0.95 }, { 0.2, 0.8, 0.3 }, { 0.95, 0.75, 0.2 }, { 0.7, 0.3, 0.9 }, { 0.9, 0.9, 0.95 } }
local GEM_CELL = 34
local gpanel, gemSel, gemHint, gemMsg
local ganim          -- animacion en curso
local dispB = {}     -- lo que se ve (durante la animacion va por detras del tablero real)

-- coloca el icono de una casilla: desplazado (dx, dy), encogido (inset) y con transparencia
local function setIcon(cell, v, dx, dy, inset, alpha)
  local ic = cell.icon
  if not v or v == 0 then ic:Hide(); return end
  inset = inset or 3
  ic:ClearAllPoints()
  ic:SetPoint("TOPLEFT", cell, "TOPLEFT", inset + (dx or 0), -inset + (dy or 0))
  ic:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", -inset + (dx or 0), inset + (dy or 0))
  ic:SetTexture(GEM_ICONS[v])
  ic:SetAlpha(alpha or 1)
  ic:Show()
end
local function cellBorder(cell, i, v)
  local col = GEM_COL[v or 0]
  if gemSel == i then cell:SetBackdropBorderColor(1, 1, 1, 1)
  elseif gemHint == i then cell:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 1)
  elseif col then cell:SetBackdropBorderColor(col[1] * 0.55, col[2] * 0.55, col[3] * 0.55, 1)
  else cell:SetBackdropBorderColor(T.border[1], T.border[2], T.border[3], 1) end
end
local function paintStatus()
  local pts = ns.GemPointsToday()
  local chips = ns.GemChipsToday()
  local txt = L("Puntos hoy: ") .. c("accent", pts) .. L("   ·   Fichas hoy: ") .. c("white", chips .. "/" .. C.GEM_DAY_CAP)
  if chips < C.GEM_DAY_CAP then txt = txt .. c("muted", L("   ·   otra ficha en ") .. ns.GemNextChip()) end
  gpanel.status:SetText(txt)
  gpanel.msg:SetText(gemMsg or "")
end
local function paintGems()
  if not gpanel then return end
  local g = ns.GemGame()
  if not ganim then for i = 1, 64 do dispB[i] = g.b[i] end end
  for i = 1, 64 do
    local cell = gpanel.cells[i]
    if not ganim then setIcon(cell, dispB[i]) end
    cellBorder(cell, i, dispB[i])
  end
  paintStatus()
end
UI.PaintGems = paintGems

local function ease(p) return 1 - (1 - p) * (1 - p) end
local SWAP_T, KILL_T, FALL_T = 0.14, 0.22, 0.24
local function gemAnimate()
  if not gpanel or not gpanel:IsShown() then return end
  local now = GetTime()
  if not ganim then
    -- seleccion: la gema elegida late
    if gemSel then
      local p = (math.sin(now * 9) + 1) / 2
      setIcon(gpanel.cells[gemSel], dispB[gemSel], 0, 0, 1 + p * 3)
    end
    return
  end
  local a = ganim
  local p = math.min(1, (now - a.t0) / a.dur)
  local cells = gpanel.cells
  if a.phase == "swap" or a.phase == "back" then
    local q = ease(p)
    if a.phase == "back" then q = 1 - q end
    local dx = (a.j == a.i + 1) and GEM_CELL or 0
    local dy = (a.j == a.i + 8) and -GEM_CELL or 0
    setIcon(cells[a.i], dispB[a.i], dx * q, dy * q)
    setIcon(cells[a.j], dispB[a.j], -dx * q, -dy * q)
    if p >= 1 then
      if a.phase == "swap" and a.ok then
        dispB[a.i], dispB[a.j] = dispB[a.j], dispB[a.i]
        setIcon(cells[a.i], dispB[a.i]); setIcon(cells[a.j], dispB[a.j])
        a.k, a.phase, a.t0, a.dur = 1, "kill", now, KILL_T
      elseif a.phase == "swap" then
        a.phase, a.t0, a.dur = "back", now, SWAP_T
      else
        ganim = nil; paintGems()
      end
    end
  elseif a.phase == "kill" then
    local st = a.steps[a.k]
    for i in pairs(st.kill) do
      setIcon(cells[i], dispB[i], 0, 0, 3 + p * 12, 1 - p * 0.9)
      cells[i]:SetBackdropBorderColor(1, 1, 1, 1 - p)
    end
    gpanel.pop:SetText(c("green", "+" .. st.pts) .. ((st.level > 1) and c("accent", "  x" .. st.level) or ""))
    gpanel.pop:SetAlpha(1 - p * 0.3)
    if p >= 1 then
      for i = 1, 64 do dispB[i] = st.board[i] end
      a.phase, a.t0, a.dur = "fall", now, FALL_T
    end
  elseif a.phase == "fall" then
    local st = a.steps[a.k]
    local q = ease(p)
    for i = 1, 64 do
      local d = st.drop[i] or 0
      setIcon(cells[i], dispB[i], 0, d * GEM_CELL * (1 - q))
      cellBorder(cells[i], i, dispB[i])
    end
    if p >= 1 then
      if a.steps[a.k + 1] then
        a.k, a.phase, a.t0, a.dur = a.k + 1, "kill", now, KILL_T
      else
        gpanel.pop:SetText("")
        ganim = nil
        paintGems()
      end
    end
  end
end

local function gemClick(i)
  if ganim and GetTime() - ganim.start < 4 then return end
  ganim = nil
  gemHint = nil
  if not gemSel then gemSel = i; paintGems(); return end
  local a, b = math.min(gemSel, i), math.max(gemSel, i)
  local dir
  if b == a + 1 and (a - 1) % 8 < 7 then dir = "r" elseif b == a + 8 then dir = "d" end
  if a == b then gemSel = nil; paintGems(); return end
  if not dir then gemSel = i; paintGems(); return end
  gemSel = nil
  local before = {}
  local g = ns.GemGame()
  for k = 1, 64 do before[k] = g.b[k] end
  local ok, pts, level, trace = ns.GemMove(a, dir, true)
  for k = 1, 64 do dispB[k] = before[k] end
  local now = GetTime()
  ganim = { phase = "swap", i = a, j = (dir == "r") and a + 1 or a + 8, ok = ok, steps = trace or {}, t0 = now, start = now, dur = SWAP_T }
  if not ok then
    gemMsg = c("red", (type(pts) == "string") and pts or L("ese cambio no junta 3"))
    if type(pts) == "string" then ganim = nil end
  else
    gemMsg = c("green", "+" .. pts) .. ((level and level > 1) and c("accent", L("  ¡cadena x") .. level .. "!") or "")
    if level and level >= 3 then sfx("win") end
  end
  paintGems()
end
UI.GemClick = gemClick

local function createGems()
  gpanel = CreateFrame("Frame", nil, win.content)
  gpanel:SetHeight(UI.GEMS_H)
  gpanel.status = font(gpanel, "GameFontHighlight", T.text)
  gpanel.status:SetPoint("TOPLEFT", gpanel, "TOPLEFT", 2, -8)
  gpanel.msg = font(gpanel, "GameFontHighlight", T.text)
  gpanel.msg:SetPoint("TOPRIGHT", gpanel, "TOPRIGHT", -70, -8)
  gpanel.msg:SetJustifyH("RIGHT")
  gpanel.hint = button(gpanel, 60, 24, L("Pista"), "ghost", function()
    local g = ns.GemGame()
    if g and not ganim then gemHint = ns.Sim.GemHint(g.b); gemSel = nil; paintGems() end
  end)
  gpanel.hint:SetPoint("TOPRIGHT", gpanel, "TOPRIGHT", 0, -2)
  -- tablero (recorta las gemas que caen desde arriba)
  local board = CreateFrame("Frame", nil, gpanel, "BackdropTemplate")
  board:SetSize(8 * GEM_CELL, 8 * GEM_CELL)
  board:SetPoint("TOP", gpanel, "TOP", 0, -34)
  if board.SetClipsChildren then board:SetClipsChildren(true) end
  flat(board, T.bg, T.border)
  gpanel.board = board
  gpanel.cells = {}
  for i = 1, 64 do
    local x, y = (i - 1) % 8, math.floor((i - 1) / 8)
    local cell = CreateFrame("Button", nil, board, "BackdropTemplate")
    cell:SetSize(GEM_CELL - 2, GEM_CELL - 2)
    cell:SetPoint("TOPLEFT", board, "TOPLEFT", 1 + x * GEM_CELL, -1 - y * GEM_CELL)
    cell:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
    cell:SetBackdropColor(T.panel[1], T.panel[2], T.panel[3], 1)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    local idx = i
    cell:SetScript("OnClick", function() gemClick(idx) end)
    gpanel.cells[i] = cell
  end
  gpanel.pop = font(gpanel, "GameFontNormalHuge", T.green)
  gpanel.pop:SetPoint("CENTER", board, "CENTER", 0, 0)
  gpanel.pop:SetJustifyH("CENTER")
  gpanel:SetScript("OnUpdate", gemAnimate)
end

function UI.ShowGems(top)
  if not gpanel then createGems() end
  gpanel:ClearAllPoints()
  gpanel:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  gpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  if not ganim then paintGems() else paintStatus() end
  gpanel:Show()
end
function UI.HideGems()
  if gpanel and gpanel:IsShown() then ns.GemFlush() end
  if gpanel then gpanel:Hide() end
end

-- (en su propio ambito do...end para no pasar el limite de 200 locales del archivo)
do
---------------------------------------------------------------------------
-- La Huida: corre por 3 carriles huyendo de Hogger. Dibujo propio (figuras simples).
---------------------------------------------------------------------------
UI.RUN_H = 240
local RVIS = 6                       -- filas visibles hacia delante
local R_LANECOL = { { 0.16, 0.14, 0.2 }, { 0.2, 0.17, 0.24 }, { 0.16, 0.14, 0.2 } }
local runTkFrame                     -- ventana flotante del modo tiktok

-- crea un "lienzo" reutilizable (lo usan la pestaña y la ventana tiktok)
local RART = "Interface\\AddOns\\MascotaGuild\\art\\"
local RTEX = { run = RART .. "player_run", jump = RART .. "player_jump", slide = RART .. "player_slide",
  chaser = RART .. "chaser", floor = RART .. "floor", coin = RART .. "coin",
  barrier = RART .. "barrier", pit = RART .. "pit", beam = RART .. "beam",
  oshadow = RART .. "oshadow" }

local function makeRunCanvas(parent)
  local cv = CreateFrame("Frame", nil, parent)
  flat(cv, { 0.06, 0.05, 0.08, 1 }, T.border)
  if cv.SetClipsChildren then cv:SetClipsChildren(true) end
  -- suelo del pasillo (se desplaza) y oscurecido de la lejania para dar profundidad
  cv.floor = cv:CreateTexture(nil, "BACKGROUND")
  cv.floor:SetTexture(RTEX.floor, true, true)   -- repetible
  cv.floor:SetAllPoints(cv)
  cv.fog = cv:CreateTexture(nil, "BACKGROUND", nil, 1)
  cv.fog:SetTexture("Interface\\Buttons\\WHITE8X8")
  if cv.fog.SetGradient and CreateColor then
    cv.fog:SetGradient("VERTICAL", CreateColor(0.03, 0.02, 0.05, 0.0), CreateColor(0.03, 0.02, 0.05, 0.94))
  elseif cv.fog.SetGradientAlpha then
    cv.fog:SetGradientAlpha("VERTICAL", 0.03, 0.02, 0.05, 0.0, 0.03, 0.02, 0.05, 0.94)
  else
    cv.fog:SetColorTexture(0.03, 0.02, 0.05, 0.6)
  end
  cv.fog:SetAllPoints(cv)
  -- rayas que separan los 3 carriles (se estrechan al fondo y se desplazan)
  cv.dash = {}
  for i = 1, (RVIS + 2) * 2 do
    local d = cv:CreateTexture(nil, "BACKGROUND", nil, 2)
    d:SetColorTexture(0.95, 0.88, 0.6, 0.5)
    d:Hide(); cv.dash[i] = d
  end
  cv.obs, cv.coins = {}, {}
  for i = 1, RVIS + 2 do
    local o = cv:CreateTexture(nil, "ARTWORK")
    o:Hide(); cv.obs[i] = o
    local cn = cv:CreateTexture(nil, "ARTWORK")
    cn:SetTexture(RTEX.coin); cn:Hide(); cv.coins[i] = cn
  end
  cv.osh = {} -- sombras en el suelo (debajo del rayo)
  for i = 1, RVIS + 2 do
    local sh = cv:CreateTexture(nil, "BACKGROUND", nil, 3)
    sh:SetTexture(RTEX.oshadow); sh:Hide(); cv.osh[i] = sh
  end
  cv.chaser = cv:CreateTexture(nil, "ARTWORK", nil, 7)
  cv.chaser:SetTexture(RTEX.chaser)
  cv.player = cv:CreateTexture(nil, "OVERLAY")
  cv.over = font(cv, "GameFontNormalLarge", T.text)
  cv.over:SetPoint("CENTER", cv, "CENTER", 0, 10)
  cv.over:SetJustifyH("CENTER")
  cv.score = font(cv, "GameFontNormalSmall", { 1, 1, 1 })
  cv.score:SetPoint("TOPLEFT", cv, "TOPLEFT", 8, -6)
  return cv
end

-- perspectiva: p=0 cerca (jugador), p=1 al fondo
local function paintRunCanvas(cv)
  local g = ns.RunGame()
  local W, H = cv:GetWidth() or 300, cv:GetHeight() or 240
  if W <= 0 then return end
  local interp = ns.RunInterp()
  -- suelo en movimiento (2 repeticiones verticales que se desplazan hacia el jugador)
  local off = ((g and (g.tick + interp)) or 0) * 0.14
  cv.floor:SetTexCoord(0, 1, -off, -off + 2)
  local function yAt(p) return H * 0.17 + (H * 0.70) * (0.42 * p + 0.58 * p * p) end
  local function scAt(p) return 1.0 - 0.74 * p end
  local function laneX(lane, sc) return W / 2 + (lane - 2) * (W * 0.31) * sc end
  -- sin rayas de carril (se quitaron: quedaban mal)
  for k = 1, #cv.dash do cv.dash[k]:Hide() end
  local oi, ci = 0, 0
  if g then
    for rel = RVIS, 1, -1 do
      local i = g.tick + rel
      local row = ns.Sim.RunRow(g.key, i)
      local p = (rel - interp) / RVIS
      if p < 0 then p = 0 end
      local y, sc = yAt(p), scAt(p)
      local dim = 1 - 0.58 * p          -- niebla: lo lejano, mas oscuro
      if row.kind then
        oi = oi + 1
        local o = cv.obs[oi]
        o:SetDrawLayer("ARTWORK", -rel)
        o:SetVertexColor(dim, dim, dim, 1)
        o:ClearAllPoints()
        cv.osh[oi]:Hide()
        if row.kind == "barrier" then
          o:SetTexture(RTEX.barrier)
          pcall(o.SetBlendMode, o, "BLEND")
          local w = W * 0.30 * sc
          o:SetPoint("BOTTOM", cv, "BOTTOMLEFT", laneX(row.lane, sc), y)
          o:SetSize(w, w)
        else
          local span = (W * 0.62 + W * 0.30) * sc   -- a lo ancho de los 3 carriles
          if row.kind == "pit" then           -- fuego en el suelo (saltar)
            o:SetTexture(RTEX.pit)
            pcall(o.SetBlendMode, o, "ADD")
            o:SetPoint("BOTTOM", cv, "BOTTOMLEFT", W / 2, y)
            o:SetSize(span, span * 0.42)
          else                                 -- rayo de energia (deslizar): elevado + sombra
            o:SetTexture(RTEX.beam)
            pcall(o.SetBlendMode, o, "ADD")
            o:SetPoint("CENTER", cv, "BOTTOMLEFT", W / 2, y + span * 0.34)
            o:SetSize(span, span * 0.30)
            local sh = cv.osh[oi]
            sh:SetVertexColor(1, 1, 1, dim * 0.95)
            sh:ClearAllPoints()
            sh:SetPoint("CENTER", cv, "BOTTOMLEFT", W / 2, y)
            sh:SetSize(span * 0.82, span * 0.16)
            sh:Show()
          end
        end
        o:Show()
      end
      if row.coin then
        ci = ci + 1
        local cn = cv.coins[ci]
        cn:SetDrawLayer("ARTWORK", 6 - rel)
        cn:SetVertexColor(dim, dim, dim, 1)
        cn:ClearAllPoints()
        cn:SetPoint("CENTER", cv, "BOTTOMLEFT", laneX(row.coin, sc), y + W * 0.09 * sc)
        cn:SetSize(W * 0.10 * sc, W * 0.10 * sc)
        cn:Show()
      end
    end
  end
  for k = oi + 1, #cv.obs do cv.obs[k]:Hide() end
  for k = oi + 1, #cv.osh do cv.osh[k]:Hide() end
  for k = ci + 1, #cv.coins do cv.coins[k]:Hide() end
  -- jugador (cerca, abajo)
  local lane = g and g.lane or 2
  local sc0 = scAt(0)
  local px = laneX(lane, sc0)
  local vs = g and g.vstate or "ground"
  cv.player:ClearAllPoints()
  if vs == "slide" then
    cv.player:SetTexture(RTEX.slide)
    cv.player:SetPoint("BOTTOM", cv, "BOTTOMLEFT", px, yAt(0))
    cv.player:SetSize(W * 0.36, W * 0.30)
  else
    cv.player:SetTexture(vs == "jump" and RTEX.jump or RTEX.run)
    local lift = (vs == "jump") and H * 0.16 or 0
    cv.player:SetPoint("BOTTOM", cv, "BOTTOMLEFT", px, yAt(0) + lift)
    cv.player:SetSize(W * 0.30, W * 0.30)
  end
  cv.player:Show() -- se ve tambien en reposo (escena lista para jugar)
  -- Hogger persiguiendo, detras del jugador y pegado abajo
  cv.chaser:ClearAllPoints()
  cv.chaser:SetPoint("BOTTOM", cv, "BOTTOMLEFT", W / 2, -H * 0.22)
  cv.chaser:SetSize(W * 0.42, W * 0.42)
  cv.chaser:Show()
  if g then
    cv.score:SetText(g.score .. (g.coins > 0 and ("  " .. c("ffffd64d", "+" .. g.coins)) or ""))
    cv.over:SetText(g.alive and "" or (c("red", L("¡Te pilló Hogger!")) .. "   " .. c("white", g.score .. L(" puntos"))))
  else
    cv.score:SetText(""); cv.over:SetText("")
  end
end
UI.PaintRunCanvas = paintRunCanvas

-- teclas: flechas mientras el lienzo esta activo y en manual (no roba teclas en combate ni al escribir)
local function runKey(frame, key)
  local g = ns.RunGame()
  local playing = g and g.alive and ns.RunMode() == "manual"
  local a
  if key == "LEFT" then a = "L" elseif key == "RIGHT" then a = "R"
  elseif key == "UP" then a = "J" elseif key == "DOWN" then a = "S" end
  local consume = (playing and a) and true or false
  -- SetPropagateKeyboardInput esta protegida en combate: solo se llama fuera de combate
  if not (InCombatLockdown and InCombatLockdown()) then pcall(frame.SetPropagateKeyboardInput, frame, not consume) end
  if consume then ns.RunInput(a) end
end

-- ------- ventana flotante del modo tiktok -------
local function buildTkFrame()
  local f = CreateFrame("Frame", "MascotaGuildTikTok", UIParent, "BackdropTemplate")
  f:SetSize(240, 380)
  f:SetFrameStrata("HIGH")
  flat(f, { 0.05, 0.04, 0.07, 0.96 }, T.accent)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.ui.tkpos = { p, rp, x, y }
  end)
  f:SetClampedToScreen(true)
  local title = font(f, "GameFontNormalSmall", T.accent)
  title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
  title:SetText(L("Modo TikTok"))
  f.title = title
  local back = button(f, 70, 22, L("Volver"), "primary", function() UI.TikTok(false) end)
  back:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
  local tkSnd = addSoundBtn(f, 44)
  tkSnd:SetPoint("RIGHT", back, "LEFT", -6, 0)
  local cv = makeRunCanvas(f)
  cv:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -34)
  cv:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 44)
  f.cv = cv
  cv.over:SetText("")
  -- controles en pantalla (solo en modo manual)
  local function tctl(txt, act, dx)
    local b = button(f, 50, 28, txt, "ghost", function() ns.RunInput(act) end)
    b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", dx, 8)
    return b
  end
  f.bl = tctl("<", "L", 8)
  f.bj = tctl("^", "J", 62)
  f.bs = tctl("v", "S", 116)
  f.br = tctl(">", "R", 170)
  f.play = button(f, 130, 28, L("¡CORRER!"), "primary", function()
    local ok, err = ns.RunStart("manual")
    if not ok then ns.Print(err or L("No se puede")) end
  end)
  f.play:SetPoint("BOTTOM", f, "BOTTOM", 0, 9)
  f:SetScript("OnUpdate", function(self, dt)
    ns.RunTick(dt) -- el tick avanza por tiempo: se llama siempre
    local g = ns.RunGame()
    self._pacc = (self._pacc or 0) + dt
    if self._pacc < (g and 0.033 or 0.4) then return end -- pintar a ~30 fps jugando, muy poco en reposo
    self._pacc = 0
    paintRunCanvas(cv)
    local manual = ns.RunMode() == "manual"
    local playing = g and g.alive and manual
    for _, b in ipairs({ f.bl, f.bj, f.bs, f.br }) do b:SetShown(playing) end
    f.play:SetShown(manual and not playing)
    f.play:SetLabel((g and not g.alive) and L("OTRA") or L("¡CORRER!"))
  end)
  f:EnableKeyboard(true)
  f:SetScript("OnKeyDown", function(self, key) runKey(self, key) end)
  f:Hide()
  runTkFrame = f
  return f
end

-- entra o sale del modo tiktok: encoge a solo el juego (ventana flotante), piloto automatico
function UI.TikTok(on, mode)
  if on then
    mode = mode or "auto"
    local ok, err = ns.RunStart(mode)
    if not ok then ns.Print(err or L("No se puede")); return end -- p.ej. nadie mas conectado: no abrir ventana vacia
    if not runTkFrame then buildTkFrame() end
    local pos = ns.db.ui.tkpos
    runTkFrame:ClearAllPoints()
    if pos then runTkFrame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else runTkFrame:SetPoint("RIGHT", UIParent, "RIGHT", -40, 0) end
    runTkFrame.title:SetText(mode == "manual" and L("La Huida") or L("Modo TikTok"))
    if win then win:Hide() end
    runTkFrame:Show()
  else
    if runTkFrame then runTkFrame:Hide() end
    ns.RunStop() -- parar la partida al salir (si no, el auto sigue corriendo sin fin)
    if win then win:Show() end
  end
end

local runTab      -- lienzo y controles de la pestaña
function UI.RunTabRender(S, out)
  intro(out, L("Corre por el pasillo huyendo de Hogger. Cámbiate de carril con las flechas o los botones, salta el fuego y deslízate bajo los rayos. Coge monedas."))
  header(out, L("Fichas"))
  add(out, L("1 ficha por cada %d puntos", C.RUN_CHIP_PTS) .. L(", hasta %d al día.", C.RUN_DAY_CAP) ..
    c("muted", "  " .. L("Hoy: ") .. ns.RunChipsToday() .. "/" .. C.RUN_DAY_CAP))
  local me = ns.MyKey()
  local ps = S.ps and S.ps[me]
  if ps and ps.rmax then add(out, L("Tu mejor marca: ") .. c("accent", ps.rmax .. L(" puntos"))) end
  local rc = S.runc
  local list = {}
  if rc and rc.d == ns.Sim.DayIndex(GetServerTime()) then
    for a, _ in pairs(rc.u) do end
  end
  -- mejores de hoy (del registro)
  local day = ns.Sim.DayIndex(GetServerTime())
  local best = {}
  for _, e in ipairs(S.runLog or {}) do
    if ns.Sim.DayIndex(e.t) == day and e.score > (best[e.a] or -1) then best[e.a] = e.score end
  end
  local top = {}
  for a, v in pairs(best) do top[#top + 1] = { a = a, v = v } end
  table.sort(top, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.a < y.a end)
  gap(out); header(out, L("Mejores de hoy"))
  if #top == 0 then add(out, c("muted", L("Hoy nadie ha jugado todavía."))) end
  for i = 1, math.min(5, #top) do add(out, i .. ".  " .. nm(top[i].a) .. c("muted", "   " .. top[i].v .. L(" puntos"))) end
  add(out, c("muted", L("El Modo TikTok juega solo y no da fichas: es para dejarlo de fondo mientras leveas.")))
end

local function createRunPanel()
  runTab = CreateFrame("Frame", nil, win.content)
  runTab:SetHeight(UI.RUN_H + 44)
  local cv = makeRunCanvas(runTab)
  cv:SetPoint("TOPLEFT", runTab, "TOPLEFT", 0, 0)
  cv:SetPoint("TOPRIGHT", runTab, "TOPRIGHT", -22, 0)
  cv:SetHeight(UI.RUN_H)
  runTab.cv = cv
  runTab:EnableKeyboard(true)
  runTab:SetScript("OnKeyDown", function(self, key) runKey(self, key) end)
  -- controles
  local function ctl(txt, act, dx)
    local b = button(runTab, 54, 30, txt, "ghost", function() ns.RunInput(act) end)
    b:SetPoint("BOTTOMLEFT", runTab, "BOTTOMLEFT", dx, 2)
    return b
  end
  runTab.bl = ctl("<", "L", 0)
  runTab.bj = ctl("^", "J", 58)
  runTab.bs = ctl("v", "S", 116)
  runTab.br = ctl(">", "R", 174)
  runTab.play = button(runTab, 120, 32, L("¡CORRER!"), "primary", function()
    UI.TikTok(true, "manual")
  end)
  runTab.play:SetPoint("BOTTOMRIGHT", runTab, "BOTTOMRIGHT", -140, 1)
  runTab.tk = button(runTab, 120, 32, L("Modo TikTok"), "ghost", function() UI.TikTok(true) end)
  runTab.tk:SetPoint("BOTTOMRIGHT", runTab, "BOTTOMRIGHT", -14, 1)
  runTab:SetScript("OnUpdate", function(self, dt)
    ns.RunTick(dt)
    local g = ns.RunGame()
    self._pacc = (self._pacc or 0) + dt
    if self._pacc < (g and 0.033 or 0.4) then return end -- pintar a ~30 fps jugando, muy poco en reposo
    self._pacc = 0
    paintRunCanvas(cv)
    local playing = g and g.alive and ns.RunMode() == "manual"
    for _, b in ipairs({ runTab.bl, runTab.bj, runTab.bs, runTab.br }) do b:SetShown(playing) end
    runTab.play:SetShown(not playing)
    runTab.play:SetLabel((g and not g.alive) and L("OTRA") or L("¡CORRER!"))
  end)
end

function UI.ShowRun(top)
  if not runTab then createRunPanel() end
  runTab:ClearAllPoints()
  runTab:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  runTab:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  paintRunCanvas(runTab.cv)
  runTab:Show()
end
function UI.HideRun() if runTab then runTab:Hide() end end
end -- fin del ambito de La Huida

local function tabGemas(S, out)
  local me = ns.MyKey()
  intro(out, L("Elige una gema y luego una vecina para cambiarlas: si juntas 3 o más iguales, desaparecen y caen otras. El tablero no se acaba nunca. Las cadenas y las líneas largas dan más puntos."))
  header(out, L("Fichas"))
  add(out, L("1 ficha por cada ") .. c("white", C.GEM_PTS .. L(" puntos")) .. L(", hasta ") .. C.GEM_DAY_CAP .. L(" al día.") ..
    c("muted", ns.GemChipsToday() >= C.GEM_DAY_CAP and L("  Hoy ya tienes el tope: puedes seguir jugando por puntos.") or ""))
  local ps = S.ps and S.ps[me]
  if ps and ps.gpts then add(out, L("Tus puntos en total: ") .. c("accent", ps.gpts)) end
  local gc = S.gemc
  local list = {}
  if gc and gc.p and gc.d == ns.Sim.DayIndex(GetServerTime()) then
    for a, v in pairs(gc.p) do if v > 0 then list[#list + 1] = { a = a, v = v } end end
  end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.a < y.a end)
  gap(out); header(out, L("Mejores de hoy"))
  if #list == 0 then add(out, c("muted", L("Hoy nadie ha jugado todavía."))) end
  for i = 1, math.min(5, #list) do add(out, i .. ".  " .. nm(list[i].a) .. c("muted", "   " .. list[i].v .. L(" puntos"))) end
  add(out, c("muted", L("Los movimientos se mandan a la guild de %d en %d (o al poco de parar), y ahí se suman los puntos.", C.GEM_SEND, C.GEM_SEND)))
end

function UI.TabHub(S, out, inp)
  header(out, L("Todos los juegos"))
  add(out, c("muted", L("Elige un juego. Los marcados como disponibles tienen premio hoy.")))
end

function UI.TabGrindr(S, out, inp)
  local g = ns.GrindrState()
  if not g then return end
  header(out, "Grindr")
  add(out, c("muted", L("Una baraja de 10 perfiles al día, la misma para toda la guild. Desliza a la derecha (LIKE) lo que encaje con lo que buscas hoy y a la izquierda (NOPE) lo demás.")))
  add(out, c("muted", L("Ojo: la foto, la edad y lo que dice el perfil tienen que cuadrar. Un perfil que dice una cosa y enseña otra es un catfish: siempre nope.")))
  add(out, c("muted", L("Premio: ") .. ns.GRINDR_CHIPS .. L(" fichas por acierto, y ") .. ns.GRINDR_PERFECT .. L(" más si aciertas los 10. Una baraja al día por cuenta; el modo infinito no da fichas.")))
  gap(out); header(out, L("Hoy en la guild"))
  local today = S.grd and S.grd[g.day] or {}
  local list = {}
  for a, sc in pairs(today) do list[#list + 1] = { a = a, sc = sc } end
  table.sort(list, function(x, y) if x.sc ~= y.sc then return x.sc > y.sc end return x.a < y.a end)
  if #list == 0 then add(out, c("muted", L("Nadie ha deslizado todavía. ¡Sé el primero!"))) end
  for _, e in ipairs(list) do
    add(out, nm(e.a) .. "   " .. c(e.sc >= ns.GRINDR_N and "green" or "white", e.sc .. "/" .. ns.GRINDR_N))
  end
end

do -- la mesa del ClueWoW: 5 sitios en fila con su sospechoso y su detalle
local cpanel
UI.CLUE_H = 196
local function marksFor(day)
  ns.db.clueMarks = ns.db.clueMarks or {}
  if ns.db.clueMarks.day ~= day then ns.db.clueMarks = { day = day } end
  return ns.db.clueMarks
end
local function layoutClue(self)
  local w = (self:GetWidth() or 540) - 24
  local sw = math.max(90, floor((w - 4 * 8) / 5))
  for i, s in ipairs(self.seats) do
    s:SetSize(sw, 120)
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT", self, "TOPLEFT", 12 + (i - 1) * (sw + 8), -26)
    s.acc:SetWidth(sw - 12)
  end
  self.table:ClearAllPoints()
  self.table:SetPoint("TOPLEFT", self, "TOPLEFT", 6, -152)
  self.table:SetPoint("RIGHT", self, "RIGHT", -6, 0)
end
local function paintClue()
  if not cpanel then return end
  local info = ns.ClueToday()
  if not info then return end
  local case = info.case
  local marks = marksFor(info.day)
  cpanel.l:SetText(c("muted", L("izquierda")))
  cpanel.r:SetText(c("muted", L("derecha")))
  for i, s in ipairs(cpanel.seats) do
    local crossed = marks[i]
    s.num:SetText(i)
    s.name:SetText(ns.ClueName(case.sus[i]))
    s.det:SetText(L(ns.CLUE_DETAILS[case.det[i]]))
    local col = crossed and T.muted or T.text
    s.name:SetTextColor(col[1], col[2], col[3])
    s.det:SetTextColor(T.muted[1], T.muted[2], T.muted[3])
    s.x:SetShown(crossed and true or false)
    local bg, br = T.panel2, T.border
    s.mark:SetText("")
    if info.acc then
      if i == case.cul then br = T.green; s.mark:SetText(c("green", L("el culpable")))
      elseif i == info.acc then br = T.red; s.mark:SetText(c("red", L("tu acusación"))) end
    elseif crossed then bg = T.bg end
    s:SetBackdropColor(bg[1], bg[2], bg[3], 1)
    s:SetBackdropBorderColor(br[1], br[2], br[3], 1)
    s.base = br
    s.acc:SetShown(not info.acc)
    s.accIdx = i
    s.acc.fn = function()
      local ok, e = ns.ClueAccuse(i)
      if not ok and e then ns.Print(e) end
      UI.RefreshWindow()
    end
    s.click = function()
      marks[i] = (not marks[i]) or nil
      UI.RefreshWindow()
    end
  end
end
local function createClue()
  cpanel = CreateFrame("Frame", nil, win.content, "BackdropTemplate")
  cpanel:SetHeight(UI.CLUE_H)
  flat(cpanel, T.panel, T.border)
  cpanel.l = font(cpanel, "GameFontDisableSmall", T.muted)
  cpanel.l:SetPoint("TOPLEFT", cpanel, "TOPLEFT", 12, -8)
  cpanel.r = font(cpanel, "GameFontDisableSmall", T.muted)
  cpanel.r:SetPoint("TOPRIGHT", cpanel, "TOPRIGHT", -12, -8)
  cpanel.title = font(cpanel, "GameFontNormalSmall", T.accent)
  cpanel.title:SetPoint("TOP", cpanel, "TOP", 0, -8)
  cpanel.title:SetText(L("La mesa"))
  cpanel.seats = {}
  for i = 1, 5 do
    local s = CreateFrame("Button", nil, cpanel, "BackdropTemplate")
    flat(s, T.panel2, T.border)
    s.num = font(s, "GameFontNormalLarge", T.accent)
    s.num:SetPoint("TOP", s, "TOP", 0, -8)
    s.name = font(s, "GameFontNormal", T.text)
    s.name:SetPoint("TOP", s.num, "BOTTOM", 0, -6)
    s.name:SetPoint("LEFT", s, "LEFT", 4, 0)
    s.name:SetPoint("RIGHT", s, "RIGHT", -4, 0)
    s.name:SetJustifyH("CENTER")
    s.name:SetWordWrap(false)
    s.det = font(s, "GameFontDisableSmall", T.muted)
    s.det:SetPoint("TOP", s.name, "BOTTOM", 0, -4)
    s.det:SetPoint("LEFT", s, "LEFT", 4, 0)
    s.det:SetPoint("RIGHT", s, "RIGHT", -4, 0)
    s.det:SetJustifyH("CENTER")
    s.mark = font(s, "GameFontDisableSmall", T.text)
    s.mark:SetPoint("TOP", s.det, "BOTTOM", 0, -6)
    s.mark:SetPoint("LEFT", s, "LEFT", 4, 0)
    s.mark:SetPoint("RIGHT", s, "RIGHT", -4, 0)
    s.x = s:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    s.x:SetPoint("CENTER", s, "CENTER", 0, 14)
    s.x:SetText(c("red", "X"))
    s.x:Hide()
    s.acc = button(s, 80, 18, L("Acusar"), "danger", function(self) if self.fn then self.fn() end end)
    s.acc:SetPoint("BOTTOM", s, "BOTTOM", 0, 6)
    s:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 1) end)
    s:SetScript("OnLeave", function(self) local b = self.base or T.border; self:SetBackdropBorderColor(b[1], b[2], b[3], 1) end)
    s:SetScript("OnClick", function(self) if self.click then self.click() end end)
    cpanel.seats[i] = s
  end
  cpanel.table = CreateFrame("Frame", nil, cpanel)
  cpanel.table:SetHeight(16)
  cpanel.table.tex = cpanel.table:CreateTexture(nil, "ARTWORK")
  cpanel.table.tex:SetAllPoints(cpanel.table)
  cpanel.table.tex:SetColorTexture(0.36, 0.25, 0.13, 1)
  cpanel.table.lbl = font(cpanel.table, "GameFontDisableSmall", { 0.95, 0.85, 0.65 })
  cpanel.table.lbl:SetPoint("CENTER", cpanel.table, "CENTER", 0, 0)
  cpanel.table.lbl:SetText(L("haz clic en un sospechoso para tacharlo"))
  cpanel:SetScript("OnSizeChanged", layoutClue)
end
function UI.ShowClue(top)
  if not cpanel then createClue() end
  cpanel:ClearAllPoints()
  cpanel:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  cpanel:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
  layoutClue(cpanel)
  paintClue()
  cpanel:Show()
end
function UI.HideClue() if cpanel then cpanel:Hide() end end
end

function UI.TabClue(S, out, inp)
  local info = ns.ClueToday()
  if not info then return end
  local case = info.case
  header(out, "ClueWoW")
  add(out, c("white", L(ns.CLUE_CRIMES[case.crime])))
  add(out, c("muted", L("Hay 5 sospechosos sentados en fila y uno es el culpable. Cada pista cuesta %d fichas (hasta %d al día) y es una declaración sobre el culpable: descarta tú a quien no encaje, con tus propias deducciones. Si aciertas, ganas %d fichas. Solo puedes acusar una vez al día.", ns.CLUE_COST, ns.CLUE_MAX, ns.CLUE_PRIZE)))
  gap(out); header(out, L("Pistas"))
  for k = 1, info.n do add(out, c("accent", L("Pista ") .. k .. ": ") .. ns.ClueText(case, k)) end
  if info.n == 0 then add(out, c("muted", L("Todavía no has comprado ninguna pista."))) end
  if info.acc then
    if info.solved then
      add(out, c("green", L("¡Caso resuelto! +") .. ns.CLUE_PRIZE .. L(" fichas.")) .. "  " .. c("muted", L(ns.CLUE_CONF[case.conf])))
    else
      add(out, c("red", L("Has acusado a la persona equivocada.")) .. c("muted", L("   El culpable era ")) .. c("white", ns.ClueName(case.sus[case.cul])) .. c("muted", ". " .. L(ns.CLUE_CONF[case.conf])))
    end
    add(out, c("muted", L("Mañana, otro caso.")))
  elseif info.n < ns.CLUE_MAX then
    add(out, L("Siguiente pista: ") .. c("white", ns.CLUE_COST .. L(" fichas")), L("Comprar pista"), function()
      local ok, e = ns.ClueBuy()
      if not ok and e then ns.Print(e) end
      UI.RefreshWindow()
    end, "primary")
  else
    add(out, c("muted", L("Ya tienes todas las pistas de hoy. Acusa a quien quede.")))
  end
  gap(out); header(out, L("Hoy en la guild"))
  local list = {}
  for a, res in pairs(info.cu and info.cu.res or {}) do list[#list + 1] = { a = a, ok = res, n = info.cu.n[a] or 0 } end
  table.sort(list, function(x, y)
    if x.ok ~= y.ok then return x.ok end
    if x.n ~= y.n then return x.n < y.n end
    return x.a < y.a
  end)
  if #list == 0 then add(out, c("muted", L("Nadie ha acusado todavía. ¡Sé el primero!"))) end
  for _, e in ipairs(list) do
    add(out, nm(e.a) .. "   " .. (e.ok and c("green", L("resuelto con ") .. e.n .. L(" pistas")) or c("red", L("se ha equivocado"))))
  end
end

local function tabWowdle(S, out, inp)
  local w, word = ns.WordleState()
  if not w then return end
  local num = ns.WordleNumber(w.day)
  if not w.done then
    inp[#inp + 1] = { label = "Wowdle #" .. num .. L(": una palabra de WoW de ") .. #word .. L(" letras. Escríbela o usa el teclado (6 intentos)."),
      btn = L("Comprobar"), maxLetters = #word,
      onChange = function(txt) wTyped = ns.WordleNorm(txt); paintWordle() end,
      fn = function(txt)
        local ok, res = ns.WordleGuess(txt)
        if not ok then ns.Print(res); return end
        wTyped = ""
        local w2 = ns.WordleState()
        if w2.done then
          if w2.won then
            ns.Print(L("¡Wowdle #") .. num .. L(" resuelto en ") .. #w2.guesses .. "/" .. ns.WOWDLE_TRIES .. "! +" .. ns.WOWDLE_CHIPS * (7 - #w2.guesses) .. L(" fichas."))
            sfx("win"); UI.Bounce()
          else
            ns.Print("Wowdle #" .. num .. L(": no lo has sacado. Era ") .. word .. ".")
          end
        end
        UI.RefreshWindow()
      end }
  end
  header(out, "Wowdle #" .. num)
  if w.done then
    if w.won then add(out, c("green", L("¡Resuelto en ") .. #w.guesses .. "/" .. ns.WOWDLE_TRIES .. "!") .. L("   La palabra era ") .. c("white", word) .. c("muted", L(".   Mañana, otra.")))
    else add(out, c("red", L("Hoy no ha habido suerte.")) .. L("   La palabra era ") .. c("white", word) .. c("muted", L(".   Mañana, otra."))) end
  else
    add(out, c("green", L("Verde")) .. L(": letra en su sitio  ·  ") .. c("ffccaa2e", L("Amarilla")) .. L(": está pero en otro sitio  ·  ") .. c("muted", L("Gris: no está")))
    add(out, c("muted", L("Premio: ") .. ns.WOWDLE_CHIPS * 6 .. L(" fichas a la primera, ") .. ns.WOWDLE_CHIPS .. L(" a la sexta. Una partida al día por cuenta.")))
  end
  gap(out); header(out, L("Hoy en la guild"))
  local today = S.wdl[w.day] or {}
  local list = {}
  for a, att in pairs(today) do list[#list + 1] = { a = a, att = att } end
  table.sort(list, function(x, y)
    local ax, ay = (x.att == 0) and 99 or x.att, (y.att == 0) and 99 or y.att
    if ax ~= ay then return ax < ay end
    return x.a < y.a
  end)
  if #list == 0 then add(out, c("muted", L("Nadie lo ha jugado todavía. ¡Sé el primero!"))) end
  for _, e in ipairs(list) do
    add(out, nm(e.a) .. "   " .. ((e.att > 0) and c("green", e.att .. "/" .. ns.WOWDLE_TRIES) or c("red", "X/" .. ns.WOWDLE_TRIES)))
  end
  gap(out); header(out, L("Ranking de la semana"))
  add(out, c("muted", L("Cada día acertado suma 7 puntos menos los intentos que gastes.")))
  local pts = {}
  for day, d in pairs(S.wdl) do
    if day > w.day - 7 then
      for a, att in pairs(d) do pts[a] = (pts[a] or 0) + ((att > 0) and (7 - att) or 0) end
    end
  end
  local rk = {}
  for a, p in pairs(pts) do rk[#rk + 1] = { a = a, p = p } end
  table.sort(rk, function(x, y) if x.p ~= y.p then return x.p > y.p end return x.a < y.a end)
  if #rk == 0 then add(out, c("muted", L("Sin partidas esta semana."))) end
  for i = 1, min(10, #rk) do add(out, i .. ".  " .. nm(rk[i].a) .. "   " .. c("accent", rk[i].p .. L(" puntos"))) end
end

local function tabHistoria(S, out)
  intro(out, L("Las mascotas que se fueron y los momentos de la guild."))
  tabCementerio(S, out)
  gap(out)
  tabAlbum(S, out)
end

function UI.RefreshWindow()
  if not win or not win:IsShown() then return end
  -- aviso de version nueva (se quita solo cuando ya la tienes)
  if win.verLabel then
    local nv = ns.db and ns.db.newVer
    if nv and not ns.VersionNewer(nv, ns.VERSION) then ns.db.newVer = nil; nv = nil end
    win.verLabel:SetText("v" .. ns.VERSION .. L("  ·  /mascota ayuda") .. (nv and ("\n|cffffaa33" .. L("Nueva versión: ") .. nv .. "|r") or ""))
  end
  local S = ns.S
  local me = ns.MyKey()
  local need = {} -- pestanas con algo pendiente (punto rojo)
  local out, inp = {}, {}
  local syncing = ns.Comm.Syncing()
  if ns.ReadOnly() then
    header(out, c("red", L("Tu versión del addon es antigua")))
    add(out, c("red", L("La guild pide como mínimo la ") .. tostring(ns.MinVerActive()) .. L(" y tú tienes la ") .. ns.VERSION ..
      L(". Actualízala en CurseForge: hasta entonces no puedes jugar y tus aportaciones se guardan en tu PC.")))
    gap(out)
  end
  if syncing and S then
    local pc = ns.Comm.SyncPct()
    header(out, L("Sincronizando con la guild") .. (pc and (": " .. pc .. "%") or "..."))
    add(out, c("muted", L("Hasta que termine, lo que ves aquí puede no estar al día (nombre, fase, fichas...). Suele tardar uno o dos minutos.")))
    gap(out)
  end
  if not S then
    win.title:SetText("Guild Helper")
    win.subtitle:SetText(IsInGuild() and L("Esperando datos de la guild...") or L("Tienes que estar en una guild"))
    win.chips:SetText("")
    win.hIcon:SetTexture(ItemIcon(ns.STAGE_ICON[0]))
    if syncing then
      header(out, L("Sincronizando con la guild..."))
      add(out, c("muted", L("Recibiendo los datos de la mascota. Suele tardar uno o dos minutos.")))
    else
      add(out, c("muted", L("Todavía no hay mascota. Haced misiones o pescad para que aparezca el huevo.")))
    end
  else
    win.title:SetText(syncing and "Guild Helper" or petName(S))
    win.subtitle:SetText(syncing and L("Sincronizando con la guild...") or (stageText(S) .. L("  ·  generación ") .. S.gen .. "  ·  " .. (STATUS_TXT[displayStatus(S)] or "")))
    win.chips:SetText(ns.Chips() .. L(" fichas"))
    UI.ApplyLook(win.hIcon, S, displayStatus(S))
    -- puntos rojos: cosas que requieren tu atencion
    if S.exp and S.exp.state == "vote" and not S.exp.voters[me] then need.aventuras = true end
    if S.boss and (S.boss.state ~= "vote" or not S.boss.voters[me]) then need.aventuras = true end
    local tm = ns.MyTourMatch()
    if tm and not tm.w and tm.b and (not tm.ready[me] or (S.duels[tm.id] and S.duels[tm.id].turn == me)) then need.torneo = true end
    if (S.elec and not S.elec.done and S.elec.first) or (S.epi and not S.epi.voted[me]) then need.votos = true end
    if ns.AmOfficer() then
      for _, se in ipairs(S.seasons) do if se.prize and not se.delivered then need.fichas = true end end
    end
    for _, d in pairs(S.duels) do
      if (d.state == "pending" and ns.SamePlayer(d.b, me) and not ns.SamePlayer(d.a, me)) or (d.state == "playing" and ns.SamePlayer(d.turn, me)) then need.jugar = true end
    end
  end
  -- secciones de la izquierda y pestanas de la seccion abierta
  local secNow = SEC_OF[currentTab]
  if secNow then
    ns.db.ui.sub = ns.db.ui.sub or {}
    ns.db.ui.sub[secNow.key] = currentTab
  end
  for _, sec in ipairs(SECTIONS) do
    local b = win.secs[sec.key]
    local active = (sec == secNow)
    b:SetBackdropColor(1, 1, 1, active and 0.07 or 0)
    if active then b.mark:Show(); b.label:SetTextColor(T.text[1], T.text[2], T.text[3])
    else b.mark:Hide(); b.label:SetTextColor(T.muted[1], T.muted[2], T.muted[3]) end
    local any = false
    for _, t in ipairs(sec.tabs) do if need[t] then any = true end end
    if any and not active then b.dot:Show() else b.dot:Hide() end
  end
  local opts = {}
  for _, t in ipairs(secNow and secNow.tabs or {}) do opts[#opts + 1] = { key = t, label = TAB_LABEL[t], dot = need[t] and t ~= currentTab } end
  local subH = win.subbar:Set(opts, currentTab, CONTENT_W + 22)
  win.content:ClearAllPoints()
  win.content:SetPoint("TOPLEFT", win.side, "TOPRIGHT", 18, -10 - subH - 10)
  win.content:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -18, 14)
  if S then
    if currentTab == "inicio" then tabEstado(S, out, inp)
    elseif currentTab == "aventuras" then tabAventuras(S, out, inp)
    elseif currentTab == "armario" then tabCosmeticos(S, out)
    elseif currentTab == "diario" then tabDiario(S, out)
    elseif currentTab == "logros" then tabLogros(S, out)
    elseif currentTab == "votos" then tabVotos(S, out, inp)
    elseif currentTab == "ranking" then tabRanking(S, out)
    elseif currentTab == "roster" then tabRoster(S, out, inp)
    elseif currentTab == "personajes" then tabPersonajes(S, out)
    elseif currentTab == "profesiones" then tabProfesiones(S, out, inp)
    elseif currentTab == "bis" then UI.TabBis(S, out, inp)
    elseif currentTab == "prep" then UI.TabPrep(S, out, inp)
    elseif currentTab == "tareas" then UI.TabTareas(S, out, inp)
    elseif currentTab == "reclutar" then tabReclutar(S, out, inp)
    elseif currentTab == "ajustes" then tabAjustes(S, out)
    elseif currentTab == "historia" then tabHistoria(S, out)
    elseif currentTab == "jugar" then tabJugar(S, out, inp)
    elseif currentTab == "wowdle" then tabWowdle(S, out, inp)
    elseif currentTab == "hub" then UI.TabHub(S, out, inp)
    elseif currentTab == "grindr" then UI.TabGrindr(S, out, inp)
    elseif currentTab == "cluewow" then UI.TabClue(S, out, inp)
    elseif currentTab == "gemas" then tabGemas(S, out)
    elseif currentTab == "huida" then UI.RunTabRender(S, out)
    elseif currentTab == "torneo" then tabTorneo(S, out)
    elseif currentTab == "fichas" then tabFichas(S, out, inp)
    elseif currentTab == "perfil" then tabPerfil(S, out, inp)
    elseif currentTab == "ayuda" then tabAyuda(S, out) end
  end
  for i = 1, 3 do
    local w, def = inputs[i], inp[i]
    if def then
      w.label:SetText(def.label); w.btn:SetLabel(def.btn); w.box.fn = def.fn; w.box.onChange = def.onChange
      w.box.mgBis = def.bis or nil
      if def.bis then UI.bisBox = w.box end
      if def.maxLetters then w.box:SetMaxLetters(def.maxLetters) else w.box:SetMaxLetters(80) end
      if def.kind == "picker" then
        if w.def ~= nil and w.def.kind ~= "picker" then w.value = nil end
        w.box:Hide(); w.dd:Show()
        w.dd:SetLabel(w.value and w.value.text or def.placeholder or L("Elige..."))
      else
        w.value = nil
        w.dd:Hide(); w.box:Show()
      end
      w.def = def
      w.holder:Show()
    else
      w.def, w.value = nil, nil
      w.box.onChange = nil
      w.holder:Hide()
    end
  end
  local top = -(#inp * 48) - (#inp > 0 and 6 or 0)
  local stageH = 0
  if currentTab == "jugar" and S then
    UI.ShowStage(0)
    stageH = UI.STAGE_H + 10 -- la mesa va arriba dentro del desplazamiento y las filas debajo
  else
    UI.HideStage()
  end
  if currentTab == "reclutar" then
    UI.ShowRecruitSlider(top)
    top = top - UI.RECRUIT_H - 10
  else
    UI.HideRecruitSlider()
  end
  if currentTab == "personajes" and S and fichaChar and S.gear and S.gear[fichaChar] then
    UI.ShowFicha(top, fichaChar)
    top = top - UI.FICHA_H - 10
  else
    UI.HideFicha()
  end
  local rview = UI.recipeView
  local recipeH = 0
  if currentTab == "profesiones" and S and rview and S.rcp and S.rcp[rview.c] and S.rcp[rview.c][rview.code] then
    recipeH = UI.ShowRecipes(0, rview) + 10 -- el panel va arriba dentro del desplazamiento y las filas debajo
  else
    UI.HideRecipes()
  end
  if currentTab == "aventuras" and S and S.boss and S.boss.state ~= "vote" then
    UI.ShowBoss(top)
    top = top - UI.BOSS_H - 10
  else
    UI.HideBoss()
  end
  if currentTab == "ranking" and S then
    rankBar = rankBar or segBar(win.content, function(k) rankKind = k; UI.RefreshWindow() end)
    local opts2 = {}
    for _, rk in ipairs(RANKS) do opts2[#opts2 + 1] = { key = rk.key, label = rk.label } end
    rankBar:ClearAllPoints()
    rankBar:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
    rankBar:SetPoint("RIGHT", win.content, "RIGHT", -22, 0)
    local h = rankBar:Set(opts2, rankKind, CONTENT_W)
    rankBar:Show()
    top = top - h - 10
  elseif rankBar then
    rankBar:Hide()
  end
  if currentTab == "gemas" and S then
    UI.ShowGems(top)
    top = top - UI.GEMS_H - 10
  else
    UI.HideGems()
  end
  if currentTab == "huida" and S then
    UI.ShowRun(top)
    top = top - (UI.RUN_H + 44) - 10
  else
    UI.HideRun()
  end
  if currentTab == "wowdle" and S then
    UI.ShowWordle(top)
    top = top - UI.WORDLE_H - 10
  else
    UI.HideWordle()
  end
  if currentTab == "hub" and S then
    UI.ShowHub(top)
    top = top - UI.HUB_H - 10
  else
    UI.HideHub()
  end
  if currentTab == "inicio" and S then
    UI.ShowToday(top, S)
    top = top - UI.TODAY_H - 10
  else
    UI.HideToday()
  end
  if currentTab == "cluewow" and S then
    UI.ShowClue(top)
    top = top - UI.CLUE_H - 10
  else
    UI.HideClue()
  end
  if currentTab == "grindr" and S then
    UI.ShowGrindr(top)
    top = top - UI.GRINDR_H - 10
  else
    UI.HideGrindr()
  end
  win.scroll:ClearAllPoints()
  win.scroll:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, top)
  win.scroll:SetPoint("BOTTOMRIGHT", win.content, "BOTTOMRIGHT", -22, 0)
  local y, zebra = recipeH + stageH, false
  for i, def in ipairs(out) do
    local r = getRow(i)
    r:ClearAllPoints()
    local h = def.gap and 10 or (def.header and 26 or ROW_H)
    r:SetPoint("TOPLEFT", win.child, "TOPLEFT", 0, -y)
    -- las frases largas pasan a la fila siguiente (solo cabeceras y huecos no)
    local wrap = (def.wrap ~= false) and not def.header and not def.gap
    r.text:SetWordWrap(wrap and true or false)
    r.text:SetText(ns.TS(def.text))
    r.accent:Hide()
    r.itemId, r.enchId, r.tipNote = def.item, def.ench, def.note
    r:EnableMouse((def.item or def.ench) and true or false)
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
    local nb = (def.btn and 1 or 0) + (def.btn2 and 1 or 0) + (def.btn3 and 1 or 0)
    r.text:SetWidth(CONTENT_W - 20 - nb * 94)
    if wrap then
      local sh = r.text.GetStringHeight and r.text:GetStringHeight()
      if not sh or sh <= 0 then
        local plain = string.gsub(string.gsub(def.text or "", "|c%x%x%x%x%x%x%x%x", ""), "|r", "")
        sh = 12 * math.ceil(#plain / max(20, floor((CONTENT_W - 20 - nb * 94) / 6)))
      end
      h = max(ROW_H, sh + 10)
    end
    r:SetHeight(h)
    y = y + h
    if def.btn then r.btn:SetLabel(def.btn); r.btn:SetKind(def.kind or "ghost"); r.btn.fn = def.fn; r.btn:Show()
    else r.btn:Hide(); r.btn.fn = nil end
    if def.btn2 then
      r.btn2:ClearAllPoints()
      if def.btn then r.btn2:SetPoint("RIGHT", r.btn, "LEFT", -6, 0) else r.btn2:SetPoint("RIGHT", r, "RIGHT", -6, 0) end
      r.btn2:SetLabel(def.btn2); r.btn2:SetKind(def.kind2 or "ghost"); r.btn2.fn = def.fn2; r.btn2:Show()
    else r.btn2:Hide(); r.btn2.fn = nil end
    if def.btn3 and def.btn2 then
      r.btn3:SetLabel(def.btn3); r.btn3:SetKind(def.kind3 or "ghost"); r.btn3.fn = def.fn3; r.btn3:Show()
    else r.btn3:Hide(); r.btn3.fn = nil end
    r:Show()
  end
  for i = #out + 1, #rows do rows[i]:Hide() end
  win.child:SetHeight(max(1, y))
end

---------------------------------------------------------------------------
-- Avisos, resultados y funeral
---------------------------------------------------------------------------
-- big = true: tambien en el centro de la pantalla (retos, tu turno)
---------------------------------------------------------------------------
-- Campanadas de Nochevieja: ventana con cuenta atras y boton de uva
---------------------------------------------------------------------------
local uvasFrame
local function createUvas()
  uvasFrame = CreateFrame("Frame", "MascotaGuildUvas", UIParent, "BackdropTemplate")
  uvasFrame:SetSize(340, 170)
  uvasFrame:SetPoint("TOP", UIParent, "TOP", 0, -140)
  uvasFrame:SetFrameStrata("DIALOG")
  flat(uvasFrame, T.panel, T.border)
  uvasFrame.title = font(uvasFrame, "GameFontNormalLarge", T.accent)
  uvasFrame.title:SetPoint("TOP", uvasFrame, "TOP", 0, -14)
  uvasFrame.title:SetText(L("Campanadas de Nochevieja"))
  uvasFrame.info = font(uvasFrame, "GameFontHighlight", T.text)
  uvasFrame.info:SetPoint("TOP", uvasFrame.title, "BOTTOM", 0, -10)
  uvasFrame.count = font(uvasFrame, "GameFontNormalLarge", T.green)
  uvasFrame.count:SetPoint("TOP", uvasFrame.info, "BOTTOM", 0, -8)
  local b = button(uvasFrame, 160, 34, L("¡Uva!"), "primary", function()
    local ok, res = ns.UvasEat()
    if not ok then UI.Notify(res) end
  end)
  b:SetPoint("BOTTOM", uvasFrame, "BOTTOM", 0, 16)
  local x = button(uvasFrame, 26, 22, "x", "ghost", function() uvasFrame:Hide() end)
  x:SetPoint("TOPRIGHT", uvasFrame, "TOPRIGHT", -6, -6)
end

function UI.UvasTick()
  local t0 = ns.UvasStart()
  local now = GetServerTime()
  if not t0 or now < t0 - 30 or now > t0 + 50 then
    if uvasFrame and uvasFrame:IsShown() then uvasFrame:Hide() end
    if t0 and now > t0 + 40 then ns.UvasFinish() end
    return
  end
  if not uvasFrame then createUvas() end
  if not uvasFrame:IsShown() and not uvasFrame.closedFor then uvasFrame:Show() end
  local dt = now - t0
  if dt < 0 then uvasFrame.info:SetText(L("Empiezan en ") .. (-dt) .. L(" s. ¡Preparad las uvas!"))
  elseif dt <= 35 then
    local i = math.floor(dt / 3) + 1
    uvasFrame.info:SetText((dt % 3 <= 1) and (L("¡DONG! Campanada ") .. i .. L(" de 12")) or (L("Campanada ") .. i .. L(" de 12...")))
  else
    uvasFrame.info:SetText(L("¡Feliz año nuevo!"))
    if dt > 40 then ns.UvasFinish() end
  end
  uvasFrame.count:SetText(ns.UvasCount() .. L(" / 12 uvas"))
end

-- Dia de los Inocentes: un aviso falso al dia (solo en tu pantalla) y luego «¡Inocente!»
function UI.InocentadaTick()
  local S = ns.S
  if not S or not ns.Sim.EventActive(S, GetServerTime(), "inocentes") then return end
  local day = ns.Sim.DayIndex(GetServerTime())
  ns.db.inoDay = ns.db.inoDay or 0
  if ns.db.inoDay == day then return end
  UI._inoWait = (UI._inoWait or (5 + math.random(0, 20))) - 1 -- minutos hasta la broma
  if UI._inoWait > 0 then return end
  ns.db.inoDay = day
  UI.Notify(ns.INOCENTADAS[math.random(1, #ns.INOCENTADAS)], true)
  C_Timer.After(8, function() UI.Notify(L("¡INOCENTE! Era broma. *se ríe muy fuerte*"), true) end)
end

function UI.Notify(text, big)
  if ns.NotifOn("personal", "chat") then ns.Print("|cffffc247" .. text .. "|r") end
  if not ns.NotifOn("personal", "screen") then
    if win and win:IsShown() then UI.RefreshWindow() end
    return
  end
  UI.Say(text)
  snd(8959)
  if big and RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, "Casino: " .. text, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.8, b = 0 })
  end
  if win and win:IsShown() then UI.RefreshWindow() end
end

function UI.GameResult(r)
  if r.rejected then ns.Print(L("Apuesta rechazada: no tenías fichas suficientes.")) return end
  if UI.StageResult(r) then return end -- lo enseña la animacion del casino
  local txt = r.roll .. "   ·   " .. ((r.win > r.bet) and (L("¡ganas ") .. r.win .. L(" fichas!")) or (r.win == r.bet) and L("recuperas la apuesta") or (L("pierdes ") .. r.bet))
  ns.Print(((r.game == "dados") and L("Dados: ") or L("Tragaperras: ")) .. txt)
  UI.Say(txt)
  if r.win > r.bet then sfx("win"); UI.Bounce() else sfx("lose") end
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
    local b1 = button(funeral, 170, 26, L("Escribir epitafio"), "primary", function() funeral:Hide(); UI.OpenTab("votos") end)
    b1:SetPoint("BOTTOMLEFT", funeral, "BOTTOMLEFT", 24, 14)
    local b2 = button(funeral, 170, 26, L("Adiós..."), "ghost", function() funeral:Hide() end)
    b2:SetPoint("BOTTOMRIGHT", funeral, "BOTTOMRIGHT", -24, 14)
  end
  local days = floor((tb.died - tb.born) / C.DAY)
  local cause = ns.CAUSES[tb.cause] or L("murió")
  if tb.cause == "valiente" and tb.by then cause = L("murió estando a cargo de ") .. nm(tb.by)
  elseif tb.cause == "aventura" and tb.by then cause = cause .. L(" (la envió ") .. nm(tb.by) .. ")" end
  UI.ApplyLook(funeral.icon, { gen = tb.gen, start = tb.born, stage = tb.stage }, nil)
  funeral.icon:SetDesaturated(true)
  funeral.title:SetText(L("Descanse en paz, ") .. tb.name)
  funeral.body:SetText(L("Generación ") .. tb.gen .. L(" · vivió ") .. days .. L(" días\n") .. cause ..
    (tb.caretaker and (L("\nSu mejor cuidador fue ") .. nm(tb.caretaker) .. ".") or "") ..
    L("\n\nHa aparecido un huevo nuevo. ¡Proponed nombres!"))
  funeral:Show()
  sfx("coin")
end


function UI.Alert(e)
  local cat = ns.NOTIF_KIND[e.k] or "otros"
  local chatOn, screenOn = ns.NotifOn(cat, "chat"), ns.NotifOn(cat, "screen")
  e = { k = e.k, t = e.t, x = ns.TS(e.x) } -- en el idioma elegido
  if chatOn then ns.Print(e.x) end
  if not screenOn then return end
  if e.k == "death" then showFuneral(); return end
  if e.k == "diary" then UI.Say(L("He escrito en mi diario. Leedlo (pestaña Diario), que salís vosotros.")); return end
  if RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, "Guild Helper: " .. e.x, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.8, b = 0 })
  end
  local PlaySound = function(id) if ns.Notif().sound then return realPlaySound(id) end end
  if e.k == "hatch" or e.k == "stage" or e.k == "branch" or e.k == "legend" or e.k == "rescued" or e.k == "exp_back" then
    pcall(PlaySound, 888)
    UI.Bounce()
  elseif e.k == "sick" or e.k == "rescue_start" or e.k == "exp_vote" or e.k == "boss_vote" or e.k == "boss_fight" or e.k == "tour_draw" then
    pcall(PlaySound, 8959)
  end
  if e.k == "boss_win" or e.k == "tour_win" or e.k == "persona" or e.k == "pot" then pcall(PlaySound, 888); UI.Bounce() end
  if e.k == "boss_vote" then UI.Say(L("¿Peleamos? ¡Votad en la pestaña Aventuras!")) end
  if e.k == "boss_fight" then UI.Say(L("¡A por él! Elegid qué hago en cada turno.")) end
  if e.k == "exp_vote" then UI.Say(L("¿Me mandáis de aventura? ¡Votad en la pestaña Aventuras!")) end
  if e.k == "ach" then pcall(PlaySound, 888); UI.Bounce() end
end

-- si algo falla al pintar, se avisa una vez con el error completo (para poder arreglarlo) y no se repite
local refreshErr
local function reportErr(err)
  if refreshErr then return end
  refreshErr = true
  ns.Print(L("|cffff5555Error en la interfaz (v") .. ns.VERSION .. "):|r " .. tostring(err) .. L("  -- mándaselo a quien mantiene el addon."))
end
function UI.RefreshPet() local ok, err = pcall(refreshPet); if not ok then reportErr(err) end end

function UI.Refresh()
  local ok, err = pcall(refreshPet)
  if not ok then reportErr(err) end
  ok, err = pcall(UI.RefreshWindow)
  if not ok then reportErr(err) end
end

-- tablas de textos de este archivo: se traducen una vez, al saber el idioma
local localized = false
function UI.Localize()
  if ns.lang ~= "en" or localized then return end
  localized = true
  for k, v in pairs(STATUS_TXT) do STATUS_TXT[k] = L(v) end
  for k, v in pairs(TAB_LABEL) do TAB_LABEL[k] = L(v) end
  for _, sec in ipairs(SECTIONS) do sec.label = L(sec.label) end
  for _, g in ipairs(GAMES) do g.label = L(g.label) end
  for _, r in ipairs(RANKS) do
    r.label = L(r.label)
    if r.unit then r.unit = L(r.unit) end
    if r.intro then r.intro = L(r.intro) end
  end
  for k, v in pairs(BJ_OUT) do BJ_OUT[k] = L(v) end
  for k, v in pairs(DAYNAME) do DAYNAME[k] = L(v) end
end
