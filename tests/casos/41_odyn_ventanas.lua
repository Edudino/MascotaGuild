print("41. Ventanas Odyn")
local h=dofile("harness.lua")
local cl=h.Client("Odyn Luz",0)
h.Login(cl)
h.Settle(30,.25)
local n,e=cl.ns,cl.env
local ui,t=n.UI,n.UIK.palette
local f=e.CreateFrame("Frame",nil,e.UIParent,"BackdropTemplate")
local bg,border
function f:SetBackdropColor(r,g,b) bg={r,g,b} end
function f:SetBackdropBorderColor(r,g,b) border={r,g,b} end
n.UIK.panel(f,30)
local function same(a,b) return a and a[1]==b[1] and a[2]==b[2] and a[3]==b[3] end
check(same(bg,t.bg) and same(border,t.border),"Panel Odyn con el fondo y borde del tema")
local function click(b) b:GetScript("OnClick")(b) end
f:Show()
click(ui.OdynClose(f))
check(not f:IsShown(),"El cierre de Odyn oculta la ventana")
local clicks=0
local b=n.FancyButton(f,100,28,134400,"Necesidad","primary",function() clicks=clicks+1 end)
b:SetUsable(false,"No disponible")
click(b)
check(clicks==0 and b.tipText=="No disponible" and b.kind.bg==t.ghost,"Tirada bloqueada con motivo")
b:SetUsable(true)
click(b)
check(clicks==1 and not rawget(b,"tipText") and b.kind.bg==t.accent,"Tirada reactivada con el color principal")
local pet=ui.PetFrameForTests()
local width,xpWidth,barHeight
local xpAnchor
function pet:SetSize(w) width=w end
function pet.xpbar:SetSize(w) xpWidth=w end
function pet.xpbar:ClearAllPoints() xpAnchor=nil end
function pet.xpbar:SetPoint(...) xpAnchor={...} end
function pet.barH:SetSize(_,height) barHeight=height end
ui.SetPetCompact(true)
check(not pet.openBtn:IsShown() and not pet.pill:IsShown() and barHeight==4,"Mascota compacta")
check(xpAnchor[1]=="BOTTOMLEFT" and xpAnchor[2]==pet.strip and xpAnchor[3]=="BOTTOMRIGHT"
  and xpAnchor[4]==0 and xpAnchor[5]==0 and xpWidth==width-4,"La barra compacta coincide con el extremo de la franja dorada")
ui.SetPetCompact(false)
check(pet.openBtn:IsShown() and pet.pill:IsShown() and xpWidth==width-24,"Mascota completa con margen en la barra")
check(xpAnchor[2]==pet and xpAnchor[4]==12 and xpAnchor[5]==10,"El formato completo recupera sus márgenes")
for _,tab in ipairs({"hub","jugar","wowdle","grindr","gemas","cluewow","huida","hub"}) do
  ui.OpenTab(tab)
  check(n.UIK.state.currentTab==tab,"Abrir "..tab.." con el tema Odyn")
end

-- Registrar la textura que se aplica a la cabecera, no la del acceso flotante.
local function headerIcon(client)
  local ns=client.ns
  ns.UI.CreateWindow()
  local icon=ns.UIK.state.win.hIcon
  local texture
  function icon:SetTexture(value) texture=value end
  return function(tab)
    texture=nil
    ns.UI.OpenTab(tab)
    return texture
  end
end
local full=headerIcon(cl)
local portrait=full("inicio")
check(portrait and not tostring(portrait):find("SimsOfOdyn"),"Retrato de la mascota en Inicio")
local solo=h.Client("Odyn Mar",3)
solo.saved={ui={onlyGuild=true}}
h.Login(solo)
h.Settle(30,.25)
local guild=headerIcon(solo)
for _,section in ipairs(ui.SECTIONS) do
  if section.key=="guild" then
    for _,tab in ipairs(section.tabs) do
      check(full(tab)==portrait,"Modo completo conserva la mascota en "..tab)
      check(tostring(guild(tab)):find("SimsOfOdyn$")~=nil,"Solo Guild muestra el logo en "..tab)
    end
  end
end
