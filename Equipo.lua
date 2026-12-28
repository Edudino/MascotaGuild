-- Guild Helper - equipo, objetos y BiS: leer y compartir tu equipo, nombres e iconos de objetos, la lista de BiS de cada
-- personaje y spec, sus alternativas, el aviso al caer un objeto de tu BiS y la linea del tooltip.
-- (1.60.3: sacado de Events.lua. No toca la simulacion.)
local ADDON, ns = ...
local L = ns.L

local function pack(...) return { n = select("#", ...), ... } end
-- llama a una funcion del juego si existe, sin errores; respeta los nil intermedios
local function call(f, ...)
  if type(f) ~= "function" then return nil end
  local r = pack(pcall(f, ...))
  if not r[1] then return nil end
  return (unpack or table.unpack)(r, 2, r.n)
end
local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end

local function itemInfo(link)
  local id = tonumber(string.match(link or "", "item:(%d+)"))
  if not id then return nil end
  local q, il
  if C_Item and C_Item.GetItemQualityByID then q = call(C_Item.GetItemQualityByID, link) end
  if C_Item and C_Item.GetDetailedItemLevelInfo then il = call(C_Item.GetDetailedItemLevelInfo, link) end
  if (not q or not il) and type(GetItemInfo) == "function" then
    local _, _, q2, il2 = call(GetItemInfo, link)
    q, il = q or q2, il or il2
  end
  return id, tonumber(q) or 1, tonumber(il) or 0
end

function ns.ReadGear()
  if type(GetInventoryItemLink) ~= "function" then return nil end
  local parts, any, missingInfo = {}, false, false
  for i, slot in ipairs(ns.GEAR_SLOTS) do
    local link = call(GetInventoryItemLink, "player", slot)
    local id, q, il = itemInfo(link)
    if id then
      any = true
      if il == 0 then missingInfo = true end
      parts[i] = id .. "." .. q .. "." .. il
    else
      parts[i] = "0"
    end
  end
  if not any then return nil end
  return table.concat(parts, ","), missingInfo
end

