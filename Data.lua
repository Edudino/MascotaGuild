-- Mascota de Guild - datos y constantes
local ADDON, ns = ...

ns.VERSION = "1.11.2"
ns.PROTO = 17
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
  DR_IDLE = 600,                  -- 10 min sin tirar = el addon tira por quien tiene el turno
  -- jefes
  BOSS_VOTE = 120,                -- 2 min de votacion
  BOSS_PREP = 120,                -- y 2 min para reunirse antes del combate
  BOSS_TURN = 30,                 -- cada turno dura 30 s
  BOSS_TURNS = 10,
  -- torneo semanal de deathroll
  TOUR_FEE = 20, TOUR_MAX = 16, TOUR_MIN = 4,
  TOUR_DRAW = 3 * DAY,            -- el cuadro se sortea el jueves a las 00:00 (inscripcion lunes a miercoles)

  FLUSH_EVERY = 300,              -- envia tus aportaciones cada 5 min
  SUMMARY_EVERY = 600,
}

-- orden fijo de contadores (importante para que todos calculen igual)
ns.KEYS = { "q", "l", "fi", "z", "b", "g", "p" }

ns.XP = { q = 5, l = 25, fi = 2, z = 8, b = 15, g = 3, p = 1 }

-- Topes por jugador (todos sus personajes) y por hora de reloj. Muy por encima de lo que se puede
-- hacer jugando; lo que pase de aqui no cuenta (protege contra addons modificados).
ns.HOUR_CAPS = { q = 40, l = 8, fi = 300, z = 40, b = 40, g = 6 }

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
  jefe = "cayó luchando contra un jefe",
}

-- Personalidad: se decide al pasar a joven segun lo que mas haya hecho la guild con ella
ns.PERSONA_ORDER = { "glotona", "pescadora", "aventurera", "ludopata", "dramatica", "mimosa" }
ns.PERSONAS = {
  glotona = { up = "GLOTONA", name = "glotona", why = "la guild no para de hacer misiones", effect = "+10% XP de misiones, pero pasa hambre antes",
    lines = { "¿Eso que llevas es comida?", "Tengo hambre. Bueno, siempre tengo hambre.", "Una misión más y me como un jabalí entero.", "*mira tu mochila fijamente*" },
    diary = { "Hoy he pensado en comida unas 400 veces. Récord.", "He soñado con un pastel de carne de jabalí. Despertar ha sido durísimo.", "Si me queréis, traedme queso. Mucho queso." } },
  pescadora = { up = "PESCADORA", name = "pescadora", why = "la guild vive con la caña en la mano", effect = "+25% XP de pesca",
    lines = { "Huele a lonja. Me encanta.", "¿Vamos a pescar? ¿Sí? ¿SÍ?", "*se relame pensando en un pez*", "Ese charco tiene peces, lo sé." },
    diary = { "Hoy olía todo a pescado. Día perfecto.", "He decidido que mi color favorito es el de las escamas.", "Me he hecho amiga de una trucha. Luego me la he comido. Así es la vida." } },
  aventurera = { up = "AVENTURERA", name = "aventurera", why = "la guild mata jefes y explora sin parar", effect = "Un poco menos de riesgo en aventuras y +10% de fuerza contra jefes",
    lines = { "¿A quién vamos a pegar hoy?", "¡Mandadme de aventura, cobardes!", "Yo sola me cargo a Onyxia. Bueno, casi.", "*hace como que da puñetazos*" },
    diary = { "Hoy he ganado una pelea imaginaria contra un dragón. Dos, en realidad.", "Me aburro si no rompo algo. Mañana, aventura.", "He practicado mi cara de miedo. Da miedo." } },
  ludopata = { up = "LUDÓPATA", name = "ludópata", why = "la guild se pasa el día en el casino", effect = "+3% en los premios del casino; se pone triste si nadie juega en todo el día",
    lines = { "La próxima es la buena, lo noto.", "¿Una tiradita? Solo una.", "Tres oros. Lo he visto en un sueño.", "*hace ruido de tragaperras*" },
    diary = { "Hoy he calculado que si apostáis todo al siete, ganamos. Hacedme caso.", "He contado las fichas de todos. Alguien hace trampa. Yo no digo quién.", "La banca siempre gana. Por eso quiero ser la banca." } },
  dramatica = { up = "DRAMÁTICA", name = "dramática", why = "la guild muere... muchísimo", effect = "Aguanta 6 h más antes de agonizar (vive del drama)",
    lines = { "¡Nadie me quiere! (bueno, un poco sí)", "*se desmaya teatralmente*", "¿Otra muerte? Lo apunto en mi lista.", "Esto es una tragedia. Una TRAGEDIA." },
    diary = { "Hoy ha sido el peor día de mi vida. Como ayer. Y anteayer.", "Llevo la cuenta de vuestras muertes en un cuaderno. Está casi lleno.", "Si muero, que sea con música triste de fondo." } },
  mimosa = { up = "MIMOSA", name = "mimosa", why = "la guild la acaricia y la lleva a todas partes", effect = "Las caricias dan el doble de felicidad",
    lines = { "¿Me acaricias? ¿Y ahora? ¿Y ahora?", "*se frota contra tu pierna*", "Hoy no me has hecho ni caso. Lo he notado.", "Abrazo. Ya. Venga." },
    diary = { "Hoy me han acariciado poco. Lo tengo apuntado (con nombres).", "He decidido que mi persona favorita es quien me acaricie mañana.", "Necesito mimos como un múrloc necesita agua." } },
}

