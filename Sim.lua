-- Guild Helper - simulacion determinista
-- El estado de la mascota NO se envia: cada cliente lo calcula a partir de las
-- mismas aportaciones (registros) y la hora del servidor, asi que todos ven lo mismo.
local ADDON, ns = ...
local C = ns.C
local SD = ns.SIM_DATA -- datos en español: la simulacion no depende del idioma de cada uno
local floor, min, max = math.floor, math.min, math.max
local R3 = ns.R3

local Sim = {}
ns.Sim = Sim

local LIMITS = { q = 50, l = 5, mx = 80, fi = 100, z = 20, b = 20, g = 12, p = 20 }
local OFFICER_KINDS = { X = true, Z = true, ZQ = true, RL = true, U = true, GB = true, Y = true, RX = true,
  SK = true, LA = true, LX = true, PZ = true, PA = true, SC = true }
-- es de oficial: si el registro trae el rango, ese manda; los antiguos (sin rango) se miran en la lista de la guild
local function byOfficer(r)
  if r.rank ~= nil then return r.rank <= 1 end
  return ns.IsOfficer(r.char)
end
local C_FIELDS = { "q", "l", "mx", "fi", "z", "b", "g", "p" }

---------------------------------------------------------------------------
-- Registros
---------------------------------------------------------------------------
function Sim.Parse(id, payload)
  local a, s = string.match(id, "^(.+)#(%d+)$")
  if not a or type(payload) ~= "string" then return nil end
  local f = ns.Split(payload, ";")
  local k, t = f[1], tonumber(f[2])
  if not k or not t then return nil end
  local r = { id = id, a = a, s = tonumber(s), k = k, t = floor(t) }
  -- ultimo campo "~numero": semilla al azar que pone el cliente al enviar. Los resultados dependen
  -- de ella, asi nadie puede calcularlos por adelantado conociendo su numero de registro.
  local nz = f[#f] and string.match(f[#f], "^~(%d+)$")
  if nz and #f > 2 then r.nz = nz; f[#f] = nil end
  r.seed = id .. (nz and ("~" .. nz) or "")
  -- acciones de oficial: llevan al final el rango que tenia quien la hizo ("r1"). Asi valen igual
  -- para todos, aunque luego le cambien el rango o la lista de la guild no este cargada.
  if OFFICER_KINDS[k] and (#f > 3 or (k == "PZ" and #f == 3)) then
    local rk = string.match(f[#f], "^r(%d+)$")
    if rk then r.rank = tonumber(rk); f[#f] = nil end
  end
  if k == "C" then
    for i, nm in ipairs(C_FIELDS) do
      local v = floor(tonumber(f[i + 2]) or 0)
      if v < 0 then v = 0 end
      if v > LIMITS[nm] then v = LIMITS[nm] end
      r[nm] = v
    end
  elseif k == "D" then
    r.inst = (f[3] == "1")
  elseif k == "SC" then
    if #f ~= 4 or not r.rank or not byOfficer(r) or not f[3]:match("^%d+$") or not f[4]:match("^%d+$") then return nil end
    r.gen, r.born = tonumber(f[3]), tonumber(f[4])
    if r.gen < 1 or r.born > r.t then return nil end
  elseif k == "N" or k == "V" or k == "X" then
    local disp, key = ns.NormalizeName(ns.Unesc(f[3] or ""))
    if not disp then return nil end
    r.name, r.key = disp, key
  elseif k == "E" or k == "Y" then
    local txt = ns.SanitizeText(ns.Unesc(f[3] or ""), 80)
    if txt == "" then return nil end
    r.text = txt
  elseif k == "F" then
    r.target = ns.Unesc(f[3] or "")
    if r.target == "" then return nil end
  elseif k == "K" then
    r.on = (f[3] == "1")
  elseif k == "W" then
    r.key = f[3]
    if not r.key or not SD.COSMETICS[r.key] then return nil end
  elseif k == "A" then
    r.tier = f[3]
    if not SD.ADVENTURES[r.tier or ""] then return nil end
  elseif k == "B" then
    r.target = ns.Unesc(f[3] or "")
    r.yes = (f[4] == "1")
    if r.target == "" then return nil end
  elseif k == "G" then
    r.game, r.bet, r.choice = f[3], floor(tonumber(f[4]) or 0), f[5]
    if r.bet < 1 or r.bet > C.MAX_BET then return nil end
    if r.game == "dados" then
      if not SD.DICE[r.choice or ""] then return nil end
    elseif r.game ~= "tragaperras" then return nil end
  elseif k == "H" then
    r.target = ns.Unesc(f[3] or "")
    r.bet = floor(tonumber(f[4]) or 0)
    if r.target == "" or ns.SamePlayer(r.target, a) or r.bet < 1 or r.bet > C.MAX_BET then return nil end
  elseif k == "I" then
    r.text = ns.SanitizeText(ns.Unesc(f[3] or ""), 48)
    if r.text == "" then return nil end
    local acct = f[4]
    if acct and string.find(acct, "^A%-%x+$") and #acct <= 20 then r.acct = acct end
  elseif k == "M" then
    r.text = ns.SanitizeText(ns.Unesc(f[3] or ""), 32)
    local n = ns.Utf8Len(r.text)
    if n < 2 or n > 16 then return nil end
  elseif k == "O" then
    r.target = ns.Unesc(f[3] or "")
    r.outcome = f[4]
    r.bet = floor(tonumber(f[5]) or 0)
    if r.target == "" or (r.outcome ~= "bien" and r.outcome ~= "herida" and r.outcome ~= "muerta") then return nil end
    if r.bet < 1 or r.bet > C.MAX_BET then return nil end
  elseif k == "Z" then
    r.text = ns.SanitizeText(ns.Unesc(f[3] or ""), 80)
    if r.text == "" then return nil end
  elseif k == "ZQ" then
    r.quit = true -- retirar el premio de la semana (ZQ;t;0;rango) o el de una semana ya terminada (ZQ;t;semana;rango)
    r.week = floor(tonumber(f[3]) or 0)
  elseif k == "RL" then
    r.on = (f[3] == "1") -- cerrar (1) o permitir (0) el addon en banda (RL;t;1;rango)
  elseif k == "U" then
    r.week = tonumber(f[3])
    if not r.week then return nil end
  elseif k == "WD" then
    r.day, r.att = floor(tonumber(f[3]) or 0), floor(tonumber(f[4]) or -1)
    if r.att < 0 or r.att > ns.WOWDLE_TRIES then return nil end
  elseif k == "CR" then
    r.bet = floor(tonumber(f[3]) or 0)
    if r.bet < 1 or r.bet > C.MAX_BET then return nil end
    -- retirada automatica (centesimas): CR;t;apuesta;objetivo
    local auto = floor(tonumber(f[4]) or 0)
    if auto >= C.CRASH_AUTO_MIN and auto <= C.CRASH_AUTO_MAX then r.auto = auto end
  elseif k == "CO" then
    r.target = ns.Unesc(f[3] or "")
    if r.target == "" then return nil end
  elseif k == "GM" then
    -- gemas: GM;t;movimientos;~semilla (la semilla elige el tablero; la partida se rehace aqui)
    r.moves = f[3] or ""
    if not r.nz or #r.moves % 3 ~= 0 or #r.moves > 3 * C.GEM_MOVES or string.find(r.moves, "[^0-9rd]") then return nil end
  elseif k == "RN" then
    -- la huida: RN;t;semilla;trozo;total;movimientos (los movimientos de una partida van en varios
    -- registros porque un mensaje no puede pasar de 255 bytes; se recomponen al aplicar)
    r.rseed = f[3]; r.ridx = tonumber(f[4]); r.rtot = tonumber(f[5]); r.chunk = f[6] or ""
    if not r.rseed or r.rseed == "" or not r.ridx or not r.rtot then return nil end
    if r.ridx < 1 or r.rtot < 1 or r.ridx > r.rtot or r.rtot > 30 then return nil end
    if #r.chunk > 220 or string.find(r.chunk, "[^0-9LRJS]") then return nil end
  elseif k == "BJ" then
    r.bet = floor(tonumber(f[3]) or 0)
    if r.bet < 1 or r.bet > C.MAX_BET then return nil end
  elseif k == "BK" then
    -- blackjack: BK;t;mano;acciones (h pedir, s plantarse, d doblar)
    r.target = ns.Unesc(f[3] or "")
    r.acts = f[4] or ""
    if r.target == "" or #r.acts > 12 or string.find(r.acts, "[^hsd]") then return nil end
  elseif k == "CL" then
    -- cluewow: comprar la siguiente pista del dia (CL;t;dia)
    r.day = floor(tonumber(f[3]) or 0)
  elseif k == "CA" then
    -- cluewow: acusar al sospechoso idx (1 a 5) del dia (CA;t;dia;idx)
    r.day, r.idx = floor(tonumber(f[3]) or 0), floor(tonumber(f[4]) or 0)
    if r.idx < 1 or r.idx > 5 then return nil end
  elseif k == "GD" then
    -- grindr: resultado de la baraja del dia (GD;t;dia;aciertos)
    r.day, r.score = floor(tonumber(f[3]) or 0), floor(tonumber(f[4]) or -1)
    if r.score < 0 or r.score > ns.GRINDR_N then return nil end
  elseif k == "WG" then
    r.day, r.n = floor(tonumber(f[3]) or 0), floor(tonumber(f[4]) or 0)
    if r.n < 1 or r.n > ns.WOWDLE_TRIES then return nil end
  elseif k == "J" or k == "L" or k == "HC" then
    r.target = ns.Unesc(f[3] or "")
    if r.target == "" then return nil end
  elseif k == "BS" then
    r.boss = f[3]
    if not SD.BOSSES[r.boss or ""] then return nil end
  elseif k == "BV" then
    r.target = ns.Unesc(f[3] or "")
    r.yes = (f[4] == "1")
    if r.target == "" then return nil end
  elseif k == "BA" then
    r.target = ns.Unesc(f[3] or "")
    r.act = f[4]
    if r.target == "" or not SD.BOSS_ACTIONS[r.act or ""] then return nil end
  elseif k == "TE" then
    -- sin campos
  elseif k == "TJ" then
    r.target = ns.Unesc(f[3] or "")
    if r.target == "" then return nil end
  elseif k == "EV" then
    r.ev = f[3]
    if r.ev == "carta" then
      r.target = ns.Unesc(f[4] or "")
      r.text = ns.SanitizeText(ns.Unesc(f[5] or ""), 80)
      if r.target == "" or r.text == "" then return nil end
    elseif r.ev == "uvas" then
      r.n = floor(tonumber(f[4]) or -1)
      if r.n < 0 or r.n > 12 then return nil end
    elseif r.ev ~= "advent" and r.ev ~= "trato" and r.ev ~= "hoguera" then
      return nil
    end
  elseif k == "PF" then
    -- profesiones: PF;t;nombre:nivel:max,nombre:nivel:max...
    local list = {}
    for item in string.gmatch(f[3] or "", "[^,]+") do
      local n, lv, mx = string.match(item, "^(.-):(%d+):(%d+)$")
      if n and #list < 8 then
        n = ns.SanitizeText(ns.Unesc(n), 24)
        if n ~= "" then list[#list + 1] = n .. ":" .. math.min(999, tonumber(lv)) .. ":" .. math.min(999, tonumber(mx)) end
      end
    end
    r.prof = table.concat(list, ",")
  elseif k == "RC" then
    -- recetas: RC;t;profesion;trozo;total;ids. Los ids van en deltas base 36 y cada uno acaba en "."; un envio son
    -- varios registros con el mismo t (un mensaje no puede pasar de 255 bytes). Se recomponen al aplicar.
    r.pcode, r.ridx, r.rtot, r.chunk = floor(tonumber(f[3]) or 0), tonumber(f[4]), tonumber(f[5]), f[6] or ""
    if r.pcode < 1 or r.pcode > ns.RECIPE_PROF_N or not r.ridx or not r.rtot then return nil end
    if r.ridx < 1 or r.rtot < 1 or r.ridx > r.rtot or r.rtot > ns.RECIPE_MAX_CHUNKS then return nil end
    if #r.chunk > 200 or string.find(r.chunk, "[^0-9a-z:%.]") then return nil end
  elseif k == "BL" then
    -- BiS de un personaje: BL;t;spec;hueco;objeto (objeto 0 = volver a la lista base)
    r.spec, r.slot, r.item = floor(tonumber(f[3]) or 0), floor(tonumber(f[4]) or 0), floor(tonumber(f[5]) or -1)
    if r.spec < 1 or r.spec > 4 or r.slot < 1 or r.slot > 19 or r.item < 0 or r.item > 9999999 then return nil end
  elseif k == "EQ" then
    -- equipo: EQ;t;id.calidad.nivel,id.calidad.nivel... en el orden de ns.GEAR_SLOTS (0 = vacio)
    local list, n = {}, 0
    for item in string.gmatch(f[3] or "", "[^,]+") do
      n = n + 1
      if n > #ns.GEAR_SLOTS then break end
      local id, q, il = string.match(item, "^(%d+)%.?(%d*)%.?(%d*)$")
      list[n] = (id and tonumber(id) > 0) and (tonumber(id) .. "." .. (tonumber(q) or 1) .. "." .. (tonumber(il) or 0)) or "0"
    end
    r.gear = table.concat(list, ",")
  elseif k == "EE" then
    -- encantamiento, sufijo y primer bonus de cada hueco del equipo (mismo orden que EQ): EE;t;e.s.b,e,0,...
    r.gear = f[3] or ""
    if #r.gear > 240 or string.find(r.gear, "[^0-9%.,%-]") then return nil end
  elseif k == "RO" then
    -- roster: RO;t;rol;main;clase;nivel  (rol "-" = quitarse del roster)
    r.role = f[3]
    if r.role == "-" then
      r.remove = true
    else
      if not SD.ROLES[r.role or ""] then return nil end
      r.main = (f[4] == "1")
      r.class = f[5]
      if type(r.class) ~= "string" or not string.find(r.class, "^%u+$") or #r.class > 20 then r.class = "?" end
      r.lvl = floor(tonumber(f[6]) or 0)
      if r.lvl < 0 or r.lvl > 200 then r.lvl = 0 end
    end
  elseif k == "RX" then
    -- roster puesto por un oficial para otro personaje: RX;t;guid;rol;main;clase;nivel;rN (rol "-" = quitarlo)
    r.target = f[3]
    if type(r.target) ~= "string" or not string.find(r.target, "^Player%-[%w%-]+$") or #r.target > 40 then return nil end
    r.role = f[4]
    if r.role == "-" then
      r.remove = true
    else
      if not SD.ROLES[r.role or ""] then return nil end
      r.main = (f[5] == "1")
      r.class = f[6]
      if type(r.class) ~= "string" or not string.find(r.class, "^%u+$") or #r.class > 20 then r.class = "?" end
      r.lvl = floor(tonumber(f[7]) or 0)
      if r.lvl < 0 or r.lvl > 200 then r.lvl = 0 end
    end
  -- Botin de banda (SR+1, Botin.lua): LS botin visto en una banda, SR reservas, SK bloquear reservas, LA adjudicar,
  -- LX deshacer una adjudicacion, PZ poner los +1 a cero
  elseif k == "LS" then
    r.inst = floor(tonumber(f[3]) or 0)
    r.name = ns.SanitizeText(ns.Unesc(f[4] or ""), 40)
    r.items = {}
    for it in string.gmatch(f[5] or "", "%d+") do
      local id = tonumber(it)
      if id and id > 0 and id < 10000000 and #r.items < 30 then r.items[#r.items + 1] = id end
    end
    if r.inst <= 0 or #r.items == 0 then return nil end
  elseif k == "SR" then
    r.inst, r.week = floor(tonumber(f[3]) or 0), floor(tonumber(f[4]) or -1)
    r.i1, r.i2 = floor(tonumber(f[5]) or 0), floor(tonumber(f[6]) or 0)
    if r.inst <= 0 or r.week < 0 or r.i1 < 0 or r.i2 < 0 or r.i1 > 9999999 or r.i2 > 9999999 then return nil end
  elseif k == "SK" then
    r.inst, r.week, r.on = floor(tonumber(f[3]) or 0), floor(tonumber(f[4]) or -1), (f[5] == "1")
    if r.inst <= 0 or r.week < 0 then return nil end
  elseif k == "LA" then
    r.delivery = f[7] and string.match(f[7], "^Player%-[%w%-]+:%d+:%d+$")
    r.inst, r.item, r.target, r.kind = floor(tonumber(f[3]) or 0), floor(tonumber(f[4]) or 0), f[5], f[6]
    if r.item <= 0 or r.item > 9999999 or type(r.target) ~= "string" or not string.find(r.target, "^Player%-[%w%-]+$")
      or not (r.kind == "ms" or r.kind == "os" or r.kind == "sr" or r.kind == "de") then return nil end
  elseif k == "LX" then
    r.ref = f[3]
    if type(r.ref) ~= "string" or not string.find(r.ref, "#%d+$") then return nil end
  elseif k == "PZ" then
    if f[3] then
      r.inst=tonumber(f[3])
      if not r.inst or r.inst<0 or r.inst%1~=0 then return nil end
    end
  elseif k == "PA" then
    if f[5] then
      r.inst=tonumber(f[5])
      if not r.inst or r.inst<0 or r.inst%1~=0 then return nil end
    end
    -- un oficial suma o quita +1 a alguien: PA;t;guid;cambio;rN
    r.target, r.delta = f[3], floor(tonumber(f[4]) or 0)
    if type(r.target) ~= "string" or not string.find(r.target, "^Player%-[%w%-]+$") or r.delta == 0 or r.delta < -9 or r.delta > 9 then return nil end
  elseif k == "GB" then
    r.m, r.d = floor(tonumber(f[3]) or 0), floor(tonumber(f[4]) or 0)
    if r.m < 1 or r.m > 12 or r.d < 1 or r.d > 31 then return nil end
  else
    return nil
  end
  return r
end

function Sim.Less(x, y)
  if x.t ~= y.t then return x.t < y.t end
  if x.a ~= y.a then return x.a < y.a end
  return x.s < y.s
end

---------------------------------------------------------------------------
-- Ayudantes
---------------------------------------------------------------------------
local function pname(S) return S.name or "La mascota" end
-- nombre de un jugador segun sus propios registros (determinista)
-- a puede ser un GUID de personaje o una cuenta ("A-xxxxxxxx")
local who
-- jugador (cuenta) al que pertenece un personaje
-- jugador (cuenta) de un personaje o de una clave antigua; sigue los alias de cuentas fusionadas
local function resolve(S, k)
  local al = S.alias
  local n = 0
  while al and al[k] and n < 10 do k = al[k]; n = n + 1 end
  return k
end
local function pkey(S, g) return resolve(S, (S.acct and S.acct[g]) or g) end

-- nombre para mostrar de un jugador o personaje (sigue los alias de cuentas antiguas)
who = function(S, a)
  if not a then return "Alguien" end
  a = resolve(S, a)
  if S.nick and S.nick[a] then return S.nick[a] end
  local main = S.mainChar and S.mainChar[a]
  if main and S.names[main] then return S.names[main] end
  if S.names and S.names[a] then return S.names[a] end
  -- cualquier personaje conocido de esa cuenta (el de clave menor, para que sea igual en todos)
  local best
  for c, acct in pairs(S.acct or {}) do  -- orden indiferente: minimo de clave
    if S.names[c] and resolve(S, acct) == a and (not best or c < best) then best = c end
  end
  if best then return S.names[best] end
  return "Alguien"
end
Sim.Who = who
Sim.PlayerKey = pkey
local feed -- se define mas abajo (seccion de fichas)
local CUR -- estado que se esta simulando (para whoS)
local function whoS(a) return who(CUR, a) end

local DIARY_EV = { hatch = true, stage = true, branch = true, legend = true, named = true, rescued = true,
  sick = true, rescue_start = true, death = true, bday = true, capricho = true, persona = true }

local function album(S, t, k, x)
  local a = S.album
  a[#a + 1] = { t = t, k = k, x = x, g = S.gen }
  while #a > C.ALBUM_MAX do table.remove(a, 1) end
  if DIARY_EV[k] and S.dlog then
    local ev = S.dlog.ev
    if #ev < 12 then ev[#ev + 1] = k end
  end
end

---------------------------------------------------------------------------
-- Logros (por jugador y para siempre)
---------------------------------------------------------------------------
local lastPage -- se define en la seccion del diario

local function pstat(S, P)
  local ps = S.ps[P]
  if not ps then ps = {}; S.ps[P] = ps end
  return ps
end

local function award(S, P, key, T)
  if not P then return end
  local got = S.ach[P]
  if not got then got = {}; S.ach[P] = got end
  if got[key] then return end
  local def = SD.ACH[key]
  if not def then return end
  got[key] = T
  S.xp = R3(S.xp + def.xp)
  S.contrib[P] = R3((S.contrib[P] or 0) + def.xp)
  Sim.Credit(S, P, floor(def.xp / C.CHIPS_PER_XP))
  album(S, T, "ach", "¡" .. whoS(P) .. " consigue «" .. def.name .. "»! +" .. def.xp .. " XP para " .. pname(S) .. ".")
  local dl = S.dlog
  if dl and #dl.achs < 6 then dl.achs[#dl.achs + 1] = { a = P, name = def.name } end
end
Sim.Award = award

local function statAch(S, P, stat, T)
  local v = pstat(S, P)[stat] or 0
  for _, a in ipairs(SD.ACHIEVEMENTS) do
    if a.stat == stat and v >= a.goal then award(S, P, a.key, T) end
  end
end

local function bump(S, P, stat, n, T)
  if not n or n <= 0 then return end
  local ps = pstat(S, P)
  ps[stat] = (ps[stat] or 0) + n
  statAch(S, P, stat, T)
end

local function sortedKeys(t)
  local k = {}
  for a in pairs(t or {}) do k[#k + 1] = a end
  table.sort(k)
  return k
end

local function isDeadName(S, key)
  for _, k in ipairs(S.deadNames) do if k == key then return true end end
  return false
end

local function addProposal(S, e, p, T)
  if isDeadName(S, p.key) or e.vetoed[p.key] then return end
  local pc = e.pcount[p.a] or 0
  if pc >= C.MAX_PROPOSALS then return end
  for _, q in ipairs(e.props) do if q.key == p.key then return end end
  if #e.props >= C.MAX_CANDIDATES then return end
  e.props[#e.props + 1] = { name = p.name, key = p.key, a = p.a, t = p.t }
  e.pcount[p.a] = pc + 1
  if not e.first then e.first = T end -- empieza la cuenta atras de 10 min
end

local function addBank(S, p)
  if S.bankVetoed[p.key] or isDeadName(S, p.key) then return end
  local n = 0
  for _, q in ipairs(S.bank) do
    if q.key == p.key then return end
    if q.a == p.a then n = n + 1 end
  end
  if n >= C.MAX_PROPOSALS or #S.bank >= C.BANK_MAX then return end
  S.bank[#S.bank + 1] = { name = p.name, key = p.key, a = p.a, t = p.t }
end

local function pickBranch(S)
  local c = S.cnt
  if c.d >= 30 and c.d * 4 >= c.q then return "espectral" end
  local e, w, f = c.q + 3 * c.z, 6 * c.b, 2 * c.fi
  if w > e and w >= f then return "guerrera" end
  if f > e and f > w then return "pescadora" end
  return "exploradora"
end

---------------------------------------------------------------------------
-- Personalidad
---------------------------------------------------------------------------
local function persAdd(S, key, n)
  if S.persona or S.stage >= 2 then return end
  local p = S.pers
  if not p then p = {}; S.pers = p end
  p[key] = (p[key] or 0) + n
end
Sim.PersAdd = persAdd

local function pickPersona(S)
  local best, key = -1, nil
  for _, k in ipairs(ns.PERSONA_ORDER) do
    local v = (S.pers and S.pers[k]) or 0
    if v > best then best, key = v, k end
  end
  if best <= 0 then key = ns.PERSONA_ORDER[ns.Hash("persona" .. S.gen .. ":" .. (S.start or 0)) % #ns.PERSONA_ORDER + 1] end
  return key
end
Sim.PickPersona = pickPersona
local function isP(S, k) return S.persona == k end

---------------------------------------------------------------------------
-- Eventos del calendario
---------------------------------------------------------------------------
-- prioridad para el disfraz cuando coinciden (el mas corto gana)
local EV_PRIO = { "inocentes", "nochevieja", "reyes", "cumple", "aniversario", "carnaval", "amor", "solsticio", "cerveza", "halloween", "invierno" }

local function inRange(m, d, from, to)
  local v, a, b = m * 100 + d, from[1] * 100 + from[2], to[1] * 100 + to[2]
  if a <= b then return v >= a and v <= b end
  return v >= a or v <= b
end

function Sim.EventsAt(S, T)
  local y, m, d = ns.MadridDate(T)
  local list = {}
  for _, key in ipairs(EV_PRIO) do
    local ev = SD.EVENTS[key]
    local on = false
    if ev.carnaval then
      local day = floor((T + ns.MadridOffset(T)) / C.DAY)
      local e = ns.EasterDay(y)
      on = day >= e - 52 and day <= e - 46 -- de jueves lardero a miercoles de ceniza
    elseif ev.guild then
      local g = S and S.gbday
      on = g and g.m == m and g.d == d or false
    else
      on = inRange(m, d, ev.from, ev.to)
    end
    if on then list[#list + 1] = key end
  end
  return list
end

function Sim.EventActive(S, T, key)
  for _, k in ipairs(Sim.EventsAt(S, T)) do if k == key then return true end end
  return false
end

-- lo que lleva puesta durante el evento principal (el de mas prioridad)
function Sim.Costume(S, T)
  local key = Sim.EventsAt(S, T)[1]
  if not key then return nil end
  local ev = SD.EVENTS[key]
  local name = SD.COSMETICS[ev.costume].name
  if ev.disguises then
    local day = floor((T + ns.MadridOffset(T)) / C.DAY)
    name = "disfrazada " .. ev.disguises[ns.Hash("carnaval" .. day) % #ev.disguises + 1]
  end
  return key, name
end

local function evJoin(S, P, T)
  if not P then return end
  for _, key in ipairs(Sim.EventsAt(S, T)) do
    local ev = SD.EVENTS[key]
    award(S, P, "ev_" .. key, T)
    if not S.evUnlocked[ev.costume] then
      S.evUnlocked[ev.costume] = true
      S.unlocked[ev.costume] = true
      album(S, T, "cosmetic", "Desbloqueado para siempre: " .. SD.COSMETICS[ev.costume].name .. " (" .. ev.name .. ").")
    end
  end
end

local function yrStat(S, T)
  local y = ns.MadridDate(T)
  local yr = S.yr
  if not yr or yr.y ~= y then
    if yr and yr.y < y then S.yrLast = yr end
    yr = { y = y, d = {}, xp = {} }
    S.yr = yr
  end
  return yr
end

local function checkCosmetics(S, T)
  for _, key in ipairs(ns.COSMETIC_ORDER) do
    if not S.unlocked[key] then
      local def = SD.COSMETICS[key]
      if def.test(S) then
        S.unlocked[key] = true
        album(S, T, "cosmetic", "Desbloqueado para " .. pname(S) .. ": " .. def.name .. ".")
      end
    end
  end
end

local function computeEquipped(S, T)
  local keep = {}
  for _, v in ipairs(S.cvotes) do
    if v.t >= T - 7 * C.DAY then keep[#keep + 1] = v end
  end
  S.cvotes = keep
  local last = {}
  for _, v in ipairs(keep) do last[v.a] = v.key end -- un voto por persona (el ultimo)
  local cnt = {}
  for _, key in pairs(last) do  -- orden indiferente: solo cuenta
    if S.unlocked[key] then cnt[key] = (cnt[key] or 0) + 1 end
  end
  local best, eq = 0, nil
  for _, key in ipairs(ns.COSMETIC_ORDER) do
    local n = cnt[key] or 0
    if n > best then best, eq = n, key end
  end
  if not eq and S.heir and S.unlocked[S.heir] then eq = S.heir end
  S.equipped = eq
  S.cosVotes = cnt
end

local function checkStage(S, T)
  local old, st = S.stage, S.stage
  if st == 0 and S.xp >= C.HATCH_XP then st = 1 end
  if st == 1 and S.xp >= C.JOVEN_XP then st = 2 end
  if st == 2 and S.xp >= C.ADULTA_XP then st = 3 end
  if st == 3 and S.xp >= C.LEGEND_XP and S.has60 then st = 4 end
  if st == old then return end
  for s2 = old + 1, st do
    S.stage = s2
    if s2 == 1 then
      S.H, S.F, S.A = 80, 80, 80
      album(S, T, "hatch", "¡El huevo se ha abierto! Ha nacido " .. pname(S) .. ".")
    elseif s2 == 2 then
      album(S, T, "stage", "¡" .. pname(S) .. " ya es joven!")
      S.persona = pickPersona(S)
      local pd = SD.PERSONAS[S.persona]
      album(S, T, "persona", "¡" .. pname(S) .. " ha resultado ser... " .. pd.up .. "! (" .. pd.why .. "). " .. pd.effect .. ".")
      for _, a in ipairs(sortedKeys(S.contrib)) do
        local ps = pstat(S, a)
        local seen = ps.pseen
        if not seen then seen = {}; ps.pseen = seen end
        if not seen[S.persona] then
          seen[S.persona] = true
          ps.pers = (ps.pers or 0) + 1
          statAch(S, a, "pers", T)
        end
      end
    elseif s2 == 3 then
      S.branch = pickBranch(S)
      album(S, T, "branch", "¡" .. pname(S) .. " ha evolucionado a adulta " .. SD.BRANCHES[S.branch].name .. "!")
    elseif s2 == 4 then
      S.legendSince = T
      album(S, T, "legend", "¡" .. pname(S) .. " es LEGENDARIA!")
      for _, a in ipairs(sortedKeys(S.contrib)) do award(S, a, "leyendaviva", T) end
    end
  end
end

local function ensureCap(S, T)
  if S.stage == 0 then S.cap = nil; return end
  local w = floor(T / C.CAPRICHO_WINDOW)
  if S.cap and S.cap.w == w then return end
  local idx = ns.Hash("cap" .. S.gen .. ":" .. w) % #SD.CAPRICHOS + 1
  S.cap = { w = w, idx = idx, prog = 0, done = false }
end

local function capProgress(S, T, counts, P)
  ensureCap(S, T)
  local cap = S.cap
  if not cap or cap.done then return end
  local def = SD.CAPRICHOS[cap.idx]
  local add = counts[def.k] or 0
  cap.prog = cap.prog + add
  if add > 0 and P then
    cap.by = cap.by or {}
    cap.by[P] = true
  end
  if cap.prog >= def.n then
    cap.done = true
    local n = 0
    for _, a in ipairs(sortedKeys(cap.by)) do
      Sim.Credit(S, a, C.CAP_CHIPS)
      bump(S, a, "cap", 1, T)
      n = n + 1
    end
    if n > 0 then feed(S, T, "Capricho cumplido: " .. n .. (n == 1 and " persona gana " or " personas ganan ") .. C.CAP_CHIPS .. " fichas por ayudar.") end
    S.xp = R3(S.xp + 100)
    if not S.rescue then
      S.F = R3(min(100, S.F + 25))
      S.A = R3(min(100, S.A + 10))
    end
    S.cnt.cap = S.cnt.cap + 1
    album(S, T, "capricho", "¡Capricho cumplido! " .. def.txt .. " Quienes ayudaron ganan " .. C.CAP_CHIPS .. " fichas.")
  end
end

---------------------------------------------------------------------------
-- Votaciones, muerte y nueva generacion
---------------------------------------------------------------------------
local function finalizeElection(S, T)
  local e = S.elec
  if not e or e.done then return end
  e.done = true
  local cands = {}
  for _, p in ipairs(e.props) do
    if not e.vetoed[p.key] then cands[#cands + 1] = p end
  end
  local winner, reason
  if #cands == 0 then
    local list = ns.DEFAULT_NAMES
    local idx = ns.Hash("names" .. S.gen .. ":" .. e.start) % #list + 1
    for i = 0, #list - 1 do
      local d, k = ns.NormalizeName(list[(idx - 1 + i) % #list + 1])
      if d and not isDeadName(S, k) then winner = { name = d, key = k }; break end
    end
    if not winner then winner = { name = "Mascota", key = "mascota" } end
    reason = "default"
  else
    local best, tied = -1, {}
    for _, p in ipairs(cands) do
      local v = e.votes[p.key] or 0
      if v > best then best, tied = v, { p }
      elseif v == best then tied[#tied + 1] = p end
    end
    winner = tied[ns.Hash("tie" .. S.gen .. ":" .. e.start) % #tied + 1]
    reason = (#tied > 1) and "tie" or "votes"
  end
  S.name, S.nameKey, S.padrino = winner.name, winner.key, winner.a
  if winner.a then award(S, winner.a, "padrino", T) end
  local txt = "La guild ha elegido el nombre: " .. winner.name
  if winner.a then txt = txt .. " (propuesto por " .. whoS(winner.a) .. ")" end
  if reason == "tie" then txt = txt .. ", tras un empate decidido por los dados"
  elseif reason == "default" then txt = "Nadie propuso nombres, así que se llamará " .. winner.name end
  album(S, T, "named", txt .. ".")
end

local function finalizeEpitaph(S)
  local epi = S.epi
  if not epi then return end
  local best, win = 0, nil
  for _, p in ipairs(epi.props) do
    local v = epi.votes[p.id] or 0
    if v > best then best, win = v, p end
  end
  if not win and #epi.props > 0 then win = epi.props[1] end
  epi.tomb.epitaph = win and win.text or ("Descansa en paz, " .. epi.tomb.name .. ".")
  epi.tomb.epiBy = win and win.a
  if win and win.a then award(S, win.a, "poeta", win.t or epi.deadline) end
  local c = S.cemetery
  c[#c + 1] = epi.tomb
  while #c > C.CEMETERY_MAX do table.remove(c, 1) end
  for i = 1, #c - 3 do c[i].diary = nil end -- solo las 3 ultimas lapidas guardan paginas del diario
  S.epi = nil
end

function Sim.NewGen(S, T)
  S.gen = S.gen + 1
  S.start = T
  S.stage, S.xp = 0, 0
  S.H, S.F, S.A = 100, 100, 100
  S.zeroSince, S.rescue, S.sickAnnounced = nil, nil, nil
  S.scars = 0
  S.cnt = { q = 0, l = 0, fi = 0, z = 0, b = 0, g = 0, p = 0, d = 0, cap = 0 }
  S.contrib = {}
  S.name, S.nameKey, S.padrino = nil, nil, nil
  S.branch, S.legendSince, S.has60 = nil, nil, false
  S.carry = {}
  S.exp = nil
  S.persona, S.pers = nil, {}
  S.boss, S.bossWins = nil, {}
  S.cap = nil
  S.bdays, S.bdayUntil = 0, nil
  S.unlocked = {}
  if S.heir then S.unlocked[S.heir] = true end
  for _, k in ipairs(sortedKeys(S.evUnlocked or {})) do S.unlocked[k] = true end
  local e = { start = T, props = {}, pcount = {}, votes = {}, vcount = {}, vetoed = {} }
  for k, v in pairs(S.bankVetoed) do e.vetoed[k] = v end  -- orden indiferente: copia
  for _, p in ipairs(S.bank) do addProposal(S, e, p, T) end
  S.bank, S.bankVetoed = {}, {}
  S.elec = e
  computeEquipped(S, T)
  album(S, T, "newgen", "Ha aparecido un huevo nuevo (generación " .. S.gen .. "). ¡Proponed nombres!")
end

function Sim.Die(S, T, cause, by)
  if S.exp and cause ~= "aventura" then Sim.RefundBets(S, S.exp, T, "la mascota murió antes de volver") end
  finalizeElection(S, T)
  if S.epi then finalizeEpitaph(S) end
  local best, care = -1, nil
  for a, v in pairs(S.contrib) do  -- orden indiferente: maximo y, a igualdad, la clave menor
    if v > best or (v == best and care and a < care) then best, care = v, a end
  end
  local tomb = {
    gen = S.gen, name = S.name or "Sin nombre", padrino = S.padrino,
    born = S.start, died = T, cause = cause, by = by,
    stage = S.stage, branch = S.branch, xp = floor(S.xp), scars = S.scars,
    caretaker = care, equipped = S.equipped, persona = S.persona,
  }
  if S.stage > 0 and lastPage then lastPage(S, T, cause, by) end
  local pages = {}
  for _, e in ipairs(S.diary or {}) do if e.gen == S.gen then pages[#pages + 1] = e end end
  while #pages > 3 do table.remove(pages, 1) end
  tomb.diary = pages
  S.epi = { tomb = tomb, deadline = T + C.EPITAPH_WINDOW, props = {}, votes = {}, voted = {}, authors = {} }
  S.trauma = (cause == "hambre")
  if cause == "vejez" then S.heir = S.equipped or "corona" else S.heir = nil end
  if S.nameKey then
    table.insert(S.deadNames, 1, S.nameKey)
    while #S.deadNames > 3 do table.remove(S.deadNames) end
  end
  local txt = tomb.name .. " " .. (SD.CAUSES[cause] or "ha muerto")
  if cause == "sacrificio" then txt = tomb.name .. " fue sacrificada por " .. who(S, by) end
  if cause == "valiente" then txt = tomb.name .. " murió estando a cargo de " .. (by and whoS(by) or "alguien") end
  album(S, T, "death", txt .. ". Descanse en paz.")
  Sim.NewGen(S, T)
end

---------------------------------------------------------------------------
-- Fichas, casino y aventuras
---------------------------------------------------------------------------
feed = function(S, t, x, a, b)
  local f = S.feed
  f[#f + 1] = { t = t, x = x, a = a, b = b }
  while #f > 40 do table.remove(f, 1) end
end

-- abona fichas; si el jugador aun no tiene cartera esta semana, empieza con las iniciales
local function credit(S, a, n)
  a = resolve(S, a)
  if S.chips[a] == nil then S.chips[a] = C.CHIPS_START end
  S.chips[a] = S.chips[a] + n
end
Sim.Credit = credit

local function wallet(S, a)
  a = resolve(S, a)
  if not S.chips[a] then S.chips[a] = C.CHIPS_START end
  if S.paid[a] ~= S.day then
    S.paid[a] = S.day
    S.chips[a] = S.chips[a] + C.CHIPS_DAILY
  end
end

local function roll(seed, n, i) return ns.Rand(seed, n, i) end

-- Bote comun: el 1% de cada apuesta (lo pone la banca). Se guarda en centesimas de ficha.
local function potAdd(S, bet) S.potc = (S.potc or C.POT_START * 100) + bet end
function Sim.Pot(S) return floor((S.potc or C.POT_START * 100) / 100) end

---------------------------------------------------------------------------
-- Gemas (juntar 3 o mas): motor puro y determinista. Lo usan la interfaz (para jugar) y la
-- simulacion (para rehacer la partida con los movimientos y dar las fichas).
---------------------------------------------------------------------------
local GW, GK, GP = 8, 6, 2147483647
Sim.GEM_W, Sim.GEM_K = GW, GK
local function gemRng(g) g.x = (g.x * 16807) % GP; return g.x % GK + 1 end
-- hay 3 o mas iguales en linea pasando por la casilla i?
local function gemLineAt(b, i)
  local c = b[i]
  if not c or c == 0 then return false end
  local x, y = (i - 1) % GW + 1, floor((i - 1) / GW) + 1
  local n = 1
  local k = x - 1
  while k >= 1 and b[(y - 1) * GW + k] == c do n = n + 1; k = k - 1 end
  k = x + 1
  while k <= GW and b[(y - 1) * GW + k] == c do n = n + 1; k = k + 1 end
  if n >= 3 then return true end
  n = 1
  k = y - 1
  while k >= 1 and b[(k - 1) * GW + x] == c do n = n + 1; k = k - 1 end
  k = y + 1
  while k <= GW and b[(k - 1) * GW + x] == c do n = n + 1; k = k + 1 end
  return n >= 3
end
local function gemPartner(i, dir)
  if dir == "r" then if (i - 1) % GW < GW - 1 then return i + 1 end
  elseif dir == "d" then if i + GW <= GW * GW then return i + GW end end
  return nil
end
local function gemSwapOk(b, i, j)
  b[i], b[j] = b[j], b[i]
  local ok = gemLineAt(b, i) or gemLineAt(b, j)
  b[i], b[j] = b[j], b[i]
  return ok
end
function Sim.GemHint(b)
  for i = 1, GW * GW do
    for _, dir in ipairs({ "r", "d" }) do
      local j = gemPartner(i, dir)
      if j and gemSwapOk(b, i, j) then return i, j end
    end
  end
  return nil
end
-- tablero nuevo sin lineas hechas y con al menos un movimiento
local function gemFresh(g)
  for _ = 1, 10 do
    for i = 1, GW * GW do
      local x, y = (i - 1) % GW + 1, floor((i - 1) / GW) + 1
      local c
      for _ = 1, 12 do
        c = gemRng(g)
        local h = x >= 3 and g.b[i - 1] == c and g.b[i - 2] == c
        local v = y >= 3 and g.b[i - GW] == c and g.b[i - 2 * GW] == c
        if not h and not v then break end
      end
      g.b[i] = c
    end
    if Sim.GemHint(g.b) then return end
  end
end
-- infinite = tablero sin fin (sin tope de movimientos ni lista de movimientos)
function Sim.GemNew(seed, infinite)
  local x = ns.Hash("gem" .. tostring(seed)) % (GP - 1) + 1
  local g = { x = x, b = {}, score = 0, moves = {}, left = C.GEM_MOVES }
  if infinite then g.moves, g.left = nil, nil end
  gemFresh(g)
  return g
end
-- quita todas las lineas, deja caer y rellena; repite mientras haya lineas. Devuelve puntos y cadenas.
local function gemResolve(g)
  local b, total, level = g.b, 0, 0
  local tr = g.trace -- pasos para la animacion (solo en la interfaz)
  while true do
    local kill, n, bonus = {}, 0, 0
    for i = 1, GW * GW do
      if b[i] > 0 and gemLineAt(b, i) then kill[i] = true; n = n + 1 end
    end
    if n == 0 then break end
    level = level + 1
    -- lineas largas: puntos extra
    for y = 1, GW do
      local x = 1
      while x <= GW do
        local c, e = b[(y - 1) * GW + x], x
        while e < GW and b[(y - 1) * GW + e + 1] == c do e = e + 1 end
        if c > 0 and e - x + 1 >= 4 then bonus = bonus + (e - x + 1 - 3) * 20 end
        x = e + 1
      end
    end
    for x = 1, GW do
      local y = 1
      while y <= GW do
        local c, e = b[(y - 1) * GW + x], y
        while e < GW and b[e * GW + x] == c do e = e + 1 end
        if c > 0 and e - y + 1 >= 4 then bonus = bonus + (e - y + 1 - 3) * 20 end
        y = e + 1
      end
    end
    total = total + (n * 10 + bonus) * level
    for i in pairs(kill) do b[i] = 0 end  -- orden indiferente: pone a 0
    local drop = tr and {}
    -- caen las de arriba y entran nuevas por arriba (columna a columna)
    for x = 1, GW do
      local w = GW
      for y = GW, 1, -1 do
        local c = b[(y - 1) * GW + x]
        if c > 0 then
          b[(w - 1) * GW + x] = c
          if drop then drop[(w - 1) * GW + x] = w - y end
          w = w - 1
        end
      end
      local empty = w
      for y = w, 1, -1 do
        b[(y - 1) * GW + x] = gemRng(g)
        if drop then drop[(y - 1) * GW + x] = empty end
      end
    end
    if tr then
      local snap = {}
      for i = 1, GW * GW do snap[i] = b[i] end
      tr[#tr + 1] = { kill = kill, board = snap, drop = drop, pts = (n * 10 + bonus) * level, level = level }
    end
  end
  return total, level
end
-- un movimiento: casilla i (1-64) con su vecina de la derecha ("r") o de abajo ("d")
function Sim.GemMove(g, i, dir)
  if g.left and g.left <= 0 then return false end
  local j = gemPartner(i, dir)
  if not j or not gemSwapOk(g.b, i, j) then return false end
  g.b[i], g.b[j] = g.b[j], g.b[i]
  local pts, level = gemResolve(g)
  g.score = g.score + pts
  g.last, g.combo = pts, level
  if g.left then g.left = g.left - 1 end
  if g.moves then g.moves[#g.moves + 1] = string.format("%02d", i - 1) .. dir end
  g.shuffled = nil
  if not Sim.GemHint(g.b) then gemFresh(g); g.shuffled = true end
  return true, pts, level
end
local gemCache = {}
function Sim.GemScore(seed, moves)
  local key = tostring(seed) .. "|" .. moves
  if gemCache[key] then return gemCache[key] end
  local g = Sim.GemNew(seed)
  for k = 1, #moves - 2, 3 do
    local i = tonumber(string.sub(moves, k, k + 1))
    if i then Sim.GemMove(g, i + 1, string.sub(moves, k + 2, k + 2)) end
  end
  gemCache[key] = g.score
  return g.score
end
function Sim.GemChips(score) return floor(score / C.GEM_PTS) end

---------------------------------------------------------------------------
-- Blackjack contra la banca: cartas sacadas de la semilla (baraja infinita). La banca se planta
-- en 17. Blackjack paga 3 a 2. Doblar solo con las dos primeras cartas. Sin dividir.
-- m2 = lo que se cobra en mitades de apuesta (4 = el doble, 5 = blackjack, 2 = empate).
---------------------------------------------------------------------------
local function bjVal(cards)
  local t, aces = 0, 0
  for _, c in ipairs(cards) do
    if c == 1 then aces = aces + 1; t = t + 11 elseif c >= 10 then t = t + 10 else t = t + c end
  end
  while t > 21 and aces > 0 do t = t - 10; aces = aces - 1 end
  return t
end
Sim.BJVal = bjVal
function Sim.BJPlay(seed, acts, final)
  local n = 0
  local function draw() n = n + 1; return ns.Rand(C.CASINO_SALT .. "bj:" .. seed, 13, n + 2) end
  local p, d = {}, {}
  p[1] = draw(); d[1] = draw(); p[2] = draw(); d[2] = draw()
  local res = { p = p, d = d, doubled = false }
  local pv, dv = bjVal(p), bjVal(d)
  if pv == 21 or dv == 21 then
    res.done, res.pv, res.dv = true, pv, dv
    if pv == 21 and dv == 21 then res.out, res.m2 = "push", 2
    elseif pv == 21 then res.out, res.m2 = "bj", 5
    else res.out, res.m2 = "dbj", 0 end
    return res
  end
  local stood = false
  for k = 1, #(acts or "") do
    if stood then break end
    local a = string.sub(acts, k, k)
    if a == "h" then
      p[#p + 1] = draw()
      if bjVal(p) >= 21 then stood = true end
    elseif a == "d" and k == 1 then
      res.doubled = true
      p[#p + 1] = draw()
      stood = true
    elseif a == "s" then
      stood = true
    end
  end
  pv = bjVal(p)
  res.pv = pv
  if pv > 21 then
    -- te has pasado: pierdes igual, pero la banca destapa y juega su mano hasta 17 (para que se vea)
    while bjVal(d) < 17 do d[#d + 1] = draw() end
    res.done, res.out, res.m2, res.dv = true, "bust", 0, bjVal(d)
    return res
  end
  if not stood and not final then res.dv = nil; return res end
  while bjVal(d) < 17 do d[#d + 1] = draw() end
  dv = bjVal(d)
  res.done, res.dv = true, dv
  if dv > 21 or pv > dv then res.out, res.m2 = "win", 4
  elseif pv == dv then res.out, res.m2 = "push", 2
  else res.out, res.m2 = "lose", 0 end
  if res.doubled then res.m2 = res.m2 * 2 end
  return res
end

---------------------------------------------------------------------------
-- La Huida: corre por 3 carriles huyendo de Hogger, esquiva obstaculos y coge monedas.
-- Motor puro y determinista: la interfaz lo juega en tiempo real y la simulacion rehace la
-- partida con los movimientos para dar las fichas (igual que las gemas). Nada de azar local.
--   obstaculos (solo en ticks pares; los impares son hueco/moneda, asi siempre hay recuperacion):
--     barrier = valla en un carril (hay que cambiarse)  ·  pit = fuego en el suelo (hay que saltar)
--     beam = rayo de energia elevado (hay que deslizarse). Los kinds siguen llamandose pit/beam
--     por compatibilidad (no cambiar: subiria PROTO); solo cambia la textura/dibujo en UI.lua.
--   acciones: L izquierda, R derecha, J saltar, S deslizarse
---------------------------------------------------------------------------
local RLANES = 3
Sim.RUN_LANES = RLANES
-- que hay en la fila i (funcion pura de la semilla y de i, para que coincida al jugar y al rehacer)
local function runRow(key, i)
  if i <= 4 then return {} end -- arranque tranquilo
  local h = ns.Hash(key .. ":" .. i)
  if i % 2 == 1 then
    -- filas impares: a veces una moneda, nunca obstaculo
    if h % 3 == 0 then return { coin = h % RLANES + 1 } end
    return {}
  end
  local density = 30 + floor(i / 20)
  if density > 72 then density = 72 end
  if h % 100 >= density then
    if floor(h / 100) % 4 == 0 then return { coin = floor(h / 7) % RLANES + 1 } end
    return {}
  end
  local typ = floor(h / 1000) % 3
  if typ == 0 then return { kind = "barrier", lane = floor(h / 13) % RLANES + 1 } end
  if typ == 1 then return { kind = "pit" } end
  return { kind = "beam" }
end
Sim.RunRow = runRow

function Sim.RunNew(seed)
  return { key = "run" .. tostring(seed), tick = 0, lane = 2, vstate = "ground", vcount = 0,
    score = 0, coins = 0, alive = true, moves = {} }
end

-- aplica una accion a la partida viva (y, al jugar, se apunta con ns.RunAction)
function Sim.RunApply(g, a)
  if not g.alive then return false end
  if a == "L" and g.lane > 1 then g.lane = g.lane - 1
  elseif a == "R" and g.lane < RLANES then g.lane = g.lane + 1
  elseif a == "J" and g.vstate == "ground" then g.vstate = "jump"; g.vcount = C.RUN_JUMP
  elseif a == "S" and g.vstate == "ground" then g.vstate = "slide"; g.vcount = C.RUN_SLIDE
  else return false end
  return true
end

-- avanza una fila: comprueba choque y recoge moneda. Devuelve false si choca (fin).
function Sim.RunStep(g)
  if not g.alive then return false end
  g.tick = g.tick + 1
  local row = runRow(g.key, g.tick)
  local crash = false
  if row.kind == "barrier" then crash = (g.lane == row.lane)
  elseif row.kind == "pit" then crash = (g.vstate ~= "jump")
  elseif row.kind == "beam" then crash = (g.vstate ~= "slide") end
  if crash then g.alive = false; return false end
  g.score = g.score + 1
  if row.coin == g.lane then g.score = g.score + C.RUN_COIN_PTS; g.coins = g.coins + 1 end
  if g.vcount > 0 then g.vcount = g.vcount - 1; if g.vcount == 0 then g.vstate = "ground" end end
  return true
end

-- piloto automatico: la accion a tomar en la ventana actual (o nil). Mira la fila que viene.
function Sim.RunBot(g)
  local nt = g.tick + 1
  local row = runRow(g.key, nt)
  if row.kind == "pit" then if g.vstate == "ground" then return "J" end
  elseif row.kind == "beam" then if g.vstate == "ground" then return "S" end
  elseif row.kind == "barrier" then
    if g.lane == row.lane then
      -- moverse a un carril libre, a ser posible hacia una moneda cercana
      local opts = {}
      if g.lane > 1 and row.lane ~= g.lane - 1 then opts[#opts + 1] = "L" end
      if g.lane < RLANES and row.lane ~= g.lane + 1 then opts[#opts + 1] = "R" end
      return opts[1]
    end
  else
    -- sin obstaculo: ir a por una moneda si la hay en una fila cercana
    local cr = runRow(g.key, nt)
    if cr.coin and cr.coin ~= g.lane and g.vstate == "ground" then
      return (cr.coin < g.lane) and "L" or "R"
    end
  end
  return nil
end

-- codificacion de los movimientos: "<delta><letra>" pegados, sin comas (la letra separa los tokens).
-- delta = ticks desde la accion anterior. Asi es compacto y no hay comas que se corten en los mensajes.
function Sim.RunEncode(list)
  local out, prev = {}, 0
  for _, m in ipairs(list) do
    out[#out + 1] = (m.t - prev) .. m.a
    prev = m.t
  end
  return table.concat(out)
end
-- rehace una partida con sus movimientos y devuelve la puntuacion (para dar las fichas sin trampas)
function Sim.RunScore(seed, moves)
  local g = Sim.RunNew(seed)
  local acts, prev, num = {}, 0, ""
  for i = 1, #(moves or "") do
    local ch = string.sub(moves, i, i)
    if ch >= "0" and ch <= "9" then
      num = num .. ch
    else
      prev = prev + (tonumber(num) or 0); num = ""
      acts[prev] = acts[prev] or {}; acts[prev][#acts[prev] + 1] = ch
    end
  end
  while g.alive and g.tick < C.RUN_MAXT do
    local list = acts[g.tick]
    if list then for _, a in ipairs(list) do Sim.RunApply(g, a) end end
    Sim.RunStep(g)
  end
  return g.score
end
function Sim.RunChips(score) return floor(score / C.RUN_CHIP_PTS) end

-- Comprobador de suerte: por jugador, cuanto se apuesta en las rondas que gana y en las que pierde.
-- Jugando limpio la cantidad apostada no depende de como sale la ronda (se elige antes), asi que
-- apostar mucho mas justo cuando se gana es la huella de un cliente que mira la semilla antes.
-- bet = lo apostado al empezar (sin doblar), stake = lo arriesgado en total, win = lo cobrado.
function Sim.LuckNote(S, a, bet, stake, win)
  if not a or bet < 1 then return end
  local x = Sim.LuckEntry(S, a)
  x.wag = x.wag + stake
  x.ret = x.ret + win
  if win > stake then x.w, x.ws, x.wq = x.w + 1, x.ws + bet, x.wq + bet * bet
  elseif win < stake then x.l, x.ls, x.lq = x.l + 1, x.ls + bet, x.lq + bet * bet end
end

-- media y varianza del pago (en veces lo apostado) de una tirada de dados o tragaperras, contando todos los resultados posibles
local gameStatCache = {}
function Sim.GameStats(game, choice, t, bet)
  local key = game .. ":" .. tostring(choice) .. ":" .. ((t or 0) >= ns.SLOT_V2_T and "2" or "1")
  -- Solo las parejas con apuesta impar pierden media ficha al redondear.
  local odd = game == "tragaperras" and (t or 0) >= ns.SLOT_V2_T and bet and bet > 0 and bet % 2 == 1
  if odd then key = key .. ":" .. bet end
  local c0 = gameStatCache[key]
  if c0 then return c0[1], c0[2] end
  local sum, sum2, n = 0, 0, 0
  local function add(m) sum = sum + m; sum2 = sum2 + m * m; n = n + 1 end
  if game == "dados" then
    for d1 = 1, 6 do for d2 = 1, 6 do
      local sm = d1 + d2
      local win = (choice == "alto" and sm >= 8) or (choice == "bajo" and sm <= 6) or (choice == "siete" and sm == 7)
      add(win and SD.DICE[choice].mult or 0)
    end end
  else
    local trip = ((t or 0) >= ns.SLOT_V2_T) and ns.SLOT_TRIPLE or ns.SLOT_TRIPLE_OLD
    local pair = ((t or 0) >= ns.SLOT_V2_T) and ns.SLOT_PAIR or 1
    if odd then pair = floor(pair * bet) / bet end
    for a1 = 1, 6 do for a2 = 1, 6 do for a3 = 1, 6 do
      if a1 == a2 and a2 == a3 then add(trip[a1])
      elseif a1 == a2 or a2 == a3 or a1 == a3 then add(pair)
      else add(0) end
    end end end
  end
  local mu = sum / n
  local var = sum2 / n - mu * mu
  gameStatCache[key] = { mu, var }
  return mu, var
end

function Sim.LuckEntry(S, a)
  S.luck = S.luck or {}
  local x = S.luck[a]
  if not x then x = { wag = 0, ret = 0, w = 0, ws = 0, wq = 0, l = 0, ls = 0, lq = 0 }; S.luck[a] = x end
  return x
end

-- dados y tragaperras: lo cobrado de verdad frente a lo que se espera de la tirada (sin bote, bonus ni eventos)
function Sim.LuckDice(S, a, bet, ret0, game, choice, t)
  if not a or bet < 1 then return end
  local mu, var = Sim.GameStats(game, choice, t, bet)
  local x = Sim.LuckEntry(S, a)
  x.dn = (x.dn or 0) + 1
  x.dr = (x.dr or 0) + ret0
  x.dm = (x.dm or 0) + bet * mu
  x.dv = (x.dv or 0) + bet * bet * var
end

-- crash: dado que te retiras en m y el punto de explosion es cp, m/cp reparte uniforme entre 0 y 1 si no se mira cp de antemano.
-- Quien se retira siempre justo antes de explotar da valores pegados a 1. Todo en enteros (milesimas).
function Sim.LuckCrash(S, a, m, cp)
  if not a or not m or not cp or cp <= 0 or m >= cp then return end
  local x = Sim.LuckEntry(S, a)
  x.ck = (x.ck or 0) + 1
  x.cs = (x.cs or 0) + floor(m * 1000 / cp)
end

-- blackjack: la parte de manos ganadas sobre las decididas (sin empates) no puede pasar del 50 % jugando limpio
function Sim.LuckBJ(S, a, won, lost)
  if not a then return end
  local x = Sim.LuckEntry(S, a)
  if won then x.bw = (x.bw or 0) + 1 elseif lost then x.bl = (x.bl or 0) + 1 end
end

-- cola de la normal (probabilidad de pasarse de z por pura suerte)
function Sim.NormTail(z)
  if z <= 0 then return 0.5 end
  if z < 3 then
    local t = 1 / (1 + 0.2316419 * z)
    local d = 0.3989422804 * math.exp(-z * z / 2)
    return d * t * (0.31938153 + t * (-0.356563782 + t * (1.781477937 + t * (-1.821255978 + t * 1.330274429))))
  end
  local z2 = z * z
  return 0.3989422804 * math.exp(-z2 / 2) / z * (1 - 1 / z2 + 3 / (z2 * z2) - 15 / (z2 * z2 * z2))
end

-- resultado del comprobador de un jugador: t (apuesta al ganar vs al perder) y z de cada tipo de rareza
function Sim.LuckStats(S, a)
  local x = S.luck and S.luck[a]
  if not x then return nil end
  local n = x.w + x.l
  local res = { n = n, wins = x.w, losses = x.l, wag = x.wag, ret = x.ret, t = 0, reasons = {} }
  if x.w > 0 then res.avgW = x.ws / x.w end
  if x.l > 0 then res.avgL = x.ls / x.l end
  if x.w >= C.LUCK_MIN_SIDE and x.l >= C.LUCK_MIN_SIDE then
    local vw = max(0, x.wq / x.w - (x.ws / x.w) ^ 2) * x.w / (x.w - 1)
    local vl = max(0, x.lq / x.l - (x.ls / x.l) ^ 2) * x.l / (x.l - 1)
    local den = math.sqrt(vw / x.w + vl / x.l)
    if den > 0 then res.t = (res.avgW - res.avgL) / den end
  end
  if (x.dn or 0) >= C.LUCK_MIN_ROUNDS and (x.dv or 0) > 0 then res.zd = (x.dr - x.dm) / math.sqrt(x.dv) end
  if (x.ck or 0) >= C.LUCK_MIN_CRASH then res.zc = (x.cs - x.ck * 500) / (1000 * math.sqrt(x.ck / 12)) end
  local nb = (x.bw or 0) + (x.bl or 0)
  if nb >= C.LUCK_MIN_ROUNDS then res.zb = ((x.bw or 0) - nb / 2) / (math.sqrt(nb) / 2) end
  if n >= C.LUCK_MIN_N and res.t >= C.LUCK_T then res.reasons[#res.reasons + 1] = "bet" end
  local zmax, which = 0, nil
  for _, k in ipairs({ "zd", "zc", "zb" }) do
    local z = res[k]
    if z and z > zmax then zmax, which = z, k end
    if z and z >= C.LUCK_Z then res.reasons[#res.reasons + 1] = k end
  end
  res.zmax, res.which = zmax, which
  if zmax > 0 then res.p = Sim.NormTail(zmax) end
  res.flag = #res.reasons > 0
  return res
end

local function playGame(S, r)
  local bal = S.chips[r.a]
  local res = { id = r.id, a = r.a, t = r.t, game = r.game, bet = r.bet, choice = r.choice, win = 0 }
  if r.bet > bal then
    res.rejected = true
  else
    local mult, m0 = 0, 0
    if r.game == "dados" then
      local d1, d2 = roll("dados" .. r.seed, 6, 1), roll("dados" .. r.seed, 6, 2)
      local sum = d1 + d2
      res.roll = d1 .. " + " .. d2 .. " = " .. sum
      res.d = { d1, d2 }
      if (r.choice == "alto" and sum >= 8) or (r.choice == "bajo" and sum <= 6) or (r.choice == "siete" and sum == 7) then
        mult = SD.DICE[r.choice].mult
        m0 = mult
        if Sim.EventActive(S, r.t, "cerveza") then mult = mult * 1.1; res.hip = true end
      end
    else
      local a1, a2, a3 = roll("slot" .. r.seed, 6, 1), roll("slot" .. r.seed, 6, 2), roll("slot" .. r.seed, 6, 3)
      local sy = SD.SLOT_SYMBOLS
      res.roll = sy[a1] .. " | " .. sy[a2] .. " | " .. sy[a3]
      res.s = { a1, a2, a3 }
      if a1 == a2 and a2 == a3 then
        mult = ((r.t >= ns.SLOT_V2_T) and ns.SLOT_TRIPLE or ns.SLOT_TRIPLE_OLD)[a1]
        m0 = mult
        if mult >= 10 then award(S, r.a, "jackpot", r.t) end
        if a1 == 4 and S.stage > 0 and not S.rescue then S.F = R3(max(0, S.F - 5)) end -- tres calaveras: se asusta
        if a1 == 4 and Sim.EventActive(S, r.t, "inocentes") then mult = 5; res.inocente = true end
      elseif a1 == a2 or a2 == a3 or a1 == a3 then
        mult = (r.t >= ns.SLOT_V2_T) and ns.SLOT_PAIR or 1
        m0 = mult
      end
    end
    res.win = floor(r.bet * mult)
    potAdd(S, r.bet)
    -- tres Oros con una apuesta de 50 o mas: se lleva el bote
    if r.game == "tragaperras" and res.s[1] == 5 and res.s[2] == 5 and res.s[3] == 5 and r.bet >= C.POT_MIN_BET then
      res.pot = Sim.Pot(S)
      S.potc = C.POT_START * 100
      album(S, r.t, "pot", "¡¡BOTE!! " .. whoS(r.a) .. " saca tres Oros y se lleva el bote: " .. res.pot .. " fichas.")
    end
    if res.win > r.bet and isP(S, "ludopata") then
      res.bonus = max(1, floor(res.win * 3 / 100))
      res.win = res.win + res.bonus
    end
    S.chips[r.a] = bal - r.bet + res.win + (res.pot or 0)
    Sim.LuckNote(S, r.a, r.bet, r.bet, res.win + (res.pot or 0))
    Sim.LuckDice(S, r.a, r.bet, floor(r.bet * m0), r.game, r.choice, r.t)
    persAdd(S, "ludopata", 4)
    if S.dlog then S.dlog.cas = (S.dlog.cas or 0) + 1 end
    local dl = S.dlog
    if dl and res.win > r.bet and (not dl.casino or res.win > dl.casino.win) then
      dl.casino = { a = r.a, win = res.win, what = (r.game == "dados") and "los dados" or "la tragaperras" }
    end
    local who = whoS(r.a)
    local what = (r.game == "dados") and ("los dados (" .. SD.DICE[r.choice].name .. ")") or "la tragaperras"
    if res.pot then
      feed(S, r.t, who .. " apuesta " .. r.bet .. " a " .. what .. ": " .. res.roll .. ". ¡Gana " .. res.win .. " y el BOTE de " .. res.pot .. "!", r.a)
    elseif res.win > r.bet then
      feed(S, r.t, who .. " apuesta " .. r.bet .. " a " .. what .. ": " .. res.roll .. ". ¡Gana " .. res.win .. "!", r.a)
    elseif res.win == r.bet then
      feed(S, r.t, who .. " apuesta " .. r.bet .. " a " .. what .. ": " .. res.roll .. ". Recupera la apuesta.", r.a)
    else
      feed(S, r.t, who .. " apuesta " .. r.bet .. " a " .. what .. ": " .. res.roll .. ". Pierde.", r.a)
    end
  end
  local g = S.games
  g[#g + 1] = res
  while #g > 30 do table.remove(g, 1) end
end

local tourMatchDone -- se define en la seccion del torneo

local function endDuel(S, id, T, winner, reason)
  local d = S.duels[id]
  if not d then return end
  S.duels[id] = nil
  d.state, d.ended, d.winner, d.reason = "end", T, winner, reason
  if d.tour then
    if winner then
      bump(S, winner, "drw", 1, T)
      local loser = (winner == d.a) and d.b or d.a
      pstat(S, winner).drl = 0
      bump(S, loser, "drl", 1, T)
      tourMatchDone(S, id, winner, T, false)
    end
    local log = S.duelLog
    log[#log + 1] = d
    while #log > 15 do table.remove(log, 1) end
    return
  end
  if winner then
    credit(S, winner, d.bet * 2)
    local loser = (winner == d.a) and d.b or d.a
    bump(S, winner, "drw", 1, T)
    pstat(S, winner).drl = 0
    bump(S, loser, "drl", 1, T)
    feed(S, T, whoS(winner) .. " gana el deathroll a " .. whoS(loser) .. " y se lleva " .. (d.bet * 2) .. " fichas.", d.a, d.b)
  elseif d.accepted then
    credit(S, d.a, d.bet)
    credit(S, d.b, d.bet)
    feed(S, T, "Deathroll entre " .. whoS(d.a) .. " y " .. whoS(d.b) .. " anulado (nadie tiraba). Fichas devueltas.", d.a, d.b)
  end
  local log = S.duelLog
  log[#log + 1] = d
  while #log > 15 do table.remove(log, 1) end
end

-- dias y semanas en hora de Madrid (con horario de verano)
function Sim.DayIndex(T) return floor((T + ns.MadridOffset(T)) / C.DAY) end
function Sim.DayStart(d)
  local t = d * C.DAY - 3600
  return d * C.DAY - ns.MadridOffset(t)
end
function Sim.WeekIndex(T) return floor((T + ns.MadridOffset(T) - 4 * C.DAY) / C.WEEK) end
function Sim.WeekStart(w)
  local t = w * C.WEEK + 4 * C.DAY - 3600
  return w * C.WEEK + 4 * C.DAY - ns.MadridOffset(t)
end

local function endSeason(S, T)
  -- se anulan los duelos abiertos (devolviendo lo reservado) antes de contar
  local ids = {}
  for id in pairs(S.duels) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local d = S.duels[id]
    if d.state == "playing" then endDuel(S, id, T, nil, "season") else S.duels[id] = nil end
  end
  local cids = {}
  for id in pairs(S.crashes or {}) do cids[#cids + 1] = id end
  table.sort(cids)
  for _, id in ipairs(cids) do
    local g = S.crashes[id]
    S.crashes[id] = nil
    credit(S, g.a, g.bet)
  end
  if S.exp and S.exp.bets then
    Sim.RefundBets(S, S.exp, T, "fin de la semana del casino")
    S.exp.bets = nil
  end
  local best, winners = -1, {}
  local list = {}
  for a, v in pairs(S.chips) do list[#list + 1] = { a = a, v = v } end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.a < y.a end)
  for _, e in ipairs(list) do
    if e.v > best then best, winners = e.v, { e.a } elseif e.v == best then winners[#winners + 1] = e.a end
  end
  local top = {}
  for i = 1, math.min(3, #list) do top[i] = { a = list[i].a, v = list[i].v } end
  if #list > 0 then
    local season = { week = S.casinoWeek, t = T, winners = winners, chips = best, prize = S.prize, top = top, delivered = false }
    S.seasons[#S.seasons + 1] = season
    while #S.seasons > 20 do table.remove(S.seasons, 1) end
    local names = {}
    for i, a in ipairs(winners) do names[i] = whoS(a) end
    local txt = "¡Fin de la semana del casino! " .. (#winners > 1 and "Empatan " or "Gana ") .. table.concat(names, " y ") ..
      " con " .. best .. " fichas."
    if S.prize then txt = txt .. " Premio: " .. S.prize .. ". Un oficial se lo entregará." end
    album(S, T, "season", txt)
    feed(S, T, txt)
  end
  S.chips, S.paid = {}, {}
  S.prize = nil -- el premio vale solo para la semana en que se pone
  if #list > 0 then for _, a in ipairs(winners) do award(S, a, "magnate", T) end end
  S.casinoWeek = Sim.WeekIndex(T)
  S.lastDayWarned = nil
end

local function checkSeason(S, T)
  local w = Sim.WeekIndex(T)
  if not S.casinoWeek then S.casinoWeek = w end
  if w ~= S.casinoWeek then endSeason(S, Sim.WeekStart(w)) end
  local warnAt = Sim.WeekStart(S.casinoWeek + 1) - C.DAY
  if T >= warnAt and S.lastDayWarned ~= S.casinoWeek then
    S.lastDayWarned = S.casinoWeek
    local leader, best = nil, -1
    for a, v in pairs(S.chips) do  -- orden indiferente: maximo y, a igualdad, la clave menor
      if v > best or (v == best and leader and a < leader) then leader, best = a, v end
    end
    if leader then
      album(S, warnAt, "season_last", "¡Último día del casino! Va ganando " .. whoS(leader) .. " con " .. best .. " fichas." ..
        (S.prize and (" Premio: " .. S.prize .. ".") or ""))
    end
  end
end

-- dia del Wowdle (hora de Espana en invierno) y su palabra
function Sim.WordleDay(T) return Sim.DayIndex(T) end
function ns.WordleNumber(day) return day - ns.WOWDLE_EPOCH + 1 end
function Sim.WordleWord(day)
  local list = ns.WOWDLE_WORDS
  return list[((day - ns.WOWDLE_EPOCH) % #list) + 1]
end

-- crash: multiplicador en centesimas tras n segundos (enteros: igual en todos los clientes)
local CRASH = { [0] = 100 }
for n = 1, C.CRASH_MAX_T do CRASH[n] = floor(CRASH[n - 1] * C.CRASH_GROWTH / 100) end
Sim.CRASH = CRASH
function Sim.CrashMult(dt)
  if dt < 0 then dt = 0 end
  if dt > C.CRASH_MAX_T then dt = C.CRASH_MAX_T end
  return CRASH[dt]
end

local function crashEnd(S, id, T, state, m)
  local g = S.crashes[id]
  if not g then return end
  S.crashes[id] = nil
  g.state, g.ended, g.m = state, T, m
  local log = S.crashLog
  log[#log + 1] = g
  while #log > 20 do table.remove(log, 1) end
  Sim.LuckNote(S, g.a, g.bet, g.bet, state == "cash" and floor(g.bet * m / 100) or 0)
  if state == "cash" and g.cp then Sim.LuckCrash(S, g.a, m, g.cp) end
  if state == "cash" then
    g.win = floor(g.bet * m / 100)
    credit(S, g.a, g.win)
    if m >= 500 then award(S, g.a, "nervios", T) end
    local dl = S.dlog
    if dl and (not dl.crash or m > dl.crash.m) then dl.crash = { a = g.a, m = m } end
    feed(S, T, whoS(g.a) .. " se retira en " .. ns.Mult(m / 100, 2) .. " y gana " .. g.win .. " fichas en el crash.", g.a)
  else
    feed(S, T, "¡CRASH! " .. whoS(g.a) .. " pierde " .. g.bet .. " fichas (explotó en " .. ns.Mult(g.cp / 100, 2) .. ").", g.a)
  end
end

-- blackjack: se cierra la mano con las acciones del jugador
local function bjEnd(S, id, T, acts)
  local g = S.bjs[id]
  if not g then return end
  S.bjs[id] = nil
  if string.sub(acts, 1, 1) == "d" and (S.chips[g.a] or 0) < g.bet then acts = "h" .. string.sub(acts, 2) end
  local res = Sim.BJPlay(g.seed, acts, true)
  if res.doubled then
    S.chips[g.a] = S.chips[g.a] - g.bet
    potAdd(S, g.bet)
  end
  g.acts, g.ended, g.out, g.pv, g.dv, g.doubled = acts, T, res.out, res.pv, res.dv, res.doubled
  g.win = floor(g.bet * res.m2 / 2)
  if g.win > 0 then credit(S, g.a, g.win) end
  local log = S.bjLog
  log[#log + 1] = g
  while #log > 20 do table.remove(log, 1) end
  local stake = g.bet * (res.doubled and 2 or 1)
  Sim.LuckNote(S, g.a, g.bet, stake, g.win)
  Sim.LuckBJ(S, g.a, g.win > stake, g.win < stake)
  if g.win > stake then bump(S, g.a, "bjw", 1, T) end
  local who = whoS(g.a)
  local hand = " (" .. (res.pv or "?") .. " contra " .. (res.dv or "?") .. ")"
  if res.out == "bj" then feed(S, T, "¡BLACKJACK! " .. who .. " gana " .. g.win .. " fichas.", g.a)
  elseif g.win > stake then feed(S, T, who .. " gana " .. g.win .. " fichas al blackjack" .. hand .. ".", g.a)
  elseif g.win == stake then feed(S, T, who .. " empata al blackjack" .. hand .. ".", g.a)
  elseif res.out == "bust" then feed(S, T, who .. " se pasa al blackjack (" .. res.pv .. ") y pierde " .. stake .. " fichas.", g.a)
  else feed(S, T, who .. " pierde " .. stake .. " fichas al blackjack" .. hand .. ".", g.a) end
end

local function checkBJ(S, T)
  local ids = {}
  for id in pairs(S.bjs) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local g = S.bjs[id]
    if T >= g.t + C.BJ_IDLE then bjEnd(S, id, g.t + C.BJ_IDLE, "") end
  end
end

local function checkCrashes(S, T)
  local ids = {}
  for id in pairs(S.crashes) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local g = S.crashes[id]
    if g.at and g.at < g.ct and T >= g.t + g.at then
      -- cobra justo el objetivo que puso (el multiplicador lo cruza entre dos segundos)
      crashEnd(S, id, g.t + g.at, "cash", g.auto)
    elseif T >= g.t + g.ct then crashEnd(S, id, g.t + g.ct, "boom") end
  end
end

function Sim.DuelRoll(S, d, who, T, seed, auto)
  local v = roll(seed, d.cur)
  d.rolls[#d.rolls + 1] = { a = who, v = v, max = d.cur, auto = auto or nil }
  d.last = T
  if S.dlog then S.dlog.cas = (S.dlog.cas or 0) + 1 end
  if v == 1 then
    endDuel(S, d.id, T, (who == d.a) and d.b or d.a, auto and "auto" or "roll")
  else
    d.cur = v
    d.turn = (who == d.a) and d.b or d.a
  end
end

local function checkDuels(S, T)
  local ids = {}
  for id in pairs(S.duels) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local d = S.duels[id]
    if d.state == "pending" and T >= d.t + C.DR_ACCEPT then
      S.duels[id] = nil
    else
      -- si quien tiene el turno no tira en 10 min, el addon tira por el
      while S.duels[id] == d and d.state == "playing" and T >= d.last + C.DR_IDLE do
        Sim.DuelRoll(S, d, d.turn, d.last + C.DR_IDLE, "drauto" .. (d.seed or d.id) .. ":" .. #d.rolls, true)
      end
    end
  end
end

local function adventureDeath(S, x)
  if x.death then return x.death, x.hurt end -- fijado al proponer: la cuota y el resultado usan lo mismo
  local tier = SD.ADVENTURES[x.tier]
  local death = tier.death - 2 * max(0, S.stage - 1) - (isP(S, "aventurera") and 3 or 0)
  if S.H < 30 or S.F < 30 then death = death + 5 end
  return max(tier.minDeath, death), tier.hurt
end
Sim.AdventureRisk = adventureDeath

-- cuotas: 90% del pago justo (la banca se queda un 10%), minimo x1.1
function Sim.BetOdds(S, x)
  local death, hurt = adventureDeath(S, x)
  local p = { bien = 100 - death - hurt, herida = hurt, muerta = death }
  local odds = {}
  for _, o in ipairs({ "bien", "herida", "muerta" }) do
    if p[o] > 0 then odds[o] = min(C.BET_MAX_ODDS, max(1.1, floor(90 / p[o] * 10) / 10)) end
  end
  return odds, p
end

local function refundBets(S, x, T, why)
  if not x or not x.bets then return end
  local n = 0
  for _, a in ipairs(sortedKeys(x.bets)) do
    credit(S, a, x.bets[a].amt)
    n = n + 1
  end
  if n > 0 then feed(S, T, "Apuestas de la aventura devueltas (" .. why .. ").") end
end
Sim.RefundBets = refundBets

local function payBets(S, x, T, result)
  if not x.bets then return end
  local winners, total = 0, 0
  for _, a in ipairs(sortedKeys(x.bets)) do
    local b = x.bets[a]
    if b.o == result then
      local win = floor(b.amt * b.mult)
      credit(S, a, win)
      if result == "muerta" then award(S, a, "profeta", T) end
      winners = winners + 1
      total = total + win
    end
  end
  local names = { bien = "vuelve bien", herida = "vuelve herida", muerta = "no vuelve" }
  if winners > 0 then
    feed(S, T, "Apuestas: acertaron \"" .. names[result] .. "\" " .. winners .. (winners == 1 and " persona" or " personas") .. " y se reparten " .. total .. " fichas.")
  else
    local n = 0
    for _ in pairs(x.bets) do n = n + 1 end  -- orden indiferente: solo cuenta
    if n > 0 then feed(S, T, "Apuestas: nadie acertó que " .. pname(S) .. " " .. names[result] .. ". La banca se lo queda todo.") end
  end
end

local function resolveAdventure(S, T)
  local x = S.exp
  local tier = SD.ADVENTURES[x.tier]
  local death, hurt = adventureDeath(S, x)
  local r = ns.Rand("exp" .. (x.seed or x.id), 100) - 1
  local loot = SD.LOOT[roll("loot" .. (x.seed or x.id), #SD.LOOT)]
  local entry = { id = x.id, a = x.a, tier = x.tier, dest = x.dest, t = T }
  payBets(S, x, T, (r < death) and "muerta" or (r < death + hurt) and "herida" or "bien")
  S.exp = nil
  S.cnt.exp = (S.cnt.exp or 0) + 1
  local dl = S.dlog
  if dl and #dl.exp < 4 then dl.exp[#dl.exp + 1] = { a = x.a, dest = x.dest, res = (r < death) and "muerta" or (r < death + hurt) and "herida" or "bien" } end
  if r < death then
    award(S, x.a, "losiento", T)
    entry.result = "muerta"
    S.expLog[#S.expLog + 1] = entry
    album(S, T, "exp_back", pname(S) .. " no ha vuelto de " .. x.dest .. "...")
    feed(S, T, pname(S) .. " no volvió de " .. x.dest .. ". La envió " .. whoS(x.a) .. ".", x.a)
    Sim.Die(S, T, "aventura", x.a)
  else
    local xp, txt
    if r < death + hurt then
      entry.result = "herida"
      xp = floor(tier.xp / 2)
      S.H = R3(max(0, S.H - 30))
      S.F = R3(max(0, S.F - 20))
      S.A = R3(min(100, S.A + 20))
      txt = pname(S) .. " vuelve HERIDA de " .. x.dest .. ". Gana " .. xp .. " XP, pero necesita comer y mimos."
    else
      entry.result = "bien"
      award(S, x.a, "agente", T)
      if x.tier == "peligrosa" then award(S, x.a, "sinmiedo", T) end
      xp = tier.xp
      S.A = R3(min(100, S.A + 40))
      S.F = R3(min(100, S.F + 10))
      if x.tier == "peligrosa" then S.cnt.exph = (S.cnt.exph or 0) + 1 end
      txt = "¡" .. pname(S) .. " vuelve de " .. x.dest .. " con " .. loot .. "! Gana " .. xp .. " XP."
      for _, a in ipairs(sortedKeys(x.voters)) do
        if x.votes[a] then credit(S, a, tier.chips) end
      end
      txt = txt .. " Quienes votaron sí ganan " .. tier.chips .. " fichas."
    end
    entry.xp = xp
    S.expLog[#S.expLog + 1] = entry
    S.xp = R3(S.xp + xp)
    album(S, T, "exp_back", txt)
    feed(S, T, txt, x.a)
    checkStage(S, T)
    checkCosmetics(S, T)
  end
  while #S.expLog > 15 do table.remove(S.expLog, 1) end
end

local function checkAdventure(S, T)
  local x = S.exp
  if not x then return end
  if x.state == "vote" and T >= x.t + C.EXP_VOTE_WINDOW then
    local close = x.t + C.EXP_VOTE_WINDOW
    if x.yes >= C.EXP_MIN_YES and x.yes > x.no and S.stage > 0 and not S.rescue then
      x.state = "away"
      x.depart = close
      x.back = close + SD.ADVENTURES[x.tier].dur
      album(S, close, "exp_start", "¡" .. pname(S) .. " parte hacia " .. x.dest .. " (aventura " .. SD.ADVENTURES[x.tier].name .. ")! Vuelve en " .. floor(SD.ADVENTURES[x.tier].dur / 60) .. " min.")
    else
      refundBets(S, x, close, "la aventura no salió")
      S.exp = nil
      album(S, close, "exp_reject", "La guild decide que " .. pname(S) .. " no va a " .. x.dest .. " (" .. x.yes .. " sí, " .. x.no .. " no).")
      return
    end
  end
  if x.state == "away" and T >= x.back then resolveAdventure(S, x.back) end
end


---------------------------------------------------------------------------
-- Jefes: combate en vivo por turnos
---------------------------------------------------------------------------
local STAGE_POWER = { [1] = 9, [2] = 12, [3] = 15, [4] = 19 }

function Sim.PetPower(S)
  local p = STAGE_POWER[S.stage] or 0
  p = p * (0.7 + 0.3 * min(S.H, S.F) / 100)
  if isP(S, "aventurera") then p = p * 1.1 end
  if S.equipped then p = p * 1.05 end
  return R3(p)
end

local function bossHeavy(b, turn)
  return ns.Rand("bheavy" .. (b.seed or b.id) .. ":" .. turn, 100) <= SD.BOSSES[b.key].heavy
end

local function endBoss(S, T, won)
  local b = S.boss
  local def = SD.BOSSES[b.key]
  local parts = sortedKeys(b.part)
  S.boss = nil
  S.bossDay = Sim.DayIndex(T)
  local log = S.bossLog
  log[#log + 1] = { key = b.key, won = won, t = T, n = #parts, turns = b.turn - 1, id = b.id }
  while #log > 15 do table.remove(log, 1) end
  local dl = S.dlog
  if dl and #dl.boss < 3 then dl.boss[#dl.boss + 1] = { key = b.key, won = won, a = b.a } end
  if won then
    S.xp = R3(S.xp + def.xp)
    S.F = R3(min(100, S.F + 15))
    S.A = R3(min(100, S.A + 20))
    S.bossWins[b.key] = (S.bossWins[b.key] or 0) + 1
    for _, a in ipairs(parts) do
      credit(S, a, def.chips)
      bump(S, a, "boss", 1, T)
      award(S, a, "j" .. b.key, T)
    end
    persAdd(S, "aventurera", 30)
    local txt = "¡" .. pname(S) .. " ha derrotado a " .. def.name .. "! +" .. def.xp .. " XP."
    if #parts > 0 then txt = txt .. " " .. #parts .. (#parts == 1 and " persona gana " or " personas ganan ") .. def.chips .. " fichas." end
    album(S, T, "boss_win", txt)
    feed(S, T, txt)
    checkStage(S, T)
    checkCosmetics(S, T)
  else
    S.H = R3(max(0, S.H - 20))
    S.F = R3(max(0, S.F - 25))
    if S.H <= 0 and not S.zeroSince then S.zeroSince = T end
    local txt = def.name .. " ha ganado. " .. pname(S) .. " vuelve hecha polvo (menos hambre y felicidad)."
    if def.lethal > 0 and ns.Rand("blethal" .. (b.seed or b.id), 100) <= def.lethal then
      album(S, T, "boss_lose", def.name .. " ha ganado... y " .. pname(S) .. " no se levanta.")
      feed(S, T, pname(S) .. " cayó luchando contra " .. def.name .. ".")
      Sim.Die(S, T, "jefe", b.a)
      return
    end
    album(S, T, "boss_lose", txt)
    feed(S, T, txt)
  end
end

local function bossTurn(S, Te)
  local b = S.boss
  local def = SD.BOSSES[b.key]
  local cnt, n = { atk = 0, cur = 0, def = 0, ani = 0 }, 0
  for _, a in ipairs(sortedKeys(b.acts)) do
    cnt[b.acts[a]] = cnt[b.acts[a]] + 1
    n = n + 1
  end
  local fa, fc, fd, fn
  if n == 0 then fa, fc, fd, fn = 0.35, 0, 0, 0 -- nadie hace nada: pega sola y flojito
  else fa, fc, fd, fn = cnt.atk / n, cnt.cur / n, cnt.def / n, cnt.ani / n end
  local v1 = 0.8 + (ns.Rand("bdmg" .. (b.seed or b.id) .. ":" .. b.turn, 41) - 1) / 100
  local v2 = 0.8 + (ns.Rand("bhit" .. (b.seed or b.id) .. ":" .. b.turn, 41) - 1) / 100
  local group = 1 + 0.05 * min(6, max(0, n - 1))
  local dmg = Sim.PetPower(S) * (fa + 0.25 * (n > 0 and 1 or 0)) * (1 + 2 * fn) * v1 * group
  local pct = R3(dmg * 100 / def.hp)
  b.bhp = R3(max(0, b.bhp - pct))
  local heal = R3(35 * fc)
  b.php = R3(min(100, b.php + heal))
  local heavy = b.heavy
  local hit = 0
  if b.bhp > 0 then
    hit = R3(def.atk * (heavy and 2.5 or 1) * (1 - 0.8 * fd) * v2)
    b.php = R3(max(0, b.php - hit))
  end
  b.log[#b.log + 1] = { turn = b.turn, n = n, dmg = pct, heal = heal, hit = hit, heavy = heavy,
    atk = cnt.atk, cur = cnt.cur, def = cnt.def, ani = cnt.ani }
  b.turn = b.turn + 1
  b.acts = {}
  b.heavy = bossHeavy(b, b.turn)
  if b.bhp <= 0 then endBoss(S, Te, true)
  elseif b.php <= 0 then endBoss(S, Te, false)
  elseif b.turn > C.BOSS_TURNS then endBoss(S, Te, false) end
end

local function checkBoss(S, T)
  local b = S.boss
  if not b then return end
  if b.state == "vote" and T >= b.t + C.BOSS_VOTE then
    local close = b.t + C.BOSS_VOTE
    local def = SD.BOSSES[b.key]
    if b.yes >= C.EXP_MIN_YES and b.yes > b.no and S.stage >= def.minStage and not S.rescue and not S.exp then
      b.state, b.start = "prep", close + C.BOSS_PREP
      album(S, close, "boss_start", "¡La guild se enfrenta a " .. def.name .. " en 2 min! Abrid la pestaña Aventuras.")
    else
      S.boss = nil
      album(S, close, "boss_reject", "Al final nadie se atreve con " .. def.name .. " (" .. b.yes .. " sí, " .. b.no .. " no).")
      return
    end
  end
  if b.state == "prep" and T >= b.start then
    b.state, b.turn, b.bhp, b.php, b.acts, b.log = "fight", 1, 100, 100, {}, {}
    b.heavy = bossHeavy(b, 1)
    album(S, b.start, "boss_fight", "¡Empieza el combate contra " .. SD.BOSSES[b.key].name .. "! 10 turnos de 30 s: elegid qué hacer.")
  end
  while S.boss == b and b.state == "fight" and T >= b.start + b.turn * C.BOSS_TURN do
    bossTurn(S, b.start + b.turn * C.BOSS_TURN)
  end
end

---------------------------------------------------------------------------
-- Torneo semanal de deathroll
---------------------------------------------------------------------------
function Sim.TourRoundDay(t, r) return 6 - (t.R - r) end -- 0 = lunes; la final siempre es el domingo
function Sim.TourRoundStart(t, r) return Sim.WeekStart(t.week) + Sim.TourRoundDay(t, r) * C.DAY end
function Sim.TourRoundEnd(t, r)
  if r == t.R then return Sim.WeekStart(t.week) + 7 * C.DAY - C.HOUR end -- la final acaba el domingo a las 23:00
  return Sim.TourRoundStart(t, r) + C.DAY
end

local function tourFind(t, id)
  for r, round in ipairs(t.rounds) do
    for i, m in ipairs(round) do if m.id == id then return m, r, i end end
  end
end
Sim.TourFind = tourFind

local function tourFinish(S, T)
  local t = S.tour
  local final = t.rounds[t.R][1]
  t.state, t.champ = "done", final.w
  t.second = (final.w == final.a) and final.b or final.a
  local p1 = floor(t.pot * 70 / 100)
  local p2 = t.pot - p1
  credit(S, t.champ, p1)
  if t.second then credit(S, t.second, p2) end
  t.prize1, t.prize2 = p1, p2
  award(S, t.champ, "campeon", T)
  local log = S.tourLog
  log[#log + 1] = { week = t.week, champ = t.champ, second = t.second, pot = t.pot, n = #t.players }
  while #log > 10 do table.remove(log, 1) end
  if S.dlog then S.dlog.tour = t.champ end
  album(S, T, "tour_win", "¡" .. whoS(t.champ) .. " gana el torneo de deathroll! Se lleva " .. p1 .. " fichas" ..
    (t.second and (" y " .. whoS(t.second) .. " " .. p2) or "") .. ".")
end

tourMatchDone = function(S, id, winner, T, auto)
  local t = S.tour
  if not t or t.state ~= "running" then return end
  local m = tourFind(t, id)
  if not m or m.w then return end
  m.w, m.auto, m.done = winner, auto, T
  local loser = (winner == m.a) and m.b or m.a
  if loser then
    feed(S, T, "Torneo: " .. whoS(winner) .. " elimina a " .. whoS(loser) .. (auto and " (tirada automática)" or "") .. ".", winner, loser)
  end
end

local function tourAuto(S, m, T)
  local d = S.duels[m.id]
  local cur, turn = C.DR_START, m.a
  if d then cur, turn = d.cur, d.turn; S.duels[m.id] = nil end
  for i = 1, 400 do
    local v = roll("tauto" .. (S.tour.seed or "") .. m.id .. ":" .. i, cur)
    if v == 1 or i == 400 then
      tourMatchDone(S, m.id, (turn == m.a) and m.b or m.a, T, true)
      return
    end
    cur = v
    turn = (turn == m.a) and m.b or m.a
  end
end

local function tourOpen(S, r, T)
  local t = S.tour
  local round = t.rounds[r]
  if r > 1 then
    local prev = t.rounds[r - 1]
    for j = 1, #prev / 2 do
      round[j] = { id = "T" .. t.week .. ":" .. r .. ":" .. j, a = prev[2 * j - 1].w, b = prev[2 * j].w, ready = {} }
    end
  end
  for _, m in ipairs(round) do
    if not m.b then m.w, m.bye, m.done = m.a, true, T end
  end
  t.open = r
end

local function tourDraw(S, T)
  local t = S.tour
  local list = {}
  for _, a in ipairs(t.players) do list[#list + 1] = a end
  if #list < C.TOUR_MIN then
    for _, a in ipairs(list) do credit(S, a, C.TOUR_FEE) end
    t.state = "cancel"
    album(S, T, "tour_cancel", "Torneo de deathroll cancelado: solo " .. #list .. (#list == 1 and " inscrito" or " inscritos") .. " (hacen falta " .. C.TOUR_MIN .. "). Entradas devueltas.")
    return
  end
  table.sort(list, function(x, y)
    local hx, hy = ns.Hash("tour" .. (t.seed or "") .. t.week .. ":" .. x), ns.Hash("tour" .. (t.seed or "") .. t.week .. ":" .. y)
    if hx ~= hy then return hx < hy end
    return x < y
  end)
  local size = 4
  while size < #list do size = size * 2 end
  t.size, t.R = size, floor(math.log(size) / math.log(2) + 0.5)
  t.rounds = {}
  for r = 1, t.R do t.rounds[r] = {} end
  for i = 1, size / 2 do
    t.rounds[1][i] = { id = "T" .. t.week .. ":1:" .. i, a = list[i], b = list[size + 1 - i], ready = {} }
  end
  t.seeds = list
  t.state, t.open = "running", 0
  album(S, T, "tour_draw", "¡Sorteado el torneo de deathroll! " .. #list .. " jugadores, " .. t.pot .. " fichas en el bote. Mira tu combate en Casino > Torneo.")
end

local function checkTour(S, T)
  local t = S.tour
  if not t then return end
  if t.state == "signup" and T >= Sim.WeekStart(t.week) + C.TOUR_DRAW then
    tourDraw(S, Sim.WeekStart(t.week) + C.TOUR_DRAW)
  end
  while t.state == "running" do
    local r = t.open
    if r == 0 or (r < t.R and T >= Sim.TourRoundEnd(t, r)) then
      local nr = r + 1
      if r > 0 then
        for _, m in ipairs(t.rounds[r]) do if not m.w then tourAuto(S, m, Sim.TourRoundEnd(t, r)) end end
      end
      local st = Sim.TourRoundStart(t, nr)
      if T < st then return end
      tourOpen(S, nr, st)
    elseif r == t.R and T >= Sim.TourRoundEnd(t, r) then
      for _, m in ipairs(t.rounds[r]) do if not m.w then tourAuto(S, m, Sim.TourRoundEnd(t, r)) end end
      tourFinish(S, Sim.TourRoundEnd(t, r))
    else
      return
    end
  end
end

---------------------------------------------------------------------------
-- Paso del tiempo
---------------------------------------------------------------------------
local function rate(hours) return 100 / (hours * 3600) end

local function decay(S, t0, t1)
  if S.stage == 0 then return end
  local dt = t1 - t0
  if S.H > 0 then
    local rh = rate(C.H_EMPTY_HOURS) * (S.trauma and C.TRAUMA_MULT or 1) * (isP(S, "glotona") and 1.15 or 1)
    local nh = S.H - rh * dt
    if nh <= 0 then
      S.zeroSince = floor(t0 + S.H / rh)
      S.H = 0
    else
      S.H = R3(nh)
    end
  end
  S.F = R3(max(0, S.F - rate(C.F_EMPTY_HOURS) * dt))
  S.A = R3(max(0, S.A - rate(C.A_EMPTY_HOURS) * dt))
end

local function rescueProgress(S, T, counts, P)
  local r = S.rescue
  local def = SD.RESCUES[r.idx]
  for _, k in ipairs(ns.KEYS) do
    if def.goal[k] then
      local add = counts[k] or 0
      r.prog[k] = (r.prog[k] or 0) + add
      if add > 0 and P then r.by = r.by or {}; r.by[P] = true end
    end
  end
  for _, k in ipairs(ns.KEYS) do
    if def.goal[k] and (r.prog[k] or 0) < def.goal[k] then return end
  end
  local n = 0
  for _, a in ipairs(sortedKeys(r.by)) do
    credit(S, a, C.RESCUE_CHIPS)
    award(S, a, "heroe", T)
    n = n + 1
  end
  S.rescue, S.zeroSince, S.sickAnnounced = nil, nil, nil
  S.H = 50
  S.F = max(S.F, 40)
  S.scars = S.scars + 1
  album(S, T, "rescued", "¡Rescate completado! " .. pname(S) .. " se salva, pero le queda una cicatriz. Quienes ayudaron ganan " .. C.RESCUE_CHIPS .. " fichas.")
  if n > 0 then feed(S, T, "Rescate: " .. n .. (n == 1 and " persona gana " or " personas ganan ") .. C.RESCUE_CHIPS .. " fichas por salvar a " .. pname(S) .. ".") end
  checkCosmetics(S, T)
end

local function checkHealth(S, T)
  if S.stage == 0 then return end
  if S.H > 0 then S.zeroSince, S.sickAnnounced = nil, nil; return end
  local z = S.zeroSince or T
  S.zeroSince = z
  if not S.rescue then
    if T - z >= C.SICK_AFTER and not S.sickAnnounced then
      S.sickAnnounced = true
      album(S, z + C.SICK_AFTER, "sick", "¡" .. pname(S) .. " está enferma! Necesita comer: misiones y pesca.")
    end
    local agony = C.AGONY_AFTER + (isP(S, "dramatica") and 6 * C.HOUR or 0)
    if T - z >= agony then
      local rs = z + agony
      local idx = ns.Hash("res" .. S.gen .. ":" .. rs) % #SD.RESCUES + 1
      S.rescue = { start = rs, idx = idx, prog = {} }
      album(S, rs, "rescue_start", "¡" .. pname(S) .. " agoniza! Rescate en 12 h: " .. SD.RESCUES[idx].txt .. ".")
    end
  end
  if S.rescue and T >= S.rescue.start + C.RESCUE_WINDOW then
    Sim.Die(S, S.rescue.start + C.RESCUE_WINDOW, "hambre")
  end
end

---------------------------------------------------------------------------
-- Diario de la mascota (en tono de broma), escrito al cambiar el dia
---------------------------------------------------------------------------
local function pick(day, i, list) return list[ns.Hash("diario" .. day .. ":" .. i) % #list + 1] end

local OPEN = {
  euforica = { "¡Querido diario: hoy ha sido un día GENIAL!", "Querido diario: estoy que no quepo en mí de felicidad.", "Querido diario: si fuera más feliz, brillaría." },
  contenta = { "Querido diario: hoy ha sido un buen día.", "Querido diario: no me puedo quejar (aunque lo intentaré).", "Querido diario: día tranquilo en la guild." },
  hambre = { "Querido diario: tengo un hambre que me comería un múrloc crudo.", "Querido diario: me suenan las tripas tan fuerte que me oyen en Forjaz.", "Querido diario: sigo esperando mi comida. Sigo esperando." },
  triste = { "Querido diario: me siento un poco abandonada.", "Querido diario: hoy nadie me ha hecho caso. Nadie.", "Querido diario: estoy aburrida como un ogro en una biblioteca." },
  mala = { "Querido diario: me encuentro fatal. Si lees esto, tráeme sopa.", "Querido diario: escribo esto con mis últimas fuerzas. Exagero un poco. O no." },
}
local CARE = { "Hoy %s me ha cuidado como nadie (%d XP). Le quiero un poquito más que al resto.",
  "Mención especial para %s, que me ha dado %d XP. Los demás, tomad nota.",
  "%s ha sido mi persona favorita hoy (%d XP). Que no se entere nadie." }
local NOBODY = { "Nadie se ha acordado de mí en todo el día. Nadie.", "Hoy no ha venido nadie. He contado las baldosas de la posada: 412.",
  "He esperado todo el día junto a la puerta. Spoiler: no vino nadie." }
local DEATHS = { "%s ha muerto %d veces. Yo no digo nada, pero me he reído.", "%s ha besado el suelo %d veces hoy. Récord personal, supongo.",
  "Atención: %s ha muerto %d veces. ¿Alguien le explica qué es la barra de vida?" }
local FISH = { "Habéis pescado %d peces y ninguno era para mí. Lo apunto.", "Hoy ha habido %d capturas de pesca. Huele a lonja desde aquí." }
local QUESTS = { "Entre todos habéis entregado %d misiones. Qué trabajadores, para variar.", "%d misiones entregadas. Ni los kobolds trabajan tanto." }
local EV = {
  hatch = "¡HOY HE NACIDO! Todo es muy grande y brillante, y alguien huele a pescado.",
  stage = "¡Hoy me he hecho mayor! Ya no me caben los zapatos.",
  branch = "He evolucionado. Sí, mírame bien. Eso es estilo.",
  legend = "Soy LEGENDARIA. A partir de hoy, tratamiento de usted.",
  named = "Ya tengo nombre. Me gusta, aunque no me preguntasteis.",
  rescued = "Casi no lo cuento: me rescatasteis por los pelos. Os debo una (o dos).",
  sick = "Me puse malita de tanta hambre. Que conste en acta.",
  rescue_start = "Estuve agonizando. Sí, AGONIZANDO. Que lo sepáis.",
  death = "Hoy se fue mi antecesora... y aquí estoy yo, recién salida del huevo. Qué presión.",
  bday = "¡Era mi cumplemés! Nadie me trajo tarta, pero lo dejo pasar.",
  capricho = "Me cumplisteis un capricho. Así me gusta.",
  persona = "Hoy he descubierto quién soy de verdad. Ya os iréis enterando.",
  nocasino = "Nadie ha jugado al casino en todo el día. Estoy de luto.",
  chamuscada = "Salté la hoguera y me chamusqué. Huelo a pollo asado y no me hace gracia.",
}
local CLOSE = { "Mañana quiero pescado.", "Mañana, más mimos, por favor.", "Mañana os quiero ver a todos. A TODOS.", "Buenas noches, guild.",
  "Mañana prometo no morder a nadie. Casi seguro.", "Fin. Ahora, a dormir encima del cofre del banco." }

local function writeDiary(S, day, T)
  local dl = S.dlog
  if not dl then return end
  local lines = {}
  if S.stage == 0 then
    lines[1] = pick(day, 1, { "*El huevo ha pasado el día calentito.*", "*El huevo se ha movido dos veces. Alguien dice que tres.*", "*Desde dentro del huevo se oye: «¿ya?»*" })
    for _, k in ipairs(dl.ev) do if k == "death" then lines[#lines + 1] = "*Ha aparecido después de un día triste para la guild.*" end end
  else
    local mood
    if S.rescue or (S.H <= 0) then mood = "mala"
    elseif S.H < 30 then mood = "hambre"
    elseif S.F < 30 then mood = "triste"
    elseif S.H > 70 and S.F > 70 and S.A > 70 then mood = "euforica"
    else mood = "contenta" end
    lines[#lines + 1] = pick(day, 1, OPEN[mood])
    if S.persona then lines[#lines + 1] = pick(day, 7, SD.PERSONAS[S.persona].diary) end
    local ek = Sim.EventsAt(S, Sim.DayStart(day) + 12 * C.HOUR)[1]
    if ek then lines[#lines + 1] = pick(day, 9, SD.EVENTS[ek].diary) end
    for _, lt in ipairs(dl.letters or {}) do
      lines[#lines + 1] = "Alguien le ha mandado una carta de amor a " .. whoS(lt.to) .. ": «" .. lt.x .. "». Qué bonito. Qué vergüenza."
      break
    end
    -- quien la cuido mas
    local best, who = 0, nil
    for _, a in ipairs(sortedKeys(S.today)) do
      local v = S.today[a]
      if v > best then best, who = v, a end
    end
    if who then lines[#lines + 1] = string.format(pick(day, 2, CARE), whoS(who), floor(best))
    else lines[#lines + 1] = pick(day, 2, NOBODY) end
    -- momentos del dia
    local seen = {}
    for _, k in ipairs(dl.ev) do
      if EV[k] and not seen[k] then seen[k] = true; lines[#lines + 1] = EV[k] end
    end
    for _, e in ipairs(dl.exp) do
      if e.res == "bien" then lines[#lines + 1] = "Me mandaron a " .. e.dest .. " y volví con un recuerdo precioso. Gracias, " .. whoS(e.a) .. "."
      elseif e.res == "herida" then lines[#lines + 1] = "Me mandaron a " .. e.dest .. " y volví hecha un cristo. Gracias, " .. whoS(e.a) .. ". GRACIAS."
      else lines[#lines + 1] = "Mi antecesora se fue a " .. e.dest .. " y no volvió. Que lo sepa " .. whoS(e.a) .. "." end
    end
  end
  -- muertes de la guild
  local dmax, dwho, dtot = 0, nil, 0
  for _, a in ipairs(sortedKeys(dl.deaths)) do
    local n = dl.deaths[a]
    dtot = dtot + n
    if n > dmax then dmax, dwho = n, a end
  end
  if dwho and dmax >= 2 then lines[#lines + 1] = string.format(pick(day, 3, DEATHS), whoS(dwho), dmax) end
  if dtot >= 10 then lines[#lines + 1] = "Entre todos habéis muerto " .. dtot .. " veces. Un respeto al cementerio." end
  if dl.q >= 20 then lines[#lines + 1] = string.format(pick(day, 4, QUESTS), dl.q) end
  if dl.fi >= 5 then lines[#lines + 1] = string.format(pick(day, 5, FISH), dl.fi) end
  for _, bt in ipairs(dl.boss or {}) do
    local bn = SD.BOSSES[bt.key].name
    if bt.won then lines[#lines + 1] = pick(day, 8, { "Hoy le he dado una paliza a " .. bn .. ". De nada.", "¡Hemos tumbado a " .. bn .. "! Bueno, yo sobre todo.", bn .. " ya no se mete con nadie. Gracias a mí (y un poco a vosotros)." })
    else lines[#lines + 1] = pick(day, 8, { bn .. " me ha dado una paliza. Que conste que fue culpa de " .. whoS(bt.a) .. ", que lo propuso.", "Contra " .. bn .. " no hubo suerte. Me duele todo. TODO.", "He perdido contra " .. bn .. ". Exijo revancha y una tirita." }) end
  end
  if dl.tour then lines[#lines + 1] = whoS(dl.tour) .. " ganó el torneo de deathroll y ya está insoportable." end
  if dl.casino and dl.casino.win >= 100 then
    lines[#lines + 1] = whoS(dl.casino.a) .. " ganó " .. dl.casino.win .. " fichas en " .. dl.casino.what .. " y no invitó a nadie."
  end
  if dl.crash and dl.crash.m >= 300 then
    lines[#lines + 1] = whoS(dl.crash.a) .. " se retiró del crash en " .. ns.Mult(dl.crash.m / 100, 2) .. ". Nervios de acero o pura suerte."
  end
  if dl.wdl then
    if dl.wdl.att == 1 then lines[#lines + 1] = whoS(dl.wdl.a) .. " acertó el Wowdle a la primera. Sospechoso."
    else lines[#lines + 1] = "El mejor del Wowdle fue " .. whoS(dl.wdl.a) .. " (" .. dl.wdl.att .. " intentos)." end
  end
  if #dl.achs > 0 then
    local parts = {}
    for i = 1, min(3, #dl.achs) do parts[i] = whoS(dl.achs[i].a) .. " («" .. dl.achs[i].name .. "»)" end
    lines[#lines + 1] = "Logros del día: " .. table.concat(parts, ", ") .. "."
  end
  if S.stage > 0 then lines[#lines + 1] = pick(day, 6, CLOSE) end
  local d = S.diary
  d[#d + 1] = { day = day, t = T, gen = S.gen, pet = pname(S), text = table.concat(lines, " ") }
  while #d > 30 do table.remove(d, 1) end
  album(S, T, "diary", pname(S) .. " ha escrito en su diario.")
end

local LAST = {
  sacrificio = "Querido diario: hoy me despido de la hermandad. Guardad una caricia para quien venga después.",
  hambre = "Querido diario: llevo días sin comer. Si alguien encuentra esto: era culpa vuestra. Os quiero igual. Un poco.",
  aventura = "Querido diario: me han mandado a %s. Tengo un mal presentimiento. Si no vuelvo, mi colección de piedras es para %s.",
  valiente = "Querido diario: %s me ha llevado a una mazmorra y la cosa pinta fatal. Si no vuelvo, que conste que fue idea suya.",
  jefe = "Querido diario: me han puesto delante de un bicho enorme. Si no vuelvo, que conste que lo propuso %s.",
  vejez = "Querido diario: ya estoy muy mayor. Ha sido una vida legendaria. Cuidad bien de la siguiente, ¿vale? Y dadle de comer.",
}
lastPage = function(S, T, cause, by)
  local txt = LAST[cause] or "Querido diario: hoy no me encuentro muy bien..."
  if cause == "aventura" then
    local x = S.expLog[#S.expLog]
    txt = string.format(txt, (x and x.dest) or "un sitio feo", by and whoS(by) or "nadie")
  elseif cause == "valiente" or cause == "jefe" then
    txt = string.format(txt, by and whoS(by) or "Alguien")
  end
  local d = S.diary
  d[#d + 1] = { day = Sim.DayIndex(T), t = T, gen = S.gen, pet = pname(S), text = txt, last = true }
  while #d > 30 do table.remove(d, 1) end
end

local function evLog(S, T, a, kind, text)
  local l = S.evLog
  l[#l + 1] = { t = T, a = a, kind = kind, x = text }
  while #l > 20 do table.remove(l, 1) end
  feed(S, T, text, a)
end

function Sim.ApplyEvent(S, r, T)
  local day = Sim.DayIndex(T)
  local ed = S.evd
  if not ed or ed.day ~= day then ed = { day = day, u = {} }; S.evd = ed end
  local once = r.a .. ":" .. r.ev
  local who = whoS(r.a)
  if r.ev == "uvas" then
    -- campanadas: entre las 00:00 y las 00:01:30 del 1 de enero (hora de Madrid)
    local y, m, d = ns.MadridDate(T)
    local start = Sim.DayStart(day)
    if not (m == 1 and d == 1 and T >= start and T <= start + 90) then return end
    S.uvas[y] = S.uvas[y] or {}
    if S.uvas[y][r.a] then return end
    S.uvas[y][r.a] = r.n
    evJoin(S, r.a, T)
    if r.n == 12 then
      credit(S, r.a, 50)
      award(S, r.a, "uvas", T)
      evLog(S, T, r.a, "uvas", "¡" .. who .. " se come las 12 uvas a tiempo! +50 fichas y un año de suerte.")
    elseif r.n >= 6 then
      credit(S, r.a, 10)
      evLog(S, T, r.a, "uvas", who .. " se come " .. r.n .. " uvas de 12. +10 fichas (y un poco de mala suerte).")
    else
      evLog(S, T, r.a, "uvas", who .. " solo se come " .. r.n .. " uvas de 12. Este año, cuidado.")
    end
    return
  end
  if ed.u[once] then return end
  if r.ev == "advent" then
    if not Sim.EventActive(S, T, "invierno") then return end
    ed.u[once] = true
    evJoin(S, r.a, T)
    if ns.Rand("advent" .. r.seed, 100) <= 70 then
      local n = 10 + ns.Rand("adventn" .. r.seed, 41) - 1
      credit(S, r.a, n)
      evLog(S, T, r.a, "advent", who .. " abre su regalo de invierno: ¡" .. n .. " fichas!")
    else
      S.xp = R3(S.xp + 50)
      S.contrib[r.a] = R3((S.contrib[r.a] or 0) + 50)
      evLog(S, T, r.a, "advent", who .. " abre su regalo de invierno: ¡50 XP para " .. pname(S) .. "!")
    end
  elseif r.ev == "trato" then
    if not Sim.EventActive(S, T, "halloween") then return end
    ed.u[once] = true
    evJoin(S, r.a, T)
    if ns.Rand("trato" .. r.seed, 100) <= 70 then
      local n = 10 + ns.Rand("caramelo" .. r.seed, 31) - 1
      credit(S, r.a, n)
      evLog(S, T, r.a, "trato", who .. " pide truco o trato... ¡trato! " .. n .. " fichas en caramelos.")
    else
      if S.stage > 0 then S.F = R3(max(0, S.F - 8)) end
      evLog(S, T, r.a, "trato", who .. " pide truco o trato... ¡TRUCO! " .. pname(S) .. " se lleva un susto de muerte.")
    end
  elseif r.ev == "hoguera" then
    if not Sim.EventActive(S, T, "solsticio") or S.stage == 0 or S.rescue then return end
    ed.u[once] = true
    evJoin(S, r.a, T)
    if ns.Rand("hoguera" .. r.seed, 100) <= 85 then
      S.xp = R3(S.xp + 40)
      S.contrib[r.a] = R3((S.contrib[r.a] or 0) + 40)
      credit(S, r.a, 10)
      evLog(S, T, r.a, "hoguera", who .. " salta la hoguera con " .. pname(S) .. ". ¡Salto limpio! +40 XP y +10 fichas.")
    else
      S.F = R3(max(0, S.F - 15))
      if S.dlog then S.dlog.ev[#S.dlog.ev + 1] = "chamuscada" end
      evLog(S, T, r.a, "hoguera", who .. " salta la hoguera con " .. pname(S) .. "... y la chamusca. Huele a pollo asado.")
    end
  elseif r.ev == "carta" then
    if not Sim.EventActive(S, T, "amor") then return end
    local to = pkey(S, r.target)
    if to == r.a then return end
    ed.u[once] = true
    -- sin evJoin: el aviso del logro delataria a quien manda la carta
    local l = S.letters
    l[#l + 1] = { to = to, x = r.text, t = T, id = r.id }
    while #l > 15 do table.remove(l, 1) end
    if S.dlog then S.dlog.letters[#S.dlog.letters + 1] = { to = to, x = r.text } end
    feed(S, T, "Alguien ha mandado una carta de amor anónima a " .. whoS(to) .. ".", to)
  end
end

local function newDayLog(S) S.dlog = { q = 0, fi = 0, deaths = {}, ev = {}, exp = {}, achs = {}, boss = {}, letters = {} } end

local function checkTimers(S, T)
  checkAdventure(S, T)
  checkBoss(S, T)
  checkTour(S, T)
  checkDuels(S, T)
  checkCrashes(S, T)
  checkBJ(S, T)
  checkSeason(S, T)
  local e = S.elec
  if e and not e.done then
    if e.first and T >= e.first + C.NAME_VOTE_WINDOW then
      finalizeElection(S, e.first + C.NAME_VOTE_WINDOW)
    elseif not e.first and T >= e.start + C.NO_NAME_DEFAULT then
      finalizeElection(S, e.start + C.NO_NAME_DEFAULT)
    end
  end
  if S.epi and T >= S.epi.deadline then finalizeEpitaph(S) end
  local nb = S.start + (S.bdays + 1) * C.BDAY_EVERY
  if T >= nb then
    S.bdays = S.bdays + 1
    S.bdayUntil = nb + C.DAY
    album(S, nb, "bday", "¡" .. pname(S) .. " cumple " .. S.bdays .. (S.bdays == 1 and " mes" or " meses") .. "! XP doble durante 24 h.")
    checkCosmetics(S, nb)
  end
  if S.legendSince and T >= S.legendSince + C.OLD_AGE then
    Sim.Die(S, S.legendSince + C.OLD_AGE, "vejez")
  end
  for _, ch in ipairs(sortedKeys(S.carry)) do
    local u = S.carry[ch]
    if u <= T then
      S.carry[ch] = nil
      award(S, pkey(S, ch), "guardaesp", u)
    end
  end
  local d = Sim.DayIndex(T)
  if d ~= S.day then
    local dayT = Sim.DayStart(d)
    -- Mantener la semana actual y la anterior. Las adjudicaciones y los +1 son independientes.
    local oldest = Sim.LootWeek(dayT) - 1
    for _, tbl in ipairs({ S.sr, S.srLock }) do
      for _, key in ipairs(sortedKeys(tbl)) do
        local week = tonumber(string.match(key, ":(%d+)$"))
        if week and week < oldest then tbl[key] = nil end
      end
    end
    -- cuidador del dia (logro) y pagina del diario del dia que acaba
    local best, who = 0, nil
    for _, a in ipairs(sortedKeys(S.today)) do
      if S.today[a] > best then best, who = S.today[a], a end
    end
    if who then bump(S, who, "care", 1, dayT) end
    if isP(S, "ludopata") and S.stage > 0 and S.dlog and (S.dlog.cas or 0) == 0 then
      S.F = R3(max(0, S.F - 10))
      if S.dlog then S.dlog.ev[#S.dlog.ev + 1] = "nocasino" end
    end
    -- amor en el aire: se enamora de alguien que la cuido ayer
    local crushPool = sortedKeys(S.today)
    writeDiary(S, S.day, dayT)
    newDayLog(S)
    S.day = d
    Sim.EventDay(S, dayT, crushPool)
    S.today, S.pets = {}, {}
    for k in pairs(S.week) do  -- orden indiferente: borra por condicion
      if k < d - 6 then S.week[k] = nil end
    end
    computeEquipped(S, T)
  end
end

function Sim.EventDay(S, dayT, crushPool)
  local now = Sim.EventsAt(S, dayT)
  local before = {}
  for _, k in ipairs(Sim.EventsAt(S, dayT - 3600)) do before[k] = true end
  for _, k in ipairs(now) do
    if not before[k] then
      local ev = SD.EVENTS[k]
      album(S, dayT, "event_start", "¡Empieza " .. ev.name .. "! " .. ev.desc)
    end
  end
  S.crush = nil
  if Sim.EventActive(S, dayT, "amor") and #crushPool > 0 and S.stage > 0 then
    S.crush = crushPool[ns.Hash("crush" .. dayT) % #crushPool + 1]
    album(S, dayT, "event", pname(S) .. " se ha enamorado de " .. whoS(S.crush) .. ". *suspira*")
  end
  local _, m, dd = ns.MadridDate(dayT)
  if m == 1 and dd == 6 then
    yrStat(S, dayT)
    local yl = S.yrLast
    if yl then
      local wd, wn = nil, 0
      for _, a in ipairs(sortedKeys(yl.d)) do if yl.d[a] > wn then wd, wn = a, yl.d[a] end end
      local wx, xn = nil, 0
      for _, a in ipairs(sortedKeys(yl.xp)) do if yl.xp[a] > xn then wx, xn = a, yl.xp[a] end end
      if wx then
        credit(S, wx, 100)
        award(S, wx, "reymago", dayT)
        album(S, dayT, "event", "¡Los Reyes Magos premian a " .. whoS(wx) .. ", mejor cuidador de " .. yl.y .. " (" .. floor(xn) .. " XP): +100 fichas!")
      end
      if wd then
        award(S, wd, "carbon", dayT)
        album(S, dayT, "event", "Y a " .. whoS(wd) .. " le dejan CARBÓN: murió " .. wn .. " veces en " .. yl.y .. ".")
      end
    end
  end
end

local function stepTo(S, T)
  while S.t < T do
    -- pasos alineados al reloj (xx:00, xx:10, ...): asi da lo mismo empezar desde cero que desde
    -- una copia compactada, y todos redondean en los mismos instantes
    local nt = min(T, (floor(S.t / C.STEP) + 1) * C.STEP)
    decay(S, S.t, nt)
    S.t = nt
    checkHealth(S, nt)
    checkTimers(S, nt)
    checkStage(S, nt)
  end
end

---------------------------------------------------------------------------
-- Aplicar un registro
---------------------------------------------------------------------------
local function carrying(S, a, T)
  local u = S.carry[a]
  return u ~= nil and u > T
end

-- Un personaje pasa a otra cuenta: se mueven TODOS los personajes de la cuenta vieja, su cartera,
-- logros y estadisticas. La clave vieja queda como alias, asi nunca se vuelve a crear con 100 fichas.
local function mergeInto(dst, src, how)
  for _, k in ipairs(sortedKeys(src)) do
    local v = src[k]
    if how == "max" then
      if type(v) == "number" then dst[k] = max(dst[k] or 0, v) elseif dst[k] == nil then dst[k] = v end
    elseif how == "min" then dst[k] = dst[k] and min(dst[k], v) or v
    elseif dst[k] == nil then dst[k] = v end
  end
end

local function mergePlayer(S, old, new)
  if old == new then return end
  S.alias = S.alias or {}
  S.alias[old] = new
  for _, c in ipairs(sortedKeys(S.acct)) do if S.acct[c] == old then S.acct[c] = new end end
  if S.chips[old] then
    if S.chips[new] then S.chips[new] = S.chips[new] + ((S.chips[old] < 0) and S.chips[old] or max(0, S.chips[old] - C.CHIPS_START))
    else S.chips[new] = S.chips[old] end
    S.chips[old] = nil
  end
  if S.paid[old] then S.paid[new] = max(S.paid[new] or 0, S.paid[old]); S.paid[old] = nil end
  if S.ach[old] then S.ach[new] = S.ach[new] or {}; mergeInto(S.ach[new], S.ach[old], "min"); S.ach[old] = nil end
  if S.ps[old] then
    local o, n = S.ps[old], S.ps[new] or {}
    S.ps[new] = n
    local seen = n.pseen or {}
    if o.pseen then mergeInto(seen, o.pseen, "keep") end
    local cnt = 0
    for _ in pairs(seen) do cnt = cnt + 1 end  -- orden indiferente: solo cuenta
    local oseen = o.pseen
    o.pseen, n.pseen = nil, nil
    mergeInto(n, o, "max")
    o.pseen = oseen
    if cnt > 0 then n.pseen, n.pers = seen, cnt end
    S.ps[old] = nil
  end
  for _, t in ipairs({ S.contrib, S.today, S.pets }) do
    if t[old] then t[new] = R3((t[new] or 0) + t[old]); t[old] = nil end
  end
  for _, yr in ipairs({ S.yr, S.yrLast }) do
    for _, t in ipairs({ yr.d, yr.xp }) do
      if t[old] then t[new] = R3((t[new] or 0) + t[old]); t[old] = nil end
    end
  end
  for _, day in ipairs(sortedKeys(S.week)) do
    local wk = S.week[day]
    if wk[old] then wk[new] = R3((wk[new] or 0) + wk[old]); wk[old] = nil end
  end
  if S.carryBan[old] then S.carryBan[new] = max(S.carryBan[new] or 0, S.carryBan[old]); S.carryBan[old] = nil end
  if S.carryLast[old] then S.carryLast[new] = max(S.carryLast[new] or 0, S.carryLast[old]); S.carryLast[old] = nil end
  if S.nick[old] and not S.nick[new] then S.nick[new], S.nickT[new] = S.nick[old], S.nickT[old] end
  S.nick[old], S.nickT[old] = nil, nil
  if S.mainChar[old] and not S.mainChar[new] then S.mainChar[new] = S.mainChar[old] end
  S.mainChar[old] = nil
  for _, id in ipairs(sortedKeys(S.duels)) do
    local d = S.duels[id]
    if d.a == old then d.a = new end
    if d.b == old then d.b = new end
    if d.turn == old then d.turn = new end
    if d.a == d.b then
      S.duels[id] = nil
      if d.accepted then credit(S, new, d.bet * 2) end
    end
  end
  for _, id in ipairs(sortedKeys(S.crashes)) do if S.crashes[id].a == old then S.crashes[id].a = new end end
  local t = S.tour
  if t then
    if t.inscr and t.inscr[old] then
      t.inscr[old] = nil
      if t.inscr[new] then
        for i = #t.players, 1, -1 do if t.players[i] == old then table.remove(t.players, i) end end
        if t.state == "signup" then t.pot = t.pot - C.TOUR_FEE; credit(S, new, C.TOUR_FEE) end
      else
        t.inscr[new] = true
        for i, a in ipairs(t.players) do if a == old then t.players[i] = new end end
      end
    end
    for _, round in ipairs(t.rounds or {}) do
      for _, m in ipairs(round) do
        if m.a == old then m.a = new end
        if m.b == old then m.b = new end
        if m.w == old then m.w = new end
        if m.ready and m.ready[old] then m.ready[new] = true; m.ready[old] = nil end
      end
    end
  end
end

-- Los contadores se reproducen con los datos del registro, sin depender de la zona local.
local function plusBucket(S,inst)
  local key=tostring(inst or 0)
  local bucket=S.raidPlus[key]
  if not bucket then bucket={counts={}}; S.raidPlus[key]=bucket end
  return bucket
end
local function changePlus(S,b,who,delta)
  local old=b.counts[who] or 0
  local value=math.max(0,old+delta)
  b.counts[who]=value>0 and value or nil
  local total=(S.plus[who] or 0)+value-old
  S.plus[who]=total>0 and total or nil
end
local function awardRaid(a)
  if a.inst and a.inst>0 then return a.inst end
  local v=ns.RAID_SEED_ITEM and ns.RAID_SEED_ITEM[a.item]
  return v and v[1] or 0
end
local function migratePlus(S)
  if S.raidPlus then return end
  S.raidPlus={}
  local old,known=S.plus,{}
  S.plus={}
  for _,a in ipairs(S.awards) do
    if a.kind=="ms" and a.period==S.plusPeriod and a.t>=(S.plusReset or 0) then
      known[a.who]=(known[a.who] or 0)+1
    end
  end
  for _,a in ipairs(S.awards) do
    if a.kind=="ms" and a.period==S.plusPeriod and a.t>=(S.plusReset or 0)
      and known[a.who]<=(old[a.who] or 0) then
      changePlus(S,plusBucket(S,awardRaid(a)),a.who,1)
    end
  end
  for ch,n in pairs(old) do -- orden indiferente: saldo independiente por personaje
    local rest=n-(S.plus[ch] or 0)
    if rest>0 then changePlus(S,plusBucket(S,0),ch,rest) end
  end
end

function Sim.Apply(S, r)
  local T = r.t
  S.consumed = (S.consumed or 0) + 1
  local k = r.k
  if k == "I" then
    S.names[r.a] = r.text
    do local P0 = pkey(S, r.a); if not S.seen[P0] then S.seen[P0] = T end end
    if r.acct then
      local new = resolve(S, r.acct)
      local old = pkey(S, r.a)
      S.acct[r.a] = new
      if old ~= new then mergePlayer(S, old, new) end
      S.mainChar[new] = r.a
    end
    return
  end
  local char = r.a
  local P = pkey(S, char)
  if not S.seen[P] then S.seen[P] = T end
  if k == "M" then
    local last = S.nickT[P]
    if last and T < last + C.DAY then return end
    local low = string.lower(r.text)
    for other, n in pairs(S.nick) do  -- orden indiferente: solo comprueba
      if other ~= P and string.lower(n) == low then return end
    end
    S.nick[P], S.nickT[P] = r.text, T
    return
  end
  -- a partir de aqui r.a es el JUGADOR (cuenta) y r.char el personaje
  r = setmetatable({ a = P, char = char }, { __index = r })
  if not S.guildView then wallet(S, r.a) end
  if k == "C" then
    local used = S.pets[r.a] or 0
    local p = r.p
    if used + p > C.PETS_PER_DAY then p = max(0, C.PETS_PER_DAY - used) end
    S.pets[r.a] = used + p
    local counts = { q = r.q, l = r.l, fi = r.fi, z = r.z, b = r.b, g = r.g, p = p }
    -- topes por hora: lo que pase del tope no cuenta
    local hr = floor(T / C.HOUR)
    local hc = S.hcap
    if not hc or hc.h ~= hr then hc = { h = hr, u = {} }; S.hcap = hc end
    local used = hc.u[r.a]
    if not used then used = {}; hc.u[r.a] = used end
    for key, cap in pairs(ns.HOUR_CAPS) do  -- orden indiferente: cada clave por separado
      local v = counts[key] or 0
      local u = used[key] or 0
      if u + v > cap then v = max(0, cap - u) end
      counts[key] = v
      used[key] = u + v
    end
    local mult = 1
    if carrying(S, r.char, T) then mult = mult * 2 end
    if S.bdayUntil and T < S.bdayUntil then mult = mult * 2 end
    local evs = Sim.EventsAt(S, T)
    local fishX = 1
    for _, ek in ipairs(evs) do
      if ek == "cumple" then mult = mult * 2 end
      if ek == "aniversario" then
        local _, em, ed = ns.MadridDate(T)
        if em == 11 and ed == 23 then mult = mult * 2 end
      end
      if ek == "solsticio" then fishX = 2 end
    end
    local xp = 0
    for _, key in ipairs(ns.KEYS) do
      local v = counts[key] * ns.XP[key]
      if key == "fi" then v = v * fishX end
      if key == "q" and isP(S, "glotona") then v = v * 1.1 end
      if key == "fi" and isP(S, "pescadora") then v = v * 1.25 end
      xp = xp + v
    end
    xp = R3(xp * mult)
    persAdd(S, "glotona", counts.q * 5); persAdd(S, "pescadora", counts.fi * 2)
    persAdd(S, "aventurera", counts.b * 15 + counts.z * 8); persAdd(S, "mimosa", p * 6)
    S.xp = R3(S.xp + xp)
    if xp > 0 then
      local yr = yrStat(S, T)
      yr.xp[r.a] = R3((yr.xp[r.a] or 0) + xp)
      if #evs > 0 then evJoin(S, r.a, T) end
    end
    S.chips[r.a] = S.chips[r.a] + floor(xp / C.CHIPS_PER_XP)
    S.contrib[r.a] = R3((S.contrib[r.a] or 0) + xp)
    S.today[r.a] = R3((S.today[r.a] or 0) + xp)
    local wk = S.week[S.day]
    if not wk then wk = {}; S.week[S.day] = wk end
    wk[r.a] = R3((wk[r.a] or 0) + xp)
    for _, key in ipairs(ns.KEYS) do S.cnt[key] = S.cnt[key] + counts[key] end
    if r.mx >= 60 then S.has60 = true end
    -- estadisticas de por vida del jugador (logros) y del dia (diario)
    bump(S, r.a, "q", counts.q, T); bump(S, r.a, "fi", counts.fi, T); bump(S, r.a, "z", counts.z, T)
    bump(S, r.a, "b", counts.b, T); bump(S, r.a, "p", counts.p, T)
    local ps = pstat(S, r.a)
    if r.mx > (ps.lvl or 0) then ps.lvl = r.mx; statAch(S, r.a, "lvl", T) end
    local dl = S.dlog
    if dl then dl.q = dl.q + counts.q; dl.fi = dl.fi + counts.fi end
    if S.stage > 0 then
      if S.rescue then
        rescueProgress(S, T, counts, r.a)
      else
        for _, key in ipairs(ns.KEYS) do
          local eff, v = ns.BAR[key], counts[key]
          if eff and v > 0 then
            if eff.H then S.H = R3(min(100, S.H + eff.H * v)) end
            if eff.F then S.F = R3(min(100, S.F + eff.F * v * ((key == "p" and isP(S, "mimosa")) and 2 or 1))) end
            if eff.A then S.A = R3(min(100, S.A + eff.A * v)) end
          end
        end
        if S.H > 0 then S.zeroSince, S.sickAnnounced = nil, nil end
      end
      capProgress(S, T, counts, r.a)
    end
    checkStage(S, T)
    checkCosmetics(S, T)
  elseif k == "D" then
    S.cnt.d = S.cnt.d + 1
    do local yr = yrStat(S, T); yr.d[r.a] = (yr.d[r.a] or 0) + 1 end
    persAdd(S, "dramatica", 12)
    bump(S, r.a, "d", 1, T)
    if S.dlog then S.dlog.deaths[r.a] = (S.dlog.deaths[r.a] or 0) + 1 end
    if S.stage > 0 and not S.rescue then S.F = R3(max(0, S.F - 3)) end
    if S.stage > 0 and carrying(S, r.char, T) then
      if ns.Rand("brave" .. r.seed, 100) - 1 < C.BRAVE_DEATH_PCT then
        local petName = pname(S)
        Sim.Die(S, T, "valiente", r.a)
        S.chips[r.a] = S.chips[r.a] - C.BRAVE_FINE -- puede quedar en negativo
        S.carryBan[r.a] = T + C.BRAVE_BAN -- y 24 h sin poder llevarse otra
        feed(S, T, whoS(r.a) .. " pierde " .. C.BRAVE_FINE .. " fichas: " .. petName .. " murió estando a su cargo.", r.a)
        return
      end
    end
    checkCosmetics(S, T)
  elseif k == "N" then
    local e = S.elec
    local p = { name = r.name, key = r.key, a = r.a, t = T }
    if e and not e.done and (not e.first or T < e.first + C.NAME_VOTE_WINDOW) then addProposal(S, e, p, T)
    else addBank(S, p) end
  elseif k == "V" then
    local e = S.elec
    if e and not e.done and e.first and T < e.first + C.NAME_VOTE_WINDOW then
      local vc = e.vcount[r.a] or 0
      if vc < C.MAX_VOTES and not e.vetoed[r.key] then
        for _, p in ipairs(e.props) do
          if p.key == r.key then
            e.votes[r.key] = (e.votes[r.key] or 0) + 1
            e.vcount[r.a] = vc + 1
            break
          end
        end
      end
    end
  elseif k == "SC" then
    -- Dos oficiales pueden confirmar a la vez. Solo vale para la vida que vieron.
    if not S.guildView and r.rank and byOfficer(r) and S.stage > 0 and S.gen == r.gen and S.start == r.born then
      Sim.Die(S, T, "sacrificio", r.a)
    end
  elseif k == "X" then
    if byOfficer(r) then
      local e = S.elec
      if e and not e.done then e.vetoed[r.key] = true else S.bankVetoed[r.key] = true end
      album(S, T, "veto", whoS(r.a) .. " ha vetado el nombre " .. r.name .. ".")
    end
  elseif k == "E" then
    local epi = S.epi
    if epi and T < epi.deadline and not epi.authors[r.a] and #epi.props < 30 then
      epi.authors[r.a] = true
      epi.props[#epi.props + 1] = { id = r.id, a = r.a, text = r.text, t = T }
    end
  elseif k == "F" then
    local epi = S.epi
    if epi and T < epi.deadline and not epi.voted[r.a] then
      for _, p in ipairs(epi.props) do
        if p.id == r.target then
          epi.votes[p.id] = (epi.votes[p.id] or 0) + 1
          epi.voted[r.a] = true
          break
        end
      end
    end
  elseif k == "K" then
    if r.on then
      local last = S.carryLast[r.a]
      local ban = S.carryBan[r.a]
      if S.stage > 0 and not (S.carry[r.char] and S.carry[r.char] > T) and not (last and T < last + C.CARRY_COOLDOWN) and not (ban and T < ban) then
        S.carry[r.char] = T + C.CARRY_DURATION
        S.carryLast[r.a] = T
        persAdd(S, "mimosa", 25)
      end
    else
      S.carry[r.char] = nil
    end
  elseif k == "W" then
    S.cvotes[#S.cvotes + 1] = { t = T, a = r.a, key = r.key }
    computeEquipped(S, T)
  elseif k == "A" then
    if S.stage > 0 and not S.rescue and not S.exp and not S.boss then
      local tier = SD.ADVENTURES[r.tier]
      local dest = tier.dest[roll("dest" .. r.seed, #tier.dest)]
      local death, hurt = Sim.AdventureRisk(S, { tier = r.tier })
      S.exp = { id = r.id, seed = r.seed, a = r.a, t = T, tier = r.tier, dest = dest, state = "vote", death = death, hurt = hurt,
        yes = 1, no = 0, voters = { [r.a] = true }, votes = { [r.a] = true } }
      album(S, T, "exp_vote", whoS(r.a) .. " propone mandar a " .. pname(S) .. " a " .. dest ..
        " (aventura " .. tier.name .. "). ¡Votad en 3 min!")
    end
  elseif k == "B" then
    local x = S.exp
    if x and x.state == "vote" and x.id == r.target and T < x.t + C.EXP_VOTE_WINDOW and not x.voters[r.a] then
      x.voters[r.a] = true
      x.votes[r.a] = r.yes
      if r.yes then x.yes = x.yes + 1 else x.no = x.no + 1 end
    end
  elseif k == "O" then
    local x = S.exp
    local closeT = x and ((x.state == "away") and (x.back - C.BET_CLOSE) or (x.t + C.EXP_VOTE_WINDOW + SD.ADVENTURES[x.tier].dur - C.BET_CLOSE))
    if x and x.id == r.target and T < closeT and S.chips[r.a] >= r.bet then
      x.bets = x.bets or {}
      local odds = Sim.BetOdds(S, x)
      if not x.bets[r.a] and odds[r.outcome] then
        S.chips[r.a] = S.chips[r.a] - r.bet
        potAdd(S, r.bet)
        x.bets[r.a] = { o = r.outcome, amt = r.bet, mult = odds[r.outcome], t = T }
      end
    end
  elseif k == "WG" then
    -- intentos gastados (se envian uno a uno: cerrar el juego no devuelve intentos)
    if r.day == Sim.WordleDay(T) then
      local wt = S.wtry[r.day]
      if not wt then
        wt = {}
        S.wtry[r.day] = wt
        for k2 in pairs(S.wtry) do if k2 < r.day - 2 then S.wtry[k2] = nil end end  -- orden indiferente: borra por condicion
      end
      if r.n > (wt[r.a] or 0) then wt[r.a] = r.n end
    end
  elseif k == "WD" then
    -- resultado del Wowdle del dia (uno por jugador y dia)
    local used = S.wtry[r.day] and S.wtry[r.day][r.a] or 0
    if r.att > 0 and r.att <= used then r = setmetatable({ att = used + 1 }, { __index = r }) end
    if r.att > ns.WOWDLE_TRIES then r = setmetatable({ att = 0 }, { __index = r }) end
    if r.day == Sim.WordleDay(T) then
      local d = S.wdl[r.day]
      if not d then
        d = {}
        S.wdl[r.day] = d
        for k2 in pairs(S.wdl) do if k2 < r.day - 7 then S.wdl[k2] = nil end end  -- orden indiferente: borra por condicion
      end
      if d[r.a] == nil then
        d[r.a] = r.att
        local n = ns.WordleNumber(r.day)
        local ps = pstat(S, r.a)
        if r.att > 0 then
          if r.att == 1 then award(S, r.a, "alaprimera", T) end
          bump(S, r.a, "wdl", 1, T)
          ps.wst = (ps.wlast == r.day - 1) and ((ps.wst or 0) + 1) or 1
          ps.wlast = r.day
          statAch(S, r.a, "wst", T)
          local dl = S.dlog
          if dl and (not dl.wdl or r.att < dl.wdl.att) then dl.wdl = { a = r.a, att = r.att } end
          local win = ns.WOWDLE_CHIPS * (7 - r.att)
          credit(S, r.a, win)
          feed(S, T, whoS(r.a) .. " resuelve el Wowdle #" .. n .. " en " .. r.att .. "/" .. ns.WOWDLE_TRIES .. " (+" .. win .. " fichas).", r.a)
        else
          ps.wst, ps.wlast = 0, r.day
          feed(S, T, whoS(r.a) .. " no ha sacado el Wowdle #" .. n .. ".", r.a)
        end
      end
    end
  elseif k == "CL" or k == "CA" then
    -- ClueWoW: un caso al dia; cada pista cuesta fichas y acertar al culpable da el premio
    if r.day == Sim.WordleDay(T) then
      local cu = S.clu[r.day]
      if not cu then
        cu = { n = {}, acc = {}, res = {} }
        S.clu[r.day] = cu
        for k2 in pairs(S.clu) do if k2 < r.day - 7 then S.clu[k2] = nil end end  -- orden indiferente: borra por condicion
      end
      local P = pkey(S, r.a)
      if cu.acc[P] == nil then
        if k == "CL" then
          wallet(S, P)
          local n = cu.n[P] or 0
          if n < ns.CLUE_MAX and (S.chips[P] or 0) >= ns.CLUE_COST then
            S.chips[P] = S.chips[P] - ns.CLUE_COST
            cu.n[P] = n + 1
          end
        else
          local case = ns.ClueCase(S, r.day)
          cu.acc[P] = r.idx
          local ok = (r.idx == case.cul)
          cu.res[P] = ok
          if ok then
            bump(S, P, "clw", 1, T)
            if (cu.n[P] or 0) == 0 then award(S, P, "sinpistas", T) end
            credit(S, P, ns.CLUE_PRIZE)
            feed(S, T, whoS(P) .. " ha resuelto el ClueWoW de hoy con " .. (cu.n[P] or 0) .. " pistas (+" .. ns.CLUE_PRIZE .. " fichas).", P)
          else
            feed(S, T, whoS(P) .. " ha acusado a la persona equivocada en el ClueWoW de hoy.", P)
          end
        end
      end
    end
  elseif k == "GD" then
    -- resultado del Grindr del dia (uno por jugador y dia)
    if r.day == Sim.WordleDay(T) then
      local d = S.grd[r.day]
      if not d then
        d = {}
        S.grd[r.day] = d
        for k2 in pairs(S.grd) do if k2 < r.day - 7 then S.grd[k2] = nil end end  -- orden indiferente: borra por condicion
      end
      if d[r.a] == nil then
        d[r.a] = r.score
        bump(S, r.a, "grd", 1, T)
        if r.score >= ns.GRINDR_N then award(S, r.a, "ojoclinico", T) end
        local win = ns.GrindrChips(r.score)
        if win > 0 then credit(S, r.a, win) end
        feed(S, T, whoS(r.a) .. " ha sacado " .. r.score .. "/" .. ns.GRINDR_N .. " en el Grindr (+" .. win .. " fichas).", r.a)
      end
    end
  elseif k == "CR" then
    persAdd(S, "ludopata", 4)
    if S.dlog then S.dlog.cas = (S.dlog.cas or 0) + 1 end
    local busy = false
    for _, g in pairs(S.crashes) do if g.a == r.a then busy = true end end  -- orden indiferente: solo comprueba
    if not busy and S.chips[r.a] >= r.bet then
      S.chips[r.a] = S.chips[r.a] - r.bet
      potAdd(S, r.bet)
      -- antes era ns.Rand("crash"..seed): formula publica y facil de rehacer. Ahora con sal y mas vueltas.
      local u = ns.Rand(C.CASINO_SALT .. "cr:" .. r.seed .. ":" .. r.bet .. ":" .. r.a, 10000, 3) - 1
      local cp = floor(C.CRASH_EDGE * 10000 / (10000 - u))
      if cp > CRASH[C.CRASH_MAX_T] then cp = CRASH[C.CRASH_MAX_T] end
      local ct = 0
      while ct < C.CRASH_MAX_T and CRASH[ct] < cp do ct = ct + 1 end
      S.crashes[r.id] = { id = r.id, a = r.a, bet = r.bet, t = T, cp = cp, ct = ct, state = "fly" }
      if r.auto then
        -- primer segundo en que el multiplicador llega al objetivo; si es antes de explotar, se retira ahi con el objetivo exacto
        local at = 0
        while at < C.CRASH_MAX_T and CRASH[at] < r.auto do at = at + 1 end
        S.crashes[r.id].auto, S.crashes[r.id].at = r.auto, at
      end
      if ct == 0 then crashEnd(S, r.id, T, "boom") end
    end
  elseif k == "GM" and r.t >= C.GEM_INF_T then
    -- tablero infinito: cada jugador tiene el suyo aqui; el registro trae los movimientos desde el ultimo envio
    S.gems = S.gems or {}
    local gs = S.gems[r.a]
    if not gs then gs = Sim.GemNew(r.nz, true); gs.carry, gs.pts = 0, 0; S.gems[r.a] = gs end
    local gained = 0
    for k2 = 1, #r.moves - 2, 3 do
      local i = tonumber(string.sub(r.moves, k2, k2 + 1))
      if i then
        local ok, pts = Sim.GemMove(gs, i + 1, string.sub(r.moves, k2 + 2, k2 + 2))
        if ok then gained = gained + pts end
      end
    end
    gs.last, gs.combo, gs.shuffled = nil, nil, nil
    local day = Sim.DayIndex(T)
    local gc = S.gemc
    if not gc or gc.d ~= day then gc = { d = day, u = {}, best = 0 }; S.gemc = gc end
    gc.p = gc.p or {}
    gc.p[r.a] = (gc.p[r.a] or 0) + gained
    local tot = gs.carry + gained
    local chips = floor(tot / C.GEM_PTS)
    gs.carry = tot - chips * C.GEM_PTS
    local used = gc.u[r.a] or 0
    if used + chips > C.GEM_DAY_CAP then chips = max(0, C.GEM_DAY_CAP - used) end
    gc.u[r.a] = used + chips
    if chips > 0 then credit(S, r.a, chips) end
    local ps = pstat(S, r.a)
    ps.gpts = (ps.gpts or 0) + gained
    gs.pts = gs.pts + gained
    if gc.p[r.a] > gc.best then gc.best, gc.top = gc.p[r.a], r.a end
  elseif k == "GM" then
    -- partidas de 20 movimientos (version 1.20.0)
    local score = Sim.GemScore(r.nz, r.moves)
    local day = Sim.DayIndex(T)
    local gc = S.gemc
    if not gc or gc.d ~= day then gc = { d = day, u = {}, best = 0 }; S.gemc = gc end
    local chips = Sim.GemChips(score)
    local used = gc.u[r.a] or 0
    if used + chips > C.GEM_DAY_CAP then chips = max(0, C.GEM_DAY_CAP - used) end
    gc.u[r.a] = used + chips
    if chips > 0 then credit(S, r.a, chips) end
    local ps = pstat(S, r.a)
    ps.gms = (ps.gms or 0) + 1
    if score > (ps.gmax or 0) then ps.gmax = score end
    local log = S.gemLog
    log[#log + 1] = { id = r.id, a = r.a, t = T, score = score, chips = chips }
    while #log > 20 do table.remove(log, 1) end
    if score > gc.best then
      gc.best, gc.top = score, r.a
      if score >= 2000 then feed(S, T, whoS(r.a) .. " hace " .. score .. " puntos en las gemas: el mejor del día.", r.a) end
    end
  elseif k == "RN" then
    S.runbuf = S.runbuf or {}
    local day = Sim.DayIndex(T)
    local bkey = r.a .. ":" .. r.rseed
    local buf = S.runbuf[bkey]
    if not buf then
      -- poda: fuera los buffers de hace mas de 2 dias (esos registros ya estan compactados)
      for k2, b2 in pairs(S.runbuf) do if (b2.day or day) < day - 2 then S.runbuf[k2] = nil end end  -- orden indiferente: borra por condicion
      buf = { tot = r.rtot, parts = {}, n = 0, day = day }; S.runbuf[bkey] = buf
    end
    if not buf.done and not buf.parts[r.ridx] and r.rtot == buf.tot then
      buf.parts[r.ridx] = r.chunk
      buf.n = buf.n + 1
      if buf.n >= buf.tot then
        buf.done = true
        local moves = table.concat(buf.parts)
        buf.parts = nil
        local score = Sim.RunScore(r.rseed, moves)
        local day = Sim.DayIndex(T)
        local rc = S.runc
        if not rc or rc.d ~= day then rc = { d = day, u = {}, best = 0 }; S.runc = rc end
        local chips = Sim.RunChips(score)
        local used = rc.u[r.a] or 0
        if used + chips > C.RUN_DAY_CAP then chips = max(0, C.RUN_DAY_CAP - used) end
        rc.u[r.a] = used + chips
        if chips > 0 then credit(S, r.a, chips) end
        local ps = pstat(S, r.a)
        ps.rms = (ps.rms or 0) + 1
        if score > (ps.rmax or 0) then ps.rmax = score end
        local log = S.runLog
        log[#log + 1] = { id = r.id, a = r.a, t = T, score = score, chips = chips }
        while #log > 20 do table.remove(log, 1) end
        if score > rc.best then
          rc.best, rc.top = score, r.a
          if score >= 1000 then feed(S, T, whoS(r.a) .. " llega a " .. score .. " puntos huyendo de Hogger: el mejor del día.", r.a) end
        end
      end
    end
  elseif k == "BJ" then
    persAdd(S, "ludopata", 4)
    if S.dlog then S.dlog.cas = (S.dlog.cas or 0) + 1 end
    local busy = false
    for _, g in pairs(S.bjs) do if g.a == r.a then busy = true end end  -- orden indiferente: solo comprueba
    if not busy and (S.chips[r.a] or 0) >= r.bet then
      S.chips[r.a] = S.chips[r.a] - r.bet
      potAdd(S, r.bet)
      S.bjs[r.id] = { id = r.id, a = r.a, bet = r.bet, t = T, seed = r.seed }
      local res = Sim.BJPlay(r.seed, "", false)
      if res.done then bjEnd(S, r.id, T, "") end
    end
  elseif k == "BK" then
    local g = S.bjs[r.target]
    if g and g.a == r.a and T < g.t + C.BJ_IDLE then bjEnd(S, g.id, T, r.acts) end
  elseif k == "CO" then
    local g = S.crashes[r.target]
    if g and g.a == r.a and g.state == "fly" then
      local dt = T - g.t
      if dt < g.ct then crashEnd(S, g.id, T, "cash", CRASH[dt]) end
    end
  elseif k == "G" then
    playGame(S, r)
  elseif k == "H" then
    local target = pkey(S, r.target)
    local dup = false
    for _, id2 in ipairs(sortedKeys(S.duels)) do
      local d2 = S.duels[id2]
      if d2.state == "pending" and d2.a == r.a and d2.b == target then dup = true end
    end
    if target ~= r.a and not dup and S.chips[r.a] >= r.bet then
      S.duels[r.id] = { id = r.id, seed = r.seed, a = r.a, b = target, bet = r.bet, t = T, state = "pending", rolls = {} }
      feed(S, T, whoS(r.a) .. " reta a " .. whoS(target) .. " a un deathroll por " .. r.bet .. " fichas.", r.a, target)
    end
  elseif k == "HC" then
    local d = S.duels[r.target]
    if d and d.state == "pending" and d.a == r.a then
      S.duels[r.target] = nil
      feed(S, T, whoS(r.a) .. " retira su reto a " .. whoS(d.b) .. ".", r.a, d.b)
    end
  elseif k == "J" then
    local d = S.duels[r.target]
    if d and d.state == "pending" and ns.SamePlayer(d.b, r.a) and not ns.SamePlayer(r.a, d.a) and T < d.t + C.DR_ACCEPT
      and (S.chips[d.a] or 0) >= d.bet and S.chips[r.a] >= d.bet then
      S.chips[d.a] = S.chips[d.a] - d.bet
      S.chips[r.a] = S.chips[r.a] - d.bet
      d.b = r.a -- nombre exacto de quien acepta
      d.seed = (d.seed or d.id) .. "/" .. r.seed -- la semilla del duelo mezcla la de los dos
      d.state, d.accepted, d.cur, d.turn, d.last = "playing", true, C.DR_START, d.a, T
    end
  elseif k == "L" then
    local d = S.duels[r.target]
    if d and d.state == "playing" and d.turn == r.a and T < d.last + C.DR_IDLE then
      Sim.DuelRoll(S, d, r.a, T, "dr" .. r.seed .. ":" .. d.id, false)
    end
  elseif k == "BS" then
    local def = SD.BOSSES[r.boss]
    if (not def.event or Sim.EventActive(S, T, def.event)) and S.stage >= def.minStage and not S.rescue and not S.exp and not S.boss and S.bossDay ~= Sim.DayIndex(T) then
      S.boss = { id = r.id, seed = r.seed, a = r.a, key = r.boss, t = T, state = "vote", yes = 1, no = 0,
        voters = { [r.a] = true }, part = {} }
      album(S, T, "boss_vote", whoS(r.a) .. " quiere que " .. pname(S) .. " luche contra " .. def.name .. " (" .. def.diff .. "). ¡Votad en 2 min!")
    end
  elseif k == "BV" then
    local b = S.boss
    if b and b.state == "vote" and b.id == r.target and T < b.t + C.BOSS_VOTE and not b.voters[r.a] then
      b.voters[r.a] = true
      if r.yes then b.yes = b.yes + 1 else b.no = b.no + 1 end
    end
  elseif k == "BA" then
    local b = S.boss
    if b and b.state == "fight" and b.id == r.target and T >= b.start and T < b.start + b.turn * C.BOSS_TURN
      and T >= b.start + (b.turn - 1) * C.BOSS_TURN and not b.acts[r.a] then
      b.acts[r.a] = r.act
      b.part[r.a] = true
      evJoin(S, r.a, T)
    end
  elseif k == "TE" then
    local w = Sim.WeekIndex(T)
    local t = S.tour
    if not t or t.week ~= w then
      if T < Sim.WeekStart(w) + C.TOUR_DRAW then
        t = { week = w, players = {}, inscr = {}, pot = 0, state = "signup" }
        S.tour = t
        album(S, T, "tour_open", "¡Abierto el torneo de deathroll de esta semana! Apúntate (" .. C.TOUR_FEE .. " fichas) hasta el miércoles.")
      else
        t = nil
      end
    end
    if t and t.state == "signup" and not t.inscr[r.a] and #t.players < C.TOUR_MAX and S.chips[r.a] >= C.TOUR_FEE then
      S.chips[r.a] = S.chips[r.a] - C.TOUR_FEE
      t.inscr[r.a] = true
      t.seed = tostring(ns.Hash((t.seed or "") .. r.seed))
      t.players[#t.players + 1] = r.a
      t.pot = t.pot + C.TOUR_FEE
      persAdd(S, "ludopata", 8)
      feed(S, T, whoS(r.a) .. " se apunta al torneo de deathroll (bote: " .. t.pot .. " fichas).", r.a)
    end
  elseif k == "TJ" then
    local t = S.tour
    if t and t.state == "running" then
      local m, rr = tourFind(t, r.target)
      if m and rr == t.open and not m.w and m.b and (m.a == r.a or m.b == r.a) and T >= Sim.TourRoundStart(t, rr) and T < Sim.TourRoundEnd(t, rr) then
        m.ready[r.a] = true
        if m.ready[m.a] and m.ready[m.b] and not S.duels[m.id] then
          S.duels[m.id] = { id = m.id, a = m.a, b = m.b, bet = 0, t = T, state = "playing", accepted = true,
            cur = C.DR_START, turn = m.a, last = T, rolls = {}, tour = true, seed = (t.seed or "") .. m.id }
          persAdd(S, "ludopata", 4)
        end
      end
    end
  elseif k == "Z" then
    if byOfficer(r) then
      S.prize = r.text
      album(S, T, "prize", "Premio del casino de esta semana: " .. r.text .. " (lo pone " .. whoS(r.a) .. "). ¡Gana quien tenga más fichas el domingo por la noche!")
    end
  elseif k == "ZQ" then
    if byOfficer(r) and r.week and r.week > 0 then
      -- premio de una semana ya terminada que aun no se ha entregado (p. ej. se quito justo despues del cierre)
      for _, se in ipairs(S.seasons or {}) do
        if se.week == r.week and se.prize and not se.delivered then
          album(S, T, "prize", "El premio de la semana del casino ya terminada (" .. se.prize .. ") lo ha retirado " .. whoS(r.a) .. ".")
          se.prize = nil
        end
      end
    elseif byOfficer(r) and S.prize then
      album(S, T, "prize", "El premio del casino de esta semana (" .. S.prize .. ") lo ha retirado " .. whoS(r.a) .. ".")
      S.prize = nil
    end
  elseif k == "RL" then
    if byOfficer(r) and (S.raidLock and true or false) ~= r.on then
      S.raidLock = r.on or nil
      if S.guildView then return end
      feed(S, T, whoS(r.a) .. (r.on and " ha cerrado el addon para la banda: no se podrá abrir en banda (los oficiales sí)." or " ha vuelto a permitir abrir el addon en banda."), r.a)
    end
  elseif k == "U" then
    if byOfficer(r) then
      for _, se in ipairs(S.seasons) do
        if se.week == r.week then se.delivered = true; se.deliveredBy = r.a end
      end
    end
  elseif k == "PF" then
    S.prof[r.char] = (r.prof ~= "") and { s = r.prof, t = T } or nil
  elseif k == "RC" then
    S.rcbuf = S.rcbuf or {}
    local day = Sim.DayIndex(T)
    local bkey = r.char .. ":" .. r.pcode .. ":" .. r.t
    local buf = S.rcbuf[bkey]
    if not buf then
      -- poda: fuera los buffers de hace mas de 2 dias
      for k2, b2 in pairs(S.rcbuf) do if (b2.day or day) < day - 2 then S.rcbuf[k2] = nil end end  -- orden indiferente: borra por condicion
      buf = { tot = r.rtot, parts = {}, n = 0, day = day }; S.rcbuf[bkey] = buf
    end
    if not buf.done and not buf.parts[r.ridx] and r.rtot == buf.tot then
      buf.parts[r.ridx] = r.chunk
      buf.n = buf.n + 1
      if buf.n >= buf.tot then
        buf.done = true
        local str = table.concat(buf.parts)
        buf.parts = nil
        S.rcp[r.char] = S.rcp[r.char] or {}
        local cur = S.rcp[r.char][r.pcode]
        if not cur or T >= cur.t then S.rcp[r.char][r.pcode] = { s = str, t = T } end
      end
    end
  elseif k == "BL" then
    local mine = S.bis[r.char]
    if not mine then mine = {}; S.bis[r.char] = mine end
    local sp = mine[tostring(r.spec)]
    if not sp then sp = {}; mine[tostring(r.spec)] = sp end
    sp["s" .. r.slot] = (r.item > 0) and r.item or nil
  elseif k == "EQ" then
    S.gear[r.char] = { s = r.gear, t = T }
  elseif k == "EE" then
    S.gearX[r.char] = { s = r.gear, t = T }
  elseif k == "LS" then
    local rl = S.raidLoot[tostring(r.inst)]
    if not rl then rl = { name = r.name, items = {} }; S.raidLoot[tostring(r.inst)] = rl end
    if r.name ~= "" then rl.name = r.name end
    for _, id in ipairs(r.items) do rl.items[tostring(id)] = true end
  elseif k == "SR" then
    -- solo vale en su semana y antes de que se bloqueen las reservas de esa banda esa semana
    local key = r.inst .. ":" .. r.week
    local lock = S.srLock[key]
    if r.week == Sim.LootWeek(T) and not (lock and T >= lock) then
      local wk = S.sr[key]
      if not wk then wk = {}; S.sr[key] = wk end
      local list = {}
      if r.i1 > 0 then list[#list + 1] = r.i1 end
      if r.i2 > 0 then list[#list + 1] = r.i2 end
      wk[r.char] = (#list > 0) and list or nil
    end
  elseif k == "SK" then
    if byOfficer(r) then S.srLock[r.inst .. ":" .. r.week] = r.on and T or nil end
  elseif k == "LA" then
    if byOfficer(r) then
      -- El maestro saliente y el entrante pueden confirmar la misma entrega.
      if r.delivery then
        -- Mantener tambien la marca tras Deshacer, para que una confirmacion
        -- tardia no vuelva a cobrar una entrega anulada.
        S.deliveryKeys = S.deliveryKeys or {}
        for _, key in ipairs(S.deliveryKeys) do
          if key == r.delivery then return end
        end
        table.insert(S.deliveryKeys, r.delivery)
        if #S.deliveryKeys > 600 then table.remove(S.deliveryKeys, 1) end
      end
      local a = { id = r.id, inst = r.inst, item = r.item, who = r.target, kind = r.kind, t = T, by = r.char }
      a.period = S.plusPeriod
      local bucket = plusBucket(S,awardRaid(a))
      a.raidPeriod=bucket.period
      S.awards[#S.awards + 1] = a
      if r.kind == "ms" then changePlus(S,bucket,r.target,1) end
      while #S.awards > 600 do table.remove(S.awards, 1) end
    end
  elseif k == "LX" then
    if byOfficer(r) then
      for i = #S.awards, 1, -1 do
        local a = S.awards[i]
        if a.id == r.ref then
          local b=plusBucket(S,awardRaid(a))
          if a.kind=="ms" and a.period==S.plusPeriod and a.raidPeriod==b.period and a.t>=(S.plusReset or 0) then
            changePlus(S,b,a.who,-1)
          end
          table.remove(S.awards, i)
          break
        end
      end
    end
  elseif k == "PZ" then
    if byOfficer(r) then
      if r.inst then
        local b=plusBucket(S,r.inst)
        for who,n in pairs(b.counts) do changePlus(S,b,who,-n) end -- orden indiferente: vaciar por personaje
        b.period=r.id
      else
        S.plus,S.plusReset,S.plusPeriod,S.raidPlus={},T,r.id,{}
      end
    end
  elseif k == "PA" then
    if byOfficer(r) then
      local b=plusBucket(S,r.inst)
      -- Un descuento histórico sin origen no permite elegir qué raid lo pagó.
      if not r.inst and r.delta<0 and (b.counts[r.target] or 0)<-r.delta then
        local total=S.plus[r.target] or 0
        for _,bucket in pairs(S.raidPlus) do -- orden indiferente: consolidar un único saldo
          bucket.counts[r.target]=nil
        end
        b.counts[r.target]=total
      end
      changePlus(S,b,r.target,r.delta)
    end
  elseif k == "RO" or (k == "RX" and byOfficer(r)) then
    -- RX: lo hace un oficial para otro personaje (quitar a quien se fue de la guild, cambiarle el rol, apuntarlo)
    local ch = (k == "RX") and r.target or r.char
    local owner = (k == "RX") and pkey(S, ch) or r.a
    if r.remove then
      S.roster[ch] = nil
    elseif not ns.ClassCanRole(r.class, r.role) then
      -- un mago no puede ser tanque: se ignora
    else
      S.roster[ch] = { role = r.role, main = r.main, class = r.class, lvl = r.lvl, t = T }
      if r.main then
        -- un solo main por jugador: los demas personajes de su cuenta pasan a alter
        for _, c in ipairs(sortedKeys(S.roster)) do
          if c ~= ch and pkey(S, c) == owner then S.roster[c].main = false end
        end
      end
    end
  elseif k == "EV" then
    Sim.ApplyEvent(S, r, T)
  elseif k == "GB" then
    if byOfficer(r) then
      S.gbday = { m = r.m, d = r.d }
      album(S, T, "event", "El cumpleaños de la guild será el " .. r.d .. "/" .. r.m .. ". ¡Habrá fiesta!")
    end
  elseif k == "Y" then
    if byOfficer(r) then
      S.phrases[#S.phrases + 1] = r.text
      while #S.phrases > C.PHRASES_MAX do table.remove(S.phrases, 1) end
    end
  end
  if not S.guildView then checkStage(S, T) end
end

---------------------------------------------------------------------------
-- API publica
---------------------------------------------------------------------------
-- semana de botin: empieza el miercoles a las 04:00 UTC (reinicio de bandas en Europa)
local LOOT_EPOCH = 1796184000 -- miercoles 02/12/2026 04:00 UTC
function Sim.LootWeek(t) return floor(((t or 0) - LOOT_EPOCH) / 604800) + 1000 end
function Sim.LootWeekStart(w) return LOOT_EPOCH + (w - 1000) * 604800 end

function Sim.NewState(t0)
  local S = {
    t = t0, gen = 0, day = Sim.DayIndex(t0),
    album = {}, cemetery = {}, bank = {}, bankVetoed = {}, deadNames = {}, phrases = {},
    week = {}, today = {}, pets = {}, cvotes = {}, consumed = 0,
  }
  Sim.Upgrade(S)
  Sim.NewGen(S, t0)
  return S
end

-- rellena campos nuevos en estados guardados por versiones anteriores
function Sim.Upgrade(S)
  S.chips = S.chips or {}
  S.paid = S.paid or {}
  S.duels = S.duels or {}
  S.duelLog = S.duelLog or {}
  S.games = S.games or {}
  S.feed = S.feed or {}
  S.expLog = S.expLog or {}
  S.seasons = S.seasons or {}
  S.carryLast = S.carryLast or {}
  S.carryBan = S.carryBan or {}
  S.names = S.names or {}
  S.acct = S.acct or {}
  S.mainChar = S.mainChar or {}
  S.nick = S.nick or {}
  S.nickT = S.nickT or {}
  S.crashes = S.crashes or {}
  S.bjs = S.bjs or {}
  S.bjLog = S.bjLog or {}
  S.gemLog = S.gemLog or {}
  S.runLog = S.runLog or {}
  S.crashLog = S.crashLog or {}
  S.luck = S.luck or {}
  S.wdl = S.wdl or {}
  S.wtry = S.wtry or {}
  S.grd = S.grd or {}
  S.clu = S.clu or {}
  S.seen = S.seen or {}
  S.ps = S.ps or {}
  S.ach = S.ach or {}
  S.diary = S.diary or {}
  S.bossLog = S.bossLog or {}
  S.bossWins = S.bossWins or {}
  S.tourLog = S.tourLog or {}
  S.evUnlocked = S.evUnlocked or {}
  S.roster = S.roster or {}
  S.raidLoot = S.raidLoot or {} -- [instancia] = { name, items = { [id] = true } } (botin visto en esa banda)
  S.sr = S.sr or {}             -- ["instancia:semana"] = { [personaje] = { id, id } } (reservas)
  S.srLock = S.srLock or {}     -- ["instancia:semana"] = hora del bloqueo
  S.awards = S.awards or {}     -- adjudicaciones { id, inst, item, who, kind, t, by }
  S.plus = S.plus or {} -- total de compatibilidad. Nunca decide tiradas.
  migratePlus(S)
  S.prof = S.prof or {}
  S.gearX = S.gearX or {}       -- [personaje] = { s = "ench.sufijo.bonus,..." } (lo que el EQ no lleva, 1.86.4)
  S.rcp = S.rcp or {}
  S.bis = S.bis or {}
  S.gear = S.gear or {}
  S.evLog = S.evLog or {}
  S.letters = S.letters or {}
  S.uvas = S.uvas or {}
  if not S.dlog then S.dlog = { q = 0, fi = 0, deaths = {}, ev = {}, exp = {}, achs = {}, boss = {} } end
  S.dlog.boss = S.dlog.boss or {}
  S.dlog.letters = S.dlog.letters or {}
  if not S.casinoWeek then S.casinoWeek = Sim.WeekIndex(S.t) end
  return S
end

function Sim.UpdateStatus(S)
  local st
  if S.stage == 0 then st = "huevo"
  elseif S.rescue then st = "agonizando"
  elseif S.exp and S.exp.state == "away" then st = "aventura"
  elseif S.boss and S.boss.state == "fight" then st = "luchando"
  elseif S.H <= 0 and S.zeroSince and S.t - S.zeroSince >= C.SICK_AFTER then st = "enferma"
  elseif S.H < 20 or S.F < 20 or S.A < 20 then st = "descuidada"
  elseif S.H < 40 then st = "hambrienta"
  elseif S.F < 40 then st = "aburrida"
  elseif S.H > 70 and S.F > 70 and S.A > 70 then st = "euforica"
  else st = "contenta" end
  S.status = st
end

-- recs: lista ordenada con Sim.Less, todos con t >= S.t (o casi)
-- Run = RunPart (aplicar registros) + Finish (avanzar hasta ahora). Separadas para poder seguir
-- aplicando registros nuevos sobre un estado ya calculado (Recompute incremental): hacer
-- RunPart(a) + RunPart(b) + Finish da exactamente lo mismo que RunPart(a+b) + Finish.
function Sim.RunPart(S, recs)
  Sim.Upgrade(S)
  CUR = S
  for _, r in ipairs(recs) do
    if r.t > S.t then stepTo(S, r.t) end
    Sim.Apply(S, r)
  end
  return S
end
function Sim.Finish(S, untilT)
  CUR = S
  if untilT > S.t then stepTo(S, untilT) end
  ensureCap(S, S.t)
  Sim.UpdateStatus(S)
  return S
end
function Sim.Run(S, recs, untilT)
  Sim.RunPart(S, recs)
  return Sim.Finish(S, untilT)
end
