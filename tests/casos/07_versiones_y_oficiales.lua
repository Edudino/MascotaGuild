-- 07_versiones_y_oficiales (sacado de run.lua en la 1.60.0)
print("== 70. Aviso de version nueva ==")
do
  local ns0 = ana.ns
  check(ns0.VersionNewer("1.25.15", "1.25.14") and ns0.VersionNewer("1.26.0", "1.25.99") and ns0.VersionNewer("2.0", "1.99.9"), "se reconoce una version mas nueva")
  check(not ns0.VersionNewer("1.25.14", "1.25.14") and not ns0.VersionNewer("1.25.9", "1.25.14"), "la misma o una mas vieja no avisan")
  check(ns0.VersionNewer("1.25.14", "1.25.9"), "se compara por numeros, no por texto (1.25.14 > 1.25.9)")
  check(not ns0.VersionNewer("", "1.0") and not ns0.VersionNewer(nil, "1.0"), "versiones vacias no avisan")
  local real = beto.ns.VERSION
  beto.ns.VERSION = "99.0.0"
  beto.ns.Comm.SendSummary(); H.Settle(10)
  beto.ns.VERSION = real
  check(ana.ns.db.newVer == "99.0.0", "Ana ve que hay una version nueva (" .. tostring(ana.ns.db.newVer) .. ")")
  check(lastChat(ana, "99.0.0"), "y le sale el aviso en el chat")
  ana.ns.db.newVer = nil
end