-- encantamiento, sufijo aleatorio y primer bonus de cada hueco (registro EE; el EQ no los lleva y las versiones
-- viejas no entenderian un EQ con mas campos). "0" = nada; si no, "ench" o "ench.sufijo.bonus".
function ns.ReadGearExtra()
  if type(GetInventoryItemLink) ~= "function" then return nil end
  local parts, any = {}, false
  for i, slot in ipairs(ns.GEAR_SLOTS) do
    local link = call(GetInventoryItemLink, "player", slot)
    local e, s, b = 0, 0, 0
    if type(link) == "string" and notSecret(link) then
      local str = string.match(link, "item:[%-%d:]*")
      if str then
        local f = {}
        for x in string.gmatch(str .. ":", "([^:]*):") do f[#f + 1] = x end
        e = math.floor(tonumber(f[3]) or 0)
        s = math.floor(tonumber(f[8]) or 0)
        if (tonumber(f[14]) or 0) > 0 then b = math.floor(tonumber(f[15]) or 0) end
      end
    end
    if e ~= 0 or s ~= 0 or b ~= 0 then any = true end
    parts[i] = (s == 0 and b == 0) and tostring(e) or (e .. "." .. s .. "." .. b)
  end
  if not any then return nil end
  local out = table.concat(parts, ",")
  if #out > 240 then -- muy largo: solo los encantamientos
    for i, p in ipairs(parts) do parts[i] = string.match(p, "^(%-?%d+)") end
    out = table.concat(parts, ",")
  end
  return out
end

-- { [i] = { e, s, b } } del registro EE de un personaje
function ns.ParseGearExtra(s)
  local out, i = {}, 0
  for item in string.gmatch(s or "", "[^,]+") do
    i = i + 1
    local e, su, b = string.match(item, "^(%-?%d+)%.?(%-?%d*)%.?(%-?%d*)$")
    out[i] = { e = tonumber(e) or 0, s = tonumber(su) or 0, b = tonumber(b) or 0 }
  end
  return out
end

-- enlace para el tooltip con encantamiento y sufijo (item:id:ench:g1:g2:g3:g4:suf:uniq:nivel:spec:mods:ctx:nBonus:b1)
function ns.GearLink(id, x)
  if not x or (x.e == 0 and x.s == 0 and x.b == 0) then return "item:" .. id end
  local f = { id, x.e ~= 0 and x.e or "", "", "", "", "", x.s ~= 0 and x.s or "", "", "", "", "", "", (x.b ~= 0) and 1 or "", x.b ~= 0 and x.b or "" }
  return "item:" .. table.concat(f, ":")
end

-- manda profesiones y equipo si han cambiado desde la ultima vez (lo compartido)
local profGearResent = false
-- Una ventana de habilidades cerrada o plegada no demuestra un abandono.
-- Solo se confirma con dos lecturas completas de la API de profesiones.
local missingProf
local function confirmLoss(S,me,profs)
  local cur=S.prof and S.prof[me]
  if not cur or not GetProfessions or not GetProfessionInfo then missingProf=nil; return end
  local known={}
  for _,p in ipairs(profs) do known[p.name]=true end
  local lost={}
  for _,p in ipairs(ns.ParseProf(cur.s)) do
    if not known[p.name] then lost[#lost+1]=p.name end
  end
  if #lost==0 then missingProf=nil; return end
  local values=pack(pcall(GetProfessions))
  if not values[1] or values.n<6 then missingProf=nil; return end
  local count=0
  for i=2,values.n do
    if not notSecret(values[i]) then missingProf=nil; return true end
    if values[i] then count=count+1 end
  end
  if count~=#profs then missingProf=nil; return true end
  local key=me..":"..table.concat(lost,",")
  if not missingProf or missingProf.key~=key then
    missingProf={key=key,t=GetTime()}
    ns.QueueProfGear(5)
    return true
  end
  if GetTime()-missingProf.t<4 then ns.QueueProfGear(5); return true end
  missingProf=nil
  for _,name in ipairs(lost) do
    local code=ns.RecipeProfCode(name)
    local old=code and S.rcp and S.rcp[me] and S.rcp[me][code]
    if old and old.s~="" then ns.AddOwn("RC;"..ns.Num(GetServerTime())..";"..code..";1;1;") end
    if ns.cdb and ns.cdb.recipes then ns.cdb.recipes[name]=nil end
  end
  if #profs==0 then ns.AddOwn("PF;"..ns.Num(GetServerTime())..";") end
end
function ns.SendProfGear()
  if not ns.ready or not ns.S then return end
  if ns.LightCombat() then ns.QueueProfGear(5); return end
  local S, me = ns.S, ns.Me()
  -- una vez por sesion se vuelven a mandar tus ultimas profesiones y equipo (por si a alguien le
  -- llegaron cortados con una version anterior)
  if not profGearResent then
    profGearResent = true
    local g = ns.G()
    local last = {}
    for id, pl in pairs(g and g.recs or {}) do
      local a, sq = string.match(id, "^(.+)#(%d+)$")
      local k = string.match(pl, "^(%u+);")
      if a == me and (k == "PF" or k == "EQ" or k == "EE") and (not last[k] or tonumber(sq) > last[k].s) then last[k] = { id = id, s = tonumber(sq), pl = pl } end
    end
    for _, e in pairs(last) do ns.Comm.BroadcastRecord(e.id, e.pl, true) end
  end
  local profs = ns.ReadProfessions()
  if not confirmLoss(S,me,profs) and #profs > 0 then
    local p, canon = {}, {}
    for i, e in ipairs(profs) do
      p[i] = ns.Esc(e.name) .. ":" .. e.lv .. ":" .. e.mx
      canon[i] = e.name .. ":" .. e.lv .. ":" .. e.mx
    end
    local str = table.concat(p, ",")
    local cur = S.prof and S.prof[me]
    if not cur or cur.s ~= table.concat(canon, ",") then
      ns.AddOwn("PF;" .. ns.Num(GetServerTime()) .. ";" .. str)
    end
  end
  local gear, missing = ns.ReadGear()
  if gear then
    local cur = S.gear and S.gear[me]
    if not cur or cur.s ~= gear then ns.AddOwn("EQ;" .. ns.Num(GetServerTime()) .. ";" .. gear) end
    -- si el juego aun no tenia la informacion de algun objeto, se vuelve a mirar en un rato
    if missing and C_Timer then C_Timer.After(20, function()
      if ns.LightCombat() then ns.QueueProfGear(5); return end
      local g2=ns.ReadGear()
      local c2=ns.S and ns.S.gear and ns.S.gear[me]
      if g2 and (not c2 or c2.s~=g2) then ns.AddOwn("EQ;"..ns.Num(GetServerTime())..";"..g2) end
    end) end
  end
  local ex = ns.ReadGearExtra()
  if ex then
    local cur = S.gearX and S.gearX[me]
    if not cur or cur.s ~= ex then ns.AddOwn("EE;" .. ns.Num(GetServerTime()) .. ";" .. ex) end
  end
end

local profGearDue
function ns.QueueProfGear(delay)
  if profGearDue then return end
  profGearDue = true
  C_Timer.After(delay or 10, function() profGearDue = nil; ns.SendProfGear() end)
end

-- para la interfaz: "id.calidad.nivel,..." -> lista de { slot, id, q, il }
function ns.ParseGear(s)
  local out, i = {}, 0
  for item in string.gmatch(s or "", "[^,]+") do
    i = i + 1
    local id, q, il = string.match(item, "^(%d+)%.(%d+)%.(%d+)$")
    out[i] = { slot = ns.GEAR_SLOTS[i], id = tonumber(id) or 0, q = tonumber(q) or 1, il = tonumber(il) or 0 }
  end
  return out
end
function ns.GearAvg(s)
  local sum, n = 0, 0
  for _, it in ipairs(ns.ParseGear(s)) do if it.id > 0 and it.il > 0 then sum = sum + it.il; n = n + 1 end end
  return (n > 0) and math.floor(sum / n + 0.5) or nil
end
function ns.ParseProf(s)
  local out = {}
  for item in string.gmatch(s or "", "[^,]+") do
    local n, lv, mx = string.match(item, "^(.-):(%d+):(%d+)$")
    if n then out[#out + 1] = { name = n, lv = tonumber(lv), mx = tonumber(mx) } end
  end
  return out
end

---------------------------------------------------------------------------
-- BiS: lista base por clase y spec (BiS.lua) + cambios de cada jugador (registro BL, por personaje)
---------------------------------------------------------------------------
-- spec que lleva puesta este personaje (1 a 3)
function ns.ActiveSpec(cls)
  if type(GetSpecialization) == "function" then
    local i = tonumber((call(GetSpecialization)))
    if i and i >= 1 and i <= 3 and i%1==0 then return i end
  end
  local points = cls and call(ns.ActiveTalentPoints,cls)
  local useTraits=points and (points[1]+points[2]+points[3]>0)
  local best, bi = 0, nil
  for tab = 1, 3 do
    local pts=useTraits and points[tab] or 0
    if not useTraits and GetTalentTabInfo then
      local first, _, third, _, fifth = call(GetTalentTabInfo, tab)
      pts = tonumber(type(first)=="number" and fifth or third) or 0
    end
    if pts > best then best, bi = pts, tab
    elseif pts == best and cls then bi=nil end
  end
  return bi
end
function ns.CurrentSpec(cls)
  cls=cls or ns.MyClassLevel()
  local sp=ns.ActiveSpec(cls)
  if cls=="DRUID" and sp==2 and call(UnitGroupRolesAssigned,"player")=="TANK" then return 4 end
  return sp
end
function ns.CheckSpec(cls)
  local sp=ns.CurrentSpec(cls)
  if sp then return sp end
  local saved=tonumber(ns.cdb and ns.cdb.prepSpec)
  return (ns.SPEC_NAMES[cls] or {})[saved] and saved or 1
end
function ns.MySpec()
  return ns.CurrentSpec() or 1
end

-- Lista de BiS en uso: "t1" (banda, BisT1.lua; de serie si existe) o "pre" (pre-raid, BiS.lua). Ajuste local
-- (ns.db.ui.bisPhase), se cambia en Guild > BiS. BL sigue publicando la última elección compatible con clientes antiguos.
function ns.BisPhase()
  local p = ns.db and ns.db.ui and ns.db.ui.bisPhase
  if p == "pre" or not (ns.BIS_T1 and next(ns.BIS_T1)) then return "pre" end
  return "t1"
end
-- El cambio de lista y las ediciones locales son visibles antes de sincronizar.
function ns.InvalidateEquipment()
  ns.gearRev=(ns.gearRev or 0)+1
  if ns.QueueLootHints then ns.QueueLootHints() end
end
function ns.InvalidateBis()
  ns.bisRev=(ns.bisRev or 0)+1
  if ns.QueueLootHints then ns.QueueLootHints() end
end
function ns.SetBisPhase(p)
  ns.InvalidateBis()
  if not ns.db then return end
  ns.db.ui = ns.db.ui or {}
  ns.db.ui.bisPhase = (p == "pre") and "pre" or nil
end
-- tabla base y de alternativas de la lista en uso para una clase y spec
function ns.BisBaseOf(cls, spec)
  local t = (ns.BisPhase() == "t1") and ns.BIS_T1 or ns.BIS_BASE
  return cls and t and t[cls] and t[cls][spec] or nil
end
function ns.BisAltOf(cls, spec)
  local t = (ns.BisPhase() == "t1") and ns.BIS_T1_ALT or ns.BIS_ALT
  return cls and t and t[cls] and t[cls][spec] or nil
end

-- objeto de BiS de un hueco: el elegido por el jugador y, si no, el de la lista base. Devuelve id y "mine"/"base"
-- Conserva el valor anterior en ambas listas al separar el hueco por primera vez.
local function localPick(spec,slot,phase)
  local t=ns.cdb and ns.cdb.bisPhases
  local p=t and t[spec..":"..slot]
  return p and p[phase]
end
function ns.PhaseItem(cls,spec,slot,phase)
  local chosen=localPick(spec,slot,phase)
  if chosen==nil then
    local mine=ns.S and ns.S.bis and ns.S.bis[ns.Me()]
    local sp=mine and mine[tostring(spec)]
    chosen=sp and sp["s"..slot]
  end
  if chosen and chosen>0 then return chosen end
  local defaults=phase=="t1" and ns.BIS_T1 or ns.BIS_BASE
  local t=defaults and defaults[cls] and defaults[cls][spec]
  return t and t[slot]
end
-- Resumen compara ambas fases sin cambiar la lista elegida en Guild > BiS.
local farmCache,raidIndex,raidTable
local function learnedRaids()
  local learned=ns.S and ns.S.raidLoot
  if not raidIndex or learned~=raidTable then
    raidTable,raidIndex=learned,{}
    for inst,r in pairs(learned or {}) do
      for id in pairs(r.items or {}) do
        local key=tonumber(id) or id
        if not raidIndex[key] or tostring(inst)<tostring(raidIndex[key]) then raidIndex[key]=inst end
      end
    end
  end
  return raidIndex
end
function ns.DayFarm(cls,spec,active)
  local equipped,stock,used,groups={},{},{},{}
  local saved=ns.S and ns.S.gear and ns.S.gear[ns.Me()]
  if saved and not GetInventoryItemID and not GetInventoryItemLink then
    for _,it in ipairs(ns.ParseGear(saved.s)) do equipped[it.slot]=it.id end
  end
  for _,slot in ipairs(ns.GEAR_SLOTS) do
    local id=call(GetInventoryItemID,"player",slot)
    if not id then
      local link=call(GetInventoryItemLink,"player",slot)
      if type(link)=="string" and notSecret(link) then id=tonumber(link:match("item:(%d+)")) end
    end
    if id and notSecret(id) then equipped[slot]=id end
    id=equipped[slot]
    if id then stock[id]=(stock[id] or 0)+1 end
  end
  local getter=C_Item and C_Item.GetItemCount or GetItemCount
  local now,me=GetTime(),ns.Me()
  if not farmCache or farmCache.rev~=ns.gearRev or farmCache.getter~=getter or farmCache.me~=me or now>=farmCache.expires then
    farmCache={rev=ns.gearRev,getter=getter,me=me,expires=now+45,counts={}}
  end
  local counts=farmCache.counts
  local function available(id)
    if not id then return false end
    if not counts[id] then
      local n=call(getter,id,true)
      if not notSecret(n) then n=nil end
      counts[id]=math.max(stock[id] or 0,tonumber(n) or 0)
      if not n and ns.BagHas(id) then counts[id]=counts[id]+1 end
    end
    return counts[id]>(used[id] or 0)
  end
  local function take(id)
    if not available(id) then return false end
    used[id]=(used[id] or 0)+1
    return true
  end
  local learned=learnedRaids()
  local function raid(id)
    if ns.RAID_SEED_ITEM and ns.RAID_SEED_ITEM[id] then return true end
    if ns.BIS_SRC and (ns.BIS_SRC[id] or ""):sub(1,2)=="A|" then return true end
    return learned[id]~=nil
  end
  -- Usar solo orígenes conocidos
  -- de la lista pre-raid y descartar además el botín aprendido por la guild.
  local function farmable(id)
    local src=id and ns.BIS_SRC and ns.BIS_SRC[id]
    if not src or raid(id) then return false end
    local kind,name=src:match("^(%a)|?([^|]*)")
    if kind=="D" then
      local zone=name:gsub("^Stratholme: .+$","Stratholme")
      local instance=ns.DUNGEON_INSTANCE and ns.DUNGEON_INSTANCE[zone]
      if not instance then return false end
      for _,r in ipairs(ns.RAID_SEED or {}) do
        if r.id==instance or r.name==zone then return false end
      end
      return true
    end
    if kind=="Q" then
      local side=UnitFactionGroup and UnitFactionGroup("player")
      if side=="Alliance" and name:find("(Horde)",1,true) then return false end
      if side=="Horde" and name:find("(Alliance)",1,true) then return false end
      return name~="" and not name:find("Darkmoon",1,true)
    end
    return kind=="P" or kind=="W"
  end
  local function alternatives(t,key)
    return t and t[cls] and t[cls][spec] and t[cls][spec][key] or {}
  end
  local rows={}
  for _,slot in ipairs(ns.GEAR_SLOTS) do
    local key=slot==12 and 11 or slot==14 and 13 or slot
    local pre=ns.PhaseItem(cls,spec,slot,"pre")
    local bis=ns.PhaseItem(cls,spec,slot,"t1")
    if pre or bis then
      local row={slot=slot,key=key,pre=pre,bis=bis}
      rows[#rows+1]=row
      groups[key]=groups[key] or {}
      groups[key][#groups[key]+1]=row
    end
  end
  -- Primero se asignan las coincidencias exactas. Una copia cubre un solo hueco.
  for _,row in ipairs(rows) do row.have=take(row.pre) end
  for _,row in ipairs(rows) do
    if not row.have and take(row.bis) then row.have=true end
  end
  local missing={}
  for _,row in ipairs(rows) do
    local key=row.key
    if not row.have then
      for _,other in ipairs(groups[key]) do
        if other~=row and other.bis~=other.pre and not used[other.bis] and take(other.bis) then row.have=true;break end
      end
    end
    if active and not row.have then
      for _,other in ipairs(groups[key]) do
        local id=equipped[other.slot]
        if id and raid(id) and take(id) then row.have=true;break end
      end
    end
    if not row.have then
      for _,id in ipairs(alternatives(ns.BIS_T1_ALT,key)) do
        if raid(id) and not used[id] and take(id) then row.have=true;break end
      end
    end
    if not row.have then
      -- Mantener intactas las filas originales para resolver anillos y abalorios.
      local offer={slot=row.slot,key=key,options={}}
      if farmable(row.pre) then offer.pre=row.pre end
      if farmable(row.bis) then offer.bis=row.bis end
      local seen={}
      if row.pre then seen[row.pre]=true end
      if row.bis then seen[row.bis]=true end
      for _,pool in ipairs({alternatives(ns.BIS_ALT,key),alternatives(ns.BIS_T1_ALT,key)}) do
        for _,id in ipairs(pool) do
          if not seen[id] and not used[id] and farmable(id) and not available(id) then
            offer.options[#offer.options+1]=id
            seen[id]=true
          end
        end
      end
      if offer.pre or offer.bis or #offer.options>0 then missing[#missing+1]=offer end
    end
  end
  -- Un solo listado de alternativas para los dos huecos de cada pareja.
  local claims,filtered={},{}
  for _,row in ipairs(missing) do
    local ids=claims[row.key] or {}
    ids.num=(ids.num or 0)+1
    claims[row.key]=ids
    if row.pre then ids[row.pre]=true end
    if row.bis then ids[row.bis]=true end
  end
  for _,row in ipairs(missing) do
    local ids,opts=claims[row.key],{}
    for _,id in ipairs(row.options) do
      if not ids[id] then opts[#opts+1]=id;ids[id]=true end
    end
    row.shared=ids.num>1
    row.options=opts
    if row.pre or row.bis or #opts>0 then filtered[#filtered+1]=row end
  end
  return filtered,#rows
end
local bisPending = {}
local function pendingItem(char, spec, slot, saved)
  if not char or char ~= ns.Me() then return saved end
  local key = tostring(spec) .. ":" .. tostring(slot)
  local pick=localPick(spec,slot,ns.BisPhase())
  if pick~=nil then if pick>0 then return pick end; return nil end
  local p = bisPending[key]
  if p and p.char == char and p.guild == ns.G() and GetTime() < p.untilTime and (saved or 0) ~= p.id then
    if p.id > 0 then return p.id end
    return nil
  end
  bisPending[key] = nil
  return saved
end
function ns.BisItem(S, char, cls, spec, slot)
  local mine = S and S.bis and S.bis[char] and S.bis[char][tostring(spec)]
  local id = mine and mine["s" .. slot]
  if S and S == ns.S then id = pendingItem(char, spec, slot, id) end
  if id then return id, "mine" end
  local base = ns.BisBaseOf(cls, spec)
  if base and base[slot] then return base[slot], "base" end
  return nil
end

function ns.SetBis(spec, slot, item)
  if not ns.ready or not ns.S then return false, L("todavía no está listo") end
  spec, slot, item = tonumber(spec), tonumber(slot), tonumber(item)
  local okSlot = false
  for _, sl in ipairs(ns.GEAR_SLOTS) do if sl == slot then okSlot = true end end
  if not spec or spec < 1 or spec > 4 or not okSlot or not item or item < 0 then return false, L("hueco u objeto no válido") end
  local cur = ns.S.bis and ns.S.bis[ns.Me()] and ns.S.bis[ns.Me()][tostring(spec)]
  if spec%1~=0 or item%1~=0 or item>9999999 then return false,L("hueco u objeto no válido") end
  local old=pendingItem(ns.Me(),spec,slot,cur and cur["s"..slot]) or 0
  if old==item then return true end
  if not ns.AddOwn("BL;" .. ns.Num(GetServerTime()) .. ";" .. spec .. ";" .. slot .. ";" .. item) then
    return false, ns.lang == "en" and "Could not save your BiS." or "No se ha podido guardar tu BiS."
  end
  if ns.cdb then
    ns.cdb.bisPhases=ns.cdb.bisPhases or {}
    local k=spec..":"..slot
    local p=ns.cdb.bisPhases[k] or {pre=old,t1=old}
    p[ns.BisPhase()]=item
    ns.cdb.bisPhases[k]=p
  end
  ns.InvalidateBis()
  bisPending[spec .. ":" .. slot] = {id=item, char=ns.Me(), guild=ns.G(), untilTime=GetTime()+15}
  return true
end

-- nombre de un objeto (el del idioma del juego) o "#id" mientras el juego no lo tenga
local bisNames = {}
function ns.ItemName(id)
  if bisNames[id] then return bisNames[id] end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  local n = ns.ItemInfoName(id)
  if n then bisNames[id] = n; return n end
  return "#" .. id
end

-- icono y calidad de un objeto (nil mientras el juego no lo conozca)
-- Los relojes de datos de objetos cambian entre clientes: se prueba la API C_Item (clientes nuevos) y las
-- funciones globales (clasicos), lo que exista.
local function okv(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
function ns.ItemInfoName(id)
  if C_Item and C_Item.GetItemNameByID then
    local ok, n = pcall(C_Item.GetItemNameByID, id)
    if ok and type(n) == "string" and n ~= "" and okv(n) then return n end
  end
  if C_Item and C_Item.GetItemInfo then
    local ok, n = pcall(C_Item.GetItemInfo, id)
    if ok and type(n) == "string" and n ~= "" and okv(n) then return n end
  end
  if type(GetItemInfo) == "function" then
    local ok, n = pcall(GetItemInfo, id)
    if ok and type(n) == "string" and n ~= "" and okv(n) then return n end
  end
  return nil
end
function ns.ItemIcon(id)
  if C_Item and C_Item.GetItemIconByID then
    local ok, icon = pcall(C_Item.GetItemIconByID, id)
    if ok and icon and okv(icon) then return icon end
  end
  if type(GetItemIcon) == "function" then
    local ok, icon = pcall(GetItemIcon, id)
    if ok and icon and okv(icon) then return icon end
  end
  if C_Item and C_Item.GetItemInfoInstant then
    local ok, _, _, _, _, icon = pcall(C_Item.GetItemInfoInstant, id)
    if ok and icon and okv(icon) then return icon end
  end
  if type(GetItemInfoInstant) == "function" then
    local ok, _, _, _, _, icon = pcall(GetItemInfoInstant, id)
    if ok and icon and okv(icon) then return icon end
  end
  return nil
end
function ns.ItemQuality(id)
  if C_Item and C_Item.GetItemQualityByID then
    local ok, q = pcall(C_Item.GetItemQualityByID, id)
    if ok and tonumber(q) and okv(q) then return q end
  end
  if type(GetItemInfo) == "function" then
    local ok, _, _, q = pcall(GetItemInfo, id)
    if ok and tonumber(q) and okv(q) then return q end
  end
  return nil
end

-- el objeto como se ve en la ficha del personaje: icono y nombre con el color de su calidad. Segundo valor: true si
-- el juego aun no tiene sus datos (el nombre sale como #id) y conviene volver a pintar en un momento.
function ns.ItemText(id)
  local nm = ns.ItemName(id)
  local ic = ns.ItemIcon(id)
  local q = ns.ItemQuality(id)
  local t = nm
  if q and ns.QUALITY_COLORS[q] then t = "|c" .. ns.QUALITY_COLORS[q] .. nm .. "|r" end
  t = "|T" .. (ic or "Interface\\Icons\\INV_Misc_QuestionMark") .. ":16:16|t " .. t -- sin datos aun: interrogacion
  return t, string.sub(nm, 1, 1) == "#"
end

-- origen de un objeto de la lista de BiS (BisAlt.lua): devuelve tipo (D, Q, P, J, S, W) y texto, o nil si no se sabe
function ns.SourceLabel(k)
  local en=ns.lang=="en"
  if k=="A" then return en and "Raid" or "Banda" end
  if k=="V" then return en and "Vendor" or "Vendedor" end
  if k=="R" then return en and "Reputation" or "Reputación" end
  if k=="Z" then return en and "Zone" or "Zona" end
  if k=="C" then return en and "Combine" or "Combinar" end
  if k=="E" then return en and "Special quest" or "Misión especial" end
end
function ns.BisSource(id)
  id=tonumber(id) or (type(id)=="string" and tonumber(id:match("item:(%d+)")))
  if not id then return nil end
  local v = ns.BIS_SRC and ns.BIS_SRC[id]
  if not v or v:sub(1,2)=="V|" then
    -- Conservar ambos orígenes si también se vende.
    local si = ns.RAID_SEED_ITEM and ns.RAID_SEED_ITEM[id]
    if si then
      for _, r in ipairs(ns.RAID_SEED or {}) do
        if r.id == si[1] then v = "A|" .. r.name .. "|" .. si[2] .. (v and (" / "..v:sub(3)) or "") end
      end
    end
  end
  if not v then
    local inst=learnedRaids()[id]
    if inst then
      local raid=ns.S.raidLoot[inst]
      local name=raid.name
      if not name or name=="" then name=ns.LootRaidName(tonumber(inst) or inst) end
      return "A",name..(ns.lang=="en" and " (seen by guild)" or " (visto por la guild)")
    end
    return nil
  end
  local k, a, b = string.match(v, "^(%a)|?([^|]*)|?(.*)$")
  if k == "D" or k=="A" or k=="Z" then return k, (b ~= "" and (a .. ": " .. b) or a)
  elseif k == "P" then return k, L(a)
  elseif k == "W" then return k, L("Drop de mundo (BoE)")
  else return k, a end
end

-- opciones de un hueco para el selector: lista de { id, bis = true/nil, kind, src }. Primero los BiS de la lista base
-- y luego las alternativas, agrupadas por origen (mazmorra, mision, oficio, JcJ, conjunto, mundo, otros).
local KIND_RANK = { D = 1, Q = 2, P = 3, J = 4, S = 5, W = 6, A = 7, V = 8, R = 9, Z = 10, E = 11, C = 12 }
function ns.BisOptions(cls, spec, slot)
  local key = (slot == 12 and 11) or (slot == 14 and 13) or slot
  local alts = ns.BisAltOf(cls, spec)
  local list = alts and alts[key]
  if not list then return {} end
  local base = ns.BisBaseOf(cls, spec) or {}
  local sib = (key == 11 and 12) or (key == 13 and 14) or nil
  local picks, alts = {}, {}
  for pos, id in ipairs(list) do
    local k, txt = ns.BisSource(id)
    local o = { id = id, kind = k, src = txt, pos = pos }
    if base[key] == id or (sib and base[sib] == id) then o.bis = true; picks[#picks + 1] = o else alts[#alts + 1] = o end
  end
  table.sort(alts, function(x, y)
    local rx, ry = KIND_RANK[x.kind or ""] or 12, KIND_RANK[y.kind or ""] or 12
    if rx ~= ry then return rx < ry end
    local sx, sy = x.src or "", y.src or ""
    if sx ~= sy then return sx < sy end
    return x.pos < y.pos
  end)
  for _, o in ipairs(alts) do picks[#picks + 1] = o end
  return picks
end

-- id de objeto de un texto: enlace de objeto o numero
function ns.ParseItemId(txt)
  txt = txt or ""
  return tonumber(string.match(txt, "item:(%d+)")) or tonumber(string.match(txt, "^%s*(%d+)%s*$"))
end

-- el personaje lleva puesto ese objeto en ese hueco (los dos anillos y los dos abalorios valen en cualquiera)
function ns.EquippedHas(S, char, slot, id)
  local g = S and S.gear and S.gear[char]
  if not g then return false end
  local pair = ({ [11] = 12, [12] = 11, [13] = 14, [14] = 13 })[slot]
  for _, it in ipairs(ns.ParseGear(g.s)) do
    if it.id == id and (it.slot == slot or it.slot == pair) then return true end
  end
  return false
end
function ns.EquippedIn(S, char, slot)
  local g = S and S.gear and S.gear[char]
  if not g then return nil end
  for _, it in ipairs(ns.ParseGear(g.s)) do
    if it.slot == slot and it.id > 0 then return it.id end
  end
  return nil
end

-- ¿es un objeto de tu BiS (de cualquier especializacion de este personaje)? Devuelve la lista de nombres de
-- especializacion donde lo es, o nil.
do
  local index
  function ns.BisSpecsOf(id)
    id=tonumber(id)
    if not id or not ns.ready or not ns.S then return end
    local me,cls,phase=ns.Me(),ns.MyClassLevel(),ns.BisPhase()
    if not me then return end
    local state=ns.S
    if not index or ns.CacheStamp(state)~=index.state or me~=index.me or cls~=index.cls or phase~=index.phase
      or ns.bisRev~=index.rev or GetTime()>=index.untilTime then
      local map,names={},ns.SPEC_NAMES[cls] or {}
      for spec=1,4 do
        local seen={}
        for _,slot in ipairs(ns.GEAR_SLOTS) do
          local it=ns.BisItem(state,me,cls,spec,slot)
          if it and not seen[it] then
            local t=map[it] or {}
            t[#t+1]=names[spec] or ("#"..spec)
            map[it],seen[it]=t,true
          end
        end
      end
      index={me=me,state=ns.CacheStamp(state),cls=cls,phase=phase,rev=ns.bisRev,untilTime=GetTime()+3,map=map}
    end
    local found=index.map[id]
    if found then return {(unpack or table.unpack)(found)} end
    return nil
  end
end

-- especializaciones donde el objeto esta entre las opciones de BiS del selector (alternativas), sin contar
-- aquellas donde ya es tu BiS. Devuelve lista de nombres o nil.
function ns.BisAltSpecsOf(id)
  id = tonumber(id)
  if not id or not ns.ready then return nil end
  local cls = ns.MyClassLevel()
  local tbl = (ns.BisPhase() == "t1" and ns.BIS_T1_ALT or ns.BIS_ALT)
  tbl = tbl and tbl[cls]
  if not tbl then return nil end
  local names = ns.SPEC_NAMES[cls] or {}
  local isBis = {}
  for _, n in ipairs(ns.BisSpecsOf(id) or {}) do isBis[n] = true end
  local out
  for spec = 1, 4 do
    local lists = tbl[spec]
    local found = false
    if lists then
      for slot = 1, 19 do
        local l = lists[slot]
        if l then for _, v in ipairs(l) do if v == id then found = true; break end end end
        if found then break end
      end
    end
    local nm = names[spec] or ("#" .. spec)
    if found and not isBis[nm] then out = out or {}; out[#out + 1] = nm end
  end
  return out
end

-- lineas del tooltip de un objeto: "Objeto BiS (specs)" y/o "Posible BiS (specs)". Devuelve lista de textos o nil
function ns.BisTooltipLines(id)
  local out
  local specs = ns.BisSpecsOf(id)
  if specs then out = { ns.TipList("|cff00ff96" .. L("Objeto BiS") .. ":|r", specs) } end
  local alt = ns.BisAltSpecsOf(id)
  if alt then
    out = out or {}
    out[#out + 1] = ns.TipList("|cff7fd4ff" .. L("Posible BiS") .. ":|r", alt)
  end
  if out then -- de donde sale (mazmorra y jefe, mision, oficio...), si se sabe
    local k, txt = ns.BisSource(tonumber(id))
    if k and txt and txt ~= "" then
      local lbl = (k == "D" and L("Mazmorra")) or (k == "Q" and L("Misión")) or (k == "P" and L("Oficio")) or
        (k == "J" and L("JcJ")) or (k == "S" and L("Conjunto")) or (k == "W" and L("Mundo")) or ns.SourceLabel(k) or L("Origen")
      if #txt > ns.TIP_MAX then
        local cut = ns.TIP_MAX - 3
        while cut > 1 and string.byte(txt, cut + 1) and string.byte(txt, cut + 1) >= 128 and string.byte(txt, cut + 1) < 192 do cut = cut - 1 end
        txt = string.sub(txt, 1, cut) .. "..."
      end
      out[#out + 1] = "|cffb0b0b0" .. lbl .. ":|r " .. txt
    end
  end
  return out
end

-- De quien de la guild es BiS o sub-BiS (alternativa del selector) un objeto. Opcion ns.db.ui.bisWho (de serie
-- apagada). Usa la clase y el rol del roster (RO) para elegir sus specs: tanque -> specs de tanque, sanador -> de
-- sanador, DPS -> las demas; sin rol, todas. No cuenta a quien ya lo lleva puesto ni a ti (eso ya sale arriba).
-- Devuelve dos listas de nombres (bis, sub) o nil. Se guarda unos segundos por objeto: el tooltip se pinta mucho.
function ns.BisWhoOn() return ns.db and ns.db.ui and ns.db.ui.bisWho == true end
local whoCache, whoAt = {}, {}
local whoIndex
-- Solo se construye si se activa el tooltip de la guild. Las listas base
-- son comunes a toda la clase, las elecciones personalizadas no.
local function sharedSlots(cache,cls,spec)
  local key=cls..spec
  local info=cache[key]
  if info then return info end
  info={base={},alts={}}
  for _,slot in ipairs(ns.GEAR_SLOTS) do
    local it=(ns.BisBaseOf(cls,spec) or {})[slot]
    if it and not info.base[it] then info.base[it]=slot end
  end
  for slot,items in pairs(ns.BisAltOf(cls,spec) or {}) do
    for _,it in ipairs(items) do if not info.alts[it] then info.alts[it]=slot end end
  end
  cache[key]=info
  return info
end
local function specFits(cls, spec, role)
  if not role or not ns.ROLES[role] then return true end
  local pr = ns.PrepRole(cls, spec)
  if role == "tank" then return pr == "tank" end
  if role == "heal" then return pr == "heal" end
  return pr ~= "tank" and pr ~= "heal"
end
function ns.BisWho(id)
  id = tonumber(id)
  local S = ns.S
  if not id or not S or not ns.ready then return nil end
  local now = GetTime and GetTime() or 0
  if not whoIndex or whoIndex.state~=ns.CacheStamp(S) or whoIndex.phase~=ns.BisPhase() or whoIndex.roster~=ns.CacheStamp(ns.rosterInfo)
      or now>=whoIndex.untilTime then
    whoIndex={state=ns.CacheStamp(S),phase=ns.BisPhase(),roster=ns.CacheStamp(ns.rosterInfo),untilTime=now+5}
    whoCache,whoAt={},{}
  end
  if whoAt[id] and now - whoAt[id] < 5 then return whoCache[id].bis, whoCache[id].sub end
  local me = ns.Me()
  local chars = {}
  for ch in pairs(S.roster or {}) do if ns.CharInGuild(ch) then chars[#chars + 1] = ch end end -- (quien se fue, no)
  table.sort(chars, function(a, b) return tostring(a) < tostring(b) end)
  local bis, sub
  for _, ch in ipairs(chars) do
    local e = S.roster[ch]
    local cls = e and e.class
    local names = ns.SPEC_NAMES[cls or ""]
    if ch ~= me and names then
      local isBis, isSub, slotOf = {}, {}, nil
      for spec = 1, 4 do
        if names[spec] and specFits(cls, spec, e.role) then
          local shared=sharedSlots(whoIndex,cls,spec)
          local mine=S.bis and S.bis[ch] and S.bis[ch][tostring(spec)]
          local slot=shared.base[id]
          if mine and next(mine) then
            slot=nil
            for _,sl in ipairs(ns.GEAR_SLOTS) do
              if ns.BisItem(S,ch,cls,spec,sl)==id then slot=sl;break end
            end
          end
          if slot then isBis[#isBis+1]=L(names[spec]);slotOf=slot
          else
            local found=shared.alts[id]
            if found then isSub[#isSub + 1] = L(names[spec]); slotOf = slotOf or found end
          end
        end
      end
      if (#isBis > 0 or #isSub > 0) and not (slotOf and ns.EquippedHas(S, ch, slotOf, id)) then
        local nm = ns.Short(ch)
        if #isBis > 0 then
          bis = bis or {}
          bis[#bis + 1] = nm .. " (" .. table.concat(isBis, ", ") .. ")"
        else
          sub = sub or {}
          sub[#sub + 1] = nm .. " (" .. table.concat(isSub, ", ") .. ")"
        end
      end
    end
  end
  whoCache[id], whoAt[id] = { bis = bis, sub = sub }, now
  return bis, sub
end
-- lineas de tooltip "BiS de: ..." y "Sub-BiS de: ..." (como mucho 6 nombres por linea, y "+N")
function ns.BisWhoLines(id)
  if not ns.BisWhoOn() then return nil end
  local bis, sub = ns.BisWho(id)
  local out
  local function line(lbl, color, l)
    out = out or {}
    out[#out + 1] = ns.TipList(color .. lbl .. "|r", l)
  end
  if bis then line(L("BiS de:"), "|cff00ff96", bis) end
  if sub then line(L("Sub-BiS de:"), "|cff7fd4ff", sub) end
  return out
end

function ns.BisTooltipLine(id)
  local l = ns.BisTooltipLines(id)
  return l and l[1] or nil
end

-- aviso al caer un objeto de tu BiS (botin o tirada de dados)
local lastBisAlert = {}
function ns.BisDrop(link)
  if type(link) ~= "string" or not notSecret(link) then return false end
  local id = tonumber(string.match(link, "item:(%d+)"))
  if not id then return false end
  local now = GetTime()
  if lastBisAlert[id] and now - lastBisAlert[id] < 90 then return false end -- (la tirada, el cuerpo y el chat avisan una vez)
  local specs = ns.BisSpecsOf(id)
  if not specs then return false end
  lastBisAlert[id] = now
  local list = table.concat(specs, ", ")
  if ns.NotifOn("bis", "chat") then
    ns.Print(L("¡Ha salido un objeto de tu BiS!") .. " " .. link .. " (" .. list .. ")")
  end
  if ns.NotifOn("bis", "screen") then
    local nm = string.match(link, "%[(.-)%]") or ("#" .. id)
    do
      pcall(ns.BigAlert, L("¡BiS!") .. " " .. nm .. " (" .. list .. ")", { r = 0, g = 1, b = 0.59 })
    end
    if ns.Sfx then ns.Sfx("jackpot") end
  end
  return true
end

-- Lectura local de bolsas. Se reutiliza una sola exploración por fotograma.
do
  local at,counts,revision
  function ns.BagHas(id)
    if not id then return false end
    local slots=C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    local item=C_Container and C_Container.GetContainerItemID or GetContainerItemID
    if slots and item then
      if at~=GetTime() or revision~=ns.gearRev then
        at,counts,revision=GetTime(),{},ns.gearRev
        for b=0,(NUM_BAG_SLOTS or 4) do
          for i=1,tonumber((call(slots,b))) or 0 do
            local v=call(item,b,i)
            if v and not (issecretvalue and issecretvalue(v)) then counts[v]=true end
          end
        end
      end
      return counts[id] or false
    end
    local n=call(C_Item and C_Item.GetItemCount or GetItemCount,id,false)
    if not n or (issecretvalue and issecretvalue(n)) then return false end
    if n>0 then
      for _,sl in ipairs(ns.GEAR_SLOTS) do
        if call(GetInventoryItemID,"player",sl)==id then n=n-1 end
      end
    end
    return n>0
  end
end
