-- Guild Helper - datos y constantes
local ADDON, ns = ...

ns.VERSION = "2.2.13"
ns.PREFIX_GUILD = "MGuildTools2"
ns.PROTO = 59
ns.PREFIX = "MascotaGuild" -- maximo 16 caracteres
ns.PREFIX_LOOT = "MascotaGuildL" -- solo tiradas de botin: el limite de envio del juego va por prefijo y la sincronizacion
                                   -- gastaba el del otro (la tarjeta para tirar llegaba tarde)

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
  BRAVE_DEATH_PCT = 10,           -- modo valiente: 10% de que muera con cada muerte tuya (en cualquier sitio)
  BRAVE_BAN = 24 * HOUR,          -- quien mata a la mascota en modo valiente no puede llevarse otra en 24 h
  BRAVE_FINE = 500,               -- fichas que pierde quien la llevaba si muere (puede quedar en negativo)
  BET_MAX_ODDS = 25,              -- cuota maxima en las apuestas de aventura
  POT_START = 100, POT_MIN_BET = 50, -- bote comun: empieza en 100; tres Oros con apuesta de 50+ se lo llevan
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
  MAX_BET = 10000,
  LUCK_MIN_N = 40,                -- comprobador de suerte: partidas minimas para poder marcar a alguien
  LUCK_MIN_SIDE = 10,             -- ... y como minimo tantas ganadas y tantas perdidas
  LUCK_T = 5,                     -- ... y a partir de esta t (apuesta media al ganar vs al perder) se marca
  LUCK_Z = 4.75,                  -- rareza: z a partir de la que se marca (un resultado asi sale 1 vez entre un millon por suerte)
  LUCK_MIN_ROUNDS = 30,           -- rareza: tiradas (o manos) minimas para calcularla
  LUCK_MIN_CRASH = 20,            -- rareza del crash: retiradas minimas
  GEM_MOVES = 20,                 -- gemas: movimientos por partida
  GEM_PTS = 50,                   -- gemas: 1 ficha por cada tantos puntos
  GEM_DAY_CAP = 100,
  RUN_LANES = 3,                  -- la huida: carriles
  RUN_JUMP = 2,                   -- la huida: ticks que dura el salto
  RUN_SLIDE = 2,                  -- la huida: ticks que dura deslizarse
  RUN_COIN_PTS = 5,               -- la huida: puntos por moneda
  RUN_CHIP_PTS = 40,              -- la huida: 1 ficha por cada X puntos
  RUN_DAY_CAP = 100,              -- la huida: tope de fichas al dia
  RUN_MAXT = 5000,                -- la huida: tope de ticks de una partida
  GEM_INF_T = 1794962136,         -- gemas: desde aqui el tablero es infinito (antes, partidas de 20 movimientos)
  GEM_SEND = 10,                  -- gemas: se mandan los movimientos de 10 en 10 (o al rato de parar)               -- gemas: como mucho estas fichas al dia
  BJ_IDLE = 300,                  -- blackjack: si no juegas la mano en 5 min, te plantas solo
  CAP_CHIPS = 15,                 -- fichas a cada jugador que ayuda a cumplir un capricho
  RESCUE_CHIPS = 40,              -- fichas a cada jugador que ayuda en un rescate
  BET_CLOSE = 60,                 -- las apuestas a la aventura cierran 1 min antes de que vuelva
  DR_START = 1000,
  CRASH_GROWTH = 108,             -- crash: el multiplicador sube un 8% cada segundo
  CRASH_MAX_T = 60,               -- como mucho 60 s (~x100)
  CRASH_EDGE = 96,                -- la banca se queda de media un 4%
  -- "sal" del casino: complica rehacer la formula del crash/blackjack desde fuera (no es un cierre
  -- real, el codigo es publico; solo frena copiar un script hecho). Al cambiar el calculo sube PROTO.
  CASINO_SALT = "soo:7b3f:",                -- el deathroll empieza en 1-1000
  DR_ACCEPT = 300,                -- 5 min para aceptar un reto
  DR_IDLE = 300,                  -- 5 min sin tirar = el addon tira por quien tiene el turno
  CRASH_AUTO_MIN = 110, CRASH_AUTO_MAX = 5000, -- retirada automatica del crash: de x1,10 a x50
  -- jefes
  BOSS_VOTE = 120,                -- 2 min de votacion
  BOSS_PREP = 120,                -- y 2 min para reunirse antes del combate
  BOSS_TURN = 30,                 -- cada turno dura 30 s
  BOSS_TURNS = 10,
  -- torneo semanal de deathroll
  TOUR_FEE = 20, TOUR_MAX = 16, TOUR_MIN = 4,
  TOUR_DRAW = 3 * DAY,            -- el cuadro se sortea el jueves a las 00:00 (inscripcion lunes a miercoles)

  FLUSH_EVERY = 300,              -- envia tus aportaciones cada 5 min
  SUMMARY_EVERY = 180,            -- cada 3 min cada uno dice que tiene (antes 10)
  CATCHUP_MIN = 40,
  SYNC_SHOW = 3,                  -- con 3 registros o mas por recibir se muestra "Sincronizando"               -- si a alguien le faltan 40 registros o mas, se pone al dia por susurro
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

-- Especies (solo aspecto: no cambian la simulacion). Cada una es un animal (icono de Interface\\Icons, nombres
-- comprobados en Wowhead/Wowpedia; Murlocin y Dragon son los iconos que ya usaba el addon). La fase se nota en el
-- tamano del icono (ns.STAGE_SCALE) y el huevo es comun y se tine con "egg". La especie de cada mascota sale de su
-- generacion (ns.PetLook), igual para todos los clientes.
ns.ART_PATH = "Interface\\AddOns\\MascotaGuild\\art\\" -- texturas propias art/pet_<especie>_<fase>.tga (128 px)
ns.SPECIES = {
  { key = "gato", art = "pet_gato",       name = "gato",       icon = "Ability_Hunter_Pet_Cat",        egg = { 1.00, 0.86, 0.72 } },
  { key = "oso", art = "pet_oso",        name = "oso",        icon = "Ability_Hunter_Pet_Bear",       egg = { 0.90, 0.78, 0.62 } },
  { key = "jabali", art = "pet_jabali",     name = "jabalí",     icon = "Ability_Hunter_Pet_Boar",       egg = { 0.95, 0.80, 0.70 } },
  { key = "lechuza", art = "pet_lechuza",    name = "lechuza",    icon = "Ability_Hunter_Pet_Owl",        egg = { 0.85, 0.90, 1.00 } },
  { key = "murcielago", art = "pet_murcielago", name = "murciélago", icon = "Ability_Hunter_Pet_Bat",        egg = { 0.80, 0.72, 0.95 } },
  { key = "cangrejo", art = "pet_cangrejo",   name = "cangrejo",   icon = "Ability_Hunter_Pet_Crab",       egg = { 1.00, 0.78, 0.70 } },
  { key = "tortuga", art = "pet_tortuga",    name = "tortuga",    icon = "Ability_Hunter_Pet_Turtle",     egg = { 0.76, 1.00, 0.80 } },
  { key = "raptor", art = "pet_raptor",     name = "raptor",     icon = "Ability_Hunter_Pet_Raptor",     egg = { 0.85, 1.00, 0.70 } },
  { key = "gorila", art = "pet_gorila",     name = "gorila",     icon = "Ability_Hunter_Pet_Gorilla",    egg = { 0.80, 0.80, 0.85 } },
  { key = "cocodrilo", art = "pet_cocodrilo",  name = "cocodrilo",  icon = "Ability_Hunter_Pet_Crocolisk",  egg = { 0.72, 0.95, 0.75 } },
  { key = "hiena", art = "pet_hiena",      name = "hiena",      icon = "Ability_Hunter_Pet_Hyena",      egg = { 1.00, 0.92, 0.70 } },
  { key = "murloc", art = "pet_murloc",     name = "murloc",     icon = "INV_Misc_Head_Murloc_01",       egg = { 0.70, 0.90, 1.00 } },
  { key = "dragon", art = "pet_dragon",     name = "dragón",     icon = "INV_Misc_Head_Dragon_01",       egg = { 1.00, 0.80, 0.78 } },
}
-- tamano del icono segun la fase (0 huevo, 1 cria ... 4 legendaria)
ns.STAGE_SCALE = { [0] = 0.88, 0.76, 0.85, 0.93, 1.0 }
ns.SHINY_ONE_IN = 12 -- una de cada 12 mascotas nace brillante

