-- Grindr: datos (perfiles de broma) y logica determinista. Todo lo que cambie el mazo diario obliga a subir ns.PROTO.
-- Los textos de los perfiles se traducen en Locale_data_en.lua; los nombres inventados no se traducen.
local _, ns = ...

ns.GRINDR_BIOS = {
  humano = {
    M = {
      "Defensor de Ventormenta. Mi armadura brilla mucho; mis excusas, todavía más.",
      "Busco a alguien que me entienda. Me han dicho que hablo demasiado de mi caballo.",
      "Fontanero de Villadorada. Si hay fuga, yo la arreglo. Si no la hay, también sé encontrarla.",
      "Anduin es mi mejor amigo. No, no me ha presentado a nadie. Ya lo he preguntado.",
      "Mido 1,80, huelo a cuero y a poco dinero. Soy un partidazo.",
      "Padre de tres lechónes de Elwynn. Disponible para ser el tuyo (papá, no lechón).",
      "Si me invitas a una pinta, te cuento cómo casi maté a Hogger. Spoiler: casi.",
    },
    F = {
      "Sacerdotisa de día. De noche también, pero eso me lo guardo.",
      "Busco un hombre fuerte y con casa propia. Si tiene montura, mejor.",
      "Costurera con buen ojo para las medidas. Para las otras cosas, también.",
      "Mi hermano es capitán de la guardia. No lo menciones en la primera cita.",
      "Soy maga: se hacer pan, agua y desaparecer despues de cenar.",
      "Me llaman la dama de Elwynn porque nadie me ha domado. Todavia.",
      "Sé cabalgar. Caballos, grifos, lo que haga falta. Referencias, a la salida.",
    },
  },
  enano = {
    M = {
      "Herrero de Forjaz. Mi martillo es famoso en toda la montana. Preguntad por ahi.",
      "Mido poco, pero la barba compensa. Y la cerveza también.",
      "Minero. Llevo toda la vida picando. Mi mayor tesoro es una veta... y mi bota de vino.",
      "Si no hueles a cerveza y a forja, no es amor, es un malentendido.",
      "Busco una enana de pelo en pecho. Que sepa lo que quiere y lo diga a gritos.",
      "Me dicen Bola de Hierro. Por la dureza. Y por los cuentos de la mina.",
      "Entro en cuevas oscuras sin miedo y salgo con tesoros. De momento he hablado de la mina.",
    },
    F = {
      "Soy dura como el granito y suave como un cojín de lana. Según el día.",
      "Mi barba es de lo mejor de Dun Morogh. Sí, tengo barba. No, me importa más bien poco.",
      "Cervecera. Mi especialidad es la rubia fuerte. En mi vida también.",
      "Busco un enano con el hacha en su sitio y el orgullo, también.",
      "Soy bajita, pero con muchas ganas. Y buen cuerpo para ser un yunque.",
      "Mi padre dice que no salga con nadie. Mi padre tiene 300 años y un hacha enorme.",
      "Hago un estofado que resucita muertos. Los vivos también quedan encantados.",
    },
  },
  gnomo = {
    M = {
      "Ingeniero. Pequeño, si. Pero muy preciso, muy eficiente y con batería para toda la noche.",
      "Mido poco, pero funciono a la primera. No como mis inventos.",
      "Me han explotado tres casas. Dos eran mias. Busco gente de mente abierta.",
      "Lo que no tengo en altura lo tengo en voltios. Pregunta por mi bobina.",
      "Si necesitas que alguien te monte algo, soy el gnomo adecuado. Instrucciones incluidas.",
      "Pequeño, calvo y adorable. Mi mamá dice que soy guapo. Mi mamá es honesta.",
      "Robot propio. Dice que le gusto. Pero es un robot, así que no cuenta.",
    },
    F = {
      "Ingeniera. Sé montar de todo, sobre todo mala fama. Y un par de cosas más.",
      "Pequeña pero explosiva. Literalmente: no me hagas enfadar con los explosivos cerca.",
      "Pelo rosa, gafas de soldar y cero verguenza. Soy lo que andabas buscando.",
      "Mi taller huele a aceite y a posibilidades. Entra sin llamar. Cuidado con la sierra.",
      "Busco a alguien que no se asuste de mis inventos. Ni de mi risa. Ni de mi tamaño, ya puestos.",
      "Si me quedo corta de altura, me subo a un taburete. Y a lo que haga falta.",
      "Fabrico lo que haga falta, desde relojes hasta problemas. Los segundos son mi especialidad.",
    },
  },
  elfo_noche = {
    M = {
      "Druida de Darnassus. Tengo 8.000 años de experiencia en casi todo. Casi.",
      "Duermo en arboles, en la luna y, si hay suerte, en la tuya.",
      "Silencioso, misterioso y siempre de noche. Pregunta por mi vista nocturna.",
      "Cazador con una pantera. La pantera tiene más citas que yo.",
      "Mido dos metros y tengo orejas largas. Sé lo que estás pensando. Sí.",
      "He vivido mucho, he amado poco y he perdido el rumbo en un bosque tres veces.",
      "No soy viejo, soy vintage. Y mucho más resistente que cualquier humano.",
    },
    F = {
      "Sacerdotisa de Elune. Mi luna es muy grande, y no solo la del cielo.",
      "Cazadora de las sombras. Me gusta acechar, sobre todo cuando no me ven. Sigilosa y ardiente.",
      "Mi cuerpo ha visto diez mil años de luna. Y sigue pidiendo más.",
      "Si me ves en el bosque a las tres de la mañana, no huyas. O si, mejor corre.",
      "Mis orejas son largas y mis pestañas más. Cuidado con el aleteo.",
      "Guardiana de Teldrassil. Tengo un arco y muchas ganas. Y buen pulso.",
      "Soy vieja, pero rejuvenezco cada vez que recibo un cumplido. Dame muchos.",
    },
  },
  orco = {
    M = {
      "Guerrero de Orgrimmar. Me enfado facil, me relajo rapido. Y entre medias, lo rompo todo.",
      "Fuerte, verde y con bastante peor humor del que aparento. Busco a alguien que aguante.",
      "Brazos como troncos. Puedo levantarte con una mano. Y con la otra, la cerveza.",
      "Thrall es mi jefe. Yo me limito a pegar. Pero con mucho cariño.",
      "Si te gustan los colmillos, has llegado al sitio correcto. Se mantienen limpios.",
      "Mi comida favorita es la carne. Mi segunda comida favorita es ver cómo la preparas.",
      "Estoy en tratamiento de ira. Va regular. Pero te traigo flores (arrancadas).",
    },
    F = {
      "Chamana de Durotar. Hablo con los espiritus; con los hombres, menos.",
      "Fuerte, verde y con colmillos a juego con mi mala leche. Un bombon, vamos.",
      "Si buscas una princesa, no soy yo. Si buscas quien te levante del suelo, si.",
      "Mi hacha es grande y mi corazon, más. Pero el hacha, más aun. Ten cuidado.",
      "Me gustan los hombres que no se asustan. Y los que si, también. Que luego se les quita.",
      "Mido dos metros y pico y todo es musculo. Las bromas sobre mi ropa las pago a puñetazos.",
      "Vivo con mis cuatro perros lobo. Si no te gustan, la puerta es la que ves, o mi puno.",
    },
  },
  no_muerto = {
    M = {
      "Renegado de Entrañas. Llevo seis anos muerto y me encuentro mejor que nunca.",
      "Me falta un brazo, pero el otro lo uso por dos. Y mi mente es muy abierta (literalmente).",
      "Tengo la piel fria y el corazon... bueno, no tengo corazon. Pero te escucho.",
      "Busco a alguien con los huesos buenos. O sin ellos, no soy exigente.",
      "Olor corporal: especial. Personalidad: encantadora. Dientes: ¿los suyos? Según el día.",
      "Me levante de la tumba a las seis de la tarde. Ahora estoy libre y disponible, aunque pudriendome.",
      "No tengo pulso, pero tengo ritmo. Bailo, y no solo.",
    },
    F = {
      "Renegada de Entrañas. Resucite hace un tiempo y la piel no me ha dejado de agradecer.",
      "Mi ex me mató. Mi siguiente ex me resucitó. Ahora no tengo ex, solo gusanos.",
      "Tengo la piel azulada, los ojos brillantes y poco que perder. Un partidazo, vamos.",
      "Dicen que estoy muerta por dentro. Falso: también por fuera.",
      "Se me cae un dedo cuando me emociono. Lo tomo como cumplido.",
      "Me gustan los hombres con carne. En el sentido literal: tengo hambre.",
      "Soy fria al tacto y calida de trato. Llévame a una cripta romantica.",
    },
  },
  tauren = {
    M = {
      "Hijo de Cima del Trueno. Soy un toro. Sí, de los de verdad. Sí, con cuernos.",
      "Mido dos metros y medio. Peso lo que un caballo. Pastar es mi hobby.",
      "Busco una vaca que me entienda. Perdon, una tauren. Perdon, una dama.",
      "Mis cuernos son de los más largos de Mulgore. Pregunta por ellos. Con respeto.",
      "Hago yoga con los espiritus. A ti no te va, pero a mí sí.",
      "Fuerte como un buey y tierno como un ternero. Déjame que te embista con cariño.",
      "Mi cuerpo es un templo. Pero un templo muy grande y con cuernos.",
    },
    F = {
      "Druida de Mulgore. Hablo con las plantas, con las estrellas y, si insistes, contigo.",
      "Mido dos metros y soy muy suave. Busco un toro que sepa lo que es la delicadeza.",
      "Cuerno largo y corazon grande. Pregunta por la leche... de mi tribu, claro.",
      "Soy vaca y me enorgullezco. Si me llamas gorda, te embisto. Con cariño.",
      "Me gustan los hombres que no me teman. Los que si, pastan en otro prado.",
      "Sabio y fuerte, pero sobre todo, paciente. Muy paciente. Tardo en decir si.",
      "Cocino cordero. Pregunta en que punto me gusta: 'bien hecho'. Como lo demas.",
    },
  },
  troll = {
    M = {
      "Brujo troll de las Islas del Eco. Vudu, magia y mucho ritmo, mon.",
      "Cuando me emociono, me regenero. Eso se nota en más cosas de las que crees, mon.",
      "Mido dos metros y cuarto y tengo dos colmillos de tamaño considerable. Todo proporcionado.",
      "Mi cuerpo es todo musculo y mi corazon, todo ritmo. Baila conmigo bajo la luna.",
      "Soy un troll muy zen. Hasta que alguien me roba el hacha. Luego, menos.",
      "Mi lengua es fuerte y larga. Para hablar, claro, mon. Para que más iba a ser.",
      "Pelo azul, piel azul y humor azul. Cuidado con mis chistes, mon.",
    },
    F = {
      "Sacerdotisa vudu. Tengo tres munecos con tu cara. Para el cariño, claro.",
      "Azul, alta y con colmillos de los buenos. Cuidado, que muerdo, mon.",
      "Mi cuerpo es de los que tienen curvas. Y plumas, a veces. Ritual, mon.",
      "Bailo bajo la luna con una serpiente. Si no te asustas, ven.",
      "Mis hechizos son baratos, mon, pero muy eficaces. Pregunta por el de enamorar.",
      "Si me regalas flores, te las devuelvo en forma de maldicion. Con mucho amor.",
      "Soy tranquila, tranquila... hasta que me enfado. Entonces soy un troll. Literal.",
    },
  },
}

