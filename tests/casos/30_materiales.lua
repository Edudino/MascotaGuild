print("Materiales interactivos en Profesiones")
local h=dofile("harness.lua")
local a=h.Client("Caro Paz",0)
h.Login(a);h.Settle(60);a.ns.Recompute()
local n,e,u=a.ns,a.env,a.ns.UI
local names={[2840]="Barra de cobre",[2589]="Paño de lino",[2862]="Piedra de afilar",[2835]="Piedra férrea"}
local function link(id) return "|cffffffff|Hitem:"..id.."|h["..names[id].."]|h|r" end
e.C_Item.GetItemInfo=function(id)
  if id==names[2840] then id=2840 end
  if names[id] then return names[id],link(id) end
end
a.trade={line="Herrería",recipes={2660},items={[2660]=2862}}
e.GetTradeSkillNumReagents=function() return 2 end
e.GetTradeSkillReagentInfo=function(_,j) return j==1 and names[2840] or names[2589],1,j+1 end
e.GetTradeSkillReagentItemLink=function(i,j) assert(i==2);return link(j==1 and 2840 or 2589) end
local _,ids,items=n.ReadRecipes()
local lines,rows=n.RecipeMaterials(2660)
check(lines[1]=="2 × Barra de cobre" and rows[1].item==2840 and rows[2].item==2589,"el enlace de cada material se obtiene de su posición")
e.GetTradeSkillReagentItemLink=function() return nil end
n.ReadRecipes()
check(n.db.reagents[2660].items[2]==2589,"una lectura incompleta no borra un enlace válido")
n.S.rcp[a.guid]={[2]={s=n.EncodeRecipes(ids,items)}}
local function action(label)
  for _,row in ipairs(u._rows) do
    if row:IsShown() then
      for _,b in ipairs({row.btn,row.btn2}) do
        if b:IsShown() and b.label:GetText()==label then b.fn();return true end
      end
    end
  end
end
local function find(id)
  for _,row in ipairs(u._rows) do
    if row:IsShown() and rawget(row,"itemId")==id then return row end
  end
end
u.OpenTab("profesiones")
assert(action("Mostrar todo") and action("Materiales"))
local copper,cloth=find(2840),find(2589)
check(find(2862) and copper and cloth and copper~=cloth and copper.text:GetText():find("|T102840",1,true)
  and cloth.text:GetText():find("3 ×",1,true),"producto y materiales son filas distintas con icono y cantidad")
local tip,chat
e.GameTooltip.SetHyperlink=function(_,s) tip=s end
e.IsShiftKeyDown=function() return true end
e.ChatEdit_InsertLink=function(s) chat=s end
copper:GetScript("OnEnter")(copper)
check(tip=="item:2840","el tooltip apunta al primer ingrediente")
cloth:GetScript("OnEnter")(cloth)
cloth:GetScript("OnMouseUp")(cloth,"LeftButton")
check(tip=="item:2589" and chat==link(2589),"el segundo ingrediente tiene su propia ficha y enlace de chat")
check(action("Ocultar") and not find(2589) and find(2862),"plegar materiales elimina los enlaces de filas reutilizadas")
n.db.reagents[2660]={"2 × Barra de cobre","1 × Sin identificar"}
local _,legacy=n.RecipeMaterials(2660)
check(legacy[1].item==2840 and not legacy[2].item and legacy[2].name=="Sin identificar","recupera la caché antigua sin inventar enlaces")
e.C_Item.GetItemInfoInstant=function(name) if name==names[2589] or name=="Sin identificar" then return 2589 end end
n.db.reagents[2660][3]="3 × Paño de lino"
local _,resolved=n.RecipeMaterials(2660)
check(not resolved[2].item and resolved[3].item==2589,"valida el nombre que devuelve la búsqueda instantánea")
a.trade=nil
e.GetNumCrafts=function() return 1 end
e.GetCraftDisplaySkillLine=function() return "Encantamiento" end
e.GetCraftInfo=function() return "Otro","","optimal" end
e.GetCraftRecipeLink=function() return "spell:1001" end
e.GetCraftNumReagents=function() return 1 end
e.GetCraftReagentInfo=function() return names[2589],5,2 end
e.GetCraftReagentItemLink=function() return link(2589) end
n.ReadRecipes()
local _,craft=n.RecipeMaterials(1001)
check(craft[1].item==2589,"enlaces de la ventana clásica de encantamiento")
e.C_TradeSkillUI={GetRecipeSchematic=function()
  return {outputItemID=2862,reagentSlotSchematics={
    {quantityRequired=3,reagents={{itemID=2840},{itemID=2835}}},
    {quantityRequired=0,reagents={{itemID=2589}}}}}
end}
local text,opts,product=n.RecipeMaterials(2660)
check(#text==1 and #opts==2 and opts[2].alt and opts[2].item==2835 and product==2862,"alternativas de una receta moderna sin duplicar cantidades")
assert(action("Materiales"))
check(find(2835) and find(2835).text:GetText():find("o  ",1,true) and not find(2589),"las alternativas tienen su propio tooltip y se distinguen con o")
local get=e.C_Item.GetItemInfo
e.C_Item.GetItemInfo=function(id) if id~=70001 then return get(id) end end
e.C_TradeSkillUI=nil
n.db.reagents[2660]={"4 × Material nuevo",items={70001}}
u.RefreshWindow()
check(find(70001) and find(70001).text:GetText():find("Material nuevo",1,true),"si el objeto tarda, conserva el nombre conocido y el tooltip")
names[70001]="Material cargado"
e.C_Item.GetItemInfo=get
h.Settle(.8,.1)
check(find(70001) and find(70001).text:GetText():find("Material cargado",1,true),"actualiza el nombre al cargar el objeto")