-- Jefes: combate en vivo de 10 turnos de 30 s. hp = vida, atk = golpe normal (el fuerte hace x2,5),
-- heavy = % de turnos con golpe fuerte (se avisa un turno antes), lethal = % de morir si se pierde.
ns.BOSS_ORDER = { "hogger", "vancleef", "lich", "onyxia" }
ns.BOSSES = {
  hogger   = { name = "Hogger", diff = "fácil", hp = 90, atk = 8, heavy = 25, lethal = 0, xp = 80, chips = 10, minStage = 1,
    icon = "Interface\\Icons\\Ability_Hunter_Pet_Hyena", hit = "un mordisco", big = "¡UN ZARPAZO DE GNOLL!" },
  vancleef = { name = "VanCleef", diff = "normal", hp = 120, atk = 10, heavy = 30, lethal = 0, xp = 150, chips = 20, minStage = 1,
    icon = "Interface\\Icons\\INV_Misc_Bandana_03", hit = "una puñalada", big = "¡LA BOMBA DE LAS MINAS!" },
  lich     = { name = "el Rey Lich de saldo", diff = "difícil", hp = 150, atk = 12, heavy = 30, lethal = 0, xp = 250, chips = 30, minStage = 2,
    icon = "Interface\\Icons\\Spell_Frost_FrostArmor02", hit = "un toque de escarcha", big = "¡AGONÍA DE ESCARCHA (de imitación)!" },
  onyxia   = { name = "Onyxia", diff = "heroica (puede morir)", hp = 170, atk = 12, heavy = 35, lethal = 35, xp = 400, chips = 50, minStage = 3,
    icon = "Interface\\Icons\\INV_Misc_Head_Dragon_Black", hit = "un coletazo", big = "¡ALIENTO PROFUNDO!" },
}
ns.BOSS_ACTIONS = {
  atk = { name = "Atacar", desc = "quita vida al jefe" },
  cur = { name = "Curar", desc = "cura a la mascota" },
  def = { name = "Defender", desc = "reduce el próximo golpe" },
  ani = { name = "Animar", desc = "la mascota pega críticos" },
}
ns.BOSS_ACTION_ORDER = { "atk", "cur", "def", "ani" }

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

