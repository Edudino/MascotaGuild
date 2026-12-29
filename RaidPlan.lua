-- Repaso en memoria. Nunca mueve jugadores ni manda órdenes al chat.
local ADDON,ns=...
local function tr(es,en) return ns.lang=="en" and en or es end
local function read(fn,...)
  if type(fn)~="function" then return end
  local ok,v=pcall(fn,...)
  if ok and not (issecretvalue and issecretvalue(v)) then return v end
end
-- Cobertura de banda (no puntúa intercambios). Rangos con el mismo nombre.
local buffs={
  {"Fortaleza","Fortitude","PRIEST",1243,21562},
  {"Intelecto","Intellect","MAGE",1459,23028},
  {"Marca","Mark","DRUID",1126,21849},
  {"Grito de batalla","Battle Shout","WARRIOR",6673},
  {"Líder de la manada","Leader of the Pack","DRUID",17007,24932},
  {"Aura de lechúcico","Moonkin Aura","DRUID",24858,24907},
  {"Disparo certero","Trueshot Aura","HUNTER",19506},
  {"Fuerza de la tierra","Strength of Earth","SHAMAN",8075,8076},
  {"Gracia del aire","Grace of Air","SHAMAN",8835,8836},
  {"Viento furioso","Windfury","SHAMAN",8512,8515},
  {"Lengua de fuego","Flametongue","SHAMAN",8227,8253},
  {"Reyes","Kings","PALADIN",20217,25898},
}
local function known(id)
  return read(IsPlayerSpell,id) or read(IsSpellKnown,id) or read(C_SpellBook and C_SpellBook.IsSpellKnown,id)
end
local function hasSpell(b)
  for i=4,#b do if known(b[i]) then return true end end
end
local function spellName(id)
  return read(C_Spell and C_Spell.GetSpellName,id) or read(GetSpellInfo,id)
end

-- Extensión de la respuesta existente. Un único mensaje, sin inspecciones remotas.
function ns.RCProfile(cls,auras,spec)
  local sp=spec or ns.CurrentSpec(cls) or 0
  local me=ns.S and ns.S.roster and ns.S.roster[ns.Me()]
  local role=read(UnitGroupRolesAssigned,"player")
  role=({TANK="tank",HEALER="heal",DAMAGER="dps"})[role] or (me and me.role)
  local r=role=="tank" and "T" or role=="heal" and "H" or role=="dps" and "D" or "U"
  local kit=""
  if cls=="PRIEST" and known(15286) then kit=kit.."V" end
  if cls=="SHAMAN" and (known(16190) or known(17354) or known(17359) or known(17360)) then kit=kit.."M" end
  if cls=="SHAMAN" and (known(5675) or known(10495) or known(10496) or known(10497)) then kit=kit.."S" end
  if cls=="WARLOCK" and read(UnitExists,"pet") then
    for _,id in ipairs({6307,7804,7805,11766,11767}) do
      if read(IsSpellKnown,id,true) then kit=kit.."I"; break end
    end
  end
  if cls=="PALADIN" then
    if known(19746) then kit=kit.."C" end
    if known(465) then kit=kit.."A" end
  end
  local cover={}
  for i,b in ipairs(buffs) do
    local active,resolved=false,false
    for j=4,#b do
      local name=spellName(b[j])
      if name then resolved=true end
      if name and auras and auras[name] then active=true;break end
    end
    local source=b[3]==cls and hasSpell(b)
    cover[i]=source and (active and "B" or resolved and "P" or "K") or active and "A" or resolved and "-" or "?"
  end
  return sp..r..kit..":"..table.concat(cover)
end