ns.BRANCHES = {
  exploradora = { name = "exploradora", desc = "La guild hace muchas misiones y explora.", icon = 6948 },
  guerrera    = { name = "guerrera", desc = "La guild no para de matar jefes.", icon = 19019 },
  pescadora   = { name = "pescadora", desc = "La guild vive con la caña en la mano.", icon = 6256 },
  espectral   = { name = "espectral", desc = "La guild muere... muchísimo.", icon = 6265 },
}

ns.CAUSES = {
  sacrificio = "fue sacrificada por decisión de la hermandad",
  hambre = "murió de hambre",
  aventura = "no volvió de una aventura",
  valiente = "murió en modo valiente",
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
ns.BOSS_ORDER = { "hogger", "vancleef", "lich", "onyxia", "abuelo", "jinete" }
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
-- jefes de evento: solo se pueden proponer durante su evento
ns.BOSSES.abuelo = { name = "el Abuelo Invierno de saldo", diff = "normal (solo en el Festival de Invierno)", hp = 110, atk = 10, heavy = 30, lethal = 0,
  xp = 200, chips = 25, minStage = 1, event = "invierno",
  icon = "Interface\\Icons\\INV_Holiday_Christmas_Present_01", hit = "una bola de nieve", big = "¡AVALANCHA DE REGALOS SIN ENVOLVER!" }
ns.BOSSES.jinete = { name = "el Jinete Sin Cabeza de saldo", diff = "normal (solo en Halloween)", hp = 110, atk = 10, heavy = 30, lethal = 0,
  xp = 200, chips = 25, minStage = 1, event = "halloween",
  icon = "Interface\\Icons\\INV_Misc_Food_59", hit = "un calabazazo", big = "¡LLUVIA DE CALABAZAS EN LLAMAS!" }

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
  "oreja", "panuelo", "hielo", "escama",
  "vela", "gorroinv", "nariz", "gafas2027", "coronareyes", "lazo", "antifaz", "flores", "jarra", "calabaza", "tarta" }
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
  -- de evento: se consiguen participando en el evento y la guild las conserva para siempre
  vela        = { name = "Vela de aniversario",      how = "Participar en el aniversario de WoW (23 nov)", test = function(S) return S.evUnlocked and S.evUnlocked.vela end },
  gorroinv    = { name = "Gorro de invierno",        how = "Participar en el Festival de Invierno",        test = function(S) return S.evUnlocked and S.evUnlocked.gorroinv end },
  nariz       = { name = "Nariz de payaso",          how = "Participar el Día de los Inocentes",           test = function(S) return S.evUnlocked and S.evUnlocked.nariz end },
  gafas2027   = { name = "Gafas de Año Nuevo",       how = "Participar en Nochevieja",                     test = function(S) return S.evUnlocked and S.evUnlocked.gafas2027 end },
  coronareyes = { name = "Corona de Rey Mago",       how = "Participar el Día de Reyes",                   test = function(S) return S.evUnlocked and S.evUnlocked.coronareyes end },
  lazo        = { name = "Lazo rosa",                how = "Participar en Amor en el aire",                test = function(S) return S.evUnlocked and S.evUnlocked.lazo end },
  antifaz     = { name = "Antifaz de carnaval",      how = "Participar en Carnaval",                       test = function(S) return S.evUnlocked and S.evUnlocked.antifaz end },
  flores      = { name = "Corona de flores",         how = "Participar en el Fuego del Solsticio",         test = function(S) return S.evUnlocked and S.evUnlocked.flores end },
  jarra       = { name = "Sombrero de cervecero",    how = "Participar en la Fiesta de la cerveza",        test = function(S) return S.evUnlocked and S.evUnlocked.jarra end },
  calabaza    = { name = "Cabeza de calabaza",       how = "Participar en Halloween",                      test = function(S) return S.evUnlocked and S.evUnlocked.calabaza end },
  tarta       = { name = "Gorro de cumpleaños",      how = "Participar en el cumpleaños de la guild",      test = function(S) return S.evUnlocked and S.evUnlocked.tarta end },
}

