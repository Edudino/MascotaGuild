-- ClueWoW: el misterio del culpable del dia. Datos (textos de broma) y logica determinista.
-- Todo lo que cambie el caso diario (textos aparte) obliga a subir ns.PROTO.
local _, ns = ...

ns.CLUE_COST = 10      -- fichas por pista
ns.CLUE_PRIZE = 100    -- fichas por acertar al culpable
ns.CLUE_MAX = 4        -- pistas por dia

ns.CLUE_CRIMES = {
  "Alguien se ha comido la tarta de cumpleaños de la guild.",
  "Han desaparecido las fichas de la hucha de la guild.",
  "Alguien ha pintado un bigote al retrato del maestro de la guild.",
  "Han soltado todos los pollos de la capital.",
  "Alguien ha vendido la montura de la guild por tres monedas.",
  "Han cambiado todo el contenido del banco de la guild por cebo de pesca.",
  "Alguien ha escrito lfg en el chat de la ciudad 400 veces.",
  "Han robado el sombrero favorito del archimago.",
  "Alguien ha puesto a bailar a todo el mundo en plena reunión de raid.",
  "Han hecho explotar el taller del gnomo del tercer piso.",
  "Alguien ha mandado a la mascota de la guild a pelear con un oso. A puñetazos.",
  "Han colgado en la taberna un anuncio de besos gratis a nombre de la guild.",
  "Alguien se ha bebido toda la cerveza de la guild justo antes de la raid.",
  "Han llenado de ranas la mochila del jefe de la guild.",
}
ns.CLUE_CONF = {
  "Fui yo. No me arrepiento de nada.",
  "Vale, fui yo. Pero tenía hambre.",
  "Lo hice por la guild. Bueno, por mí. Pero también por la guild.",
  "Me habéis pillado. La próxima vez no dejaré pistas.",
  "Era una broma. Una broma que me ha salido muy bien.",
  "Yo no he sido. Es mentira, he sido yo.",
}
-- rasgos: { corto (en la ficha), frase de la pista }
ns.CLUE_ATTRS = {
  { "capa", "llevaba capa" },
  { "huele a queso", "olía a queso" },
  { "tararea", "tarareaba una canción" },
  { "descalzo", "iba descalzo" },
  { "sombrero ridículo", "llevaba un sombrero ridículo" },
  { "sudoroso", "estaba sudando" },
}
ns.CLUE_NPCS = {
  "El Conserje de Dalaran",
  "Una oveja polimorfa",
  "Un murloc con gabardina",
  "El gnomo del tercer piso",
  "Tu yo del futuro",
}

---------------------------------------------------------------------------
-- Caso del dia: 5 sospechosos (jugadores de la guild que ya existian antes de que empezara el dia;
-- si faltan, personajes ficticios). Sale solo de la semilla del dia y del estado compartido.
---------------------------------------------------------------------------
local floor = math.floor
local Sim = ns.Sim
local NSUS = 5

local function hsort(list, seed)
  table.sort(list, function(x, y)
    local hx, hy = ns.Hash(seed .. x), ns.Hash(seed .. y)
    if hx ~= hy then return hx < hy end
    return x < y
  end)
end

