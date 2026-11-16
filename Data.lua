-- Mascota de Guild - datos y constantes
local ADDON, ns = ...

ns.VERSION = "1.8.0"
ns.PROTO = 10
ns.PREFIX = "MascotaGuild" -- maximo 16 caracteres

local HOUR, DAY = 3600, 86400

ns.C = {
  HOUR = HOUR, DAY = DAY,
  STEP = 600,                     -- resolucion de la simulacion (10 min)

  -- XP necesaria para cada fase
  HATCH_XP = 150, JOVEN_XP = 2000, ADULTA_XP = 8000, LEGEND_XP = 25000,

  -- horas que tarda cada barra en vaciarse de 100 a 0
  H_EMPTY_HOURS = 12, F_EMPTY_HOURS = 36, A_EMPTY_HOURS = 96,
  TRAUMA_MULT = 1.15,             -- si la anterior murio de hambre, esta tiene mas hambre

  -- salud
  SICK_AFTER = 12 * HOUR,         -- hambre a 0 durante 12 h -> enferma
  AGONY_AFTER = 24 * HOUR,        -- hambre a 0 durante 24 h -> agoniza (rescate)
  RESCUE_WINDOW = 12 * HOUR,      -- tiempo para completar el rescate
  OLD_AGE = 60 * DAY,             -- dias que vive tras ser legendaria

  -- votaciones
  NAME_VOTE_WINDOW = 10 * 60,     -- la votacion dura 10 min desde el primer nombre sugerido
  NO_NAME_DEFAULT = 48 * HOUR,    -- si nadie propone nada en 48 h, nombre al azar
  EPITAPH_WINDOW = 24 * HOUR,
  MAX_PROPOSALS = 2, MAX_VOTES = 3, MAX_CANDIDATES = 30, BANK_MAX = 40,

  PETS_PER_DAY = 5,               -- caricias que cuentan por personaje y dia
  CARRY_DURATION = 1 * HOUR,      -- modo valiente: dura como maximo 1 h
  CARRY_COOLDOWN = 4 * HOUR,      -- y cada jugador solo puede llevarsela una vez cada 4 h
  BRAVE_DEATH_PCT = 10,
  BDAY_EVERY = 30 * DAY,
  CAPRICHO_WINDOW = 12 * HOUR,

  SNAP_LAG_DAYS = 2,              -- los datos de hace mas de 2 dias se compactan
  ALBUM_MAX = 40, CEMETERY_MAX = 100, PHRASES_MAX = 30,

  -- aventuras
  EXP_VOTE_WINDOW = 180,          -- 3 min para votar si se manda
  EXP_MIN_YES = 2,                -- hacen falta al menos 2 "si" (contando quien propone) y mas si que no

  -- casino (fichas virtuales)
  CHIPS_START = 100,              -- fichas al empezar
  CHIPS_DAILY = 20,               -- paga diaria al jugar ese dia
  WEEK = 7 * DAY,                 -- temporada del casino: una semana
  -- la semana acaba el domingo a medianoche, hora de España en invierno (23:00 UTC).
  -- El 1/1/1970 fue jueves: +4 dias para empezar en lunes, -1 h por la zona horaria.
  WEEK_OFFSET = 4 * DAY - HOUR,
  CHIPS_PER_XP = 5,               -- 1 ficha por cada 5 XP que das a la mascota
  MAX_BET = 1000,
  CAP_CHIPS = 15,                 -- fichas a cada jugador que ayuda a cumplir un capricho
  RESCUE_CHIPS = 40,              -- fichas a cada jugador que ayuda en un rescate
  BET_CLOSE = 60,                 -- las apuestas a la aventura cierran 1 min antes de que vuelva
  DR_START = 1000,
  CRASH_GROWTH = 108,             -- crash: el multiplicador sube un 8% cada segundo
  CRASH_MAX_T = 60,               -- como mucho 60 s (~x100)
  CRASH_EDGE = 96,                -- la banca se queda de media un 4%                -- el deathroll empieza en 1-1000
  DR_ACCEPT = 300,                -- 5 min para aceptar un reto
  DR_IDLE = 600,                  -- 10 min sin tirar = se anula y se devuelven las fichas

  FLUSH_EVERY = 300,              -- envia tus aportaciones cada 5 min
  SUMMARY_EVERY = 600,
}

-- orden fijo de contadores (importante para que todos calculen igual)
ns.KEYS = { "q", "l", "fi", "z", "b", "g", "p" }

ns.XP = { q = 5, l = 25, fi = 2, z = 8, b = 15, g = 3, p = 1 }