-- Iconos de los accesorios (carpeta Interface\\Icons). Cada uno lleva candidatos del mas parecido al mas seguro:
-- se usa el primero que el cliente reconoce y, si no puede comprobarlo, el ULTIMO (un icono ya usado por el addon).
ns.COSMETIC_ICON = {
  fiesta      = { "INV_Misc_Orb_05", "INV_Misc_Gem_Diamond_01" },
  bufanda     = { "INV_Misc_Bandana_03" },
  gafas       = { "INV_Misc_Goggles_01", "INV_Misc_Spyglass_02", "INV_Misc_Gem_Sapphire_01" },
  alas        = { "INV_Misc_Cape_01", "INV_Misc_Head_Dragon_Black" },
  parche      = { "INV_Misc_Eye_01", "INV_Misc_Bandana_03" },
  sabana      = { "Spell_Shadow_Possession", "INV_Misc_Bone_HumanSkull_01" },
  mochila     = { "INV_Misc_Bag_07", "INV_Misc_Gem_Topaz_01" },
  casco       = { "INV_Helmet_01", "INV_Misc_Gem_Diamond_01" },
  corona      = { "INV_Crown_01", "INV_Misc_Gem_Topaz_01" },
  oreja       = { "Ability_Hunter_Pet_Hyena" },
  panuelo     = { "INV_Misc_Bandana_02", "INV_Misc_Bandana_03" },
  hielo       = { "INV_Crown_02", "Spell_Frost_FrostArmor02" },
  escama      = { "INV_Misc_Head_Dragon_01" },
  vela        = { "INV_Misc_Candle_01", "INV_Misc_Gem_Topaz_01" },
  gorroinv    = { "INV_Holiday_Christmas_Present_01" },
  nariz       = { "INV_Misc_Gem_Ruby_01" },
  gafas2027   = { "INV_Misc_Spyglass_03", "INV_Misc_Gem_Sapphire_01" },
  coronareyes = { "INV_Crown_02", "INV_Misc_Gem_Topaz_01" },
  lazo        = { "INV_Valentinescard01", "INV_Misc_Gem_Amethyst_01" },
  antifaz     = { "INV_Misc_Mask_01", "INV_Misc_Bandana_02" },
  flores      = { "INV_Misc_Flower_02", "INV_Misc_Gem_Emerald_01" },
  jarra       = { "INV_Drink_03", "INV_Misc_Food_59" },
  calabaza    = { "INV_Misc_Gem_Topaz_01" },
  tarta       = { "INV_Misc_Food_15", "INV_Misc_Food_59" },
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
  { key = "grindr", name = "Grindr" },
  { key = "cluewow", name = "ClueWoW" },
  { key = "jefes", name = "Jefes" },
  { key = "eventos", name = "Eventos" },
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
  { key = "guardaesp",  cat = "aventura", name = "Guardaespaldas",   desc = "Llevarla contigo 1 h entera sin que muera", xp = 75 },
  { key = "jackpot",    cat = "casino", name = "¡Jackpot!",          desc = "Tres iguales de x10 o más en la tragaperras", xp = 100 },
  { key = "nervios",    cat = "casino", name = "Nervios de acero",   desc = "Retirarte del crash en x5 o más",          xp = 100 },
  { key = "duelista",   cat = "casino", name = "Duelista",           desc = "Ganar 5 deathrolls",                       xp = 75,  stat = "drw",  goal = 5 },
  { key = "gafe",       cat = "casino", name = "Gafe",               desc = "Perder 5 deathrolls seguidos",             xp = 25,  stat = "drl",  goal = 5 },
  { key = "profeta",    cat = "casino", name = "Profeta",            desc = "Acertar una apuesta de \"no vuelve\"",    xp = 100 },
  { key = "magnate",    cat = "casino", name = "Magnate",            desc = "Ganar una semana del casino",              xp = 300 },
  { key = "alaprimera", cat = "wowdle", name = "¡A la primera!",     desc = "Acertar el Wowdle en 1 intento",           xp = 150 },
  { key = "constante",  cat = "wowdle", name = "Constante",          desc = "7 días seguidos acertando el Wowdle",      xp = 200, stat = "wst",  goal = 7 },
  { key = "linguista",  cat = "wowdle", name = "Lingüista",          desc = "30 Wowdles resueltos",                     xp = 300, stat = "wdl",  goal = 30 },
  { key = "ojoclinico", cat = "grindr", name = "Ojo clínico",          desc = "10/10 en el Grindr del día",               xp = 150 },
  { key = "swipeador",  cat = "grindr", name = "Swipeador",           desc = "Jugar 20 días al Grindr",                  xp = 200, stat = "grd",  goal = 20 },
  { key = "sinpistas",  cat = "cluewow", name = "Sin pistas",         desc = "Acertar al culpable del ClueWoW sin comprar pistas", xp = 200 },
  { key = "detective",  cat = "cluewow", name = "Detective",          desc = "Resolver 10 casos del ClueWoW",            xp = 250, stat = "clw",  goal = 10 },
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
  { key = "ev_aniversario", cat = "eventos", name = "Veterano de Azeroth",  desc = "Participar en el aniversario de WoW",     xp = 50 },
  { key = "ev_invierno",  cat = "eventos", name = "Espíritu invernal",     desc = "Participar en el Festival de Invierno",   xp = 50 },
  { key = "ev_inocentes", cat = "eventos", name = "Inocente, inocente",    desc = "Participar el Día de los Inocentes",      xp = 50 },
  { key = "ev_nochevieja", cat = "eventos", name = "Fin de año",           desc = "Participar en Nochevieja",                xp = 50 },
  { key = "ev_reyes",     cat = "eventos", name = "Me he portado bien",    desc = "Participar el Día de Reyes",              xp = 50 },
  { key = "ev_amor",      cat = "eventos", name = "Corazón de múrloc",     desc = "Participar en Amor en el aire",           xp = 50 },
  { key = "ev_carnaval",  cat = "eventos", name = "Disfrazado",            desc = "Participar en Carnaval",                  xp = 50 },
  { key = "ev_solsticio", cat = "eventos", name = "Saltahogueras",         desc = "Participar en el Fuego del Solsticio",    xp = 50 },
  { key = "ev_cerveza",   cat = "eventos", name = "Hip",                   desc = "Participar en la Fiesta de la cerveza",   xp = 50 },
  { key = "ev_halloween", cat = "eventos", name = "Truco o trato",         desc = "Participar en Halloween",                 xp = 50 },
  { key = "ev_cumple",    cat = "eventos", name = "Fiestero",              desc = "Participar en el cumpleaños de la guild", xp = 50 },
  { key = "uvas",         cat = "eventos", name = "Uvas de la suerte",     desc = "Comerte las 12 uvas en las campanadas",   xp = 100 },
  { key = "carbon",       cat = "eventos", name = "Carbón",                desc = "Ser quien más murió en el año (Reyes)",   xp = 10 },
  { key = "reymago",      cat = "eventos", name = "Regalo de Reyes",       desc = "Ser el mejor cuidador del año (Reyes)",   xp = 150 },
  { key = "jabuelo",      cat = "jefes",  name = "Adiós, abuelito",        desc = "Ganar al Abuelo Invierno de saldo",       xp = 100 },
  { key = "jjinete",      cat = "jefes",  name = "Sin cabeza y sin suerte", desc = "Ganar al Jinete Sin Cabeza de saldo",    xp = 100 },
  { key = "campeon",    cat = "casino", name = "Campeón",            desc = "Ganar el torneo semanal de deathroll",     xp = 200 },
}
ns.ACH = {}
for _, a in ipairs(ns.ACHIEVEMENTS) do ns.ACH[a.key] = a end

-- tipos de entradas del album que muestran aviso en pantalla
-- Tipos de aviso que se pueden silenciar por separado (pestaña Ajustes)
ns.NOTIF_CATS = {
  { key = "mascota", name = "La mascota", desc = "nace, crece, enferma, agoniza, muere, cumplemés, caprichos", kinds = { "hatch", "stage", "branch", "legend", "named", "sick", "rescue_start", "rescued", "death", "bday", "persona", "capricho" } },
  { key = "votos", name = "Votaciones", desc = "piden vuestro voto para una aventura o un jefe", kinds = { "exp_vote", "boss_vote" } },
  { key = "aventuras", name = "Aventuras y jefes", desc = "sale, vuelve, empieza el combate, ganáis o perdéis", kinds = { "exp_start", "exp_back", "exp_reject", "boss_start", "boss_fight", "boss_win", "boss_lose", "boss_reject" } },
  { key = "casino", name = "Casino, torneo y bote", desc = "fin de semana, premio, bote, torneo", kinds = { "season", "season_last", "prize", "pot", "tour_open", "tour_draw", "tour_win", "tour_cancel" } },
  { key = "personal", name = "Para ti", desc = "te retan, es tu turno, tu combate del torneo, cartas", kinds = {} },
  { key = "bis", name = "Objetos BiS", desc = "cae un objeto de tu lista BiS en el botín o en una tirada de dados", kinds = {} },
  { key = "tareas", name = "Tareas y cooldowns", desc = "al entrar al juego, avisa de cooldowns listos y de tareas diarias o semanales pendientes", kinds = {} },
  { key = "logros", name = "Logros", desc = "cuando alguien consigue un logro", kinds = { "ach" } },
  { key = "eventos", name = "Eventos y armario", desc = "empieza un evento, cosas nuevas en el armario", kinds = { "event_start", "event", "cosmetic" } },
  { key = "diario", name = "Diario", desc = "la mascota ha escrito en su diario", kinds = { "diary" } },
}
ns.NOTIF_KIND = {}
for _, cat in ipairs(ns.NOTIF_CATS) do for _, k in ipairs(cat.kinds) do ns.NOTIF_KIND[k] = cat.key end end