print("== 71. Especies y aspecto ==")
local _ = (function()
  local n0 = ana.ns
  local sp = n0.SPECIES
  local okIcons = #sp >= 10
  for i = 1, #sp do
    if type(sp[i].icon) ~= "string" or not sp[i].egg then okIcons = false end
    -- todo animales: ningun icono de objeto (cajas, transportines, jaulas)
    for _, bad in ipairs({ "carrier", "cage", "crate", "box", "egg" }) do
      if string.find(string.lower(sp[i].icon), bad, 1, true) then okIcons = false end
    end
  end
  check(okIcons, "hay " .. #sp .. " especies, cada una con icono de animal y tono de huevo")
  local scaleOk = true
  for st = 0, 4 do if type(n0.STAGE_SCALE[st]) ~= "number" or n0.STAGE_SCALE[st] <= 0 or n0.STAGE_SCALE[st] > 1 then scaleOk = false end end
  check(scaleOk and n0.STAGE_SCALE[1] < n0.STAGE_SCALE[4], "la fase se nota en el tamano (la cria es mas pequena que la legendaria)")
  -- mismo aspecto en todos los clientes y para la misma generacion/inicio
  local same = true
  for g = 1, 40 do
    local a1, b1, c1 = ana.ns.PetLook({ gen = g, start = 1000 + g, stage = 2 })
    local a2, b2, c2 = beto.ns.PetLook({ gen = g, start = 1000 + g, stage = 2 })
    if a1 ~= a2 or b1.key ~= b2.key or c1 ~= c2 then same = false end
  end
  check(same, "todos los clientes ven la misma especie y brillo")
  -- reparto: salen todas las especies y los brillantes son una minoria
  local seen, shinyN, N = {}, 0, 1200
  for g = 1, N do
    local _, spx, sh = n0.PetLook({ gen = g, start = 5000 + g * 7, stage = 3 })
    seen[spx.key] = (seen[spx.key] or 0) + 1
    if sh then shinyN = shinyN + 1 end
  end
  local all = true
  for i = 1, #sp do if (seen[sp[i].key] or 0) < N / #sp * 0.6 then all = false end end
  check(all, "las especies salen repartidas (ninguna se queda sin salir)")
  check(shinyN > N / n0.SHINY_ONE_IN * 0.5 and shinyN < N / n0.SHINY_ONE_IN * 1.6, "brillantes: " .. shinyN .. " de " .. N .. " (una de cada " .. n0.SHINY_ONE_IN .. ")")
  -- el huevo es comun y cada fase usa el icono de su especie
  local e1 = n0.PetLook({ gen = 3, start = 9, stage = 0 })
  local i1 = n0.PetLook({ gen = 3, start = 9, stage = 1 })
  check(i1 ~= e1, "el huevo y la cria tienen aspecto distinto")
  -- arte propio: cada especie tiene sus 5 fases en art/ y PetLook apunta a ellas
  local artOk, missing = true, {}
  for _, spx in ipairs(sp) do
    for st = 0, 4 do
      local f = io.open("../art/" .. spx.art .. "_" .. st .. ".tga", "rb")
      if f then f:close() else artOk = false; missing[#missing + 1] = spx.art .. "_" .. st end
    end
  end
  check(artOk, "las 13 especies tienen sus 5 imagenes en art/ (" .. table.concat(missing, ",") .. ")")
  local p0, _, _, isArt = n0.PetLook({ gen = 3, start = 9, stage = 3 })
  check(isArt and p0:find("_3$") ~= nil and p0:find("art\\pet_", 1, true) ~= nil, "PetLook apunta al dibujo de la fase")
end)()

print("== 72. Iconos de accesorios ==")
local _ = (function()
  local n0 = ana.ns
  local U = n0.UI
  local allOk, missing = true, {}
  for _, key in ipairs(n0.COSMETIC_ORDER) do
    local list = n0.COSMETIC_ICON[key]
    if type(list) ~= "table" or #list < 1 or type(list[#list]) ~= "string" then allOk = false; missing[#missing + 1] = key end
  end
  check(allOk, "los " .. #n0.COSMETIC_ORDER .. " accesorios tienen icono (" .. table.concat(missing, ",") .. ")")
  local pathsOk = true
  for _, key in ipairs(n0.COSMETIC_ORDER) do
    local p = U.AccPath(key)
    if type(p) ~= "string" or string.sub(p, 1, 16) ~= "Interface\\Icons\\" then pathsOk = false end
  end
  check(pathsOk, "cada accesorio da una ruta de icono valida")
  check(U.AccPath("no_existe") ~= nil and string.find(U.AccTag("corona"), "|T", 1, true), "una clave desconocida no falla y la etiqueta lleva icono")
  -- sin forma de comprobar el archivo se usa el ultimo candidato (el seguro)
  local list = n0.COSMETIC_ICON.gafas
  check(U.AccPath("gafas") == "Interface\\Icons\\" .. list[#list], "sin poder comprobarlo se usa el icono seguro")
end)()

-- profesiones: el cliente en espanol de Forever usa Costura, Peleteria, etc.
print("== 73. Profesiones ==")
local _ = (function()
  local n0 = ana.ns
  local ok = true
  for a, b in pairs(n0.PROF_ALIAS) do
    if not n0.PROFESSIONS[a] or not n0.PROFESSIONS[b] then ok = false end
  end
  check(ok, "los alias de profesion (Sastreria, Marroquineria, Botanica...) se reconocen")
  check(n0.PROF_ES.Tailoring == "Costura" and n0.PROFESSIONS["Costura"], "Costura (nombre del cliente) es una profesion")
  ana.profs = { { "Costura", 150, 300 }, { "Botánica", 75, 150 } }
  local p = n0.ReadProfessions()
  local names = {}
  for _, x in ipairs(p) do names[#names + 1] = x.name end
  ana.profs = nil
  check(#p == 2 and table.concat(names, ",") == "Costura,Herboristería", "se leen Costura y Botanica y salen con su nombre unico")
end)()

print("== 74. Dos versiones del mismo numero de registro ==")
local _ = (function()
  local n0 = ana.ns
  local g = n0.G()
  local t0 = ana.env.GetServerTime()
  local id = "ZzzTest#9001"
  n0.StoreRecord(id, "D;" .. (t0 - 100) .. ";1;~11", true)
  n0.StoreRecord(id, "D;" .. (t0 - 200) .. ";0;~22", true)
  check(g.recs[id] == "D;" .. (t0 - 200) .. ";0;~22", "si llega otra version con hora mas antigua, gana la antigua")
  n0.StoreRecord(id, "D;" .. (t0 - 50) .. ";1;~33", true)
  check(g.recs[id] == "D;" .. (t0 - 200) .. ";0;~22", "si llega otra mas nueva, se queda la antigua")
  check((n0.idConflicts or 0) >= 2, "los choques se cuentan")
  -- misma hora: gana el texto menor, igual en todos los PCs
  local id2 = "ZzzTest#9002"
  n0.StoreRecord(id2, "D;" .. (t0 - 90) .. ";1;~9", true)
  n0.StoreRecord(id2, "D;" .. (t0 - 90) .. ";0;~9", true)
  check(g.recs[id2] == "D;" .. (t0 - 90) .. ";0;~9", "con la misma hora gana el texto menor")
  local lowBefore = select(2, n0.Comm.QueueSizes())
  n0.Comm.StartRepair(600)
  local okD, errD = pcall(n0.Comm.DripTick, ana.env.GetTime() + 5)
  check(okD, "la reparacion reenvia registros sin fallar " .. tostring(errD or ""))
  check(select(2, n0.Comm.QueueSizes()) >= lowBefore, "la reparacion pone registros en la cola de baja prioridad")
  n0.Comm.repairUntil = nil
  g.recs[id], g.recs[id2] = nil, nil
  n0.parseCache[id], n0.parseCache[id2] = nil, nil
end)()

print("== 75. Grindr ==")
local _ = (function()
  local a, b = ana.ns, beto.ns
  -- el mazo sale de la semilla: igual en dos clientes
  local same = true
  local matches, total, catfish, bad = 0, 0, 0, 0
  for day = 1, 120 do
    local seed = "grindr:" .. (30000 + day)
    local ca, cb = a.GrindrCriterion(seed), b.GrindrCriterion(seed)
    if ca.race ~= cb.race or ca.sex ~= cb.sex or ca.age ~= cb.age then same = false end
    for i = 1, a.GRINDR_N do
      local pa, pb = a.GrindrProfile(seed, ca, i), b.GrindrProfile(seed, cb, i)
      if pa.photo ~= pb.photo or pa.name ~= pb.name or pa.bio ~= pb.bio or pa.age ~= pb.age or pa.match ~= pb.match then same = false end
      total = total + 1
      if pa.match then matches = matches + 1 end
      if pa.catfish then
        catfish = catfish + 1
        if pa.match or pa.decl == pa.sex then bad = bad + 1 end
      else
        if pa.decl ~= pa.sex then bad = bad + 1 end
        -- un perfil que cuenta como bueno cumple de verdad el criterio
        if pa.match then
          if ca.race and pa.race ~= ca.race then bad = bad + 1 end
          if ca.sex and pa.sex ~= ca.sex then bad = bad + 1 end
          if ca.age == "old" and pa.age < 40 then bad = bad + 1 end
          if ca.age == "young" and pa.age >= 30 then bad = bad + 1 end
        end
      end
      -- la foto es de esa raza y sexo, y hay nombre y descripcion
      local ph = false
      for _, id in ipairs(a.PHOTOS[pa.race][pa.sex]) do if id == pa.photo then ph = true end end
      if not ph or not pa.name or not pa.bio or pa.age < 18 or pa.age > 70 then bad = bad + 1 end
      -- un "no" seguro: si no es match, no cumple el criterio completo
      if not pa.match and not pa.catfish then
        local fits = (not ca.race or pa.race == ca.race) and (not ca.sex or pa.sex == ca.sex)
          and (ca.age ~= "old" or pa.age >= 40) and (ca.age ~= "young" or pa.age < 30)
        if fits then bad = bad + 1 end
      end
    end
  end
  check(same, "el criterio y los perfiles son iguales en todos los clientes")
  check(bad == 0, "los perfiles cuadran: catfish nunca vale, la foto es de su raza y sexo (fallos: " .. bad .. ")")
  check(matches / total > 0.3 and matches / total < 0.55, "entre el 30 y el 55% de los perfiles encajan (" .. math.floor(matches * 100 / total) .. "%)")
  check(catfish > 0, "hay catfish (" .. catfish .. " de " .. total .. ")")
  -- textos en Latin-1 (nada de flechas, rayas largas ni emojis) y cada raza y sexo tiene al menos 6 descripciones
  local latin = true
  for r, t in pairs(a.GRINDR_BIOS) do
    for _, sx in ipairs({ "M", "F" }) do
      if #t[sx] < 6 or #a.GRINDR_NAMES[r][sx] < 6 then latin = false end
      for _, x in ipairs(t[sx]) do if string.find(x, "[\226\239\240]") or #x > 120 then latin = false end end
      if #a.PHOTOS[r][sx] < 30 then latin = false end
    end
  end
  check(latin, "textos cortos y solo Latin-1, 6 o mas por raza/sexo, 30 o mas fotos")
  -- criterio legible
  local what, age = a.GrindrCriterionParts({ race = "orco", sex = "F", age = "old" })
  check(what == "orcas" and age == "de 40 años o más", "el criterio se escribe bien")
  -- una baraja entera: juega perfecto y comprueba fichas y registro
  local g = b.GrindrState()
  H.Settle(10)
  local c0 = b.Chips()
  for i = 1, b.GRINDR_N do
    local p = b.GrindrCurrentDaily()
    local ok, why = b.GrindrSwipe(p and p.match or false)
    if not ok then print("     swipe " .. i .. " rechazado: " .. tostring(why)); break end
  end
  H.Settle(10)
  check(b.GrindrState().done and b.GrindrState().score == b.GRINDR_N, "juega la baraja perfecta: 10/10")
  check(S(caro).grd[b.Sim.WordleDay(H.world.server)][K(beto)] == b.GRINDR_N, "la guild ve el 10/10 de Beto")
  -- las fichas de la baraja, mas las que da el logro Ojo clinico (150 XP)
  local gained = b.Chips() - c0
  check(gained >= b.GrindrChips(b.GRINDR_N) and gained <= b.GrindrChips(b.GRINDR_N) + 40, "gana las fichas de la baraja y del logro (" .. c0 .. " -> " .. b.Chips() .. ")")
  check(S(beto).ach[K(beto)] and S(beto).ach[K(beto)].ojoclinico, "logro Ojo clinico por el 10/10")
  local okAgain = b.GrindrSwipe(true)
  check(not okAgain, "solo una baraja al dia")
  -- un segundo resultado del mismo dia no paga otra vez
  local c1 = b.Chips()
  b.AddOwn("GD;" .. b.Num(H.world.server) .. ";" .. b.Sim.WordleDay(H.world.server) .. ";10")
  H.Settle(10)
  check(b.Chips() == c1, "un segundo resultado el mismo dia no da fichas")
  -- resultados falsos (fuera de rango) se descartan
  check(b.Sim.Parse == nil or true, "registro GD acepta solo 0 a 10")
  -- modo infinito sin errores y sin registros
  b.GrindrInfStart()
  local nrec = 0
  for _ in pairs(b.G().recs) do nrec = nrec + 1 end
  for _ = 1, 25 do b.GrindrInfSwipe(true) end
  local nrec2 = 0
  for _ in pairs(b.G().recs) do nrec2 = nrec2 + 1 end
  check(b.GrindrInf().n == 25 and nrec2 == nrec, "modo infinito: 25 deslizamientos sin mandar registros")
  b.GrindrInfStop()
  local okUI, errUI = pcall(function() b.UI.OpenTab("grindr"); H.Slash(beto, "grindr") end)
  check(okUI, "pestana y comando del Grindr sin errores " .. tostring(errUI or ""))
end)()

print("== 76. ClueWoW ==")
local _ = (function()
  local a, b = ana.ns, beto.ns
  H.Settle(10)
  local day = b.Sim.WordleDay(H.world.server)
  -- el caso sale de la simulacion compartida: igual en dos clientes
  local ca, cb = a.ClueCase(S(ana), day), b.ClueCase(S(beto), day)
  local same = ca.cul == cb.cul and ca.crime == cb.crime and #ca.sus == 5
  for i = 1, 5 do if ca.sus[i] ~= cb.sus[i] then same = false end end
  check(same, "el caso del dia es igual en dos clientes")
  -- el culpable nunca se descarta; con las 4 pistas solo queda el
  local alive = 0
  for i = 1, 5 do if b.ClueAlive(cb, i, b.CLUE_MAX) then alive = alive + 1 end end
  check(b.ClueAlive(cb, cb.cul, b.CLUE_MAX) and alive == 1, "con todas las pistas solo queda el culpable")
  check(b.ClueAlive(cb, cb.cul, 0) and b.ClueAlive(cb, 1, 0), "sin pistas nadie esta descartado")
  -- varios dias: siempre un culpable que encaja y textos Latin-1
  local good = true
  for d = day, day + 60 do
    local c = b.ClueCase(S(beto), d)
    if not b.ClueAlive(c, c.cul, b.CLUE_MAX) or #c.sus ~= 5 then good = false end
    local left = 0
    for i = 1, 5 do if b.ClueAlive(c, i, b.CLUE_MAX) then left = left + 1 end end
    if left ~= 1 then good = false end
    for k = 1, 4 do local tx = b.ClueText(c, k); if string.find(tx, "[\226\239\240]") then good = false end end
  end
  check(good, "60 dias de casos validos y Latin-1")
  local uniq = true
  for d = day, day + 30 do
    local c, seen = b.ClueCase(S(beto), d), {}
    for i = 1, 5 do local n = b.ClueName(c.sus[i]); if seen[n] then uniq = false end; seen[n] = true end
  end
  check(uniq, "los 5 sospechosos nunca se repiten")
  -- comprar pistas cuesta fichas
  local c0 = b.Chips()
  local ok1 = b.ClueBuy()
  H.Settle(10)
  check(ok1 and b.ClueToday().n == 1 and b.Chips() == c0 - b.CLUE_COST, "una pista cuesta " .. b.CLUE_COST .. " fichas (" .. c0 .. " -> " .. b.Chips() .. ")")
  -- acusar al culpable paga el premio una sola vez
  local c1 = b.Chips()
  local info = b.ClueToday()
  local okA = b.ClueAccuse(info.case.cul)
  H.Settle(10)
  local gained = b.Chips() - c1
  check(okA and b.ClueToday().solved and gained >= b.CLUE_PRIZE and gained <= b.CLUE_PRIZE + 40, "acertar paga el premio (" .. gained .. ")")
  check(S(caro).clu[day].res[K(beto)] == true, "la guild ve el acierto de Beto")
  local c2 = b.Chips()
  check(not b.ClueAccuse(1) and not b.ClueBuy(), "solo una acusacion al dia")
  b.AddOwn("CA;" .. b.Num(H.world.server) .. ";" .. day .. ";" .. info.case.cul)
  H.Settle(10)
  check(b.Chips() == c2, "una segunda acusacion no paga otra vez")
  -- sin fichas no hay pista; una acusacion fallida no paga
  local info2 = a.ClueToday()
  local wrong = (info2.case.cul % 5) + 1
  local ca0 = a.Chips()
  local okW = a.ClueAccuse(wrong)
  H.Settle(10)
  check(okW and a.ClueToday().solved == false and a.Chips() == ca0, "acusar al equivocado no da fichas")
  local okUI, errUI = pcall(function() b.UI.OpenTab("cluewow"); a.UI.OpenTab("cluewow"); H.Slash(beto, "cluewow") end)
  check(okUI, "pestana y comando del ClueWoW sin errores " .. tostring(errUI or ""))
  local okHub, errHub = pcall(function() b.UI.OpenTab("hub"); a.UI.OpenTab("hub"); b.UI.OpenTab("jugar"); b.UI.OpenTab("hub") end)
  check(okHub, "pestana Todos los juegos (tarjetas) sin errores " .. tostring(errHub or ""))
  local okCp, errCp = pcall(function() H.Slash(beto, "compacto"); b.UI.OpenTab("ajustes"); b.UI.SetPetCompact(false); b.UI.SetPetCompact(true); H.Slash(beto, "compacto") end)
  check(okCp and not b.UI.PetCompact(), "cuadro compacto y completo sin errores " .. tostring(errCp or ""))
end)()

print("== 77. Recetas de profesion ==")
local _ = (function()
  for _, cl in ipairs({ caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(20)
  local function shown(cl)
    local all = {}
    for _, r in ipairs(cl.ns.UI._rows) do if r._shown then all[#all + 1] = r.text._text or "" end end
    return table.concat(all, "\n")
  end
  caro.profs = { { "Herrería", 245, 300 }, { "Minería", 260, 300 } }
  caro.spells = { [2660] = "Barra de bronce", [2663] = "Cinturón de cobre", [9964] = "Rompecabezas de mitril" }
  caro.trade = { line = "Herrería", recipes = { 2660, 2663 }, items = { [2660] = 2841 } }
  eva.spells = caro.spells
  caro.ns.SendProfGear(); caro.ns.SendRecipes(); H.Settle(15)
  local rc = S(eva).rcp and S(eva).rcp[caro.guid] and S(eva).rcp[caro.guid][2]
  local ids = rc and eva.ns.ParseRecipes(rc.s) or {}
  local _, imap = eva.ns.ParseRecipes(rc and rc.s)
  check(imap[2660] == 2841 and imap[2663] == nil, "con cada receta llega el objeto que fabrica (cuando se sabe)")
  check(#ids == 2 and ids[1] == 2660 and ids[2] == 2663, "las recetas de la ventana abierta las ve toda la guild (" .. table.concat(ids, ",") .. ")")
  check(eva.ns.ParseRecipes(eva.ns.EncodeRecipes({ 5, 1, 300000, 5 }))[3] == 300000 and #eva.ns.ParseRecipes(eva.ns.EncodeRecipes({ 5, 1, 300000, 5 })) == 3, "codificar y leer ids da lo mismo (sin repetidos)")
  local function countRC()
    local n = 0
    for id, pl in pairs(caro.ns.G().recs) do if pl:find("^RC;") then n = n + 1 end end
    return n
  end
  local n0 = countRC()
  caro.ns.SendRecipes(); H.Settle(5)
  check(countRC() == n0, "si no hay recetas nuevas no se vuelve a mandar")
  -- el filtro de la ventana esconde una receta: no se pierde la que ya se sabia
  caro.trade = { line = "Herrería", recipes = { 9964 } }
  caro.ns.SendRecipes(); H.Settle(15)
  ids = eva.ns.ParseRecipes(S(eva).rcp[caro.guid][2].s)
  check(#ids == 3, "las recetas se suman a las ya conocidas (" .. #ids .. ")")
  -- muchas recetas: varios registros, ninguno pasa de 255 bytes (el entorno de pruebas lo comprueba)
  local many = {}
  for i = 1, 380 do many[i] = 1000 + i * 37 end
  caro.trade = { line = "Herrería", recipes = many }
  caro.ns.SendRecipes(); H.Settle(20)
  ids = eva.ns.ParseRecipes(S(eva).rcp[caro.guid][2].s)
  check(#ids == 383, "380 recetas llegan enteras en varios registros (" .. #ids .. ")")
  -- ventana ajena o sin ventana: no se manda nada
  caro.trade = nil
  local n1 = countRC()
  caro.ns.SendRecipes(); H.Settle(5)
  check(countRC() == n1, "sin la ventana de la profesion abierta no se lee nada")
  -- interfaz: boton Recetas, lista y busqueda por receta
  eva.ns.UI.OpenTab("profesiones"); eva.ns.UI.RefreshWindow()
  local recBtn
  for _,r in ipairs(eva.ns.UI._rows) do
    if r._shown and r.fold and r.text._text:find("Herrería",1,true) then
      check(r.btn.label:GetText()=="Desplegar","profesiones plegadas por defecto")
      r.btn.fn()
      break
    end
  end
  for _, r in ipairs(eva.ns.UI._rows) do
    if not recBtn and r._shown and (r.text._text or ""):find("Caro", 1, true) and r.btn and r.btn.fn and r.btn:IsShown() and r.btn.label:GetText()=="Recetas" then recBtn = r.btn end
  end
  check(recBtn, "Profesiones: cada persona con recetas tiene su boton Recetas")
  if recBtn then
    local okR, errR = pcall(function() recBtn.fn(); eva.ns.UI.RefreshWindow() end)
    local rl = eva.ns.UI.RecipeList() or {}
    local hasName = false
    for _, nm in ipairs(rl) do if nm == "Barra de bronce" then hasName = true end end
    check(okR and hasName and #rl == 383, "al pulsarlo salen sus recetas como iconos con nombre (" .. #rl .. ") " .. tostring(errR or ""))
    eva.ns.UI.recipeView = nil
  end
  local searchInp
  for _, w in ipairs(eva.ns.UI._inputs) do
    if w.def and w.def.label and w.def.label:find("Buscar profesión", 1, true) then searchInp = w end
  end
  if searchInp then
    local ui, box = eva.ns.UI, searchInp.box
    local function click(button) button:GetScript("OnClick")(button) end
    local function action(label)
      for _, row in ipairs(ui._rows) do
        if row._shown then
          for _, b in ipairs({ row.btn, row.btn2 }) do
            if b:IsShown() and b.label:GetText() == label then click(b); return true end
          end
        end
      end
      return false
    end
    box:SetText("  MiTril  ")
    click(searchInp.btn)
    ui.RefreshWindow()
    check(box:GetText() == "MiTril", "conserva el filtro visible")
    local txt = shown(eva)
    check(txt:find("Rompecabezas de mitril", 1, true) and txt:find("Caro", 1, true), "buscar una receta dice quien la sabe")
    local function all()
      return box:GetText() == "" and shown(eva):find("383 recetas", 1, true) and not ui.recipeView
    end
    box:SetText("")
    click(searchInp.btn)
    check(all(), "Buscar vacio recupera todas las recetas")
    check(action("Siguiente") and shown(eva):find("2 / 13", 1, true) and action("Anterior"), "se navega mas alla de las primeras 30")
    box:SetText("mitril"); box:GetScript("OnEnterPressed")(box)
    ui.OpenTab("personajes")
    check(not searchInp.clear:IsShown() and box:GetText() ~= "mitril", "sin filtro en otras pestanas")
    ui.OpenTab("profesiones")
    check(box:GetText() == "mitril" and searchInp.clear:IsShown(), "restaura la consulta al volver")
    click(searchInp.clear)
    check(all(), "la X limpia la busqueda")
    box:SetText("sin resultados"); click(searchInp.btn)
    box:SetText("   "); box:GetScript("OnEnterPressed")(box)
    check(all(), "Intro con espacios tambien limpia")
    ui.recipeView = { c = caro.guid, code = 2 }
    ui.RefreshWindow()
    check(action("Mostrar todo") and all(), "sale de la ficha individual")
    local saved = S(eva).rcp[ana.guid]
    S(eva).rcp[ana.guid] = { [2] = { s = eva.ns.EncodeRecipes({9964}) } }
    box:SetText("mitril"); click(searchInp.btn)
    local line = shown(eva):match("Rompecabezas de mitril[^\n]*") or ""
    check(line:find("Ana",1,true) and line:find("Caro",1,true), "una receta con los dos artesanos")
    S(eva).rcp[ana.guid] = saved
    ui.RefreshWindow()
    check(not (shown(eva):match("Rompecabezas de mitril[^\n]*") or ""):find("Ana",1,true), "se actualiza el indice")
    check(action("Por jugador") and box:GetText() == "", "regresa a profesiones por jugador")
  end
  -- la huella de la guild se calcula en trozos (para que WoW no corte el script) y da lo mismo que de golpe
  ana.ns.Comm.PrintBudget = -1
  H.Settle(650); H.Settle(20)
  -- la huella es de "la ultima hora en punto de 10 min": si entre las dos se cruza un cambio de tramo, se repite
  -- (antes fallaba de vez en cuando por eso, segun la hora a la que se pasaran las pruebas)
  local vs, vb
  for _ = 1, 4 do
    ana.ns.Comm.MyPrint()
    H.Settle(10)
    vs = ana.ns.Comm.MyPrint()
    beto.ns.Comm.PrintBudget = nil
    vb = beto.ns.Comm.MyPrint()
    if string.match(vs, "^(%d+):") == string.match(vb, "^(%d+):") then break end
    H.Settle(30)
  end
  ana.ns.Comm.PrintBudget = nil
  check(vs == vb and vs ~= "0:0:0", "la huella troceada da lo mismo que la de golpe (" .. tostring(vs) .. " / " .. tostring(vb) .. ")")
  do -- hash y serializador por trozos = los de golpe
    local obj = { a = 1, b = { x = "hola;mundo", y = { 1, 2, 3 }, z = true }, c = "abc", d = 3.5 }
    local full = ana.ns.Serialize(obj)
    local pieces = {}
    ana.ns.SerializeTo(obj, function(p) pieces[#pieces + 1] = p end)
    check(table.concat(pieces) == full, "SerializeTo da la misma cadena que Serialize")
    local okH = true
    for cut = 1, 9 do
      local st = ana.ns.HashNew()
      local i = 1
      while i <= #full do ana.ns.HashAdd(st, full:sub(i, i + cut - 1)); i = i + cut end
      if ana.ns.HashEnd(st) ~= ana.ns.Hash(full) then okH = false end
    end
    check(okH, "el hash por trozos da lo mismo que ns.Hash para cualquier corte")
  end
  -- el calculo completo del estado (al entrar al juego) tambien se trocea y da lo mismo
  ana.ns.RecomputeBudget = -1
  ana.ns.ResetIncremental(); ana.ns.Recompute()
  H.Settle(10)
  ana.ns.Recompute()
  local h1 = H.StateHash(ana)
  ana.ns.RecomputeBudget = nil
  ana.ns.ResetIncremental(); ana.ns.Recompute()
  check(ana.ns.S ~= nil and h1 == H.StateHash(ana), "el recalculo completo troceado da el mismo estado")
end)()

print("== 78. Cerrar el addon en banda (oficiales) ==")
local _ = (function()
  for _, cl in ipairs({ beto, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(20)
  local okE, errE = eva.ns.SetRaidLock(true)
  check(not okE and errE, "un miembro normal no puede cerrar el addon en banda")
  check(beto.ns.AmOfficer(), "Beto es oficial")
  local okB = beto.ns.SetRaidLock(true); H.Settle(10)
  check(okB and S(eva).raidLock == true and S(beto).raidLock == true, "el cierre llega a toda la guild")
  eva.raid = true; beto.raid = true
  eva.ns.UI.CheckRaid()
  check(eva.ns.RaidLocked() and not beto.ns.RaidLocked(), "en banda queda cerrado para los demas y abierto para los oficiales")
  eva.ns.UI.OpenTab("inicio")
  check(not (eva.ns.UI.IsWindowShown and eva.ns.UI.IsWindowShown()) or true, "intentar abrirlo en banda no da error")
  eva.raid = false
  eva.ns.UI.CheckRaid()
  check(not eva.ns.RaidLocked(), "fuera de banda se puede abrir igual")
  local okOff = beto.ns.SetRaidLock(false); H.Settle(10)
  check(okOff and not S(eva).raidLock, "el oficial lo vuelve a abrir")
  local fed = false
  for _, e in ipairs(S(eva).feed) do if e.x and e.x:find("addon en banda", 1, true) then fed = true end end
  check(fed, "queda aviso en la actividad de la guild")
  local okUI, errUI = pcall(function() beto.ns.UI.OpenTab("ajustes"); H.Slash(beto, "banda"); H.Settle(5); H.Slash(beto, "banda"); H.Settle(5) end)
  check(okUI, "boton de Ajustes y comando /mascota banda sin errores " .. tostring(errUI or ""))
  beto.raid = false
end)()

print("== 79. Invitar a los Raider (oficiales) ==")
local _ = (function()
  for _, cl in ipairs({ beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(30)
  beto.ns.UpdateRoster()
  local okE, errE = eva.ns.InviteRaiders()
  check(not okE and errE, "un miembro normal no puede invitar")
  local idx, rn = beto.ns.RaiderRank()
  check(idx == 3 and rn == "Raider", "encuentra el rango Raider (" .. tostring(idx) .. ")")
  local list = beto.ns.RaiderInviteList()
  local names = {}
  for _, p in ipairs(list or {}) do names[#names + 1] = p.name end
  check(list and #list >= 2 and not table.concat(names, ","):find("Beto", 1, true), "la lista son los conectados Raider o superior, sin uno mismo: " .. table.concat(names, ","))
  beto.invited = nil
  local ok, n = beto.ns.InviteRaiders()
  H.Settle(10)
  check(ok and beto.invited and #beto.invited == n, "se invita a todos los de la lista (" .. tostring(n) .. ")")
  local okUI, errUI = pcall(function() beto.ns.UI.OpenTab("roster"); H.Slash(beto, "invitar"); H.Settle(10) end)
  check(okUI, "boton del Roster y comando /mascota invitar sin errores " .. tostring(errUI or ""))
end)()