ns.COSMETIC_ORDER = { "fiesta", "bufanda", "gafas", "alas", "parche", "sabana", "mochila", "casco", "corona",
  "oreja", "panuelo", "hielo", "escama" }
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
  oreja   = { name = "Oreja de Hogger",      how = "Derrotar a Hogger",            test = function(S) return ((S.bossWins or {}).hogger or 0) >= 1 end },
  panuelo = { name = "Pañuelo de VanCleef",  how = "Derrotar a VanCleef",          test = function(S) return ((S.bossWins or {}).vancleef or 0) >= 1 end },
  hielo   = { name = "Corona de hielo de saldo", how = "Derrotar al Rey Lich de saldo", test = function(S) return ((S.bossWins or {}).lich or 0) >= 1 end },
  escama  = { name = "Escama de Onyxia",     how = "Derrotar a Onyxia",            test = function(S) return ((S.bossWins or {}).onyxia or 0) >= 1 end },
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
  luchando   = { "¡Toma! ¡Y toma!", "¡Ayudadme, que este pega fuerte!", "*esquiva con estilo*", "¡Curadme, curadme!" },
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
-- premio por tres iguales (x apuesta); dos iguales = x1,5 (redondeando hacia abajo). Devuelve un 93% de media.
ns.SLOT_TRIPLE = { 10, 12, 8, 0, 20, 16 }
ns.SLOT_PAIR = 1.5
-- partidas anteriores a este momento (17/11/2026 03:00 UTC) se calculan con la tabla vieja
ns.SLOT_V2_T = 1794884400
ns.SLOT_TRIPLE_OLD = { 10, 15, 8, 0, 50, 25 }