ns.ALERT_TYPES = {
  hatch = true, stage = true, branch = true, legend = true, named = true,
  sick = true, rescue_start = true, rescued = true, death = true,
  capricho = true, bday = true, cosmetic = true,
  exp_vote = true, exp_start = true, exp_back = true, exp_reject = true,
  season = true, season_last = true, prize = true, ach = true, diary = true,
  pot = true, event_start = true, event = true, persona = true, boss_vote = true, boss_start = true, boss_fight = true, boss_win = true, boss_lose = true, boss_reject = true,
  tour_open = true, tour_draw = true, tour_win = true, tour_cancel = true,
}

-- Wowdle: una palabra de WoW al dia, la misma para toda la guild.
-- IMPORTANTE: no reordenar la lista; las palabras nuevas se anaden AL FINAL.
ns.WOWDLE_EPOCH = 20774     -- dia (hora de Espana) del 17/11/2026 = Wowdle n.1
ns.WOWDLE_TRIES = 6
ns.WOWDLE_CHIPS = 20        -- fichas = 20 x (7 - intentos): de 120 (a la primera) a 20 (a la sexta)
ns.WOWDLE_CODED = {
  "TRFTRD",
  "HNZONUD",
  "OAYLIWHH",
  "CGCSJ",
  "TGCCPXP",
  "OYYBYCOK",
  "MGCLV",
  "CJFEYACG",
  "NGKQN",
  "TRFTLD",
  "NOPTJ",
  "EKOWGD",
  "QAYQG",
  "QTBDRWOL",
  "VPHFSBHT",
  "IOPDV",
  "EEWLND",
  "OOGUG",
  "HUWUH",
  "LDON",
  "AMSASTL",
  "DGMHV",
  "QKDSV",
  "OQIWMJZ",
  "XNGHPR",
  "KAKTMVWT",
  "CWUYDAOA",
  "UUCHZ",
  "THTN",
  "CGCTJ",
  "HRTVJ",
  "YOUN",
  "XJZUSN",
  "GJWKLH",
  "QHBN",
  "FVTSJ",
  "VZSUM",
  "KQUKSAWH",
  "QUWBJ",
  "BXRKN",
  "PRPKMV",
  "BTNBV",
  "TRQTPR",
  "DGULTNFH",
  "SARPIKM",
  "LRSKPR",
  "PDUN",
  "JJPNJD",
  "JAEFVXZ",
  "TXGTBD",
  "SGEEI",
  "EGRQN",
  "IXFMVKZ",
  "SQPAOJL",
  "XGZIFXL",
  "PXCEEGY",
  "XJIKCQ",
  "HAOZMQ",
  "PDQM",
  "GAWIRD",
  "QRLOV",
  "PUOOCV",
  "GDSKTR",
  "XNAIJR",
  "UMKQSGW",
  "TDZN",
  "QAPASOL",
  "DGCHJ",
  "UPFHQMCK",
  "JDOB",
  "YWCA",
  "TLLN",
  "VXHSIABT",
  "ADXN",
  "TQIHVFL",
  "HXFKG",
  "TMVOUXZ",
  "XACYCR",
  "WQJYBJZ",
  "WPLSMUZH",
  "HHNR",
  "TAEPVXL",
  "BDLB",
  "RXJTRR",
  "EPIBJD",
  "NMINPYS",
  "ZAMDSO",
  "OHWTHNFH",
  "ZGISIPSK",
  "JMQWEUC",
  "NUXWOZP",
  "SKWLNR",
  "SGMYV",
  "TUEASOL",
  "DKCTJ",
  "JMSWMRZ",
  "EKWLKR",
  "XAOFND",
  "QXBXBD",
  "JRBB",
  "TGIWMRL",
  "MXHSYACG",
  "LEKWCRZ",
  "QRGBMQ",
  "JXVN",
  "PDQAYU",
  "SMXNJSL",
  "EUAXHD",
  "JLUB",
  "FTLDJ",
  "YJCN",
  "LGOIIAWT",
  "FNGMGD",
  "LXUZCU",
  "IMKWMRL",
  "LZVNHOL",
  "GNBBXD",
  "LOCEQYP",
  "GXZHQR",
  "JDDN",
  "NMCWYOL",
  "SKTDV",
  "EUWTBR",
  "BROUV",
  "FJPHQD",
  "XRSGBD",
  "NTMNPUOK",
  "PJBSYV",
  "JDSKRH",
  "MONEM",
  "QRHBAR",
  "MGYPV",
  "NGRYV",
  "NGRJUKD",
  "TJGMCO",
  "LEGWEGD",
  "IBDTBD",
  "PHHB",
  "NDTN",
  "IOPBJ",
  "DUQHZ",
  "VJWHJACG",
  "ZQDEMRL",
  "WPASLNFB",
  "QRON",
  "WDQNZR",
  "HGCHV",
  "KJNNQJHT",
  "AMSWSJZ",
  "XASTLW",
  "HZXQJRL",
  "QODJV",
  "BXAYV",
  "BSTWJ",
  "OHJHVRHN",
  "ZJFBYQ",
  "JQIRFFL",
  "DDLLIWHT",
  "WGNYJ",
  "HXFFJ",
  "PVLBJ",
  "CAKEI",
  "GDSKLR",
  "AAIPVML",
  "FXXEN",
  "CUEYI",
  "GXFVCO",
  "ZMEWEUC",
  "HROUJR",
  "DPFHWVOG",
  "VDRYVRZ",
  "IURQM",
  "GONXV",
  "JAOLAR",
  "KGTDV",
  "WJHBPR",
  "PXJV",
  "QRFCV",
  "QGNJJ",
  "XXUB",
  "UOEQI",
  "NJPTJL",
  "RTLQIAWT",
  "MOMHJ",
  "YUKB",
  "KRYQXRXH",
  "IRLB",
  "BREQM",
  "QKCHJ",
  "GXZEYU",
  "WXAUPD",
  "IOOHV",
  "CWUSXAOA",
  "CNFUEWOL",
  "QRBXPR",
  "FYAYV",
  "JMINFZL",
  "ZKWCJ",
  "KDSKPD",
  "XAIXLR",
  "CONB",
  "FXGJSH",
  "OXPHJG",
  "KQWAOYL",
  "ZTMBEMCK",
  "EHUN",
  "NTMHIAHH",
  "AJCKFXOK",
  "KLVN",
  "MUKB",
  "NXULEWHX",
  "JAIPFFL",
  "MPHFVNXH",
  "WORYV",
  "TGMYJ",
  "FXQE",
  "WMEPBTZ",
  "CUWIV",
  "DAPLV",
  "RTRZHGC",
  "SUMEO",
  "OHWZVLVT",
  "EDBB",
  "ZGSWTZL",
  "DOWE",
  "EWWEJR",
  "PRAN",
  "IBQTKD",
  "KMCWSGY",
  "NGEQM",
  "TQUWMRL",
  "CMDLJXZ",
  "PDBN",
  "FJGMMQ",
  "QAWFJ",
  "UXZWB",
  "MOXEI",
  "HXZWOFL",
  "TMEVBTL",
  "HLVNPZS",
  "BXPDV",
  "SWMQGD",
  "KDVN",
  "EAHAYV",
  "AXJB",
  "XTZZVROG",
  "HATIJ",
  "KGIKUGC",
  "BDON",
  "JDFJJIL",
  "GRIWYG",
  "OMILJGD",
  "PBPZV",
  "XTVTPXGT",
  "EWRNGQ",
  "OHNQIUZT",
  "QJRXPD",
  "WDFBFZL",
  "CXFDRLWH",
  "TRSECV",
  "AUCHJ",
  "TATDJRL",
  "HDHQFXZ",
  "DXLHWOOE",
  "TRSWPD",
  "OGRNHKY",
  "JDZPJIZ",
  "AUKWOKD",
  "MPMSMUZH",
  "CPLFIAOL",
  "LJZVMQ",
  "QDON",
  "LDATLR",
  "CXFZJ",
  "JGCACXL",
  "BPAMEACL",
  "SAPTV",
  "MAYQM",
  "ADHN",
  "HXTVJ",
  "NHZN",
  "YCCY",
  "XRFBMQ",
  "IBQNBR",
  "GXBXHR",
  "GJRXLD",
  "KCNNVLVT",
  "LRSKZD",
  "MJWGMUZH",
  "GAPWJ",
  "WJZFMQ",
  "JMDLBTL",
  "HYLHFZZ",
  "KDXN",
  "PZUEDOZ",
  "ZPHCEAWT",
  "JRJB",
  "GRSKTR",
  "CGTDZ",
  "IMEZFXL",
  "DGCJV",
  "ADRN",
  "KGGZHDFT",
  "KAWYMV",
  "UAXRV",
  "DGDSJ",
  "WJGMPH",
  "TKWBJ",
  "JTZIFXL",
  "TJFVFH",
  "QRHKGO",
  "TXQBMQ",
  "FACGAH",
  "GACYV",
  "XXFGCR",
  "MTHSEDFH",
  "BXMEG",
  "MAIPVTL",
  "MURHJ",
  "WMCWEOY",
  "HBLATZL",
  "DACQM",
  "KQJPJTZ",
  "MKNXZ",
  "MPNDHAOE",
  "TGIWEOY",
  "JMDLFUY",
  "FDWMPH",
  "AMCAOZZ",
  "BXXQN",
  "JXUTRD",
  "YLZR",
  "QDFDQJUZ",
  "OCWZRCOK",
  "VJXTVA",
  "OQINFXZ",
  "YQJKSZP",
  "HZTEBTZ",
  "HTZCJ",
  "LPHPYNHX",
  "GXVXRH",
  "FXZOYU",
  "CUCHBTZ",
  "IGNXV",
  "RXMSSAWT",
  "UORHZ",
  "YCIE",
  "IUKRLQ",
  "LEKKRAP",
  "EGCTJ",
  "ARTN",
  "KQINPZL",
  "VGKHBTO",
  "NGXKO",
  "TQIYBJZ",
  "OHJDGCFH",
  "WGDXE",
  "XAIVFD",
  "MDFLMUZH",
  "ZXZCGQ",
  "ZMKESUD",
  "IUCTV",
  "GQGAMOY",
  "WKCTZ",
  "EAQTLR",
  "QDFEMF",
  "LEHQJBL",
  "TDKN",
  "MJZB",
  "PXVN",
  "UMIWOPL",
  "GJABLR",
  "JXVNJMZ",
  "RAPIJ",
  "LJQAYV",
  "WDHRXAIH",
  "IAPLJ",
  "SQTDVFL",
  "ZNBXLR",
  "UGCJV",
  "KDOB",
  "SKXXRR",
  "KELDRMWS",
  "PDGB",
  "KXPEGQ",
  "DGXFJ",
  "LPFKIBHT",
  "WGWBZ",
  "CUEQN",
  "IKCEZ",
  "GXAXRD",
  "BTAHWCFH",
  "ZXZVYQ",
  "JNGMGQ",
  "RRSUJD",
  "THTB",
  "ZMCRBPP",
  "FTNDVJBH",
  "JAJPVXL",
  "PPHSEBAT",
  "AAGWDOZ",
  "MRLCV",
  "TLVB",
  "JAIWAUY",
  "EDZE",
  "OOYZV",
  "LJFIGD",
  "XJBJSH",
  "CUXRV",
  "TDSGRH",
  "DUDJV",
  "AUXRD",
  "EBOERR",
  "TGMBZ",
  "TMHQJTL",
  "UDSLMV",
  "PDZB",
  "XRSKPD",
  "YURNYU",
  "LZVIJMZ",
  "QNRBTK",
  "WDZOJUY",
  "ZGCMGRDX",
  "ECOJSH",
  "PNSKMB",
  "GJGBLR",
  "UPYKXQOL",
  "NGUFSWSL",
  "NLKB",
  "NGRNEOL",
  "ZAYFEAWT",
  "DUXKI",
  "KDRAOUC",
  "WRZNPR",
  "JMCWNGC",
  "IMEZJJZ",
  "LEVJDOL",
  "MDWHRNFH",
  "MOOUM",
  "XDLSVNBW",
  "NGJWOUD",
  "GQOFYQ",
  "ZGCMGNGT",
  "QJYQVNFH",
  "LETWNGD",
  "ZADXSGD",
  "JUSVFD",
  "OQTDJFZ",
  "IDLFVRL",
  "KDGTLR",
  "LJNTLD",
  "FRRN",
  "WDSKRH",
  "HAIBBD",
  "UXFSJ",
  "VNZTRR",
  "FPHBPNSY",
  "EAPBJ",
  "FJFKGO",
  "GXQBLD",
  "NUYZZ",
  "ZGIUSLOK",
  "FXUB",
  "QUWLJ",
  "WPALEMOK",
  "OGGYJ",
  "MGIXPRR",
  "SOGQG",
  "ZRSGRR",
  "CGYTV",
  "WRUBJR",
  "XAWGCR",
  "NGRCV",
  "LJYDYU",
  "KDZWYQ",
  "DGCDZ",
  "TGYQM",
  "QRLJV",
  "KASFGR",
  "JQXQFXL",
  "QKCBV",
  "JDZOUGW",
  "VJDMMU",
  "DKDJV",
  "DUMHZ",
  "WPTLSAFT",
  "AKIWOJP",
  "WOFTV",
  "FRPAF",
  "UPLZDQOG",
  "XDSKAD",
  "UXZBG",
  "XNFKMU",
  "GXZBLD",
  "GVTN",
  "XQFTJO",
  "KXHAGN",
  "CGYSJ",
  "BTFHUDWT",
  "MGCZXDFT",
  "NMICPRL",
  "YGAQMVOK",
  "OOPLZ",
  "HTZBG",
  "MRLLZ",
  "ADREEUC",
  "DJTBPR",
  "IUYWJ",
  "ADWF",
  "IUWQGU",
  "GUCZV",
  "XASZSD",
  "LJMPYNRT",
  "JPHCEUOK",
  "ZQTNFZZ",
  "KDHN",
  "QRXN",
  "RRXB",
  "WKWUI",
  "BHPZV",
  "NMCHJTL",
  "QJUQHROG",
  "HEVOJTZ",
  "WTWZRRQH",
  "PXOUI",
  "TNNNLD",
  "ZMXNBJZ",
  "KQDKOOZ",
  "IWWZKD",
  "JLON",
  "IGCWYU",
  "ZMIZJTL",
}
-- La lista va cifrada para que no baste con abrir este archivo para ver la palabra del dia.
-- Para anadir palabras: ns.WordleEncode("PALABRA") da el texto que hay que anadir AL FINAL.
local function wshift(w, sign)
  local L, out = #w, {}
  for k = 1, L do
    local c = string.byte(w, k) - 65
    out[k] = string.char((c + sign * (5 * k + 3 * L + 7)) % 26 + 65)
  end
  return table.concat(out)