function ns.ClueCase(S, day)
  local cands = {}
  for k in pairs(S.ps or {}) do
    if Sim.PlayerKey(S, k) == k then
      local seenAt = S.seen and S.seen[k]
      if not seenAt or Sim.DayIndex(seenAt) < day then cands[#cands + 1] = k end
    end
  end
  -- sin repetidos: dos claves con el mismo nombre visible son la misma persona
  table.sort(cands)
  local byName, uniq = {}, {}
  for _, k in ipairs(cands) do
    local nmv = Sim.Who(S, k)
    if nmv ~= "Alguien" and not byName[nmv] then byName[nmv] = true; uniq[#uniq + 1] = k end
  end
  cands = uniq
  hsort(cands, day .. ":s:")
  local sus = {}
  for i = 1, math.min(NSUS, #cands) do sus[i] = cands[i] end
  local npcs = {}
  for i = 1, #ns.CLUE_NPCS do npcs[i] = "npc:" .. i end
  hsort(npcs, day .. ":n:")
  local j = 0
  while #sus < NSUS do j = j + 1; sus[#sus + 1] = npcs[j] end
  local seed = "clue:" .. day
  local cul = ns.Rand(seed .. ":c", NSUS)
  -- rasgos: 4 de pista (el culpable los tiene todos) y el resto de relleno
  local ids = {}
  for i = 1, #ns.CLUE_ATTRS do ids[i] = i end
  table.sort(ids, function(x, y)
    local hx, hy = ns.Hash(seed .. ":a" .. x), ns.Hash(seed .. ":a" .. y)
    if hx ~= hy then return hx < hy end
    return x < y
  end)
  local A = { ids[1], ids[2], ids[3], ids[4] }
  local vis = {}
  for i = 1, NSUS do
    local v = {}
    for _, id in ipairs(ids) do v[id] = (ns.Rand(seed .. ":v" .. i .. ":" .. id, 2) == 1) end
    if i == cul then
      for _, id in ipairs(A) do v[id] = true end
    else
      -- cae en la pista e: tiene los rasgos de las pistas anteriores y le falta el de la pista e
      local e = ns.Rand(seed .. ":e" .. i, ns.CLUE_MAX)
      for n = 1, ns.CLUE_MAX do
        if n < e then v[A[n]] = true elseif n == e then v[A[n]] = false end
      end
    end
    vis[i] = v
  end
  return { day = day, sus = sus, cul = cul, A = A, vis = vis,
    crime = ns.Rand(seed .. ":k", #ns.CLUE_CRIMES), conf = ns.Rand(seed .. ":f", #ns.CLUE_CONF) }
end

-- el sospechoso i sigue en pie despues de las n primeras pistas?
function ns.ClueAlive(case, i, n)
  for k = 1, n do if not case.vis[i][case.A[k]] then return false end end
  return true
end

-- texto en español de la pista k
function ns.ClueText(case, k)
  return "Un testigo vio que el culpable " .. ns.CLUE_ATTRS[case.A[k]][2] .. "."
end

-- nombre de un sospechoso (real o ficticio)
function ns.ClueName(key)
  if string.sub(key, 1, 4) == "npc:" then return ns.L(ns.CLUE_NPCS[tonumber(string.sub(key, 5))] or "?") end
  return ns.Short(key)
end

---------------------------------------------------------------------------
-- Estado del jugador (todo vive en la simulacion: lo ven todos los PCs)
---------------------------------------------------------------------------
function ns.ClueToday()
  local S, me = ns.S, ns.MyKey()
  if not S or not me then return nil end
  local day = Sim.WordleDay(GetServerTime())
  local cu = S.clu and S.clu[day]
  local case = ns.ClueCase(S, day)
  local info = { day = day, case = case, n = 0, acc = nil, solved = false, cu = cu, me = me }
  if cu then
    info.n = (cu.n and cu.n[me]) or 0
    info.acc = cu.acc and cu.acc[me]
    info.solved = cu.res and cu.res[me] or false
  end
  return info
end

function ns.ClueBuy()
  local info = ns.ClueToday()
  if not info then return false, ns.L("aún cargando") end
  if info.acc then return false, ns.L("ya has acusado a alguien hoy: vuelve mañana") end
  if info.n >= ns.CLUE_MAX then return false, ns.L("ya tienes todas las pistas de hoy") end
  if ns.Chips() < ns.CLUE_COST then return false, ns.L("no tienes fichas para otra pista") end
  local can, why = ns.CanPlay()
  if not can then return false, why end
  ns.AddOwn("CL;" .. ns.Num(GetServerTime()) .. ";" .. info.day)
  return true
end

function ns.ClueAccuse(idx)
  local info = ns.ClueToday()
  if not info then return false, ns.L("aún cargando") end
  if info.acc then return false, ns.L("ya has acusado a alguien hoy: vuelve mañana") end
  idx = floor(tonumber(idx) or 0)
  if idx < 1 or idx > NSUS then return false end
  local can, why = ns.CanPlay()
  if not can then return false, why end
  ns.AddOwn("CA;" .. ns.Num(GetServerTime()) .. ";" .. info.day .. ";" .. idx)
  return true
end