-- efecto de cada aportacion en las barras (H hambre, F felicidad, A aventura)
ns.BAR = {
  q  = { H = 6 },
  fi = { H = 4 },
  l  = { F = 12 },
  g  = { F = 3 },
  p  = { F = 4 },
  z  = { A = 10 },
  b  = { A = 8, F = 2 },
}

ns.STAGES = { [0] = "Huevo", "Cría", "Joven", "Adulta", "Legendaria" }

-- iconos por ID de objeto (el cliente resuelve el icono)
ns.STAGE_ICON = { [0] = 6889, 8499, 8498, 10822, 18422 }

ns.BRANCHES = {
  exploradora = { name = "exploradora", desc = "La guild hace muchas misiones y explora.", icon = 6948 },
  guerrera    = { name = "guerrera", desc = "La guild no para de matar jefes.", icon = 19019 },
  pescadora   = { name = "pescadora", desc = "La guild vive con la caña en la mano.", icon = 6256 },
  espectral   = { name = "espectral", desc = "La guild muere... muchísimo.", icon = 6265 },
}

ns.CAUSES = {
  hambre = "murió de hambre",
  aventura = "no volvió de una aventura",
  valiente = "cayó en combate",
  vejez = "murió de vieja, rodeada de su guild",
}

-- caprichos: dos al dia (uno cada 12 h)
ns.CAPRICHOS = {
  { k = "fi", n = 5,  txt = "¡Quiero pescado fresco! Pescad 5 veces." },
  { k = "q",  n = 15, txt = "Contadme historias: entregad 15 misiones." },
  { k = "z",  n = 3,  txt = "Quiero ver mundo: descubrid 3 lugares nuevos." },
  { k = "b",  n = 3,  txt = "¡Quiero ver jefes caer! Matad 3 jefes." },
  { k = "g",  n = 6,  txt = "Jugad juntos: 1 hora en grupo con gente de la guild." },
  { k = "l",  n = 2,  txt = "¡Subid 2 niveles entre todos!" },
  { k = "p",  n = 10, txt = "Quiero mimos: 10 caricias." },
}

-- misiones de rescate cuando agoniza
ns.RESCUES = {
  { goal = { q = 10, fi = 5 }, txt = "entregad 10 misiones y pescad 5 veces" },
  { goal = { q = 15 },         txt = "entregad 15 misiones" },
  { goal = { fi = 10 },        txt = "pescad 10 veces" },
  { goal = { b = 3 },          txt = "matad 3 jefes" },
  { goal = { z = 3, q = 5 },   txt = "descubrid 3 lugares y entregad 5 misiones" },
  { goal = { l = 2, q = 5 },   txt = "subid 2 niveles y entregad 5 misiones" },
}

ns.COSMETIC_ORDER = { "fiesta", "bufanda", "gafas", "alas", "parche", "sabana", "mochila", "casco", "corona" }
ns.COSMETICS = {
  fiesta  = { name = "Sombrero de fiesta",   how = "Cumplir el primer mes",        test = function(S) return S.bdays >= 1 end },
  bufanda = { name = "Bufanda de lana",      how = "500 misiones entregadas",      test = function(S) return S.cnt.q >= 500 end },
  gafas   = { name = "Gafas de bucear",      how = "150 capturas de pesca",        test = function(S) return S.cnt.fi >= 150 end },
  alas    = { name = "Alas de murciélago",   how = "50 jefes derrotados",          test = function(S) return S.cnt.b >= 50 end },
  parche  = { name = "Parche pirata",        how = "Sobrevivir a un rescate",      test = function(S) return S.scars >= 1 end },
  sabana  = { name = "Sábana de fantasma",   how = "50 muertes de la guild",       test = function(S) return S.cnt.d >= 50 end },
  mochila = { name = "Mochila de explorador", how = "60 lugares descubiertos",     test = function(S) return S.cnt.z >= 60 end },
  casco   = { name = "Casco abollado",       how = "Volver viva de una aventura peligrosa", test = function(S) return (S.cnt.exph or 0) >= 1 end },
  corona  = { name = "Corona",               how = "Llegar a legendaria",          test = function(S) return S.stage >= 4 end },
}

ns.DEFAULT_NAMES = { "Murlocín", "Pelusa", "Grrgl", "Bigotes", "Chispa", "Garbanzo", "Pancho", "Mordisquitos", "Trufa", "Fideo" }