end
function ns.WordleEncode(w) return wshift(w, 1) end
ns.WOWDLE_WORDS = {}
for i, w in ipairs(ns.WOWDLE_CODED) do ns.WOWDLE_WORDS[i] = wshift(w, -1) end

---------------------------------------------------------------------------
-- Eventos del calendario (fechas en hora de Madrid, ambas incluidas).
-- costume: lo que lleva puesto durante el evento (y se desbloquea para siempre al participar)
---------------------------------------------------------------------------
ns.EVENT_ORDER = { "aniversario", "invierno", "inocentes", "nochevieja", "reyes", "amor", "carnaval", "solsticio", "cerveza", "halloween", "cumple" }
ns.EVENTS = {
  aniversario = { name = "Aniversario de WoW", from = { 11, 23 }, to = { 11, 30 }, costume = "vela",
    desc = "El 23 de noviembre toda la XP vale doble. Quien participe desbloquea la Vela de aniversario.",
    lines = { "¡Feliz cumpleaños, World of Warcraft! ¿Hay tarta?", "Dicen que antes esto era todo campo. Y múrlocs.", "*sopla una vela imaginaria*", "¡Cuántos años, y Hogger sigue ahí!" },
    diary = { "Hoy es el aniversario de WoW. Me he puesto mi vela y nadie me ha cantado. Lo apunto.", "Aniversario de WoW: he pedido un deseo. No os lo digo, que no se cumple (es comida).", "Llevamos años en Azeroth y seguimos muriendo igual. Qué bonita tradición." } },
  invierno = { name = "Festival de Invierno", from = { 12, 15 }, to = { 1, 2 }, costume = "gorroinv",
    desc = "Calendario de adviento: abre un regalo al día. Además, se puede retar al Abuelo Invierno de saldo.",
    lines = { "¡Jo, jo, jo! Bueno, solo «jo».", "¿Me habéis traído algo? ¿Algo de comer?", "*hace un muñeco de nieve con forma de múrloc*", "Huele a turrón. O a jabalí asado. Me valen los dos." },
    diary = { "Hoy he abierto un regalo y era un calcetín. Uno. Sin pareja.", "Me he puesto el gorro de invierno. Estoy guapísima, no hace falta que lo digáis.", "Alguien ha dejado nieve en la posada. He sido yo. Perdón." } },
  inocentes = { name = "Día de los Inocentes", from = { 12, 28 }, to = { 12, 28 }, costume = "nariz",
    desc = "Hoy la mascota gasta bromas. Y en la tragaperras, tres calaveras pagan x5. ¡Inocente!",
    lines = { "¡Me he muerto! ...¡Inocente!", "Os he cambiado las fichas por botones. ...Que no, que es broma.", "*te pega un monigote en la espalda*", "Hoy no me creáis nada. Ni esto." },
    diary = { "Hoy he gastado 14 bromas. Me han pillado en 2. Soy un genio.", "Le he dicho a toda la guild que me había muerto. Nadie lloró. Lo apunto también.", "Día de los Inocentes: lo mejor del año, con diferencia." } },
  nochevieja = { name = "Nochevieja", from = { 12, 31 }, to = { 1, 1 }, costume = "gafas2027",
    desc = "A medianoche, campanadas: cómete las 12 uvas a tiempo (una cada 3 segundos) y gana fichas.",
    lines = { "¿Tenéis las uvas preparadas?", "Este año prometo no morirme. Bueno, intentarlo.", "*se pone las gafas de Año Nuevo al revés*", "¡Feliz año! (por si acaso, ya lo digo)" },
    diary = { "Mis propósitos para el año nuevo: comer, comer y que no me matéis.", "Último día del año. Gracias por cuidarme (a los que me cuidasteis). Al resto: tomo nota.", "Las campanadas me ponen nerviosa. ¿Y si me atraganto con una uva?" } },
  reyes = { name = "Día de Reyes", from = { 1, 6 }, to = { 1, 6 }, costume = "coronareyes",
    desc = "Los Reyes premian al mejor cuidador del año y dejan carbón a quien más murió.",
    lines = { "¿Os habéis portado bien? Yo sí. Casi siempre.", "Yo pedí un pez. Uno grande.", "*se pone la corona torcida*", "El roscón, ¿para cuándo?" },
    diary = { "Hoy han venido los Reyes. A mí me han traído una piedra. Brilla un poco. La quiero.", "Ya sé quién se ha llevado el carbón. No digo nada, pero me río.", "Me ha tocado la sorpresa del roscón. Era una figurita de Hogger. Inquietante." } },
  amor = { name = "Amor en el aire", from = { 2, 7 }, to = { 2, 21 }, costume = "lazo",
    desc = "Cada día la mascota se enamora de alguien. Puedes mandar una carta de amor anónima (una al día).",
    lines = { "*suspira mirando al infinito*", "¿Tú crees en el amor a primera vista? Yo sí, con el pescado.", "Me late el corazón muy fuerte. Puede que sea hambre.", "Hoy todo huele a rosas. Y a múrloc." },
    diary = { "Estoy enamorada. No sé de quién todavía, pero estoy enamorada.", "Alguien me ha mirado raro hoy. Creo que es amor. O que tengo algo en la cara.", "El amor está en el aire. También el olor de la pescadería." } },
  carnaval = { name = "Carnaval", costume = "antifaz", carnaval = true,
    desc = "Cada día, un disfraz distinto. Quien participe desbloquea el Antifaz de carnaval.",
    lines = { "¿A que no sabes quién soy?", "Hoy voy de incógnito. Shhh.", "*da vueltas para lucir el disfraz*", "Mi disfraz es mejor que el tuyo. Es un hecho." },
    diary = { "Hoy me he disfrazado y nadie me ha reconocido. O no se han fijado. Prefiero lo primero.", "Carnaval: el único día en que mis pintas son normales.", "Me he comido el confeti. No lo recomiendo." },
    disguises = { "de múrloc", "de Hogger en miniatura", "de esqueleto", "de gnomo ingeniero", "de dragón de papel", "de fantasma de sábana" } },
  solsticio = { name = "Fuego del Solsticio", from = { 6, 21 }, to = { 7, 5 }, costume = "flores",
    desc = "La pesca da el doble de XP. Y una vez al día podéis saltar la hoguera con ella (con cuidado).",
    lines = { "¡Qué calor! ¿Vamos a la playa?", "*mira la hoguera con ganas de saltar*", "Huele a sardinas asadas. Me encanta el verano.", "Este año salto más alto. O me chamusco. Una de dos." },
    diary = { "Hoy he saltado la hoguera. Tengo menos pelo que ayer, pero más gloria.", "Noche de hogueras: he quemado mis malos recuerdos. Y una bota de alguien.", "Verano: pesca doble, calor doble, siestas dobles." } },
  cerveza = { name = "Fiesta de la cerveza", from = { 9, 20 }, to = { 10, 6 }, costume = "jarra",
    desc = "La mascota está muy «contenta». Las apuestas ganadoras en los dados pagan un 10% más.",
    lines = { "Hip. ¿Quién ha movido el suelo?", "Os quiero mucho a todos. ¡A TODOS! Hip.", "*canta una canción enana desafinando*", "Una más y me voy. Lo prometo. Hip." },
    diary = { "Hoy he bebido zumo de manzana. Mucho. Bueno, creo que era zumo.", "Ayer canté encima de una mesa. Hoy me duele la cabeza y la dignidad.", "Fiesta de la cerveza: he hecho amigos enanos. No me acuerdo de sus nombres." } },
  halloween = { name = "Halloween", from = { 10, 18 }, to = { 11, 1 }, costume = "calabaza",
    desc = "Una vez al día: truco o trato (caramelos en fichas... o un susto). Y se puede retar al Jinete Sin Cabeza de saldo.",
    lines = { "¡Buuu! ¿Te he asustado? Di que sí.", "¿Truco o trato? Mejor trato. Con chocolate.", "*se esconde dentro de la calabaza*", "Hoy los fantasmas me dan menos miedo que vuestras muertes." },
    diary = { "Hoy me he disfrazado de calabaza. Muy realista: alguien ha intentado hacerme sopa.", "He pedido caramelos por toda la posada. Botín: 3 caramelos y un pelo de gnomo.", "En Halloween todo da miedo. Excepto mi disfraz, que da envidia." } },
  cumple = { name = "Cumpleaños de la guild", costume = "tarta", guild = true,
    desc = "¡Feliz cumpleaños, guild! Toda la XP vale doble hoy.",
    lines = { "¡Felicidades a todos! ¿Quién trae la tarta?", "Otro año juntos. Qué bonito. Qué peligroso.", "*se pone el gorro de cumpleaños*", "¡Que hable el jefe de guild! ¡Que hable!" },
    diary = { "Hoy es el cumpleaños de la guild. Os quiero a todos (hoy sí).", "Un año más aguantándoos. Y vosotros a mí, que también tiene mérito.", "He soplado las velas de la guild. Ahora toca un año de buena suerte. O eso dicen." } },
}
-- mensajes de las inocentadas (solo en pantalla, no cambian nada)
ns.INOCENTADAS = {
  "¡La mascota ha muerto!", "¡Has ganado el bote común: 99.999 fichas!", "Un oficial te ha quitado todas las fichas.",
  "¡La mascota se ha escapado con el banco de la guild!", "¡Nuevo jefe: Hogger, versión 60 élite!",
}

