-- Raid views: fixed controls outside the scrolling rows. No changes to guild data.
local ADDON, ns = ...
local K,UI,L=ns.UIK,ns.UI,ns.L
local US,c=K.state,K.c
local floor,min,max=math.floor,math.min,math.max
local function tr(es,en) return ns.lang=="en" and en or es end
local pool,used={},0
local width
local function start(w)
  width=w
  if not UI.raidPanel then
    UI.raidPanel=CreateFrame("Frame",nil,US.win.content)
    UI.raidPanel:SetAllPoints(US.win.content)
  end
  used=0
  UI.raidPanel:Show()
end
local function acquire(kind,x,y,w,h)
  used=used+1
  local id=kind..used
  local o=pool[id]
  if not o then
    if kind=="boss" then
      o=K.button(UI.raidPanel,w,h,"","ghost")
      o.label:SetWordWrap(false)
    elseif kind=="button" then
      o=K.button(UI.raidPanel,w,h,"","ghost")
      o.label:SetWordWrap(false)
      o:SetScript("OnEnter",function(self)
        local k=self.kind
        self:SetBackdropColor(k.hover[1],k.hover[2],k.hover[3],1)
        if self.tip and GameTooltip then
          GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
          if type(self.tip)=="number" then pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..self.tip)
          else GameTooltip:SetText(self.tip) end
          GameTooltip:Show()
        end
      end)
      o:SetScript("OnLeave",function(self)
        local k=self.kind
        self:SetBackdropColor(k.bg[1],k.bg[2],k.bg[3],1)
        if self.tip and GameTooltip then GameTooltip:Hide() end
      end)
    elseif kind=="bar" then o=K.bar(UI.raidPanel,w,h,{0.52,0.86,0.7})
    else o=K.font(UI.raidPanel,"GameFontHighlightSmall",{0.86,0.9,0.96});o:SetWordWrap(false) end
    pool[id]=o
  end
  o:ClearAllPoints()
  o:SetPoint("TOPLEFT",UI.raidPanel,"TOPLEFT",x,-y)
  o:SetSize(w,h)
  o:Show()
  return o
end
local function label(x,y,w,text)
  local o=acquire("label",x,y,w,22)
  o:SetText(text)
end
local function btn(x,y,w,txt,fn,on,tip,h)
  local b=acquire("button",x,y,w,h or 24)
  b:SetKind(on and "primary" or "ghost")
  b.label:SetWidth(w-6)
  b:SetLabel(txt)
  b.fn,b.tip=fn,tip
  b:EnableMouseWheel(false)
  b:SetScript("OnMouseWheel",nil)
  return b
end
local function redraw()
  UI.resetRaidScroll=true
  UI.RefreshWindow()
end

-- Keep the editing controls in the original editor. The overview reads the same
-- character, spec, bag scan, active effects and custom lists as the editor.
local edit,showAll,folded=false,false,{}
local function meter(index,title,value,pct,warn)
  local w=floor((width-24)/3)
  local x=(index-1)*(w+12)
  label(x,-3,w,c("muted",title))
  label(x,14,w,value)
  local bar=acquire("bar",x,38,w,4)
  if warn then bar:SetStatusBarColor(0.949,0.349,0.349) else bar:SetStatusBarColor(0.349,0.851,0.502) end
  bar:SetValue(pct or 0)
end
local function switchFilter(all)
  showAll,folded=all,{}
  redraw()