ns.GRINDR_NAMES = {
  humano = {
    M = { "Roque Manoslargas", "Anselmo Villarrica", "Dorian Lanzarrota", "Bertrand Cueroduro", "Ulises Pechofirme", "Casimiro Tresjarras", "Rufino Escudoroto", "Gaspar Dosmonturas" },
    F = { "Isolda Pestañalarga", "Marisol Ventormenta", "Brunilda Corsé", "Dulcinea Tresvelos", "Elvira Buenaparte", "Genoveva Lazos", "Odalys Cintura", "Pía Trenzadora" },
  },
  enano = {
    M = { "Durgan Barbalarga", "Brokk Yunquetriste", "Haldor Cervezasola", "Gimbur Picoduro", "Thrain Panzafuerte", "Bromir Martillazo", "Korgan Medioalto", "Dolgan Barrilete" },
    F = { "Helga Barbaprimorosa", "Brunhilda Rubiafuerte", "Dagna Yunquera", "Freya Hachazo", "Gerda Caldera", "Hilda Doblebarba", "Ragna Taberna", "Sigrun Pechoroca" },
  },
  gnomo = {
    M = { "Fizzbolt Tornillín", "Gizmo Chispasueltas", "Blinky Cortocircuito", "Nutwick Tuercas", "Pip Sobrecarga", "Sprocket Mininuts", "Wiblo Fusible", "Zibbo Pilaflojo" },
    F = { "Zazzle Bobina", "Pixie Soldadora", "Fizzy Voltios", "Nibbs Engranaje", "Tilly Chispita", "Wanda Remache", "Bitsy Circuita", "Lolly Tornilla" },
  },
  elfo_noche = {
    M = { "Elandor Lunaplateada", "Thalion Sombrasuave", "Veyran Nocheprofunda", "Ilyrion Ramaverde", "Aelthas Pasosuave", "Sylvarion Luzdeluna", "Naradel Cazalechuzas", "Faelan Ochomilanos" },
    F = { "Ysildra Lunasuspiro", "Shandria Ojosdeluna", "Lyrael Sombraseda", "Elunara Pestañalunar", "Tyrianna Vientosuave", "Merelith Bosqueprofundo", "Naeva Arcoluna", "Sylvaris Noctámbula" },
  },
  orco = {
    M = { "Gruk Rompecosas", "Thok Manogrande", "Dargosh Machacahuesos", "Mogruk Rugidocálido", "Zug Cuernotorcido", "Korgul Hachazo", "Grommel Sangrefresca", "Haggar Panzaverde" },
    F = { "Gorza Puñodeacero", "Shakra Colmilloblanco", "Durga Piedra", "Murga Rompecuellos", "Zarga Lanzallamas", "Brutha Ternura", "Ugra Cuellotoro", "Mazka Doscolmillos" },
  },
  no_muerto = {
    M = { "Mortimer Carnepodrida", "Lázaro Pudrición", "Ezequiel Huesos", "Ossian Sinbrazo", "Cadavius Frío", "Nicodemo Gusanera", "Esteban Calavera", "Tobías Sinpulso" },
    F = { "Morgana Pielazul", "Lilith Sinpulso", "Esmeralda Cripta", "Dolores Tumba", "Calixta Ojosbrillantes", "Perpetua Resucitada", "Sepulcra Dulzura", "Mortadela Huesitos" },
  },
  tauren = {
    M = { "Bram Cuernolargo", "Tohok Pezuñafirme", "Grull Pastoverde", "Kodo Embestida", "Magahrn Doscuernos", "Torbak Praderaviva", "Brogan Bisonte", "Ahuk Rumiante" },
    F = { "Mahala Pezuñaligera", "Tamara Cuernosuave", "Huyana Pradera", "Onawa Lecheespesa", "Kaya Vaquillona", "Nuna Pastoverde", "Seqita Rumia", "Wenona Lunallena" },
  },
  troll = {
    M = { "Zanju Vudú", "Mon'tazu Colmillo", "Jin'dala Colmillazul", "Zan'tuk Rastas", "Ras'zul Dedodulce", "Tak'jin Serpenteante", "Zeb'rok Coloso", "Bwa'tak Sombra" },
    F = { "Zuli'ana Vudú", "Yaza'ra Colmilladulce", "Tak'ya Plumasazules", "Nala'zi Lunaroja", "Vol'ka Hechiza", "Mojo'la Serpiente", "Zina'ri Curvas", "Hahri'li Raíces" },
  },
}