---------------------------------------------------------------------------
-- Roster de la guild: rol de cada personaje y si es main o alter
---------------------------------------------------------------------------
ns.ROLE_ORDER = { "tank", "heal", "dps" }
ns.ROLES = {
  tank = { name = "Tanque", plural = "Tanques" },
  heal = { name = "Sanador", plural = "Sanadores" },
  dps  = { name = "DPS", plural = "DPS" },
}
ns.CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID",
  "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER" }
-- roles que puede hacer cada clase (los botones del roster solo ofrecen estos)
function ns.ClassCanRole(cls, role)
  local d = ns.CLASSES[cls or ""]
  if not d then return ns.ROLES[role or ""] ~= nil end -- clase desconocida: cualquiera
  for _, r in ipairs(d.roles) do if r == role then return true end end
  return false
end
ns.CLASSES = {
  WARRIOR = { name = "Guerrero", color = "ffc69b6d", roles = { "tank", "dps" } },
  PALADIN = { name = "Paladín", color = "fff48cba", roles = { "tank", "heal", "dps" } },
  HUNTER = { name = "Cazador", color = "ffaad372", roles = { "dps" } },
  ROGUE = { name = "Pícaro", color = "fffff468", roles = { "dps" } },
  PRIEST = { name = "Sacerdote", color = "ffffffff", roles = { "heal", "dps" } },
  SHAMAN = { name = "Chamán", color = "ff0070dd", roles = { "heal", "dps" } },
  MAGE = { name = "Mago", color = "ff3fc7eb", roles = { "dps" } },
  WARLOCK = { name = "Brujo", color = "ff8788ee", roles = { "dps" } },
  DRUID = { name = "Druida", color = "ffff7c0a", roles = { "tank", "heal", "dps" } },
  DEATHKNIGHT = { name = "Caballero de la Muerte", color = "ffc41e3a", roles = { "tank", "dps" } },
  MONK = { name = "Monje", color = "ff00ff98", roles = { "tank", "heal", "dps" } },
  DEMONHUNTER = { name = "Cazador de demonios", color = "ffa330c9", roles = { "tank", "dps" } },
  EVOKER = { name = "Evocador", color = "ff33937f", roles = { "heal", "dps" } },
}