-- frases segun el estado de animo (%s = nombre de la mascota)
ns.PHRASES = {
  huevo      = { "*el huevo se mueve un poquito*", "*toc, toc*", "*el huevo está calentito*", "*se oye un pío muy flojito*" },
  contenta   = { "¡Qué bien se está en esta guild!", "*mueve la cola*", "¿Vamos de aventura?", "Hoy es un buen día.", "*ronronea*" },
  euforica   = { "¡¡SOY LA MASCOTA MÁS FELIZ DE AZEROTH!!", "*da vueltas de alegría*", "¡Os quiero a todos!" },
  hambrienta = { "Tengo hambre... ¿alguna misión?", "Huele a pescado... ¿no?", "*le suenan las tripas*" },
  aburrida   = { "Me aburrooo...", "¿Nadie quiere jugar conmigo?", "*bosteza*" },
  descuidada = { "Me siento un poco abandonada...", "¿Hola? ¿Hay alguien?", "*mira por la ventana*" },
  enferma    = { "No me encuentro bien...", "*tose*", "Necesito comer algo, por favor..." },
  agonizando = { "...ayuda...", "*respira muy débil*", "¡Completad el rescate, por favor!" },
  dormida    = { "Zzz...", "*ronca*", "Zzz... pescado... Zzz..." },
  aventura   = { "*la mascota está de aventura*", "*se oye a lo lejos un rugido... ¿será ella?*" },
}

ns.DEATH_COMMENTS = {
  "¿Otra vez muerto, %s?",
  "%s ha besado el suelo. Qué torpe.",
  "Tranquilo, %s, a todos nos pasa... a ti más.",
  "¡%s ha muerto! Yo no he visto nada.",
}

ns.LEVEL_COMMENTS = {
  "¡%s ha subido a nivel %d!",
  "¡%s ya es nivel %d! ¡Fiesta!",
}

-- aventuras: probabilidades en %. La muerte baja 2 puntos por cada fase por encima de cria
-- y sube 5 si tiene mucha hambre o esta triste (barras por debajo de 30).
ns.ADVENTURE_ORDER = { "facil", "media", "peligrosa" }
ns.ADVENTURES = {
  facil = {
    name = "fácil", dur = 30 * 60, xp = 150, death = 3, minDeath = 0, hurt = 12, chips = 10,
    dest = { "el Bosque de Elwynn", "los Claros de Tirisfal", "Los Baldíos", "Dun Morogh", "Mulgore", "Teldrassil" },
  },
  media = {
    name = "media", dur = 60 * 60, xp = 400, death = 9, minDeath = 2, hurt = 25, chips = 25,
    dest = { "las Minas de la Muerte", "las Cuevas de los Lamentos", "el Bosque del Ocaso", "el Pantano de las Penas", "Sima Ígnea" },
  },
  peligrosa = {
    name = "peligrosa", dur = 2 * 60 * 60, xp = 1000, death = 20, minDeath = 6, hurt = 30, chips = 60,
    dest = { "la Cumbre de Roca Negra", "las Tierras de la Peste del Este", "la guarida de Onyxia", "el Templo de Atal'Hakkar", "Scholomance" },
  },
}
ns.LOOT = {
  "un colmillo de jabalí", "una bolsa de cobre", "un pez que aún se mueve", "una piedra brillante",
  "una pluma de grifo", "un trozo de mapa", "un huevo de múrloc (¡no!)", "una espada oxidada",
  "una seta sospechosa", "la gorra de un kobold", "una vela que no se apaga", "una carta de amor de un ogro",
}

-- casino
ns.DICE = {
  alto  = { name = "alto (8-12)", mult = 2 },
  bajo  = { name = "bajo (2-6)", mult = 2 },
  siete = { name = "siete", mult = 5 },
}
ns.SLOT_SYMBOLS = { "Múrloc", "Dragón", "Pez", "Calavera", "Oro", "Mascota" }
ns.SLOT_ICONS = {
  "Interface\\Icons\\INV_Misc_Head_Murloc_01",
  "Interface\\Icons\\INV_Misc_Head_Dragon_01",
  "Interface\\Icons\\INV_Misc_Fish_02",
  "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
  "Interface\\Icons\\INV_Misc_Coin_01",
  "Interface\\Icons\\INV_Box_PetCarrier_01",
}
ns.SLOT_TRIPLE = { 10, 15, 8, 0, 50, 25 } -- premio por tres iguales (x apuesta); dos iguales = recuperas la apuesta

-- tipos de entradas del album que muestran aviso en pantalla
ns.ALERT_TYPES = {
  hatch = true, stage = true, branch = true, legend = true, named = true,
  sick = true, rescue_start = true, rescued = true, death = true,
  capricho = true, bday = true, cosmetic = true,
  exp_vote = true, exp_start = true, exp_back = true, exp_reject = true,
  season = true, season_last = true, prize = true,
}