-- Los id se traducen en el cliente que los recibe. Prioridad a los obligatorios.
function ns.RCDetails(rows,res,limit)
  local items={}
  for i,r in ipairs(rows) do
    local v=res[i]
    if v and v.status~="active" and v.status~="other" then
      local id=tonumber(v.id)
      local status=v.status=="bag" and "B" or v.status=="missing" and "M" or "U"
      if v.unchecked then status="U" end
      if r.opt then status=status=="M" and "O" or nil
      elseif not id or id<1 or id>9999999 then status,id="U",0
      elseif r.kind=="potion" and status=="B" then status=nil end
      if status and id then
        local parts={status..id}
        if status=="M" then
          for _,alt in ipairs(r.ids or {}) do
            local other=tonumber(alt)
            if other and other~=id and other>0 and other<10000000 then parts[#parts+1]=other end
          end
        end
        items[#items+1]={s=status,parts=parts}
      end
    end
  end
  local out,left,partial={},limit-1,false
  for _,k in ipairs({"M","B","U","O"}) do
    for _,v in ipairs(items) do
      if v.s==k then
        local a=v.parts[1]
        if #a+1<=left then
          out[#out+1]=a
          v.index=#out
          left=left-#a-1
        elseif k~="O" then partial=true end
      end
    end
  end
  for _,v in ipairs(items) do
    if v.index then
      for i=2,#v.parts do
        local alt="/"..v.parts[i]
        if #alt<=left then out[v.index]=out[v.index]..alt;left=left-#alt
        else partial=true;break end
      end
    end
  end
  return (partial and "!" or "=")..table.concat(out,",")
end
function ns.RCDecode(a,profile,detail)
  if type(profile)=="string" then
    local sp,role,kit,b=profile:match("^([0-4])([HTDU])([VMCASI]*):([ABPK?%-]+)$")
    if sp and #b==#buffs then a.sp,a.role,a.kit,a.cover=tonumber(sp),role,kit,b end
  end
  if type(detail)~="string" or not detail:match("^[!=]") then return end
  a.partial=detail:sub(1,1)=="!"
  a.details={}
  for token in detail:sub(2):gmatch("[^,]+") do
    local kind,ids=token:match("^([MBUO])(%d[%d/]*)$")
    local list={}
    for id in (ids or ""):gmatch("%d+") do
      if #id<=7 then list[#list+1]=tonumber(id) end
    end
    if list[1] then
      a.details[#a.details+1]={kind=kind,ids=list}
      if kind=="B" then a.inBag=true elseif kind=="M" then a.missing=true elseif kind=="U" then a.unknown=true end
    else a.partial=true end
  end
end
local function title(k)
  if k=="B" then return tr("Sin usar","Not used") end
  if k=="M" then return tr("Falta","Missing") end
  if k=="O" then return tr("Opcional","Optional") end
  return tr("Sin datos","Unknown")
end
local function item(id)
  if id==0 then return "?" end
  return ns.PrepName(id)
end
function ns.RCDetailText(a,brief)
  if not a then return tr("Sin respuesta","No reply") end
  if not a.details then return tr("Sin detalle · versión anterior","No details · older version") end
  local lines={}
  for _,v in ipairs(a.details) do
    if not brief or v.kind~="O" then
      local names={}
      for i,id in ipairs(v.ids) do
        names[i]=item(id)
        if brief then break end
      end
      local line=title(v.kind).." · "..table.concat(names,tr(" o "," or "))
      if brief and #lines>0 and #table.concat(lines,", ")+#line>150 then return table.concat(lines,", ").."…" end
      lines[#lines+1]=line
    end
  end
  if a.partial then lines[#lines+1]=tr("Detalle parcial","Partial details") end
  return table.concat(lines,brief and ", " or "\n")
end
local function roleOf(cls,a)
  if not a then return "U" end
  if a.role and a.role~="U" then return a.role end
  if not a.sp or a.sp==0 or not cls then return "U" end
  local role=ns.PrepRole(cls,a.sp)
  return role=="tank" and "T" or role=="heal" and "H" or "D"
end

local function groupOf(r)
  if not IsInRaid or not IsInRaid() then return 1 end
  local index=tonumber(r.unit and r.unit:match("^raid(%d+)$"))
  if not index or not GetRaidRosterInfo then return end
  local ok,_,_,g=pcall(GetRaidRosterInfo,index)
  if ok and type(g)=="number" and g>=1 and g<=8 then return g end
end
local function member(r)
  local a=r.a
  local cls=r.class
  local role=roleOf(cls,a)
  local sp=a and a.sp or 0
  local kit=a and a.kit or ""
  local mana=cls and cls~="WARRIOR" and cls~="ROGUE" and cls~="DEATHKNIGHT" and not (cls=="DRUID" and sp==2)
  local cast=mana and (role=="H" or cls=="MAGE" or cls=="PRIEST" or cls=="WARLOCK" or
    (cls=="DRUID" or cls=="SHAMAN") and sp==1)
  local online=read(UnitIsConnected,r.unit)~=false
  local knownRole=online and role~="U" and a and a.kit
  return {name=r.name,guid=r.guid,role=role,sp=sp,cls=cls,kit=kit,online=online,
    eligible=knownRole and role~="T",heal=role=="H" and 1 or 0,tank=role=="T" and 1 or 0,
    mana=knownRole and mana and (role=="H" and 4 or cast and 3 or 1) or 0,
    cast=knownRole and cast and (role=="H" and 3 or 2) or 0,
    tidal=cls=="SHAMAN" and kit:find("M") and 1 or 0,spring=cls=="SHAMAN" and kit:find("S") and 1 or 0,
    imp=cls=="WARLOCK" and kit:find("I") and 1 or 0,shadow=cls=="PRIEST" and kit:find("V") and 1 or 0,
    pal=cls=="PALADIN" and kit:find("C") and 1 or 0,armor=cls=="PALADIN" and kit:find("A") and 1 or 0}
end

-- Pesos de utilidad para decidir entre dos distribuciones. No son porcentajes de DPS.
-- Una única aura por paladín, sin sumar dos veces el mismo beneficio.
local function value(g)
  local mana,cast,tanks,tidal,shadow,pal,armor,n,h,paladins=0,0,0,0,0,0,0,0,0,0
  local spring,imp=0,0
  for _,m in ipairs(g) do
    if m.online then
      n=n+1;h=h+m.heal
      mana,cast,tanks=mana+m.mana,cast+m.cast,tanks+m.tank
      tidal,shadow,pal,armor=tidal+m.tidal,shadow+m.shadow,pal+m.pal,armor+m.armor
      spring,imp=spring+m.spring,imp+m.imp
      if m.pal+m.armor>0 then paladins=paladins+1 end
    end
  end
  local a=armor>0 and tanks*6 or 0
  local c=pal>0 and cast or 0
  local aura=paladins>1 and a+c or math.max(a,c)
  local water=(tidal>0 or spring>0) and mana or 0
  return aura+water+(shadow>0 and n*2 or 0)+(imp>0 and n+tanks*4 or 0),h
end
local function benefits(g)
  local mana,cast,tanks,tidal,shadow,pal,armor={},{},{},{},{},{},{}
  local spring,imp={},{}
  for _,m in ipairs(g) do
    if m.online then
      if m.mana>0 then mana[#mana+1]=m.name end
      if m.cast>0 then cast[#cast+1]=m.name end
      if m.tank>0 then tanks[#tanks+1]=m.name end
      if m.tidal>0 then tidal[#tidal+1]=m.name end
      if m.spring>0 then spring[#spring+1]=m.name end
      if m.imp>0 then imp[#imp+1]=m.name end
      if m.shadow>0 then shadow[#shadow+1]=m.name end
      if m.pal>0 then pal[#pal+1]=m.name end
      if m.armor>0 then armor[#armor+1]=m.name end
    end
  end
  local short,detail={},{}
  local function put(source,name,target)
    if not source or not target[1] then return end
    short[#short+1]=name.." ×"..#target
    detail[#detail+1]=source.." · "..name.." → "..table.concat(target,", ")
  end
  put(tidal[1] or spring[1],tidal[1] and tr("Marea","Mana Tide") or tr("Fuente de maná","Mana Spring"),mana)
  if tidal[1] and spring[1] then detail[#detail+1]=tr("Entre mareas · Fuente de maná","Between tides · Mana Spring").." · "..spring[1] end
  local people={}
  for _,m in ipairs(g) do if m.online then people[#people+1]=m.name end end
  put(shadow[1],tr("Abrazo","Embrace"),people)
  put(imp[1],tr("Pacto de sangre","Blood Pact"),people)
  local p,c=armor[1],pal[1]
  if p and c==p then
    if armor[2] then p=armor[2] elseif pal[2] then c=pal[2]
    else
      local weight=0
      for _,m in ipairs(g) do weight=weight+m.cast end
      if #tanks*6>=weight then c=nil else p=nil end
    end
  end
  put(p,tr("Devoción","Devotion"),tanks)
  put(c,tr("Concentración","Concentration"),cast)
  return table.concat(short," · "),table.concat(detail,"\n")
end

function ns.RaidComposition(rows)
  local result={groups={},coverage={},roles={T=0,H=0,D=0,U=0},offline=0,unplaced=0}
  local sig={}
  for i,b in ipairs(buffs) do result.coverage[i]={name=tr(b[1],b[2]),class=b[3],providers={},seen={},absent={},unknown=0} end
  for _,r in ipairs(rows) do
    local m=member(r)
    local idx=groupOf(r)
    sig[#sig+1]=r.guid..":"..(idx or "?")..":"..m.role..m.sp..m.kit..(m.online and "+" or "-")
    if idx then
      local g=result.groups[idx] or {}
      g[#g+1]=m
      result.groups[idx]=g
    else result.unplaced=result.unplaced+1 end
    if not m.online then result.offline=result.offline+1
    else
      result.roles[m.role]=result.roles[m.role]+1
      for i,b in ipairs(buffs) do
        local c=result.coverage[i]
        local flag=r.a and r.a.cover and r.a.cover:sub(i,i)
        if b[3]==m.cls then
          c.possible=true
          if flag=="P" or flag=="B" or flag=="K" then c.providers[#c.providers+1]=m.name end
        end
        if flag=="A" or flag=="B" then c.seen[#c.seen+1]=m.name
        elseif (flag=="P" or flag=="-") and r.a.scanned then c.absent[#c.absent+1]=m.name
        else c.unknown=c.unknown+1 end
      end
    end
  end
  table.sort(sig)
  result.key=table.concat(sig,";")
  for i=1,8 do
    local g=result.groups[i]
    if g then
      table.sort(g,function(a,b)return a.guid<b.guid end)
      g.score,g.heals=value(g)
      g.summary,g.detail=benefits(g)
    end
  end
  return result
end

-- Un mejor intercambio por pareja de grupos. Sugerencias independientes y compatibles.
function ns.RaidSwaps(plan)
  local candidates,used,out={},{},{}
  if plan.unplaced>0 then return out end
  local groups=plan.groups
  for i=1,7 do
    local x=groups[i]
    for j=i+1,8 do
      local y,best=groups[j],nil
      if x and y then
        for ai,a in ipairs(x) do
          for bi,b in ipairs(y) do
            if a.eligible and b.eligible and (x.heals-a.heal+b.heal>=math.min(1,x.heals))
              and (y.heals-b.heal+a.heal>=math.min(1,y.heals)) then
              x[ai],y[bi]=b,a
              local gain=value(x)+value(y)-x.score-y.score
              if gain>0 and (not best or gain>best.gain) then
                best={i=i,j=j,a=a,b=b,gain=gain,ai=ai,bi=bi}
              end
              x[ai],y[bi]=a,b
            end
          end
        end
      end
      if best then candidates[#candidates+1]=best end
    end
  end
  table.sort(candidates,function(a,b)
    if a.gain~=b.gain then return a.gain>b.gain end
    if a.i~=b.i then return a.i<b.i end
    return a.j<b.j
  end)
  for _,s in ipairs(candidates) do
    if not used[s.i] and not used[s.j] then
      local x,y=groups[s.i],groups[s.j]
      x[s.ai],y[s.bi]=s.b,s.a
      s.left,s.whyLeft=benefits(x)
      s.right,s.whyRight=benefits(y)
      x[s.ai],y[s.bi]=s.a,s.b
      out[#out+1]=s
      used[s.i],used[s.j]=true,true
    end
  end
  return out
end

local gold="|cffffd180"
local green="|cff83ddb9"
local grey="|cffacb8c5"
local red="|cffff9079"
local function label(f,x,y,w,font)
  local t=f:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
  t:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y);t:SetWidth(w);t:SetJustifyH("LEFT")
  t:SetWordWrap(false)
  return t
end
local function line(f,x,y,w)
  local b=CreateFrame("Frame",nil,f)
  b:SetSize(w,21);b:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y)
  b:EnableMouse(true)
  b.tx=label(b,4,4,w-8)
  b:SetScript("OnEnter",function(self)
    if not GameTooltip or not self.tip or self.tip=="" then return end
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    GameTooltip:SetText(self.tip,1,1,1,1,true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
  return b
end
local function heading(g,s,detail)
  return gold.."G"..g.."|r  "..(s~="" and s or "—")..(detail~="" and "\n"..detail or "")
end
local function names(a) return #a>0 and table.concat(a,", ") or "—" end
local classes={WARRIOR={"guerrero","warrior"},PRIEST={"sacerdote","priest"},MAGE={"mago","mage"},DRUID={"druida","druid"},
  SHAMAN={"chamán","shaman"},HUNTER={"cazador","hunter"},PALADIN={"paladín","paladin"}}
local function populate(f,plan)
  local r=plan.roles
  f.roles:SetText(gold..tr("Tanques ","Tanks ")..r.T.."     "..tr("Sanadores ","Healers ")..r.H.."     DPS "..r.D..
    "|r     "..grey..tr("Sin rol ","Unknown ")..r.U.."     "..tr("Desconectados ","Offline ")..plan.offline.."|r")
  for i,c in ipairs(plan.coverage) do
    local b=f.buffs[i]
    local cls=classes[c.class]
    local info=c.providers[1] and green..c.providers[1] or (#c.seen>0 and green..tr("Detectado","Detected")
      or c.possible and gold..tr("Por confirmar","Unconfirmed") or red..tr("Sin "..cls[1],"No "..cls[2]))
    if #c.providers>1 then info=info.." +"..(#c.providers-1) end
    local scanned=#c.seen+#c.absent
    b.tx:SetText(c.name.."   "..info.."|r   "..grey..(scanned>0 and #c.seen.."/"..scanned or "—").."|r")
    b.tip=gold..c.name.."|r\n"..tr("Pueden darlo: ","Providers: ")..names(c.providers)..
      "\n"..tr("Detectado en: ","Seen on: ")..names(c.seen).."\n"..tr("Sin detectar: ","Not seen: ")..names(c.absent)..
      "\n"..tr("Sin lectura: ","Unknown: ")..c.unknown
    if i==10 or i==11 then b.tip=b.tip.."\n"..tr("Viento furioso y Lengua de fuego son excluyentes.","Windfury and Flametongue are exclusive.") end
  end
  for i,b in ipairs(f.groups) do
    local g=plan.groups[i]
    b:SetShown(g~=nil)
    if g then
      local people={}
      for _,m in ipairs(g) do
        local spec=(ns.SPEC_NAMES[m.cls] or {})[m.sp]
        local role=({T=tr("Tanque","Tank"),H=tr("Sanador","Healer"),D="DPS"})[m.role] or "?"
        people[#people+1]=ns.CharacterText(ns.S,m.guid,m.name,m.cls).." · "..(m.online and role or tr("Desconectado","Offline"))..(spec and " · "..ns.L(spec) or "")
      end
      b.tx:SetText(gold.."G"..i.."|r  "..grey..#g.."/5|r   "..(g.summary~="" and g.summary or "—"))
      b.tip=heading(i,g.summary,table.concat(people,"\n"))..(g.detail~="" and "\n\n"..g.detail or "")
    end
  end
  for i,b in ipairs(f.swaps) do
    local s=f.result and f.result[i]
    b:SetShown(s~=nil)
    if s then
      local left=s.left~="" and s.left or "—"
      local right=s.right~="" and s.right or "—"
      b.tx:SetText(gold.."G"..s.i.."  |r"..ns.CharacterText(ns.S,s.a.guid,s.a.name,s.a.cls)..gold.."  ↔  G"..s.j.."  |r"..ns.CharacterText(ns.S,s.b.guid,s.b.name,s.b.cls).."     "..grey.."G"..s.i.." "..left.."   /   G"..s.j.." "..right.."|r")
      b.tip=tr("Tras el intercambio","After swapping").."\n"..heading(s.i,s.left,s.whyLeft).."\n"..heading(s.j,s.right,s.whyRight)
    end
  end
  local prompt=tr("Calcula intercambios sin mover jugadores.","Suggest swaps without moving players.")
  if plan.unplaced>0 then prompt=tr("Faltan datos de subgrupo. Repite el repaso.","Subgroups unavailable. Check again.")
  elseif ns.LightCombat() or read(InCombatLockdown) then prompt=tr("Espera a salir de combate.","Wait until combat ends.")
  elseif f.result then
    prompt=#f.result==0 and tr("Sin intercambios ventajosos con los datos recibidos.","No beneficial swaps with the available data.") or ""
  end
  f.prompt:SetText(grey..prompt.."|r")
end
local function create(parent)
  local f=CreateFrame("Frame",nil,parent,"BackdropTemplate")
  f:SetPoint("TOPLEFT",parent,"TOPLEFT",5,-30)
  f:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-5,40)
  f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"})
  f:SetBackdropColor(.045,.07,.095,1);f:EnableMouse(true)
  f.roles=label(f,12,8,780,"GameFontHighlight")
  label(f,12,37,780,"GameFontNormal"):SetText(tr("Banda   ·   proveedor y cobertura detectada","Raid   ·   provider and observed coverage"))
  f.buffs,f.groups,f.swaps={},{},{}
  for i=1,12 do f.buffs[i]=line(f,8+((i-1)%2)*394,57+math.floor((i-1)/2)*21,390) end
  label(f,12,198,780,"GameFontNormal"):SetText(tr("Por grupo   ·   asignaciones sugeridas","Party   ·   suggested assignments"))
  for i=1,8 do f.groups[i]=line(f,8+((i-1)%2)*394,218+math.floor((i-1)/2)*23,390) end
  label(f,12,324,580,"GameFontNormal"):SetText(tr("Intercambios sugeridos","Suggested swaps"))
  f.calc=ns.LootControl(f,tr("Optimizar","Optimize"),function()
    if read(InCombatLockdown) then f.prompt:SetText(tr("Espera a salir de combate.","Wait until combat ends."));return end
    local plan=ns.RaidComposition(ns.RCRows())
    f.key,f.result=plan.key,ns.RaidSwaps(plan)
    populate(f,plan)
  end)
  f.calc:SetSize(125,22);f.calc:SetPoint("TOPRIGHT",f,"TOPRIGHT",-14,-317)
  f.prompt=label(f,12,357,780)
  for i=1,4 do f.swaps[i]=line(f,8,348+22*(i-1),780) end
  label(f,12,449,780):SetText(grey..tr("Pasa el ratón para ver nombres. Se respetan tanques y el último sanador de cada grupo.",
    "Hover for names. Tanks and each party’s last healer stay in place.").."|r")
  return f
end
function ns.ShowRaidPlan(p,rows)
  if type(p.plan)~="table" then p.plan=create(p) end
  local f=p.plan
  local plan=ns.RaidComposition(rows)
  if plan.key~=f.key then f.result=false end
  populate(f,plan)
  f:Show()
end

function ns.RCEnchantCell(a)
  if a.enchLegacy then return a.noEnch>0 and (gold..a.noEnch.."?|r") or (a.enchUnknown and "?" or grey.."ok*|r") end
  if (a.noEnch or 0)>0 then return red..a.noEnch..(a.enchUnknown and "?" or "").."|r" end
  if a.enchUnknown then return gold.."?|r" end
  if (a.enchOther or 0)>0 then return gold..tr("Otro","Other").."|r" end
  return green.."ok|r"
end

function ns.RCEnchantText(a,brief)
  local groups=a.enchSlots
  if not groups then
    if a.enchLegacy then
      if brief then return "" end
      return tr("Encantamientos · cliente anterior, sin desglose","Enchants · older client, no breakdown")
        ..(a.noEnch>0 and (" · "..a.noEnch..tr(" por revisar"," to check")) or "")
    end
    return (a.noEnch or 0)>0 and ns.L("encantamientos") or ""
  end
  local function slots(list)
    local names={}
    for i,slot in ipairs(list) do names[i]=ns.L(ns.SLOT_NAMES[slot] or "?") end
    return table.concat(names,", ")
  end
  local missing=#groups.M>0 and tr("Sin encantar · ","Unenchanted · ")..slots(groups.M) or ""
  if brief then return missing end
  local lines={tr("Encantamientos","Enchants")..(a.enchCustom and tr(" · lista personal"," · custom list") or "")
    ..tr(" · comprobados "," · checked ")..a.enchChecked}
  if missing~="" then lines[#lines+1]=red..missing.."|r" end
  if #groups.O>0 then lines[#lines+1]=gold..tr("Otro encantamiento · ","Different enchant · ")..slots(groups.O).."|r" end
  if #groups.U>0 then lines[#lines+1]=grey..tr("Sin comprobar · ","Unchecked · ")..slots(groups.U).."|r" end
  if a.enchChecked==0 and #groups.U==0 then lines[#lines+1]=tr("Sin huecos comprobables","No slots to check") end
  if #groups.Y>0 then lines[#lines+1]=green..tr("Recomendado · ","Recommended · ")..slots(groups.Y).."|r" end
  return table.concat(lines,"\n")
end

function ns.RCPreview(a)
  if not a.details then return grey..tr("Sin detalle","No detail").."|r" end
  local first,n=nil,0
  for _,v in ipairs(a.details) do
    if v.kind~="O" then first=first or v;n=n+1 end
  end
  if first then
    local more=n>1 and (" +"..(n-1)) or ""
    return (first.kind=="M" and red or gold)..title(first.kind)..more.."|r  "..item(first.ids[1])
  end
  if (a.noEnch or 0)>0 and not a.enchLegacy then return red..ns.RCEnchantText(a,true).."|r" end
  if a.enchUnknown then return gold..tr("Encantamientos sin verificar","Unverified enchants").."|r" end
  if (a.enchOther or 0)>0 then return gold..tr("Otro encantamiento","Different enchant").."|r" end
  if a.partial or a.unknown then return gold..tr("Detalle parcial","Partial details").."|r" end
  if a.others and a.others[1] then return green..tr("Otro · ","Other · ")..item(a.others[1]).."|r" end
  return green..tr("Al día","Ready").."|r"
end
local function details(r)
  local text=ns.RCDetailText(r.a,false)
  if r.a and r.a.others and #r.a.others>0 then
    local active={}
    for _,id in ipairs(r.a.others) do active[#active+1]=item(id) end
    text=text.."\n"..green..tr("Otros activos · ","Other active · ")..table.concat(active,", ").."|r"
  end
  if text=="" then text=green..tr("Consumibles al día","Consumables ready").."|r" end
  if r.a then
    text=text.."\n"..tr("Pociones de la lista en bolsas · ","Listed potions in bags · ")..(r.a.potsUnknown and "?" or tostring(r.a.pots or 0))
      ..tr(" (sin runas ni materiales)"," (excludes runes and supplies)")
  end
  local ench=r.a and ns.RCEnchantText(r.a,false) or ""
  if ench~="" then text=ench.."\n\n"..text end
  return ns.CharacterText(ns.S,r.guid,r.name,r.class).."\n"..text
end
function ns.RCDetailTip(owner,r)
  GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
  GameTooltip:SetText(details(r),1,1,1,1,true)
  GameTooltip:Show()
end
function ns.RCDetailPanel(p,r)
  if type(p.detail)~="table" then
    local d=CreateFrame("Frame",nil,p,"BackdropTemplate")
    d:SetPoint("CENTER",p,"CENTER",0,0)
    d:SetFrameStrata("FULLSCREEN_DIALOG")
    d:SetClampedToScreen(true);d:EnableMouse(true)
    d:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    d:SetBackdropColor(.045,.07,.095,1);d:SetBackdropBorderColor(.85,.65,.25,1)
    d.close=ns.LootControl(d,"x",function() d:Hide() end)
    d.close:SetPoint("TOPRIGHT",d,"TOPRIGHT",-8,-8)
    d.text=label(d,14,14,474,"GameFontHighlight")
    d.text:SetWordWrap(true)
    if d.text.SetSpacing then d.text:SetSpacing(4) end
    p.detail=d
  end
  local d=p.detail
  d.guid=r.guid
  d.text:SetText(details(r))
  d:SetSize(535,math.max(76,(d.text:GetStringHeight() or 190)+34))
  d:Show()
  if GameTooltip then GameTooltip:Hide() end
end