ns.GRINDR_FB = {
  like_ok = {
    "Match! Es justo lo que buscabas hoy.",
    "Match perfecto. Sois tal para cual.",
    "Doble like: ella también te ha dado a ti.",
    "Ese si era. Qué ojo tienes.",
  },
  like_bad = {
    "Error. Hoy buscabas otra cosa. Te ha dejado en visto.",
    "Fallo. No era lo que buscabas. Te quedas sin cena.",
    "Mal. Ese perfil era para otro. Se te ha pasado el vino.",
  },
  like_catfish = {
    "CATFISH! La foto y el perfil no coinciden. Te han engañado.",
    "Menudo catfish. Decia una cosa y la foto otra. Cuidado a quien das like.",
  },
  nope_ok = {
    "Bien visto: ese no era.",
    "Descartado con criterio. Siguiente.",
    "Buen ojo. Te has librado.",
  },
  nope_catfish = {
    "Descartado, y además era un catfish. Bien visto.",
    "Catfish detectado: la foto no coincidia con el perfil. Muy bien.",
  },
  nope_bad = {
    "Error: ese era lo que buscabas hoy. Se ha ido con otro.",
    "Fallo. Era el perfil bueno y lo has dejado escapar.",
  },
}

---------------------------------------------------------------------------
-- Logica (determinista: sale de la semilla del dia, igual en todos los clientes)
---------------------------------------------------------------------------
local floor = math.floor
ns.GRINDR_N = 10          -- perfiles por baraja
ns.GRINDR_CHIPS = 10      -- fichas por acierto (+20 si aciertas los 10: hasta 120)
ns.GRINDR_PERFECT = 20
local RACES = { "humano", "enano", "gnomo", "elfo_noche", "orco", "no_muerto", "tauren", "troll" }
ns.GRINDR_RACES = RACES
-- como se nombra cada raza: m, f y los dos (para "Hoy buscas: ...")
ns.GRINDR_RACE_TXT = {
  humano = { m = "humanos", f = "humanas", both = "humanos y humanas" },
  enano = { m = "enanos", f = "enanas", both = "enanos y enanas" },
  gnomo = { m = "gnomos", f = "gnomas", both = "gnomos y gnomas" },
  elfo_noche = { m = "elfos de la noche", f = "elfas de la noche", both = "elfos y elfas de la noche" },
  orco = { m = "orcos", f = "orcas", both = "orcos y orcas" },
  no_muerto = { m = "no-muertos", f = "no-muertas", both = "no-muertos y no-muertas" },
  tauren = { m = "taurens", f = "taurens hembra", both = "taurens y taurens hembra" },
  troll = { m = "trolls", f = "trolls hembra", both = "trolls y trolls hembra" },
}
ns.GRINDR_RACE_ES = { humano = "humano", enano = "enano", gnomo = "gnomo", elfo_noche = "elfo de la noche", orco = "orco",
  no_muerto = "no-muerto", tauren = "tauren", troll = "troll" }

