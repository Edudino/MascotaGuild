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
-- detalles que lleva cada sospechoso
ns.CLUE_DETAILS = {
  "una capa",
  "un sombrero ridículo",
  "una bufanda enorme",
  "unas botas de agua",
}
ns.CLUE_NPCS = {
  "El Conserje de Dalaran",
  "Una oveja polimorfa",
  "Un murloc con gabardina",
  "El gnomo del tercer piso",
  "Tu yo del futuro",
}

---------------------------------------------------------------------------
-- Caso del dia: 5 sospechosos sentados en fila (jugadores de la guild que ya existian antes de que
-- empezara el dia; si faltan, personajes ficticios). Cada uno lleva un detalle. Las pistas son
-- relaciones sobre el culpable (vecinos, extremos, izquierda/derecha...) y el que deduce eres tu.
---------------------------------------------------------------------------
local floor = math.floor
local Sim = ns.Sim
local NSUS = 5

local function hsort(list, seed, key)
  local function kf(v) if key then return v[key] end return v end
  table.sort(list, function(x, y)
    local hx, hy = ns.Hash(seed .. kf(x)), ns.Hash(seed .. kf(y))
    if hx ~= hy then return hx < hy end
    return kf(x) < kf(y)
  end)
end

-- se cumple la pista cl para el sospechoso i?
local function holds(case, cl, i)
  local det, t = case.det, cl.t
  if t == "has" then return det[i] == cl.d
  elseif t == "hasnt" then return det[i] ~= cl.d
  elseif t == "near" or t == "nonear" then
    local n = (i > 1 and det[i - 1] == cl.d) or (i < NSUS and det[i + 1] == cl.d)
    if t == "near" then return n and true or false end
    return not n
  elseif t == "ext" then return i == 1 or i == NSUS
  elseif t == "mid" then return i > 1 and i < NSUS
  elseif t == "left" then return i < cl.p
  elseif t == "right" then return i > cl.p
  elseif t == "between" then return i == cl.p + 1
  elseif t == "endnext" then return (cl.p == 2 and i == 1) or (cl.p == NSUS - 1 and i == NSUS)
  end
  return false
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
  hsort(sus, day .. ":m:") -- orden en la mesa, de izquierda a derecha
  local seed = "clue:" .. day
  local cul = ns.Rand(seed .. ":c", NSUS)
  local det = {}
  for i = 1, NSUS do det[i] = ns.Rand(seed .. ":d" .. i, #ns.CLUE_DETAILS) end
  local case = { day = day, sus = sus, cul = cul, det = det,
    crime = ns.Rand(seed .. ":k", #ns.CLUE_CRIMES), conf = ns.Rand(seed .. ":f", #ns.CLUE_CONF) }
  -- pistas verdaderas sobre el culpable
  local pool = {}
  local function add(cl) pool[#pool + 1] = cl end
  for d = 1, #ns.CLUE_DETAILS do
    if det[cul] == d then add({ t = "has", d = d }) else add({ t = "hasnt", d = d }) end
    local cl = { t = "near", d = d }
    if holds(case, cl, cul) then add(cl) else add({ t = "nonear", d = d }) end
  end
  add({ t = (cul == 1 or cul == NSUS) and "ext" or "mid" })
  for p = 1, NSUS do
    if p > cul then add({ t = "left", p = p }) elseif p < cul then add({ t = "right", p = p }) end
  end
  for n, cl in ipairs(pool) do cl.n = n end
  hsort(pool, seed .. ":p:", "n")
  local alive = {}
  for i = 1, NSUS do alive[i] = true end
  local function count() local n = 0; for i = 1, NSUS do if alive[i] then n = n + 1 end end; return n end
  local clues = {}
  for k = 1, ns.CLUE_MAX do
    local pick
    if k == ns.CLUE_MAX and count() > 1 then
      -- ultima pista: identifica al culpable sin dudas
      if cul == 1 then pick = { t = "endnext", p = 2 }
      elseif cul == NSUS then pick = { t = "endnext", p = NSUS - 1 }
      else pick = { t = "between", p = cul - 1, p2 = cul + 1 } end
    else
      for _, cl in ipairs(pool) do
        if not cl.used then
          local kills = false
          for i = 1, NSUS do if alive[i] and not holds(case, cl, i) then kills = true end end
          if kills then pick = cl; break end
        end
      end
      if not pick then
        for _, cl in ipairs(pool) do if not cl.used then pick = cl; break end end
      end
    end
    pick.used = true
    clues[k] = pick
    for i = 1, NSUS do if alive[i] and not holds(case, pick, i) then alive[i] = false end end
  end
  case.clues = clues
  return case
end

-- el sospechoso i sigue en pie despues de las n primeras pistas?
function ns.ClueAlive(case, i, n)
  for k = 1, math.min(n, #case.clues) do
    if not holds(case, case.clues[k], i) then return false end
  end
  return true
end

-- texto de la pista k (en el idioma elegido)
function ns.ClueText(case, k)
  local cl = case.clues[k]
  if not cl then return "" end
  local t = cl.t
  local function nmAt(p) return ns.ClueName(case.sus[p]) end
  local function dt(d) return ns.L(ns.CLUE_DETAILS[d]) end
  if t == "has" then return ns.L("Un testigo vio que el culpable llevaba %s.", dt(cl.d))
  elseif t == "hasnt" then return ns.L("Un testigo jura que el culpable no llevaba %s.", dt(cl.d))
  elseif t == "near" then return ns.L("El culpable estaba sentado justo al lado de alguien con %s.", dt(cl.d))
  elseif t == "nonear" then return ns.L("El culpable no tenía al lado a nadie con %s.", dt(cl.d))
  elseif t == "ext" then return ns.L("El culpable estaba en un extremo de la mesa.")
  elseif t == "mid" then return ns.L("El culpable no estaba en ningún extremo de la mesa.")
  elseif t == "left" then return ns.L("El culpable estaba sentado más a la izquierda que %s.", nmAt(cl.p))
  elseif t == "right" then return ns.L("El culpable estaba sentado más a la derecha que %s.", nmAt(cl.p))
  elseif t == "between" then return ns.L("El culpable estaba sentado entre %s y %s.", nmAt(cl.p), nmAt(cl.p2))
  elseif t == "endnext" then return ns.L("El culpable estaba en un extremo, junto a %s.", nmAt(cl.p))
  end
  return ""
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
