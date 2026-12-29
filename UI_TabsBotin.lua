-- Guild Helper - pestana Guild > Botin: reservas (SR), +1, reparto del maestro despojador e historial (Botin.lua)
local ADDON, ns = ...
local K = ns.UIK
local US = K.state
ns.UITabs = ns.UITabs or {}
local L, UI, add, c, charName, classColor = K.L, K.UI, K.add, K.c, K.charName, K.classColor
local gap, header, intro = K.gap, K.header, K.intro

local KIND_TXT = { sr2 = "SR x2", sr = "SR", ms = "Principal", os = "Secundaria", de = "Desencantar" }
local function shortLabel(es,en) return ns.lang=="en" and en or es end
local function kindTxt(k) return L(KIND_TXT[k] or k) end

local function nameOf(S, ch)
  return classColor(ns.DisplayClass(S, ch), charName(S, ch))
end

local searchPage,searchKey=1,nil
local function limitSearch(out,items,view,inst,filter)
  if not view or not filter or view.selected or #items<=40 then
    searchPage,searchKey=1,nil
    return items
  end
  local key=inst..":"..filter
  if searchKey~=key then searchPage,searchKey=1,key end
  local pages=math.ceil(#items/40)
  searchPage=math.min(searchPage,pages)
  local function move(d)
    searchPage=math.max(1,math.min(pages,searchPage+d))
    UI.resetRaidScroll=true; UI.RefreshWindow()
  end
  local function pager()
    add(out,c("muted",#items..shortLabel(" objetos"," items").." · "..searchPage.." / "..pages),
      searchPage<pages and L("Siguiente") or nil,function() move(1) end,"ghost",
      searchPage>1 and L("Anterior") or nil,function() move(-1) end,"ghost")
  end
  pager()
  local part={}
  for i=(searchPage-1)*40+1,math.min(searchPage*40,#items) do part[#part+1]=items[i] end
  return part,pager
end
local function tabBotin(S,out,inp,view)
  local officer=ns.AmOfficer()
  local page=view and view.page
  if not page then
  intro(out, shortLabel("2 SR por banda. Si repites objeto, cuenta el mayor de dos dados. ","2 SR per raid. Reserve twice for the best of two rolls. ") ..
    c("muted", L("Las reservas se borran con el reinicio del miércoles.")))
  end
  if not page or page=="roll" then
  -- reparto en curso (quien reparte)
  local roll = ns.LootRoll
  if roll and officer and not roll.watch then
    local detached = ns.LootDetachedHint(roll)
    header(out, L("Tirada en curso"))
    out[#out + 1] = { text = "   " .. roll.link, item = roll.id, itemLink=roll.link,
      btn = L("Cancelar"), fn = function() ns.LootCancelRoll(); UI.RefreshWindow() end, kind = "ghost",
      btn2 = not detached and L("Anunciar otra vez") or nil, fn2 = function() ns.LootAnnounce() end, kind2 = "ghost" }
    local res = roll.reserves or ns.ReservedBy(roll.id, roll.inst)
    if #res > 0 then
      local names = {}
      for _, e in ipairs(res) do names[#names + 1] = nameOf(S, e.ch) .. (e.n > 1 and c("accent", " x2") or "") end
      add(out, c("muted", L("Reservado por: ")) .. table.concat(names, ", "))
    end
    local rolls = ns.LootSortedRolls()
    local waiting = ns.LootAwaitingSecond(roll)
    local blocked = not roll.delivery and (detached or waiting or ns.LootTieWaiting(roll) or #ns.LootTied(rolls) > 1)
    if detached then
      add(out, c("accent", detached))
    elseif waiting then
      add(out, shortLabel("Esperando el segundo dado…","Waiting for the second roll…"))
    elseif blocked then
      add(out, L("Resuelve el empate antes de entregar."), not ns.LootTieWaiting(roll) and L("Desempate") or nil,
        function() ns.LootTieRound(roll) end, "primary")
    end
    if #rolls == 0 then add(out, c("muted", shortLabel("Principal  /roll     ·     Secundaria  /roll 99","Main  /roll     ·     Off  /roll 99"))) end
    for i, r in ipairs(rolls) do
      local delivery = roll.delivery
      local player = ns.CharacterText(S, r.guid, r.name, r.class)
      local give = function()
        if ns.LootRoll ~= roll then return end
        local ok, a
        if delivery then ok, a = ns.LootConfirm(roll) else ok, a = ns.LootGive(r.guid, r.kind) end
        if not ok then ns.Print(a) end
        UI.RefreshWindow()
      end
      out[#out + 1] = {
        cells = {c(i == 1 and not blocked and "green" or "accent", ns.LootDice(r)), player ..
          (r.again and c("red", L("   (tiró otra vez)")) or ""), kindTxt(r.kind) .. c("muted", "   +" .. r.plus)},
        raidWidths = {96,124},
        text = "   " .. (i == 1 and not blocked and c("green", "1. ") or (i .. ". ")) .. player .. "   " .. c("accent", ns.LootDice(r)) ..
          c("muted", "   " .. kindTxt(r.kind) .. "   +" .. r.plus) .. (r.again and c("red", L("   (tiró otra vez)")) or ""),
        btn = (not blocked and not delivery and (not roll.tie or i == 1) and L("Dar")) or (delivery and delivery.guid == r.guid and L("Confirmar") or nil), fn = give, kind = (not blocked and i == 1) and "primary" or "ghost",
      }
    end
    gap(out)
  end

  -- ventana de botin abierta (maestro despojador): empezar tiradas
  if ns.lootWindowOpen and officer and not roll then
    local inst = ns.LootCurrentRaid()
    header(out, L("Botín del cuerpo"))
    for _, it in ipairs(ns.LootWindowItems()) do
      local res = ns.ReservedBy(it.id, inst)
      local names = {}
      for _, e in ipairs(res) do names[#names + 1] = nameOf(S, e.ch) .. (e.n > 1 and " x2" or "") end
      out[#out + 1] = { text = "   " .. ns.ItemText(it.id) .. (#names > 0 and c("muted", "   SR: ") .. table.concat(names, ", ") or ""),
        item = it.id, itemLink=it.link,
        btn = L("Tirar"), fn = function() ns.LootStartItem(inst, it) end,
        kind = "primary" }
    end
    gap(out)
  end
  end
  -- elegir banda
  local raids = ns.LootRaids()
  local cur = ns.LootCurrentRaid()
  if not US.lootInst then US.lootInst = cur or (raids[1] and raids[1].inst) end
  -- si la banda elegida se asocio despues a una conocida, se pasa a su numero (si no, no se veria el bloqueo)
  if US.lootInst then US.lootInst = ns.LootCanon(US.lootInst) or US.lootInst end
  if not page then
  header(out, L("Banda"))
  if #raids == 0 then
    add(out, c("muted", L("Todavía no se conoce ninguna banda. La lista se llena sola en cuanto alguien de la guild con el addon ve botín dentro de una banda; mientras, entra en la banda o pega el enlace del objeto abajo.")))
  else
    local def
    for i, r in ipairs(raids) do
      if (i - 1) % 3 == 0 then def = { text = "" }; out[#out + 1] = def end
      local slot = (i - 1) % 3
      local keys = ({ { "btn", "fn", "kind" }, { "btn2", "fn2", "kind2" }, { "btn3", "fn3", "kind3" } })[slot + 1]
      def[keys[1]] = r.name
      def[keys[2]] = function() US.lootInst = r.inst; UI.RefreshWindow() end
      def[keys[3]] = (US.lootInst == r.inst) and "primary" or "ghost"
    end
  end
  else
    view.raids=raids
    view.inst=US.lootInst
  end
  local inst=US.lootInst
  if inst then
    local locked=ns.ReservesLocked(inst)
    if not page then
    gap(out)
    header(out, L("Tus reservas en ") .. ns.LootRaidName(inst) .. (locked and c("red", L("  (bloqueadas)")) or ""))
    local mine = ns.MyReserves(inst)
    for i = 1, 2 do
      local id = mine[i]
      if id then
        out[#out + 1] = { text = "   " .. i .. ".  " .. ns.ItemText(id), item = id,
          btn = (not locked) and L("Quitar") or nil, fn = function()
            local ok, e = ns.RemoveReserve(inst, i); if not ok then ns.Print(e) end
          end, kind = "ghost" }
      else
        add(out, "   " .. i .. ".  " .. c("muted", L("(libre)")))
      end
    end
    else
      view.locked=locked
      view.mine=ns.MyReserves(inst)
    end
    if not page or page=="items" then
    -- buscador: lo que escribes va filtrando el botin de la banda de abajo (por nombre del objeto o del jefe); con un
    -- enlace o un numero, el boton lo reserva
    local function setFilter(txt)
      txt = txt or ""
      local f = (string.find(txt, "item:%d") or string.match(txt, "^%s*%d+%s*$")) and "" or string.lower(string.gsub(txt, "^%s+", ""))
      if f == (US.lootFilter or "") then return end
      US.lootFilter = (f ~= "") and f or nil
      UI.lootBoss=nil; UI.resetRaidScroll=true
      if C_Timer and C_Timer.After then
        US.lootFilterGen = (US.lootFilterGen or 0) + 1
        local gen = US.lootFilterGen
        C_Timer.After(0.25, function() if US.lootFilterGen == gen then UI.RefreshWindow() end end)
      else
        UI.RefreshWindow()
      end
    end
    if not locked then
      if view and view.mine and not view.mine[2] then
        add(out,c("muted",shortLabel("Dos reservas por banda. Repite objeto para quedarte con la mejor de dos tiradas.",
          "Two reserves per raid. Reserve the same item twice to keep the higher roll.")))
      end
      local function parse(txt)
        local id=tonumber(txt:match("item:(%d+)") or txt:match("^%s*(%d+)%s*$"))
        if id and id>0 and id<10000000 then return id end
      end
      local function identify(txt)
        local id=parse(txt)
        if not id then return end
        local name=ns.ItemName(id)
        if name and name~="#"..id then return id,name end
      end
      local label=shortLabel("Buscar objeto o jefe · Pega enlace o ID para reservar","Search item or boss · Paste link or ID to reserve")
      inp[#inp+1]={label=label,btn=L("Limpiar"),onChange=setFilter,
        describe=function(txt)
          local id,name=identify(txt)
          if id then return L("Reservar"),name.."  ·  #"..id end
          if parse(txt) then return L("Actualizar"),shortLabel("Objeto sin identificar · Comprueba el ID","Unknown item · Check the ID") end
          return L("Limpiar"),label
        end,
        fn=function(txt)
          local id=identify(txt)
          if not id then
            if parse(txt) then UI.RefreshWindow();return false end
            setFilter("")
            return true
          end
          local ok,e=ns.AddReserve(inst,id)
          if not ok then ns.Print(e);return false end
          return true
        end}
    else
      inp[#inp + 1] = { label = shortLabel("Buscar objeto o jefe","Search item or boss"), btn = L("Limpiar"),
        onChange = setFilter, fn = function() US.lootFilter = nil; UI.RefreshWindow(); return true end }
    end
    inp[#inp].lootSearch=inst
    if view then
      view.groups,view.byName={},{}
      view.filter=US.lootFilter
    end
    -- botin conocido de la banda
    local allItems = ns.LootItems(inst)
    local items = allItems
    local flt = US.lootFilter
    if flt then
      items = {}
      for _, id in ipairs(allItems) do
        local nm = string.lower(ns.ItemName and ns.ItemName(id) or "")
        local bs = string.lower(ns.LootBossOf(id) or "")
        if bs=="chillhowl" then bs=bs.." deepscar matriarch" end
        if bs=="trash" then bs=bs.." "..string.lower(L("Bichos de la banda")) end
        if bs=="unknown" then bs=bs.." "..string.lower(L("Jefe sin confirmar")) end
        if string.find(nm, flt, 1, true) or string.find(bs, flt, 1, true) then items[#items + 1] = id end
      end
    end
    if view then
      for _,id in ipairs(items) do
        local key=ns.LootBossOf(id) or "?"
        local g=view.byName[key]
        if not g then
          local label=key=="?" and L("Otros (visto en la banda)") or key=="Trash" and L("Bichos de la banda") or key=="Unknown" and L("Jefe sin confirmar") or key
          g={key=key,label=label,ids={}}
          view.byName[key]=g
          view.groups[#view.groups+1]=g
        end
        g.ids[#g.ids+1]=id
      end
      view.selected=view.byName[view.boss] or (not flt and view.groups[1] or nil)
      if view.selected then items=view.selected.ids end
      if #items==0 then add(out,c("muted",L("Ningún objeto coincide con la búsqueda."))) end
    end
    if #allItems > 0 then
      if not view then
      gap(out)
      header(out, L("Botín de la banda") .. c("muted", "  (" .. (flt and (#items .. L(" de ") .. #allItems .. L(" con «") .. flt .. "»") or #allItems) .. ")"))
      if flt and #items == 0 then add(out, c("muted", L("Ningún objeto coincide con la búsqueda.")), L("Limpiar"), function() US.lootFilter = nil; UI.RefreshWindow() end, "ghost") end
      end
      -- Índices solo para esta vista. La prioridad de reparto sigue en ReservedBy.
      local pager
      items,pager=limitSearch(out,items,view,inst,flt)
      local counts = {}
      if #items > 0 and ns.S then
        for ch, ids in pairs(ns.ReservesFor(inst)) do
          if ns.CharInGuild(ch) then
            local counted = {}
            for _, id in ipairs(ids) do
              if not counted[id] then
                counts[id] = (counts[id] or 0) + 1
                counted[id] = true
              end
            end
          end
        end
      end
      local lastBoss
      for _, id in ipairs(items) do
        local boss = ns.LootBossOf(id) or "?"
        if boss ~= lastBoss then
          lastBoss = boss
          add(out, c("accent", "  " .. (boss == "?" and L("Otros (visto en la banda)") or boss == "Trash" and L("Bichos de la banda")
            or boss == "Unknown" and L("Jefe sin confirmar") or boss == "Chillhowl" and "Deepscar Matriarch (Chillhowl)" or boss)))
        end
        local count = counts[id] or 0
        if view and boss~=view.lastBoss then
          view.lastBoss=boss
          out[#out].text=c("accent",view.byName[boss].label.."  ("..#view.byName[boss].ids..")")
        end
        local bis, itemText = ns.BisSpecsOf(id), ns.ItemText(id)
        out[#out + 1] = {
          text = "   " .. itemText .. (bis and c("green", L("  tu BiS")) or "") ..
            (count > 0 and c("muted", "   " .. count .. " SR") or ""),
          item = id,
          btn = (not locked) and L("Reservar") or nil, fn = function()
            local ok, e = ns.AddReserve(inst, id); if not ok then ns.Print(e) end
          end, kind = "ghost" }
        if view then
          local row=out[#out]
          row.cells={"",itemText..(bis and c("green", L("  tu BiS")) or ""),count>0 and c("accent",count.." SR") or c("muted","-")}
          row.raidWidths={6,48}
        end
      end
      if pager then pager() end
    end
    end
    if not page or page=="guild" then
    -- reservas de la guild
    local all = ns.ReservesFor(inst)
    local byItem, order = {}, {}
    for ch, list in pairs(all) do -- orden indiferente: se ordena
      if ns.CharInGuild(ch) then
        local cnt = {}
        for _, id in ipairs(list) do cnt[id] = (cnt[id] or 0) + 1 end
        for id, n in pairs(cnt) do -- orden indiferente
          if not byItem[id] then byItem[id] = {}; order[#order + 1] = id end
          byItem[id][#byItem[id] + 1] = { ch = ch, n = n }
        end
      end
    end
    table.sort(order, function(a, b) return (ns.ItemName(a) or "") < (ns.ItemName(b) or "") end)
    gap(out)
    header(out, L("Reservas de la guild esta semana") .. c("muted", "  (" .. #order .. ")"))
    if #order == 0 then add(out, c("muted", L("Nadie ha reservado nada todavía."))) end
    for _, id in ipairs(order) do
      local l = byItem[id]
      table.sort(l, function(a, b) if a.n ~= b.n then return a.n > b.n end return charName(S, a.ch) < charName(S, b.ch) end)
      local names = {}
      for _, e in ipairs(l) do names[#names + 1] = nameOf(S, e.ch) .. (e.n > 1 and c("accent", " x2") or "") end
      out[#out + 1] = { text = "   " .. ns.ItemText(id) .. "   " .. table.concat(names, ", "), item = id }
    end

    if officer then
      gap(out)
      header(out, L("Oficiales"))
      add(out, locked and L("Las reservas de esta banda están bloqueadas esta semana.") or
        L("Bloquea las reservas al empezar la banda: las que lleguen después no cuentan."),
        locked and L("Desbloquear") or L("Bloquear"), function()
          local ok, e = ns.LockReserves(inst, not locked); if not ok then ns.Print(e) end
        end, locked and "ghost" or "primary")
    end
    end
  end
  if not page or page=="roll" then
  -- +1
  gap(out)
  local scope=inst or 0
  local label=inst and ns.LootRaidName(inst) or shortLabel("Sin asignar","Unassigned")
  local counts=ns.PlusCounts(scope)
  header(out, "+1  ·  "..label)
  local other={}
  for ch,n in pairs(ns.PlusCounts(0)) do
    if n>0 and ns.CharInGuild(ch) then other[#other+1]=nameOf(S,ch).." +"..n end
  end
  if inst and #other>0 then
    table.sort(other)
    add(out,c("muted",shortLabel("Sin asignar · no afecta a las tiradas: ","Unassigned · excluded from raid rolls: ")..table.concat(other,", ")))
  end
  add(out, c("muted", shortLabel("Principal sin reserva suma +1. Tiene prioridad quien acumule menos.","Unreserved main spec wins add +1. Lower totals have priority.")))
  local plist = {}
  for ch, n in pairs(counts) do -- orden indiferente: se ordena
    if n > 0 and ns.CharInGuild(ch) then plist[#plist + 1] = { ch = ch, n = n } end
  end
  table.sort(plist, function(a, b) if a.n ~= b.n then return a.n > b.n end return charName(S, a.ch) < charName(S, b.ch) end)
  if #plist == 0 then add(out, c("muted", L("Nadie tiene +1."))) end
  local parts = {}
  for _, e in ipairs(plist) do parts[#parts + 1] = nameOf(S, e.ch) .. c("accent", " +" .. e.n) end
  if #parts > 0 then K.para(out, table.concat(parts, c("muted", ",  "))) end
  if officer then
    -- sumar o quitar +1 a cualquiera (registro PA)
    local who = US.plusWho
    inp[#inp + 1] = { kind = "picker", label = L("Cambiar el +1 de"), btn = L("Elegir"), placeholder = L("Elige a alguien de la guild..."),
      options = function()
        local opts, seen = {}, {}
        local function addo(ch)
          if type(ch) == "string" and string.find(ch, "^Player%-") and not seen[ch] and ns.CharInGuild(ch) then
            seen[ch] = true; opts[#opts + 1] = { value = ch, text = charName(S, ch) .. ((ns.PlusOf(ch,scope) > 0) and ("  +" .. ns.PlusOf(ch,scope)) or "") }
          end
        end
        local n = (type(GetNumGroupMembers) == "function" and GetNumGroupMembers()) or 0
        local raid = type(IsInRaid) == "function" and IsInRaid()
        for i = 1, n do
          local ok, g = pcall(UnitGUID, raid and ("raid" .. i) or (i == 1 and "player" or ("party" .. (i - 1))))
          if ok then addo(g) end
        end
        local rest = {}
        for ch in pairs(S.roster or {}) do rest[#rest + 1] = ch end -- orden indiferente: se ordena
        for ch in pairs(counts) do rest[#rest + 1] = ch end -- orden indiferente: se ordena
        table.sort(rest, function(a, b) return charName(S, a) < charName(S, b) end)
        for _, ch in ipairs(rest) do addo(ch) end
        return opts
      end,
      fn = function(o) US.plusWho = o.value; UI.RefreshWindow() end }
    if who then
      add(out, L("+1 de ") .. nameOf(S, who) .. ": " .. c("accent", "+" .. ns.PlusOf(who,scope)), L("Sumar +1"), function()
        local ok, e = ns.AdjustPlusOne(who, 1,scope); if not ok then ns.Print(e) end
      end, "primary")
      add(out, c("muted", L("Quitarle uno (no baja de cero)")), L("Quitar +1"), function()
        local ok, e = ns.AdjustPlusOne(who, -1,scope); if not ok then ns.Print(e) end
      end, "ghost")
    end
    add(out, c("muted", shortLabel("Reiniciar solo los +1 de ","Reset +1 only for ")..label), L("Poner a cero"), function()
      local ok, e = ns.ResetPlusOnes(scope); if not ok then ns.Print(e) end
    end, "danger")
  end

  -- verdes automaticos (oficial que reparte)
  if officer then
    gap(out)
    header(out, L("Verdes automáticos"))
    local on = ns.LootGreensOn()
    add(out, L("Dar solos los objetos verdes al abrir el cuerpo (si eres maestro despojador en un grupo de la guild): ") ..
      c("white", ns.LootGreensTo()), on and L("Sí") or "No", function()
        ns.db.ui.lootGreens = (not on) or nil; UI.RefreshWindow()
      end, on and "primary" or "ghost")
    inp[#inp + 1] = { kind = "picker", label = L("A quién se dan los verdes"), btn = L("Elegir"), placeholder = L("Elige a alguien de la banda..."),
      options = function()
        local opts, seen = {}, {}
        local function addo(nm) if nm and nm ~= "" and not seen[nm] then seen[nm] = true; opts[#opts + 1] = { value = nm, text = nm } end end
        addo(ns.MyName())
        for _, m in ipairs(ns.LootGroupMembers()) do addo(ns.StripRealm(m.name)) end
        addo(ns.db.ui.lootGreensTo)
        return opts
      end,
      fn = function(o) ns.db.ui.lootGreensTo = o.value; ns.Print(L("Los verdes se darán a ") .. o.value); UI.RefreshWindow() end }
  end
  end
  if not page or page=="history" then
  -- historial
  gap(out)
  header(out, L("Últimos objetos repartidos"))
  local aw = S.awards or {}
  if #aw == 0 then add(out, c("muted", L("Todavía no se ha repartido nada."))) end
  local shown = 0
  for i = #aw, 1, -1 do
    local a = aw[i]
    if ns.CharInGuild(a.who) then
      shown = shown + 1
      if shown > 25 then break end
      local log=ns.AwardDetails(a)
      local reason=log and log[1] and log[1].guid==a.who and ns.PriorityReason(log[1],log[2]) or log and "Manual"
      local detail=UI.awardOpen==a.id
      out[#out + 1] = {
        text = "   " .. c("muted", date("%d/%m %H:%M", a.t) .. "  ") .. ns.ItemText(a.item) .. "  " .. nameOf(S, a.who) ..
          c("muted", "  " .. kindTxt(a.kind).." · "..shortLabel("por ","by "))..nameOf(S,a.by)..(reason and c("muted"," · "..reason) or ""),
        wrap=true,
        btn2=log and #log>0 and (detail and L("Cerrar") or shortLabel("Tiradas","Rolls")) or nil,
        fn2=function() UI.awardOpen=not detail and a.id or nil; UI.RefreshWindow() end,
        item = a.item,
        btn = officer and L("Deshacer") or nil, fn = function()
          local ok, e = ns.UndoAward(a.id); if not ok then ns.Print(e) end
        end, kind = "ghost" }
      if detail and log then
        for j,r in ipairs(log) do
          local result=ns.LootDice(r)
          for _,score in ipairs(r.scores) do result=result.." > "..score end
          local tone=r.guid==a.who and "accent" or "muted"
          add(out,c(tone,j..". ")..ns.CharacterText(S,r.guid,r.name,r.class)..c(tone," · "..kindTxt(r.kind).." · +1: "..r.plus.." · "..result))
        end
      end
    end
  end
  end
end

ns.UITabs.tabBotin = tabBotin