-- criterio del dia (o de la baraja): { race, sex ("M"/"F"), age ("old"/"young") }; cada parte puede faltar
function ns.GrindrCriterion(seed)
  local t = ns.Rand(seed .. ":crit", 5)
  local crit = {}
  local race = RACES[ns.Rand(seed .. ":race", #RACES)]
  local sex = (ns.Rand(seed .. ":sex", 2) == 1) and "M" or "F"
  local age = (ns.Rand(seed .. ":age", 2) == 1) and "old" or "young"
  if t == 1 then crit.race, crit.sex = race, sex
  elseif t == 2 then crit.sex = sex
  elseif t == 3 then crit.race = race
  elseif t == 4 then crit.sex, crit.age = sex, age
  else crit.race, crit.age = race, age end
  return crit
end

-- texto en español del criterio (la interfaz lo traduce por partes con L)
function ns.GrindrCriterionParts(crit)
  local what
  if crit.race and crit.sex then what = ns.GRINDR_RACE_TXT[crit.race][crit.sex == "M" and "m" or "f"]
  elseif crit.race then what = ns.GRINDR_RACE_TXT[crit.race].both
  else what = (crit.sex == "M") and "hombres" or "mujeres" end
  local age
  if crit.age == "old" then age = "de 40 años o más" elseif crit.age == "young" then age = "de menos de 30 años" end
  return what, age
end

local function ageOk(crit, age)
  if crit.age == "old" then return age >= 40 end
  if crit.age == "young" then return age < 30 end
  return true
end
local function matches(crit, p)
  if p.catfish then return false end
  if crit.race and p.race ~= crit.race then return false end
  if crit.sex and p.sex ~= crit.sex then return false end
  return ageOk(crit, p.age)
end

-- perfil numero i de la baraja `seed`
function ns.GrindrProfile(seed, crit, i)
  local k = seed .. "#" .. i
  local roll = ns.Rand(k .. ":r", 100)
  local mode = (roll <= 40) and "match" or ((roll <= 58) and "catfish" or "miss")
  local race = RACES[ns.Rand(k .. ":race", #RACES)]
  local sex = (ns.Rand(k .. ":sex", 2) == 1) and "M" or "F"
  local age
  if crit.age == "old" and mode ~= "miss" then age = 40 + ns.Rand(k .. ":age", 25) - 1
  elseif crit.age == "young" and mode ~= "miss" then age = 18 + ns.Rand(k .. ":age", 12) - 1
  else age = 19 + ns.Rand(k .. ":age", 46) - 1 end
  if mode ~= "miss" then
    if crit.race then race = crit.race end
    if crit.sex then sex = crit.sex end
  end
  local p = { race = race, sex = sex, age = age, catfish = (mode == "catfish") }
  if mode == "miss" and matches(crit, p) then
    -- un "no" seguro: se rompe una de las condiciones
    if crit.sex then p.sex = (p.sex == "M") and "F" or "M"
    elseif crit.race then
      local n = ns.Rand(k .. ":other", #RACES - 1)
      local j = 0
      for _, r in ipairs(RACES) do
        if r ~= crit.race then j = j + 1; if j == n then p.race = r break end end
      end
    else p.age = (crit.age == "old") and (19 + ns.Rand(k .. ":young", 20) - 1) or (40 + ns.Rand(k .. ":old", 25) - 1) end
  end
  p.decl = p.catfish and ((p.sex == "M") and "F" or "M") or p.sex
  local photos = ns.PHOTOS[p.race][p.sex]
  p.photo = photos[ns.Rand(k .. ":photo", #photos)]
  local names, bios = ns.GRINDR_NAMES[p.race][p.decl], ns.GRINDR_BIOS[p.race][p.decl]
  p.name = names[ns.Rand(k .. ":name", #names)]
  p.bio = bios[ns.Rand(k .. ":bio", #bios)]
  p.match = matches(crit, p)
  p.i = i
  return p
end

-- veredicto de un deslizamiento: ok (bool) y clave del comentario
function ns.GrindrJudge(p, like)
  if like then
    if p.match then return true, "like_ok" end
    return false, p.catfish and "like_catfish" or "like_bad"
  end
  if p.match then return false, "nope_bad" end
  return true, p.catfish and "nope_catfish" or "nope_ok"
end

function ns.GrindrFeedback(key, seed, i)
  local list = ns.GRINDR_FB[key]
  return list[ns.Rand(seed .. "#" .. i .. ":fb", #list)]
end

-- fichas por una puntuacion
function ns.GrindrChips(score)
  return score * ns.GRINDR_CHIPS + ((score >= ns.GRINDR_N) and ns.GRINDR_PERFECT or 0)
end

---------------------------------------------------------------------------
-- Estado del jugador. La baraja del dia se guarda en la cuenta; el modo infinito vive en memoria
-- (sin fichas, para jugar todo lo que quieras) y no manda registros.
---------------------------------------------------------------------------
local L = ns.L
local cache = {}
local function deckInfo(seed)
  local c = cache[seed]
  if not c then
    cache = {}
    c = { crit = ns.GrindrCriterion(seed) }
    cache[seed] = c
  end
  return c
end

function ns.GrindrState()
  if not ns.db then return nil end
  local day = ns.Sim.WordleDay(GetServerTime())
  local g = ns.db.grindr
  if not g or g.day ~= day then
    g = { day = day, i = 1, score = 0 }
    ns.db.grindr = g
  end
  local S, me = ns.S, ns.MyKey()
  if S and me and not g.done then
    local fin = S.grd and S.grd[day] and S.grd[day][me]
    if fin ~= nil then g.done, g.score = true, fin end
  end
  g.seed = "grindr:" .. day
  g.crit = deckInfo(g.seed).crit
  return g
end

-- perfil actual de la baraja diaria (nil si ya la terminaste)
function ns.GrindrCurrentDaily()
  local g = ns.GrindrState()
  if not g or g.done then return nil, g end
  return ns.GrindrProfile(g.seed, g.crit, g.i), g
end

function ns.GrindrSwipe(like)
  local g = ns.GrindrState()
  if not g then return false, L("aún cargando") end
  if g.done then return false, L("ya has jugado el Grindr de hoy: vuelve mañana") end
  local can, why = ns.CanPlay()
  if not can then return false, why end
  local p = ns.GrindrProfile(g.seed, g.crit, g.i)
  local ok, key = ns.GrindrJudge(p, like)
  if ok then g.score = g.score + 1 end
  g.last = { ok = ok, key = key, i = g.i, seed = g.seed }
  g.i = g.i + 1
  if g.i > ns.GRINDR_N then
    g.done = true
    ns.AddOwn("GD;" .. ns.Num(GetServerTime()) .. ";" .. g.day .. ";" .. g.score)
  end
  return true, ok, key
end

-- modo infinito: una baraja tras otra (cada 10 perfiles cambia el criterio), con racha
local inf
function ns.GrindrInf()
  return inf
end
function ns.GrindrInfStart()
  inf = { base = "grindr:inf:" .. ns.Num(GetServerTime()), n = 0, ok = 0, streak = 0, best = 0 }
  return inf
end
function ns.GrindrInfStop() inf = nil end
local function infDeck()
  local b = math.floor(inf.n / ns.GRINDR_N)
  local seed = inf.base .. ":" .. b
  return seed, deckInfo(seed).crit, inf.n % ns.GRINDR_N + 1
end
function ns.GrindrInfCurrent()
  if not inf then return nil end
  local seed, crit, i = infDeck()
  return ns.GrindrProfile(seed, crit, i), crit, i, seed
end
function ns.GrindrInfSwipe(like)
  if not inf then return false end
  local seed, crit, i = infDeck()
  local p = ns.GrindrProfile(seed, crit, i)
  local ok, key = ns.GrindrJudge(p, like)
  inf.n = inf.n + 1
  if ok then
    inf.ok = inf.ok + 1
    inf.streak = inf.streak + 1
    if inf.streak > inf.best then inf.best = inf.streak end
  else inf.streak = 0 end
  inf.last = { ok = ok, key = key, i = i, seed = seed }
  return true, ok, key
end