end
function UI.PrepOverview(S,out,cls,spec,role,names)
  local groups={{},{},{},{},{}}
  local shop={}
  local seen={}
  local function needItem(id,text)
    if not seen[id] then seen[id]=true; shop[#shop+1]=text end
  end
  local pending,bag,partial=0,false,false
  local focus={ench=2,dur=3,supplies=1}
  local function line(g,slot,what,status,action,item,ench,note)
    local need=action~=nil and g~=4
    if need then pending=pending+1 end
    if need or showAll or g==5 then
      local entries=groups[g]
      entries[#entries+1]={text=slot.." "..what.." "..status,item=item,ench=ench,note=note,
        cells={c("muted",slot),what,status..(action and ("  "..c("muted",action)) or "")},
        raidWidths={min(132,floor(width*.23)),min(204,floor(width*.34))}}
    end
  end
  local rows=ns.PrepRowsFor(cls,spec,role,true)
  local states=ns.PrepScan(rows)
  local have,total=0,0
  for i,r in ipairs(rows) do
    local st=states[i]
    local ok=st.status=="active" or st.status=="other"
    local inBag=st.status=="bag"
    local status=ok and c("green",st.status=="other" and L("llevas otro") or L("puesto"))
      or inBag and c("accent",tr("Mochila","Bags").." x"..st.count) or c("red",L("falta"))
    if r.kind=="potion" and inBag then
      ok=true
      status=c("green",tr("Preparada","Ready").." x"..st.count)
    elseif r.opt and st.status=="missing" then
      status=c("muted",tr("Opcional","Optional"))
    end
    if not r.opt and not st.unchecked then
      total=total+1
      if ok then have=have+1 elseif inBag then bag=true end
    end
    local action
    if st.unchecked then
      status=c("muted",tr("Sin comprobar","Unchecked"))
      if not r.opt then partial=true; action=tr("Revisar","Check") end
    elseif not ok and not r.opt then action=inBag and tr("Activar","Use") or tr("Conseguir","Get") end
    if st.hands then status=status.." · "..st.hands end
    if not st.unchecked and not ok and not r.opt and not inBag and st.id then
      needItem(st.id,"1 × "..(ns.ItemName(st.id) or "#"..st.id).." · "..L(r.label))
    end
    local g=r.opt and 4 or 1
    line(g,L(r.label),ns.ItemText(st.id),status,action,st.id)
    if showAll and r.kind=="potion" then groups[g][#groups[g]].focusKey="pots" end
  end
  if showAll then
    for _,other in ipairs(states.others or {}) do
      if not other.used then line(4,tr("Extra","Extra"),ns.ItemText(other.id),c("green",L("puesto")),nil,other.id) end
    end
  end
  local enchants=ns.PrepEnchFor(cls,spec)
  local good,slots,different=0,0,0
  local function inspect(slot,en)
    local state=ns.EnchantState(slot,en)
    if state=="empty" then return end
    if state=="unknown" then
      partial=true
      line(2,L(ns.SLOT_NAMES[slot] or "?"),tr("Encantamiento","Enchant"),c("muted",tr("Sin comprobar","Unchecked")),tr("Revisar","Check"))
      return
    end
    slots=slots+1
    local custom=type(en)=="table"
    local mismatch=state=="other"
    local ok=state=="ok"
    if ok then good=good+1 end
    local info
    if custom then info=ns.PrepEnchCustomInfo(en) elseif en then info=ns.PrepEnchInfo(en) end
    local what=info and ((info.icon and ("|T"..info.icon..":16:16|t ") or "")..info.name)
      or type(en)=="string" and en or tr("Encantamiento","Enchant")
    local status=ok and c("green",L("encantado")) or mismatch and c("accent",tr("Otro","Different")) or c("red",tr("Sin encantar","Missing"))
    local action
    if mismatch then different=different+1
    elseif not ok then action=tr("Encantar","Enchant") end
    if state=="missing" and en and not (info and info.item and ns.BagHas(info.item)) then
      needItem("e"..slot,L(ns.SLOT_NAMES[slot] or "?").." · "..(info and info.name or type(en)=="string" and en or tr("Encantamiento","Enchant")))
    end
    line(mismatch and 5 or 2,L(ns.SLOT_NAMES[slot] or "?"),what,status,action,info and info.item,info and info.ench,
      info and info.note and L("Hay 5 variantes de este arcano, una por estadística: elige la que necesites."))
  end
  if enchants then
    for _,key in ipairs(ns.PREP_ENCH_ORDER) do
      if enchants[key] then inspect(ns.PREP_ENCH_SLOT[key],enchants[key]) end
    end
  else
    for _,slot in ipairs(ns.PREP_ENCHANT_SLOTS) do inspect(slot) end
  end
  local _,low,slot=ns.PrepGear()
  local damaged=low and low<50
  if low then line(3,L(ns.SLOT_NAMES[slot] or "?"),tr("Pieza más dañada","Lowest durability"),c(damaged and "red" or "green",low.."%"),damaged and tr("Reparar","Repair") or nil) end
  local unknown=tr("Sin datos","Unavailable")
  meter(1,L("Consumibles"),total>0 and (have.." / "..total..tr(" preparados"," ready")) or "-",100*have/max(1,total))
  meter(2,L("Encantamientos"),slots>0 and (slots..tr(" revisados"," checked")..(different>0 and (" · "..different..tr(" dif."," diff.")) or "")) or unknown,100*(good+different)/max(1,slots))
  meter(3,tr("Durabilidad mínima","Lowest durability"),low and low.."%  "..L(ns.SLOT_NAMES[slot] or "?") or unknown,low,damaged)
  local specLabel=names[spec] and L(names[spec]) or ("Spec "..spec)
  label(0,53,width-276,c("accent",specLabel).."  ·  "..tr("Pendientes","Pending").." ("..pending..")")
  btn(width-272,52,98,tr("Pendiente","Pending"),function() switchFilter(false) end,not showAll)
  btn(width-170,52,65,tr("Todo","All"),function() switchFilter(true) end,showAll)
  btn(width-101,52,101,L("Actualizar"),function() UI.RefreshWindow() end)
  UI.raidTop=84
  if spec~=ns.CheckSpec(cls) then
    K.add(out,c("accent",tr("Vista previa · En banda se usa ","Preview · Raid check uses ")..L(names[ns.CheckSpec(cls)] or "?")),
        tr("Automática","Auto"),function() UI.dayPrep=nil;redraw() end,"ghost")
  end
  UI.prepShopping=shop
  if #shop>0 then
    out[#out+1]={text=c("accent",tr("Lista de compra","Shopping list").." ("..#shop..")"),btn=L("Copiar"),
      fn=function() UI.ShowCopy(tr("Lista de compra","Shopping list"),table.concat(shop,"\n")) end,kind="ghost"}
  end
  local titles={L("Consumibles"),L("Encantamientos"),tr("Durabilidad","Durability"),tr("Opcionales y extras","Optional and extra"),tr("Mejoras sugeridas · ya encantado","Suggested upgrades · already enchanted")}
  if different>0 then focus.ench=5 end
  if #groups[1]==0 then focus.supplies=4 end
  for i,list in ipairs(groups) do
    if #list>0 then
      local function toggle() folded[i]=not folded[i]; UI.RefreshWindow() end
      out[#out+1]={focusKey=focus[UI.focusKey]==i and UI.focusKey or nil,fold=true,text=c("accent",titles[i].."  ("..#list..")"),btn=folded[i] and tr("Desplegar","Expand") or tr("Plegar","Collapse"),fn=toggle}
      if not folded[i] then for _,row in ipairs(list) do out[#out+1]=row end end
    end
  end
  if UI.focusKey=="pots" then
    local found=false
    for _,row in ipairs(out) do if row.focusKey=="pots" then found=true; break end end
    if not found then
      K.add(out,c("muted",tr("No hay pociones en esta lista.","No potions in this list.")))
      out[#out].focusKey="pots"
    end
  end
  if partial or not low or slots==0 then K.add(out,c("muted",tr("Faltan datos de equipo. Pulsa Actualizar para volver a comprobarlo.","Gear data incomplete. Refresh to check again.")))
  elseif pending==0 and not showAll then K.add(out,c("green",tr("Sin tareas pendientes en tu lista.","Nothing pending on your list."))) end
  if bag then K.add(out,c("muted",tr("Ya tienes consumibles en la mochila. Úsalos cuando empiece la banda.","You have supplies in your bags. Use them at raid start."))) end
end

local function prep(S,out,inp)
  if UI.focusKey then edit,showAll,folded=false,true,{} end
  local editing=edit or UI.prepChar~=nil
  btn(width-113,-49,119,editing and tr("Volver","Back") or tr("Editar lista","Edit list"),function()
    edit=not editing
    UI.prepChar,UI.prepViewSpec,UI.prepSel=nil,nil,nil
    redraw()
  end,editing)
  if ns.AmOfficer() and ns.RCStart then
    btn(width-256,-49,137,L("Repasar la banda"),function()
      local ok,e=ns.RCStart()
      if not ok then ns.Print(e) end
    end,false,tr("Consumibles por jugador, composición y grupos","Player supplies, composition and parties"))
  end
  UI.TabPrep(S,out,inp,not editing)
end
local page,offset,lastFilter,lastRaid="items",0,nil,nil
local function chooseRaid(inst)
  US.lootInst,US.lootFilter,UI.lootBoss=inst,nil,nil
  page,offset=page=="roll" and "roll" or "items",0
  redraw()
end
local function raids(view)
  local options=view.raids
  if #options<=3 then
    local w=min(144,floor((width-108)/3))
    for i,raid in ipairs(options) do
      btn(width+6-(#options-i+1)*(w+4),-49,w,raid.name,function() chooseRaid(raid.inst) end,view.inst==raid.inst,raid.name)
    end
  else
    local pick
    pick=btn(width-202,-49,208,ns.LootRaidName(view.inst).."  v",function()
      local choices={}
      for _,raid in ipairs(options) do choices[#choices+1]={text=raid.name,value=raid.inst} end
      K.openPopup(pick,choices,function(o) chooseRaid(o.value) end)
    end)
  end
end
local function reserves(view)
  local mine,locked,inst=view.mine,view.locked,view.inst
  local count=(mine[1] and 1 or 0)+(mine[2] and 1 or 0)
  local double=mine[1] and mine[1]==mine[2]
  label(0,0,120,c("accent",double and tr("SR · mejor de 2","SR · best of 2") or (tr("Mis reservas","My reserves").."  "..count.."/2")))
  local w=floor((width-246)/2)
  for i=1,2 do
    local x=120+(i-1)*w
    local id=mine[i]
    if id then
      btn(x,0,w-(locked and 4 or 31),ns.ItemText(id),function() ns.ChatItemClick(id) end,false,id)
      if not locked then
        btn(x+w-29,0,24,"x",function()
          local current=ns.MyReserves(inst)
          if ns.ReservesLocked(inst) or current[i]~=id then redraw();return end
          local ok,e=ns.RemoveReserve(inst,i)
          if not ok then ns.Print(e) end
          UI.RefreshWindow()
        end,false,L("Quitar"))
      end
    else label(x+5,0,w-6,c("muted",i..".  "..L("(libre)"))) end
  end
  label(width-124,-6,124,locked and c("red",tr("Bloqueadas","Locked")) or c("green",tr("Abiertas","Open")))
  label(width-124,9,124,c("muted",tr("Reinicio: miércoles","Reset: Wednesday")))
end
-- Sólo el selector de jefes de las reservas. IDs de CreatureDisplayInfo de
-- Forever (OneForAll, datos de las tres bandas), no IDs de objeto o de NPC.
local displays={
  Chillhowl=141938, ["Khalith the Dreadspinner"]=144154, ["Elder Tangleclaw"]=145087,
  ["Well of Sorrow"]=144287, Amethrax=144670, ["Del'lynar Songwood"]=142070,
  ["Ravus and Darlissa"]=105317, ["Sonya Darkhallow"]=142071,
  Bandalar=136071, ["Ancient of Decay"]=137771, ["Sylvestris Dusksong"]=140306,
  ["Old Gloomlurker"]=140148, ["Gharalis the Abyssal"]=138177, ["Kathris the Haunted"]=136184,
  ["Elder Minderel"]=138023, ["Anara Chillwind"]=136065, ["Tracker Stillwind"]=136167,
  ["Council of Thorns"]=136168, ["The Wild King"]=136172, ["Nythus the Dreambound"]=137726,
  Onyxia=8570,
}
-- Para el batallón usamos a Vaelorian, no al controlador invisible del encuentro.
local creatures={Umbrinoth=259913, ["Time-Lost Battalion"]=250081}
local icons={
  Trash="Ability_DualWield", Unknown="INV_Misc_QuestionMark", ["?"]="INV_Misc_Bag_10",
  ["Time-Lost Battalion"]="Spell_Holy_BorrowedTime", Umbrinoth="Spell_Shadow_Shadowform",
}
local short={
  ["Khalith the Dreadspinner"]="Khalith", ["Nythus the Dreambound"]="Nythus",
  ["Gharalis the Abyssal"]="Gharalis", ["Kathris the Haunted"]="Kathris",
  ["Sylvestris Dusksong"]="Sylvestris", ["Del'lynar Songwood"]="Del'lynar",
  ["Ravus and Darlissa"]="Ravus / Darlissa", ["Time-Lost Battalion"]=tr("Batallón","Battalion"),
}
local preview, hovered, loading = nil, nil, {}
local function paintFace(tex,key)
  local id=displays[key]
  if tex.faceKey==key and tex.faceID==id then return end
  tex.faceKey,tex.faceID=key,id
  tex:SetTexture(nil)
  if id and SetPortraitTextureFromCreatureDisplayID then
    local ok,result=pcall(SetPortraitTextureFromCreatureDisplayID,tex,id)
    if ok and result~=false then return end
  end
  tex:SetTexture("Interface\\Icons\\"..(icons[key] or "Ability_Creature_Cursed_02"))
end

-- Sólo dos NPC sin display fijo. Se consulta una vez por sesión fuera de combate.
-- El modelo invisible se vacía al terminar. Las filas sólo usan texturas estáticas.
local function resolveFace(key)
  local npc=creatures[key]
  if not npc or displays[key] or loading[key] or not SetPortraitTextureFromCreatureDisplayID
      or not C_Timer or not C_Timer.After or (InCombatLockdown and InCombatLockdown()) then return end
  loading[key]=true
  local ok,m=pcall(CreateFrame,"PlayerModel",nil,UIParent)
  if not ok or not m then return end
  m:SetSize(1,1);m:SetPoint("CENTER");m:SetAlpha(0)
  local done=false
  local function finish(timeout)
    if done then return end
    local read,id=pcall(m.GetDisplayInfo,m)
    local valid=read and type(id)=="number" and id>0
    if not valid and not timeout then return end
    done=true
    pcall(m.SetScript,m,"OnModelLoaded",nil)
    m:Hide();pcall(m.ClearModel,m)
    if not valid then return end
    displays[key]=id
    for _,b in pairs(pool) do
      if rawget(b,"bossKey")==key then paintFace(b.face,key) end
    end
    if preview and hovered and hovered.bossKey==key then paintFace(preview.face,key) end
  end
  pcall(m.SetScript,m,"OnModelLoaded",function() finish(false) end)
  local set=pcall(m.SetCreature,m,npc)
  finish(not set)
  if not done then C_Timer.After(4,function() finish(true) end) end
end

local function hideFace(b)
  if preview and hovered==b then hovered=nil;preview:Hide() end
end
local function showFace(b)
  if not preview then
    preview=CreateFrame("Frame",nil,UI.raidPanel,"BackdropTemplate")
    preview:SetFrameStrata("TOOLTIP");preview:SetClampedToScreen(true)
    preview:SetSize(252,60)
    local white="Interface\\Buttons\\WHITE8X8"
    preview:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=1})
    preview:SetBackdropColor(.06,.09,.13,.98);preview:SetBackdropBorderColor(.65,.49,.25,1)
    preview.face=preview:CreateTexture(nil,"ARTWORK")
    preview.face:SetSize(48,48);preview.face:SetPoint("LEFT",6,0)
    preview.title=preview:CreateFontString(nil,"OVERLAY","GameFontNormal")
    preview.title:SetPoint("LEFT",62,0);preview.title:SetWidth(182);preview.title:SetJustifyH("LEFT")
  end
  hovered=b
  preview:ClearAllPoints();preview:SetPoint("LEFT",b,"RIGHT",6,0)
  preview.title:SetText(b.tip);paintFace(preview.face,b.bossKey);preview:Show()
end

local function bossButton(g,y,w,selected)
  local b=acquire("boss",0,y,w,24)
  if not rawget(b,"face") then
    b.rim=b:CreateTexture(nil,"BACKGROUND")
    b.rim:SetSize(22,22);b.rim:SetPoint("LEFT",3,0)
    b.face=b:CreateTexture(nil,"ARTWORK")
    b.face:SetSize(20,20);b.face:SetPoint("LEFT",4,0)
    b.label:ClearAllPoints();b.label:SetPoint("LEFT",29,0);b.label:SetJustifyH("LEFT")
    b.amount=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    b.amount:SetWidth(24);b.amount:SetPoint("RIGHT",-5,0);b.amount:SetJustifyH("RIGHT")
    b:SetScript("OnEnter",function(self)
      local k=self.kind
      self:SetBackdropColor(k.hover[1],k.hover[2],k.hover[3],1)
      showFace(self)
    end)
    b:SetScript("OnLeave",function(self)
      local k=self.kind
      self:SetBackdropColor(k.bg[1],k.bg[2],k.bg[3],1)
      hideFace(self)
    end)
    b:SetScript("OnHide",hideFace)
  end
  b.bossKey=g.key
  b.tip=g.key=="Chillhowl" and "Deepscar Matriarch (Chillhowl)" or g.label
  b:SetKind(selected and "primary" or "ghost")
  b.label:SetWidth(max(1,w-60))
  b:SetLabel(g.label)
  if short[g.key] and (w<178 or (b.label.IsTruncated and b.label:IsTruncated())) then b:SetLabel(short[g.key]) end
  b.amount:SetText(tostring(#g.ids))
  if selected then
    b.rim:SetColorTexture(1,.8,.31,1);b.amount:SetTextColor(.16,.10,.03)
  else
    b.rim:SetColorTexture(.08,.09,.12,1);b.amount:SetTextColor(.77,.8,.85)
  end
  paintFace(b.face,g.key);resolveFace(g.key)
  b.fn=function() UI.lootBoss=g.key;redraw() end
  b:EnableMouseWheel(false);b:SetScript("OnMouseWheel",nil)
  return b
end

local function bossList(view)
  local groups=view.groups
  if not groups or #groups==0 then return end
  local inset=min(199,floor(width*.32))
  UI.raidInset=inset
  local height=(US.win.content:GetHeight() or ((US.win:GetHeight() or 560)-192))-UI.raidTop-54
  local count=max(3,floor(height/27))
  local overflow=#groups>count
  if overflow then count=count-1 end
  if lastFilter~=view.filter or lastRaid~=view.inst then offset=0 end
  lastFilter,lastRaid=view.filter,view.inst
  local limit=max(0,#groups-count)
  offset=min(offset,limit)
  local function move(step)
    offset=min(limit,max(0,offset+step))
    UI.RefreshWindow()
  end
  local y=UI.raidTop+54
  if overflow then
    btn(0,y,35,"<",function() move(-count) end)
    label(41,y,inset-87,(offset+1).."-"..min(offset+count,#groups).." / "..#groups)
    btn(inset-44,y,34,">",function() move(count) end)
    y=y+27
  end
  for i=1,min(count,#groups-offset) do
    local g=groups[i+offset]
    local b=bossButton(g,y,inset-10,view.selected==g)
    if overflow then
      b:EnableMouseWheel(true)
      b:SetScript("OnMouseWheel",function(_,d) move(-d) end)
    end
    y=y+27
  end
end
local function loot(S,out,inp)
  local live=ns.AmOfficer() and ((ns.LootRoll and not ns.LootRoll.watch) or ns.lootWindowOpen)
  local view={page=page,boss=UI.lootBoss}
  ns.UITabs.tabBotin(S,out,inp,view)
  raids(view)
  local y=0
  if view.mine then reserves(view);y=36 end
  local tabs={{"items",tr("Botín","Loot")},{"guild",tr("Reservas de la guild","Guild reserves")},
    {"roll",live and tr("Reparto activo","Live roll") or tr("Reparto y +1","Rolls and +1")},{"history",tr("Historial","History")}}
  local x=0
  for i,t in ipairs(tabs) do
    local w=floor(width*({.18,.34,.27,.21})[i])-4
    local b=btn(x,y,w,t[2],function() page=t[1];redraw() end,page==t[1],t[2])
    if i==3 and live and page~="roll" then b:SetKind("success") end
    x=x+w+4
  end
  UI.raidTop=y+32
  if not view.inst then K.add(out,c("muted",tr("No hay bandas disponibles.","No raids available."))) end
  if page=="items" then bossList(view) end
end

function UI.RaidView(tab,S,out,inp,w)
  start(w)
  for _,o in pairs(pool) do o:Hide() end
  if tab=="prep" then prep(S,out,inp) else loot(S,out,inp) end
end
