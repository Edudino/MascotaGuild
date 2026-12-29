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
function pet:SetSize(w) width=w end
function pet.xpbar:SetSize(w) xpWidth=w end
function pet.barH:SetSize(_,height) barHeight=height end
ui.SetPetCompact(true)
check(not pet.openBtn:IsShown() and not pet.pill:IsShown() and barHeight==4,"Mascota compacta")
ui.SetPetCompact(false)
check(pet.openBtn:IsShown() and pet.pill:IsShown() and xpWidth==width-24,"Mascota completa con margen en la barra")
for _,tab in ipairs({"hub","jugar","wowdle","grindr","gemas","cluewow","huida","hub"}) do
  ui.OpenTab(tab)
  check(n.UIK.state.currentTab==tab,"Abrir "..tab.." con el tema Odyn")
end
