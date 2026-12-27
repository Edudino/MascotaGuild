-- 08_bis_y_rendimiento (sacado de run.lua en la 1.60.0)
print("== 80. BiS por personaje y spec ==")
local _ = (function()
  for _, cl in ipairs({ caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(20)
  caro.gear = { [1] = 16947, [5] = 16950 }
  caro.ns.SendProfGear(); H.Settle(10)
  for _, cl in ipairs({ caro, eva }) do cl.ns.BIS_BASE.WARRIOR = { [1] = { [1] = 16947, [5] = 99999 } } end
  check(eva.ns.ParseItemId("|cffa335ee|Hitem:19019::::::::60:::::|h[Espada]|h|r") == 19019 and eva.ns.ParseItemId(" 123 ") == 123 and not eva.ns.ParseItemId("hola"), "se entiende un enlace de objeto o un numero")
  local id0, src0 = eva.ns.BisItem(S(eva), caro.guid, "WARRIOR", 1, 5)
  check(id0 == 99999 and src0 == "base", "sin cambios sale el de la lista base")
  check(caro.ns.SetBis(1, 5, 12345), "Caro cambia su BiS de pecho para la spec 1"); H.Settle(10)
  local id1, src1 = eva.ns.BisItem(S(eva), caro.guid, "WARRIOR", 1, 5)
  check(id1 == 12345 and src1 == "mine", "toda la guild ve el cambio (" .. tostring(id1) .. ")")
  do -- aviso de botin y tooltip de objetos BiS
    local sp = caro.ns.BisSpecsOf(12345)
    check(sp and #sp >= 1, "un objeto de tu BiS se reconoce")
    check(caro.ns.BisSpecsOf(777) == nil, "otro objeto no es BiS")
    do -- "Posible BiS": un objeto de las alternativas del selector que no es tu BiS
      local cls = caro.ns.MyClassLevel()
      local altId
      local l = caro.ns.BIS_ALT[cls] and caro.ns.BIS_ALT[cls][1] and caro.ns.BIS_ALT[cls][1][1]
      for _, v in ipairs(l or {}) do if not caro.ns.BisSpecsOf(v) then altId = v; break end end
      if altId then
        local ls = caro.ns.BisTooltipLines(altId)
        local hit = false -- (puede llevar debajo la linea de origen: se busca en todas)
        for _, x in ipairs(ls or {}) do if string.find(x, "Posible BiS", 1, true) then hit = true end end
        check(hit, "una alternativa sale como Posible BiS en el tooltip")
      end
      check(caro.ns.BisAltSpecsOf(777) == nil, "un objeto fuera de las listas no es posible BiS")
      do -- preparacion de raid
        local P = caro.ns
        check(P.PrepRole("MAGE", 2) == "caster" and P.PrepRole("WARRIOR", 3) == "tank" and P.PrepRole("ROGUE", 1) == "agi", "rol de preparacion por clase y spec")
        check(P.PrepRole("PALADIN", 1) == "heal" and P.PrepRole("PALADIN", 3) == "str" and P.PrepRole("DRUID", 4) == "tank", "rol de preparacion de paladin y druida")
        check(P.PrepRole("SHAMAN", 2) == "str" and P.PrepRole("PRIEST", 3) == "caster" and P.PrepRole("HUNTER", 2) == "hunter", "rol de chaman, sacerdote y cazador")
        check(P.PrepRole("MAGE", 1, "heal") == "heal" and P.PrepRole("WARRIOR", 1, "tank") == "tank", "el rol del roster manda")
        local nR = 0
        for _, role in ipairs(P.PREP_ROLES) do
          check(P.PREP[role] and #P.PREP[role] >= 4, "el rol " .. role .. " tiene filas")
          for _, r in ipairs(P.PREP[role]) do
            nR = nR + 1
            check(#r.ids >= 1 and r.label and r.kind, "fila de preparacion completa: " .. role .. "/" .. tostring(r.key))
            for _, id in ipairs(r.ids) do check(P.PREP_NAMES[id], "tiene nombre el objeto " .. id) end
          end
        end
        local rows = P.PrepRows("MAGE", 3, "caster")
        local hasSchool = false
        for _, r in ipairs(rows) do if r.key == "school" then hasSchool = (r.ids[1] == 17708) end end
        check(hasSchool, "el mago de escarcha lleva el elixir de poder de escarcha")
        local rowsF = P.PrepRows("MAGE", 2, "caster")
        local fireSchool = false
        for _, r in ipairs(rowsF) do if r.key == "school" then fireSchool = (r.ids[1] == 6373) end end
        check(fireSchool, "el mago de fuego lleva el elixir de poder de fuego (lista propia de la spec)")
        local nPal = P.PrepRows("WARRIOR", 1, "str")
        check(nPal[1].ids[1]==274274 and #P.PrepRows("WARRIOR",1,"heal")==#P.PREP.heal, "Armas usa su frasco y respeta un rol manual")
        check(#P.PREP.caster == 7, "PrepRows no cambia la tabla original")
        local res = P.PrepScan(rows)
        check(#res == #rows and res[1].status == "missing", "sin buffs ni mochila todo falta")
        check(type(P.PrepUnknown()) == "table", "PrepUnknown devuelve una lista")
        for cls0, specs in pairs(P.PREP_ENCH) do
          local names0 = P.SPEC_NAMES[cls0]
          check(names0 and #specs == #names0, "encantamientos de " .. cls0 .. " para cada spec")
          for sp0, t0 in ipairs(specs) do
            check(t0.head and t0.chest and t0.wrist and t0.weapon, "encantamientos completos " .. cls0 .. " " .. sp0)
            for k0 in pairs(t0) do check(P.PREP_ENCH_SLOT[k0], "hueco conocido " .. k0) end
          end
        end
        check(P.PREP_ENCH.MAGE[2].weapon == "Enchant Weapon - Revelation", "el mago lleva Revelacion en el arma")
      end
      local withSrc
      for id0 in pairs(caro.ns.BIS_SRC or {}) do if caro.ns.BisSpecsOf(id0) or caro.ns.BisAltSpecsOf(id0) then withSrc = id0; break end end
      if withSrc then
        local ls = caro.ns.BisTooltipLines(withSrc)
        check(ls and #ls >= 2 and string.find(ls[#ls], ":|r", 1, true), "el tooltip dice de donde sale el objeto")
      end
    end
    local ln = caro.ns.BisTooltipLine(12345)
    check(ln and string.find(ln, "BiS", 1, true), "el tooltip lleva el texto de BiS")
    check(caro.ns.BisTooltipLine(777) == nil, "sin BiS no hay linea de tooltip")
    check(caro.ns.BisDrop("|cff0070dd|Hitem:12345::::::::|h[Prueba]|h|r") == true, "cae un objeto BiS y avisa")
    check(caro.ns.BisDrop("|cff0070dd|Hitem:12345::::::::|h[Prueba]|h|r") == false, "no avisa dos veces seguidas")
    check(caro.ns.BisDrop("|Hitem:777::|h[Otro]|h") == false, "un objeto que no es BiS no avisa")
    check(caro.ns.BisDrop(nil) == false, "sin enlace no avisa")
    -- tirada de dados con el objeto aun sin cargar: se reintenta y avisa igual (sin abrir el cuerpo)
    H.Settle(92, 4)
    local calls = 0
    caro.env.GetLootRollItemLink = function() calls = calls + 1; if calls < 3 then return nil end return "|cff0070dd|Hitem:12345::::::::|h[Prueba]|h|r" end
    local before = #caro.chat
    caro.ns.BisCheckRoll(5)
    H.Settle(3)
    local got = false
    for i = before + 1, #caro.chat do if string.find(caro.chat[i], "BiS", 1, true) then got = true end end
    check(got and calls >= 3, "la tirada de dados avisa del BiS aunque el objeto tarde en cargar")
    caro.env.GetLootRollItemLink = nil
  end
  local id2 = eva.ns.BisItem(S(eva), caro.guid, "WARRIOR", 2, 5)
  check(id2 == nil, "otra spec no se toca")
  check(eva.ns.EquippedHas(S(eva), caro.guid, 1, 16947) and not eva.ns.EquippedHas(S(eva), caro.guid, 1, 5), "se compara con lo que lleva puesto")
  check(not caro.ns.SetBis(5, 1, 5) and not caro.ns.SetBis(1, 4, 5), "spec o hueco inventados no valen")
  caro.ns.SetBis(1, 5, 0); H.Settle(10)
  local id3, src3 = eva.ns.BisItem(S(eva), caro.guid, "WARRIOR", 1, 5)
  check(id3 == 99999 and src3 == "base", "con 0 vuelve a la lista base")
  check(caro.ns.MySpec() >= 1 and caro.ns.MySpec() <= 3, "la spec se lee del juego")
  local okUI, errUI = pcall(function()
    caro.ns.UI.OpenTab("bis"); caro.ns.UI.RefreshWindow()
    eva.ns.UI.bisChar = caro.guid; eva.ns.UI.OpenTab("bis"); eva.ns.UI.RefreshWindow()
  end)
  check(okUI, "la pestana BiS se pinta sin errores " .. tostring(errUI or ""))
  local okP, errP = pcall(function()
    caro.ns.UI.OpenTab("prep"); caro.ns.UI.RefreshWindow()
    caro.ns.UI.prepRole = "heal"; caro.ns.UI.RefreshWindow(); caro.ns.UI.prepRole = nil
    eva.ns.UI.OpenTab("prep"); eva.ns.UI.RefreshWindow()
  end)
  check(okP, "la pestana Preparacion se pinta sin errores " .. tostring(errP or ""))
  -- selector de alternativas con origen
  local opts = caro.ns.BisOptions("DRUID", 1, 1)
  check(#opts >= 3 and opts[1].bis == true, "el selector da el BiS primero y luego alternativas (" .. #opts .. ")")
  local rank, okOrd = { D = 1, Q = 2, P = 3, J = 4, S = 5, W = 6 }, true
  local last = 0
  for i = 2, #opts do
    local r = rank[opts[i].kind or ""] or 7
    if r < last then okOrd = false end
    last = r
  end
  check(okOrd, "las alternativas van agrupadas por origen")
  local k, txt = caro.ns.BisSource(18350)
  check(caro.ns.BisSource(1) == nil, "un objeto sin origen conocido devuelve nil")
  check(#caro.ns.BisOptions("DRUID", 1, 12) == #caro.ns.BisOptions("DRUID", 1, 11), "el anillo 2 usa la lista del anillo 1")
  check(#caro.ns.BisOptions("DEATHKNIGHT", 1, 1) == 0, "sin lista para la clase: sin alternativas")
  local okSel, errSel = pcall(function()
    caro.ns.UI.bisChar = nil; caro.ns.UI.bisSlot = 1; caro.ns.UI.bisSpec = nil
    caro.ns.UI.OpenTab("bis"); caro.ns.UI.RefreshWindow()
    caro.ns.UI.bisSlot = nil
  end)
  check(okSel, "el selector se pinta sin errores " .. tostring(errSel or ""))
end)()

print("== 81. Trabajo repartido en fotogramas ==")
local _ = (function()
  local ns = ana.ns
  local function runAll(fn)
    local out
    local h = ns.RunSliced(fn, function(ok, ...) out = { ok, ... } end)
    local n = 0
    while not h.done and n < 3000 do H.Settle(0.1, 0.05); n = n + 1 end
    return out
  end
  local big = {}
  for i = 1, 300 do big["k" .. i] = { a = i, b = { "x" .. i, i * 2, true }, c = "texto;con;puntos" .. i } end
  local direct = ns.Serialize(big)
  ns.SliceBudget = -1
  local r = runAll(function(tick)
    local cp = ns.DeepCopy(big)
    local s = ns.Serialize(big)
    local back = ns.Deserialize(s)
    local nums = {}
    for i = 1, 500 do nums[i] = (i * 7919) % 1009 end
    ns.SortList(nums, function(x, y) return x < y end)
    return s, ns.Serialize(cp), ns.Serialize(back), nums, ns.HashSliced(string.rep("abcdefghij", 5000))
  end)
  ns.SliceBudget = nil
  check(r and r[1] == true, "el trabajo repartido termina")
  check(r and r[2] == direct and r[3] == direct and r[4] == direct, "copiar, serializar y leer repartidos dan lo mismo que de golpe")
  local sorted = true
  for i = 2, 500 do if r[5][i - 1] > r[5][i] then sorted = false end end
  check(sorted, "la ordenacion por mezcla ordena")
  check(r and r[6] == ns.Hash(string.rep("abcdefghij", 5000)), "el hash repartido de una cadena larga da lo mismo")

  -- lista ordenada de registros: la de la cache (con registros nuevos insertados) = la de ordenar desde cero
  local g = ns.G()
  local snapDay = g.snap and g.snap.day or 0
  local function fresh(minT)
    local l = {}
    for id, p in pairs(g.recs) do local rr = ns.ParsedRecord(id, p); if rr and rr.t >= minT then l[#l + 1] = rr end end
    table.sort(l, ns.Sim.Less)
    return l
  end
  local function same(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
  end
  check(same(ns.SortedRecords(g, snapDay), fresh(snapDay)), "la lista ordenada coincide con ordenar desde cero")
  ns.SetBis(1, 5, 4242); H.Settle(2)
  check(same(ns.SortedRecords(g, snapDay), fresh(snapDay)), "tras un registro nuevo la lista de la cache sigue igual que la de cero")
  ns.SliceBudget = -1
  local r2 = runAll(function(tick) return ns.SortedRecords(g, snapDay + 1) end)
  ns.SliceBudget = nil
  check(r2 and r2[1] and same(r2[2], fresh(snapDay + 1)), "ordenar los registros repartido da el mismo orden")
end)()

local _ = (function()
if os.getenv("AUDIT") then
  local leaked, miss = {}, {}
  for _, c0 in ipairs({ ana, beto, caro, eva }) do
    if c0.env then for k in pairs(c0.env) do if not c0.envKeys0[k] and type(k) == "string" then leaked[k] = true end end end
  end
  local l = {}
  for k in pairs(leaked) do l[#l + 1] = k end
  table.sort(l)
  print("AUDIT globales escritas por el addon: " .. table.concat(l, ", "))
  local m = {}
  for k, n in pairs(H.missing or {}) do m[#m + 1] = k .. "(" .. n .. ")" end
  table.sort(m)
  print("AUDIT globales leidas sin existir: " .. table.concat(m, ", "))
end
end)()

print("== 82. Un registro ajeno no valido no deja la sincronizacion colgada ==")
local _ = (function()
  if not eva.online then H.Login(eva) end
  H.Settle(10)
  local g = eva.ns.G()
  local a = "Player-9999-000AAAA"
  local base = (g.contig[a] or 0)
  local id1, id2 = a .. "#" .. (base + 1), a .. "#" .. (base + 2)
  local rj0 = eva.ns.rejects.parse
  check(eva.ns.StoreRecord(id1, "esto no es un registro", true) == false, "el registro no valido no se guarda")
  check(g.skip and g.skip[id1] == true, "se anota como saltado")
  check((g.contig[a] or 0) == base + 1, "y no deja un hueco: lo contiguo avanza (" .. tostring(g.contig[a]) .. ")")
  check(eva.ns.rejects.parse == rj0 + 1, "se cuenta como rechazado para /mascota debug")
  eva.ns.StoreRecord(id2, "tampoco ~~;;", true)
  check((g.contig[a] or 0) == base + 2, "dos seguidos tampoco bloquean")
end)()

print("== 83. Comprobador de suerte ==")
local _ = (function()
  local Sim = eva.ns.Sim
  local LS = { luck = {} }
  -- limpio: la apuesta no depende de como sale la ronda
  for i = 1, 200 do
    local bet = ({ 10, 50, 100, 250 })[(i * 7) % 4 + 1]
    Sim.LuckNote(LS, "limpio", bet, bet, (i * 13) % 3 == 0 and bet * 2 or 0)
  end
  local sl = Sim.LuckStats(LS, "limpio")
  check(sl and sl.n == 200 and not sl.flag, "jugar limpio no se marca (t " .. string.format("%.2f", sl and sl.t or 0) .. ")")
  -- tramposo: mucho mas cuando gana
  for i = 1, 200 do
    local win = (i * 13) % 3 == 0
    local bet = win and (900 + (i % 5) * 20) or (10 + (i % 4) * 5)
    Sim.LuckNote(LS, "truco", bet, bet, win and bet * 2 or 0)
  end
  local st = Sim.LuckStats(LS, "truco")
  check(st and st.flag and st.t >= eva.ns.C.LUCK_T, "apostar fuerte solo al ganar se marca (t " .. string.format("%.1f", st and st.t or 0) .. ")")
  -- apuesta siempre igual: no hay senal
  for i = 1, 100 do Sim.LuckNote(LS, "fijo", 100, 100, i % 2 == 0 and 200 or 0) end
  check(not Sim.LuckStats(LS, "fijo").flag and Sim.LuckStats(LS, "fijo").t == 0, "apostar siempre lo mismo no se marca")
  -- pocas partidas: nunca se marca
  for i = 1, 5 do Sim.LuckNote(LS, "poco", i % 2 == 0 and 1000 or 1, 1, 0) end
  check(not Sim.LuckStats(LS, "poco").flag, "con pocas partidas no se marca")
  -- rareza: cola de la normal y esperanza de las tiradas
  local p475 = Sim.NormTail(4.75)
  check(p475 > 0.8e-6 and p475 < 1.3e-6 and math.abs(Sim.NormTail(0) - 0.5) < 1e-9, "la cola de la normal en 4,75 es cerca de 1 entre un millon (" .. p475 .. ")")
  local mu = Sim.GameStats("dados", "alto", 0)
  check(math.abs(mu - 2 * 15 / 36) < 1e-9, "esperanza de los dados altos = 2 x 15/36 (" .. mu .. ")")
  local mu2 = Sim.GameStats("tragaperras", nil, eva.ns.SLOT_V2_T + 1)
  check(mu2 > 0.5 and mu2 < 1.1, "esperanza de la tragaperras entre 0,5 y 1,1 (" .. string.format("%.3f", mu2) .. ")")
  -- dados: un jugador normal (aciertos al ritmo esperado) y uno que gana siempre
  local honest, seed = 0, 12345
  for i = 1, 300 do
    seed = (seed * 1103515245 + 12345) % 2147483648
    local hit = (seed / 2147483648) < 15 / 36
    Sim.LuckDice(LS, "dado_ok", 100, hit and 200 or 0, "dados", "alto", 0)
  end
  check(not Sim.LuckStats(LS, "dado_ok").flag, "dados al ritmo esperado no se marcan (z " .. string.format("%.2f", Sim.LuckStats(LS, "dado_ok").zd or 0) .. ")")
  for i = 1, 60 do Sim.LuckDice(LS, "dado_truco", 100, 500, "dados", "siete", 0) end
  local sd = Sim.LuckStats(LS, "dado_truco")
  check(sd.flag and sd.zd >= eva.ns.C.LUCK_Z, "ganar 60 de 60 al siete se marca (z " .. string.format("%.1f", sd.zd or 0) .. ")")
  -- crash: retirarse en un punto sin mirar la explosion reparte uniforme; pegarse siempre a ella no
  local sc = 777
  for i = 1, 200 do
    sc = (sc * 1103515245 + 12345) % 2147483648
    local v = (sc % 1000 + 0.5) / 1000
    Sim.LuckCrash(LS, "cr_ok", 200, math.floor(200 / v))
  end
  check(not Sim.LuckStats(LS, "cr_ok").flag, "retiradas normales en el crash no se marcan (z " .. string.format("%.2f", Sim.LuckStats(LS, "cr_ok").zc or 0) .. ")")
  for i = 1, 40 do Sim.LuckCrash(LS, "cr_truco", 300 + i, 300 + i + 3) end
  local sk = Sim.LuckStats(LS, "cr_truco")
  check(sk.flag and sk.zc >= eva.ns.C.LUCK_Z, "retirarse siempre justo antes de explotar se marca (z " .. string.format("%.1f", sk.zc or 0) .. ")")
  -- blackjack: 45 % de ganadas no es nada, ganar casi todas si
  for i = 1, 100 do Sim.LuckBJ(LS, "bj_ok", i <= 45, i > 45) end
  check(not Sim.LuckStats(LS, "bj_ok").flag, "45 manos ganadas de 100 no se marca")
  for i = 1, 60 do Sim.LuckBJ(LS, "bj_truco", i <= 58, i > 58) end
  check(Sim.LuckStats(LS, "bj_truco").flag, "58 manos ganadas de 60 se marca (z " .. string.format("%.1f", Sim.LuckStats(LS, "bj_truco").zb or 0) .. ")")
  -- el blackjack doblado cuenta la apuesta inicial, no la doblada
  local LS2 = { luck = {} }
  Sim.LuckNote(LS2, "bj", 100, 200, 400)
  check(LS2.luck.bj.ws == 100 and LS2.luck.bj.wag == 200, "al doblar se compara la apuesta inicial (" .. LS2.luck.bj.ws .. ")")
  -- en una partida real todos los clientes llevan lo mismo
  for _, cl in ipairs({ ana, beto, caro, eva }) do if not cl.online then H.Login(cl) end end
  H.Settle(10)
  local c0 = eva.ns.Chips()
  if c0 < 20 then quests(eva, 40); eva.ns.Flush(); H.Settle(5) end
  local okD = eva.ns.PlayDice(10, "alto"); H.Settle(8)
  local mine = S(eva).luck and S(eva).luck[K(eva)]
  check(okD and mine and mine.w + mine.l >= 0 and mine.wag == 10 or (mine and mine.wag > 0), "una tirada real queda anotada")
  for _, cl in ipairs({ ana, beto, caro, eva }) do
    local okU, errU = pcall(function() cl.ns.UI.OpenTab("fichas"); cl.ns.UI.RefreshWindow() end)
    check(okU, "la pestaña Fichas se pinta (" .. tostring(cl.name or "?") .. (okU and "" or ": " .. tostring(errU)) .. ")")
  end
  check(allEqual((function() local t = {} for _, cl in ipairs({ ana, beto, caro, eva }) do local x = S(cl).luck and S(cl).luck[K(eva)]; t[#t + 1] = x and (x.wag .. ":" .. x.ret .. ":" .. x.w .. ":" .. x.l) or "nada" end return t end)()), "todos los clientes ven lo mismo")
end)()