-- Anuncio de reclutamiento (cada uno el suyo, guardado en su PC)
ns.RECRUIT_DEFAULT = "Sons of Odyn, hermandad proveniente de retail con experiencia en raideo mítico recluta para raid, mazmorras, leveo y demás /w para mas info"
ns.RECRUIT_MIN, ns.RECRUIT_MAX, ns.RECRUIT_EVERY = 3, 60, 15 -- minutos

-- Profesiones que se reconocen al leer las habilidades del personaje (nombres en espanol y en ingles)
ns.PROFESSIONS = {
  ["Alquimia"] = true, ["Herrería"] = true, ["Encantamiento"] = true, ["Ingeniería"] = true, ["Herboristería"] = true,
  ["Peletería"] = true, ["Minería"] = true, ["Desuello"] = true, ["Sastrería"] = true, ["Costura"] = true,
  ["Marroquinería"] = true, ["Botánica"] = true, ["Desollar"] = true, ["Desollado"] = true, ["Curtido"] = true, ["Joyería"] = true,
  ["Inscripción"] = true, ["Cocina"] = true, ["Primeros auxilios"] = true, ["Pesca"] = true, ["Arqueología"] = true,
  ["Alchemy"] = true, ["Blacksmithing"] = true, ["Enchanting"] = true, ["Engineering"] = true, ["Herbalism"] = true,
  ["Leatherworking"] = true, ["Mining"] = true, ["Skinning"] = true, ["Tailoring"] = true, ["Jewelcrafting"] = true,
  ["Inscription"] = true, ["Cooking"] = true, ["First Aid"] = true, ["Fishing"] = true, ["Archaeology"] = true,
}
ns.PROF_ES = { Alchemy = "Alquimia", Blacksmithing = "Herrería", Enchanting = "Encantamiento", Engineering = "Ingeniería",
  Herbalism = "Herboristería", Leatherworking = "Peletería", Mining = "Minería", Skinning = "Desuello", Tailoring = "Costura",
  Jewelcrafting = "Joyería", Inscription = "Inscripción", Cooking = "Cocina", ["First Aid"] = "Primeros auxilios",
  Fishing = "Pesca", Archaeology = "Arqueología" }
-- otros nombres que usa el cliente en espanol (Forever/Classic) -> el nombre que mostramos
ns.PROF_ALIAS = { ["Sastrería"] = "Costura", ["Marroquinería"] = "Peletería", ["Curtido"] = "Peletería",
  ["Botánica"] = "Herboristería", ["Desollar"] = "Desuello", ["Desollado"] = "Desuello" }

-- Nombres de las 3 especializaciones de cada clase (el numero de spec es el de la lista; SOLO AÑADIR, no reordenar)
ns.SPEC_NAMES = {
  WARRIOR = { "Armas", "Furia", "Protección" }, PALADIN = { "Sagrado", "Protección", "Reprensión", "Shockadin" },
  HUNTER = { "Bestias", "Puntería", "Supervivencia", "Supervivencia cuerpo a cuerpo" }, ROGUE = { "Asesinato", "Combate", "Sutileza" },
  PRIEST = { "Disciplina", "Sagrado", "Sombras" }, SHAMAN = { "Elemental", "Mejora", "Restauración" },
  MAGE = { "Arcano", "Fuego", "Escarcha" }, WARLOCK = { "Aflicción", "Demonología", "Destrucción" },
  DRUID = { "Equilibrio", "Feral", "Restauración", "Feral tanque" }, DEATHKNIGHT = { "Sangre", "Escarcha", "Profano" },
}

-- Profesiones con recetas compartidas: el registro RC lleva el numero de esta lista. SOLO AÑADIR AL FINAL.
ns.RECIPE_PROFS = { "Alquimia", "Herrería", "Encantamiento", "Ingeniería", "Peletería", "Minería", "Costura", "Joyería",
  "Inscripción", "Cocina", "Primeros auxilios", "Herboristería", "Desuello", "Pesca", "Arqueología" }