-- Logros: por jugador (cuenta) y para siempre. Dan XP a la mascota (y por tanto fichas).
-- stat/goal: contador de por vida que se muestra como progreso.
ns.ACH_CATS = {
  { key = "cuidar", name = "Cuidar a la mascota" },
  { key = "mundo", name = "Pesca, exploración, mazmorras y niveles" },
  { key = "aventura", name = "Aventuras y heroicidades" },
  { key = "casino", name = "Casino" },
  { key = "wowdle", name = "Wowdle" },
  { key = "jefes", name = "Jefes" },
  { key = "guild", name = "Guild y de broma" },
}
ns.ACHIEVEMENTS = {
  { key = "pasos",      cat = "cuidar", name = "Primeros pasos",     desc = "Tu primera misión con el addon",           xp = 25,  stat = "q",    goal = 1 },
  { key = "recadero",   cat = "cuidar", name = "Recadero",           desc = "100 misiones",                             xp = 100, stat = "q",    goal = 100 },
  { key = "incansable", cat = "cuidar", name = "Incansable",         desc = "500 misiones",                             xp = 250, stat = "q",    goal = 500 },
  { key = "milhist",    cat = "cuidar", name = "Mil historias",      desc = "1.000 misiones",                           xp = 500, stat = "q",    goal = 1000 },
  { key = "achuchador", cat = "cuidar", name = "Achuchador",         desc = "50 caricias",                              xp = 50,  stat = "p",    goal = 50 },
  { key = "mejoramigo", cat = "cuidar", name = "Mejor amigo",        desc = "Ser cuidador del día 7 veces",             xp = 150, stat = "care", goal = 7 },
  { key = "primerpez",  cat = "mundo",  name = "Primer pez",         desc = "Tu primera captura",                       xp = 25,  stat = "fi",   goal = 1 },
  { key = "pescador",   cat = "mundo",  name = "Pescador",           desc = "100 capturas",                             xp = 100, stat = "fi",   goal = 100 },
  { key = "lobodemar",  cat = "mundo",  name = "Lobo de mar",        desc = "500 capturas",                             xp = 250, stat = "fi",   goal = 500 },
  { key = "turista",    cat = "mundo",  name = "Turista",            desc = "25 lugares descubiertos",                  xp = 50,  stat = "z",    goal = 25 },
  { key = "cartografo", cat = "mundo",  name = "Cartógrafo",         desc = "100 lugares descubiertos",                 xp = 150, stat = "z",    goal = 100 },
  { key = "matajefes",  cat = "mundo",  name = "Matajefes",          desc = "10 jefes",                                 xp = 75,  stat = "b",    goal = 10 },
  { key = "azote",      cat = "mundo",  name = "Azote de mazmorras", desc = "50 jefes",                                 xp = 200, stat = "b",    goal = 50 },
  { key = "nivel20",    cat = "mundo",  name = "Veinteañero",        desc = "Llegar a nivel 20",                        xp = 50,  stat = "lvl",  goal = 20 },
  { key = "nivel40",    cat = "mundo",  name = "Cuarentón",          desc = "Llegar a nivel 40",                        xp = 100, stat = "lvl",  goal = 40 },
  { key = "nivel60",    cat = "mundo",  name = "Leyenda",            desc = "Llegar a nivel 60",                        xp = 300, stat = "lvl",  goal = 60 },
  { key = "agente",     cat = "aventura", name = "Agente de viajes", desc = "Proponer una aventura que vuelva bien",    xp = 50 },
  { key = "sinmiedo",   cat = "aventura", name = "Sin miedo",        desc = "Proponer una peligrosa y que vuelva bien", xp = 150 },
  { key = "losiento",   cat = "aventura", name = "Lo siento mucho",  desc = "Proponer una aventura de la que no vuelve", xp = 10 },
  { key = "heroe",      cat = "aventura", name = "Héroe",            desc = "Participar en un rescate que salga bien",  xp = 150 },
  { key = "consentidor", cat = "aventura", name = "Consentidor",     desc = "Ayudar a cumplir 10 caprichos",            xp = 100, stat = "cap",  goal = 10 },
  { key = "guardaesp",  cat = "aventura", name = "Guardaespaldas",   desc = "Llevarla 1 h entera en modo valiente sin que muera", xp = 75 },
  { key = "jackpot",    cat = "casino", name = "¡Jackpot!",          desc = "Tres iguales de x10 o más en la tragaperras", xp = 100 },
  { key = "nervios",    cat = "casino", name = "Nervios de acero",   desc = "Retirarte del crash en x5 o más",          xp = 100 },
  { key = "duelista",   cat = "casino", name = "Duelista",           desc = "Ganar 5 deathrolls",                       xp = 75,  stat = "drw",  goal = 5 },
  { key = "gafe",       cat = "casino", name = "Gafe",               desc = "Perder 5 deathrolls seguidos",             xp = 25,  stat = "drl",  goal = 5 },
  { key = "profeta",    cat = "casino", name = "Profeta",            desc = "Acertar una apuesta de \"no vuelve\"",    xp = 100 },
  { key = "magnate",    cat = "casino", name = "Magnate",            desc = "Ganar una semana del casino",              xp = 300 },
  { key = "alaprimera", cat = "wowdle", name = "¡A la primera!",     desc = "Acertar el Wowdle en 1 intento",           xp = 150 },
  { key = "constante",  cat = "wowdle", name = "Constante",          desc = "7 días seguidos acertando el Wowdle",      xp = 200, stat = "wst",  goal = 7 },
  { key = "linguista",  cat = "wowdle", name = "Lingüista",          desc = "30 Wowdles resueltos",                     xp = 300, stat = "wdl",  goal = 30 },
  { key = "padrino",    cat = "guild",  name = "Padrino",            desc = "Proponer el nombre que gana",              xp = 100 },
  { key = "poeta",      cat = "guild",  name = "Poeta",              desc = "Escribir el epitafio ganador",             xp = 75 },
  { key = "iman",       cat = "guild",  name = "Imán de suelo",      desc = "Morir 10 veces",                           xp = 25,  stat = "d",    goal = 10 },
  { key = "inmortalno", cat = "guild",  name = "Inmortal no soy",    desc = "Morir 100 veces",                          xp = 50,  stat = "d",    goal = 100 },
  { key = "leyendaviva", cat = "guild", name = "Leyenda viva",       desc = "Haber ayudado cuando la mascota llega a legendaria", xp = 500 },
  { key = "psicologo",  cat = "guild",  name = "Psicólogo de mascotas", desc = "Criar mascotas de 3 personalidades distintas", xp = 75, stat = "pers", goal = 3 },
  { key = "lohevisto",  cat = "guild",  name = "Lo he visto todo",   desc = "Criar mascotas de las 6 personalidades",   xp = 300, stat = "pers", goal = 6 },
  { key = "jhogger",    cat = "jefes",  name = "¡Hogger al suelo!",  desc = "Ganar a Hogger",                           xp = 50 },
  { key = "jvancleef",  cat = "jefes",  name = "Justicia minera",    desc = "Ganar a VanCleef",                         xp = 100 },
  { key = "jlich",      cat = "jefes",  name = "Frío, frío",         desc = "Ganar al Rey Lich de saldo",               xp = 150 },
  { key = "jonyxia",    cat = "jefes",  name = "Más escupitajos",    desc = "Ganar a Onyxia",                           xp = 250 },
  { key = "jefes10",    cat = "jefes",  name = "Rompejefes",         desc = "Ganar 10 combates contra jefes",           xp = 150, stat = "boss", goal = 10 },
  { key = "campeon",    cat = "casino", name = "Campeón",            desc = "Ganar el torneo semanal de deathroll",     xp = 200 },
}
ns.ACH = {}
for _, a in ipairs(ns.ACHIEVEMENTS) do ns.ACH[a.key] = a end