ns.RECIPE_PROF_N = 15 -- (la simulacion no puede leer ns.RECIPE_PROFS: se traduce con el idioma)
ns.RECIPE_CHUNK, ns.RECIPE_MAX_CHUNKS = 170, 24 -- letras por registro y registros por profesion

-- Huecos de equipo que se comparten (en este orden). Camisa y tabardo no cuentan.
ns.GEAR_SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
ns.SLOT_NAMES = { [1] = "Cabeza", [2] = "Cuello", [3] = "Hombros", [15] = "Espalda", [5] = "Pecho", [9] = "Muñecas",
  [10] = "Manos", [6] = "Cintura", [7] = "Piernas", [8] = "Pies", [11] = "Anillo", [12] = "Anillo", [13] = "Abalorio",
  [14] = "Abalorio", [16] = "Mano derecha", [17] = "Mano izquierda", [18] = "A distancia" }
-- colores de calidad: gris, blanco, verde, azul, morado, naranja, rojo/legendario
ns.QUALITY_COLORS = { [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee", [5] = "ffff8000", [6] = "ffe6cc80", [7] = "ff00ccff" }
-- Fotos de perfil: displayId de NPC por raza y sexo (M/F). Verificados con los datos de Wowhead (Character.Race/Gender).
-- Solo se pueden AÑADIR al final de cada lista: los mazos diarios dependen del orden.
ns.PHOTOS = {
  humano = {
    M = { 3167, 5566, 4996, 1357, 1434, 1494, 4592, 4893, 13891, 13895, 1429, 1431, 1433, 1484, 1499, 1504, 1507, 1688, 1736, 1756, 3246, 3354, 5072, 5073, 5080, 5082, 5128, 5548, 5728, 15115 },
    F = { 5444, 1450, 1498, 1526, 2993, 15455, 1440, 1444, 1448, 1469, 1495, 5546, 7669, 176, 1441, 1449, 1482, 1523, 1692, 1856, 2375, 2400, 2481, 2521, 3133, 3270, 3330, 3367, 3463, 3630 },
  },
  enano = {
    M = { 3045, 3086, 3103, 3088, 4950, 1354, 1355, 1362, 1363, 1376, 1567, 1569, 1570, 1598, 1622, 1623, 1683, 1684, 1891, 2790, 3388, 3389, 3391, 3392, 3393, 3394, 3395, 3396, 3397, 3398, 3399, 3400, 3401, 3406, 3407, 3408, 3409, 3410, 3411, 3412, 3413, 3414, 3415, 3416, 3417, 3418, 3419, 3420, 3421, 3422, 3423, 3424, 3425, 3426, 3427, 3428, 3429, 3430, 3431, 3433, 3434, 3435, 3436, 3438, 3513, 3558, 4890, 5105, 5106, 5131, 5648, 10109, 10110, 10111, 11899, 12065, 12474, 12967, 15134, 126743, 143532, 144321, 144653, 145018, 145048, 148468, 148471, 149207, 2363 },
    F = { 2999, 14754, 3405, 1651, 1981, 3838, 5040, 7808, 9253, 11752, 140654, 145046, 146689, 148470, 1286, 1404, 1839, 1850, 1927, 2036, 3049, 3051, 3060, 3063, 3066, 3071, 3764, 3840, 4965, 7754 },
  },
  gnomo = {
    M = { 3055, 6072, 7331, 1930, 2891, 3440, 3441, 3607, 4775, 4864, 6973, 7038, 7852, 9211, 10215, 10216, 1832, 2071, 2872, 3040, 3105, 3110, 3113, 3116, 3314, 3403, 3469, 3568, 3733, 4316 },
    F = { 3121, 3125, 5093, 7039, 12940, 145047, 3106, 3108, 3119, 3120, 3124, 3562, 3569, 3584, 5017, 5018, 5033, 5042, 6975, 6976, 7119, 8478, 9131, 9331, 9818, 10569, 10571, 10575, 10620, 10722 },
  },
  elfo_noche = {
    M = { 2245, 2247, 2249, 2270, 1732, 1542, 5071, 1285, 1706, 1722, 1770, 1956, 2063, 2192, 2257, 2263, 2267, 2273, 2277, 3131, 3444, 4160, 4172, 4201, 4237, 4271, 4401, 4415, 4485, 5440 },
    F = { 2199, 2213, 2217, 5439, 1708, 7602, 14873, 2232, 2233, 2203, 2196, 2197, 2198, 2201, 2202, 2205, 2206, 2210, 2211, 10624, 2216, 2231, 2208, 2214, 1700, 1719, 1914, 2058, 2209, 2224 },
  },
  orco = {
    M = { 1872, 4464, 1619, 1379, 1393, 1329, 1315, 1883, 1386, 3753, 3755, 3884, 4209, 4259, 4296, 4515, 4611, 5307, 5705, 5729, 5730, 9151, 9213, 9470, 9794, 9798, 10009, 10010, 10038, 10071, 10570, 12089, 14371, 15139, 144648, 144933, 145036, 145037, 1275, 1653, 1876, 1877, 1880, 1881, 1884, 1885, 1886, 3736, 3737, 3738, 3739, 3740, 3741, 3742, 3743, 3744, 3745, 3746, 3747, 3748, 3749 },
    F = { 1358, 4728, 11871, 11901, 145031, 148335, 148947, 1875, 1878, 1879, 12477, 1312, 1333, 1378, 1389, 2577, 3850, 3953, 4046, 4191, 4196, 4352, 4356, 4496, 4502, 4702, 4706, 4964, 6005, 6392 },
  },
  no_muerto = {
    M = { 2620, 2622, 2648, 2810, 3862, 2646, 1027, 1577, 1584, 1590, 1606, 1660, 1838, 2137, 2612, 2619, 2628, 2635, 2643, 2650, 2655, 2852, 2859, 3516, 3533, 3548, 3674, 3680, 3864, 4006 },
    F = { 2657, 2661, 2667, 1029, 1592, 1601, 1633, 1637, 1814, 2656, 2663, 2666, 2671, 2674, 2858, 3130, 3520, 3540, 3544, 3650, 3657, 3677, 3883, 4009, 4041, 4053, 4058, 4108, 4122, 4129 },
  },
  tauren = {
    M = { 4307, 3823, 2098, 2104, 2090, 2100, 2083, 2092, 2093, 2094, 2101, 2091, 2099, 2086, 2084, 2085, 2089, 2097, 2095, 1624, 2578, 3129, 3776, 3795, 3810, 3818, 3845, 4289, 4517, 4952 },
    F = { 3820, 2110, 2109, 2126, 2127, 2108, 2116, 2118, 2119, 2114, 2117, 2125, 2111, 2107, 2124, 15631, 1322, 2123, 2579, 3779, 3797, 3807, 3867, 4375, 4529, 5487, 6831, 7376, 7625, 8356 },
  },
  troll = {
    M = { 4068, 4072, 4074, 4075, 4083, 4086, 4532, 4537, 4577, 4078, 4082, 4609, 4610, 5370, 5605, 5608, 5610, 5612, 5613, 5626, 7037, 9768, 9911, 10171, 5611, 4071, 4228, 13089, 1976, 4001 },
    F = { 14759, 4526, 7040, 9262, 11734, 144913, 145038, 148391, 4085, 4087, 4089, 1882, 2734, 3992, 4002, 4357, 4362, 4770, 4780, 6414, 6484, 6498, 6536, 6679, 6998, 9677, 10249, 10663, 11204, 11442 },
  },
}