-- tipos de entradas del album que muestran aviso en pantalla
ns.ALERT_TYPES = {
  hatch = true, stage = true, branch = true, legend = true, named = true,
  sick = true, rescue_start = true, rescued = true, death = true,
  capricho = true, bday = true, cosmetic = true,
  exp_vote = true, exp_start = true, exp_back = true, exp_reject = true,
  season = true, season_last = true, prize = true, ach = true, diary = true,
  persona = true, boss_vote = true, boss_start = true, boss_fight = true, boss_win = true, boss_lose = true, boss_reject = true,
  tour_open = true, tour_draw = true, tour_win = true, tour_cancel = true,
}

-- Wowdle: una palabra de WoW al dia, la misma para toda la guild.
-- IMPORTANTE: no reordenar la lista; las palabras nuevas se anaden AL FINAL.
ns.WOWDLE_EPOCH = 20774     -- dia (hora de Espana) del 17/11/2026 = Wowdle n.1
ns.WOWDLE_TRIES = 6
ns.WOWDLE_CHIPS = 5         -- fichas = 5 x (7 - intentos): de 30 (a la primera) a 5 (a la sexta)
ns.WOWDLE_WORDS = {
  "GUARDIAN",
  "AHNQIRAJ",
  "AFFLICT",
  "LOKTAR",
  "RETRI",
  "ODOCAMP",
  "BALADAS",
  "OUTLAW",
  "SARGERAS",
  "TOTEM",
  "ZULAMAN",
  "RAZORFEN",
  "STAFF",
  "RENEW",
  "HORDE",
  "HEARTH",
  "BOMB",
  "ALLIANCE",
  "ORIBOS",
  "PWNED",
  "ANVILMAR",
  "FELWOOD",
  "TURTLE",
  "AUCTION",
  "CENARIUS",
  "GREEN",
  "DRAIN",
  "BLUFF",
  "CAIRNE",
  "LEVEL",
  "YSERA",
  "SPIRIT",
  "LUNAR",
  "NOZDORMU",
  "MACE",
  "COPPER",
  "DALARAN",
  "PATCH",
  "STEED",
  "MURKY",
  "NECKLACE",
  "TANK",
  "HAVOC",
  "DIREMAUL",
  "BOOTS",
  "TURALYON",
  "GOLD",
  "ILLIDAN",
  "HUNTER",
  "HARPY",
  "CHICKEN",
  "SKINNING",
  "SPELL",
  "WIPE",
  "SYLVANAS",
  "GARR",
  "BOLVAR",
  "SHIELD",
  "LIGHT",
  "AZURE",
  "SKARR",
  "NAZJATAR",
  "SHADOWS",
  "ENGINEER",
  "BRONZE",
  "HYDRA",
  "CRAB",
  "LIADRIN",
  "PROTECT",
  "SCORPID",
  "WISP",
  "DAGGER",
  "HOGGER",
  "MAILBOX",
  "HELLFIRE",
  "CHEESE",
  "SURAMAR",
  "HELM",
  "OUTLAND",
  "TAVERN",
  "FIRE",
  "LICH",
  "ROMMATH",
  "EXECUTE",
  "VOLJIN",
  "GOTHIK",
  "SILITHUS",
  "DRAKE",
  "DESOLACE",
  "CHARGER",
  "FURY",
  "ATIESH",
  "GRRGL",
  "PANDARIA",
  "QIRAJI",
  "DISCI",
  "ENERGY",
  "MARAUDON",
  "GARGOYLE",
  "WORGEN",
  "NERF",
  "SATYR",
  "TIRION",
  "TROUT",
  "EMERALD",
  "ARMS",
  "MANKRIK",
  "LOATHEB",
  "ROGUE",
  "GURKY",
  "KODOS",
  "ENHANCE",
  "BANK",
  "SILVER",
  "ZEPPELIN",
  "CLAM",
  "VASHJ",
  "ELEKK",
  "AUGMENT",
  "OGRE",
  "GOBLIN",
  "SULFURON",
  "FERALAS",
  "LOBSTER",
  "NOTH",
  "MOAM",
  "SULFURAS",
  "SHAMAN",
  "VRYKUL",
  "DWARF",
  "CENTAUR",
  "HAKKAR",
  "WATCHER",
  "FISHPOLE",
  "ALCHEMY",
  "DREKTHAR",
  "DRAGON",
  "TRINKET",
  "STEALTH",
  "GHOUL",
  "ARATHI",
  "ALLERIA",
  "THRALL",
  "BARRENS",
  "BEAR",
  "MAMMOTH",
  "CATFISH",
  "PIRANHA",
  "VULPERA",
  "SUCCUBUS",
  "FLASK",
  "CURSE",
  "WETLANDS",
  "TEROKKAR",
  "KITE",
  "ENCHANT",
  "EARTHEN",
  "BOOTYBAY",
  "VANCLEEF",
  "UTHER",
  "WAILING",
  "BUFF",
  "SPARK",
  "CATFORM",
  "DAGRAN",
  "ANUBARAK",
  "BEARFORM",
  "EXODAR",
  "MENETHIL",
  "BLIZZARD",
  "MANA",
  "TREANT",
  "ROKHAN",
  "WYVERN",
  "JINYU",
  "BLUE",
  "MECHANO",
  "SENJIN",
  "LURE",
  "HEALER",
  "SQUID",
  "PULL",
  "DEMON",
  "KALECGOS",
  "BLESSING",
  "GEARS",
  "ISHNU",
  "MOONFIRE",
  "TAUNT",
  "MURADIN",
  "FARM",
  "SHAMANS",
  "KEEPERS",
  "TUSKARR",
  "TITAN",
  "AZSHARA",
  "MOONKIN",
  "KAELTHAS",
  "DEFIAS",
  "ELIXIR",
  "FEAR",
  "HOLY",
  "MONK",
  "ARTHAS",
  "MANTID",
  "SENTINEL",
  "ELDER",
  "SHOULDER",
  "NATURE",
  "WORM",
  "VANISH",
  "INFERNAL",
  "KHADGAR",
  "FISH",
  "SHORELAN",
  "TAUNKA",
  "DABU",
  "OGAR",
  "SPIDER",
  "RESTO",
  "RAID",
  "BOAT",
  "TIRISFAL",
  "MOOSE",
  "FAIRE",
  "OSSIRIAN",
  "DRAENOR",
  "EVOKER",
  "PEARL",
  "VISCIDUS",
  "SILITHID",
  "ARGUS",
  "RAPTOR",
  "OURO",
  "ALTERAC",
  "EVERLOOK",
  "MINING",
  "HALLOW",
  "CARPET",
  "ORGRIM",
  "SPRINT",
  "GOLEMAGG",
  "VEKLOR",
  "GROUPER",
  "SHAZZRAH",
  "CTHUN",
  "KULTIRAS",
  "OCTOPUS",
  "ZEKHAN",
  "TANARIS",
  "TALENT",
  "SAUROK",
  "EDWIN",
  "OYSTER",
  "WESTFALL",
  "MOGRAINE",
  "GHUUN",
  "FROST",
  "ZULJIN",
  "CHIMERA",
  "POTION",
  "VOID",
  "BADLANDS",
  "ORACLE",
  "CARNIVAL",
  "RUNE",
  "BRILL",
  "LOKNAR",
  "OBSIDIAN",
  "GLUTH",
  "GOGGLES",
  "BANSHEE",
  "NEFARIAN",
  "BUBBLE",
  "GNOME",
  "DUROTAR",
  "HUHURAN",
  "WAND",
  "KOBOLD",
  "ANCIENT",
  "FERAL",
  "MOIRA",
  "RARE",
  "BRACERS",
  "AKAMA",
  "YETI",
  "KRAKEN",
  "ULDAMAN",
  "VARIAN",
  "BAINE",
  "PANDAREN",
  "DUSKWOOD",
  "CLOAK",
  "CHARGE",
  "RATCHET",
  "SKERAM",
  "BEAST",
  "HEIGAN",
  "SHADOW",
  "WYRM",
  "GULDAN",
  "TABARD",
  "GENN",
  "SWORD",
  "FELHOUND",
  "GRIND",
  "ASPECT",
  "HOZEN",
  "FOCUS",
  "TALBUK",
  "DRUID",
  "WOLF",
  "BOAR",
  "ZANDALAR",
  "TIGER",
  "TROGG",
  "ANDUIN",
  "DRAENEI",
  "DUNGEON",
  "TROLL",
  "JUMPER",
  "DARKMOON",
  "THUNDER",
  "ASSASSIN",
  "VANESSA",
  "KURZEN",
  "DRYAD",
  "GOLEM",
  "WRENCH",
  "TYRANDE",
  "MOLTEN",
  "FUSE",
  "MAGE",
  "PRIEST",
  "PALADIN",
  "TAUREN",
  "GUILD",
  "SUBTLETY",
  "PRESERVE",
  "ANDU",
  "MAGMADAR",
  "GOREMAW",
  "SHEEP",
  "MOUNT",
  "MACKEREL",
  "EPIC",
  "ENTANGLE",
  "ARTIFACT",
  "DORNOGAL",
  "JENKINS",
  "RAJAXX",
  "KODO",
  "WENDIGO",
  "VELEN",
  "ELEMENT",
  "STRIDER",
  "NOOB",
  "LOOT",
  "WHELP",
  "EPICS",
  "RAGNAROS",
  "BLOODELF",
  "GREYMANE",
  "NAXX",
  "BALANCE",
  "CAMP",
  "DIREWOLF",
  "MISHA",
  "TINKER",
  "MAMMOTHS",
  "SNAPPER",
  "BOBBER",
  "SALMON",
  "THADDIUS",
  "MRGLGL",
  "ULDUAR",
  "STOCKADE",
  "PILGRIM",
  "JAINA",
  "WARLOCK",
  "MOGU",
  "LOADING",
  "ANKH",
  "KHARANOS",
  "WARRIOR",
  "ARUGAL",
  "GRYPHON",
  "MARKSMAN",
  "ONYXIA",
  "WINDWALK",
  "FISHING",
  "FESTIVAL",
  "ELWYNN",
  "SURVIVAL",
  "GNOLL",
  "PEPE",
  "RING",
  "WRATH",
  "KEEPER",
  "DESTRO",
  "ZUGZUG",
  "CHROMIE",
  "SPOREBAT",
  "COMBO",
  "KARAZHAN",
  "LUCIFRON",
  "FURBOLG",
  "RESPAWN",
  "NERUBIAN",
  "AYAMISS",
  "FLASH",
  "BRANN",
  "GELBIN",
  "NIGHTELF",
  "BROOM",
  "ROCKET",
  "PROPHET",
  "COOKING",
  "TRAVEL",
  "BLACK",
  "NAGRAND",
  "SMITE",
  "REXXAR",
  "FANKRISS",
  "GLOVES",
  "NERZHUL",
  "WARGS",
  "VEREESA",
  "GALLYWIX",
  "LEEROY",
  "MAGNI",
  "GRUUL",
  "MAIEV",
  "SCROLL",
  "MUTANUS",
  "GLIDER",
  "BROOD",
  "ZEALOT",
  "AGGRO",
  "BLINK",
  "BURU",
  "FIREBALL",
  "HERRING",
  "KALIMDOR",
  "HEROISM",
  "NZOTH",
  "BREAD",
  "ARCANE",
  "HERB",
  "GHOST",
  "PORTAL",
  "MURLOC",
  "KARGATH",
  "SARTURA",
  "FLIGHT",
  "BASILISK",
  "THROMKA",
  "BELT",
  "TALANJI",
  "TIMEWALK",
  "RAGE",
  "SCARLET",
  "ZANGAR",
  "FELGUARD",
  "ADDARAN",
  "WARHORSE",
  "MEDIVH",
  "NATHANOS",
  "QUEST",
  "QUILBOAR",
  "BREWFEST",
  "BLADES",
  "NAGA",
  "REDRIDGE",
  "MULGORE",
  "AZEROTH",
  "GARROSH",
  "GEHENNAS",
  "GIZMO",
}
