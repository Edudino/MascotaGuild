-- Guild Helper - preparacion de raid: que consumibles, encantamientos y durabilidad hay que llevar segun el rol.
-- La lista es local. RaidCheck comparte el resultado al repasar el grupo de la guild.
-- Origen de los datos (WoW Forever, contrastados entre fuentes): Method.gg (ids de objeto de Wowhead Forever y comida por rol)
-- y RankedBoost (que lleva cada rol en raid). Los ids no se han podido probar dentro del juego: si un objeto sale
-- como "#numero" tras cargar, el id puede ser erroneo (/mascota prepids los lista).
local ADDON, ns = ...
local L = ns.L

ns.PREP_ROLES = { "tank", "heal", "str", "agi", "hunter", "caster" }
ns.PREP_ROLE_NAMES = {
  tank = "Tanque", heal = "Sanador", str = "Cuerpo a cuerpo (fuerza)", agi = "Cuerpo a cuerpo (agilidad)",
  hunter = "Cazador", caster = "Lanzador de hechizos",
}

-- Cada fila: key, label, kind (flask|elixir|food|oil|potion), ids = cualquiera de estos vale, opt = opcional
local function R(key, label, kind, ids, opt) return { key = key, label = label, kind = kind, ids = ids, opt = opt and true or nil } end

-- Prioridades revisadas con wowtbc.gg/warcraftforever/class-guides (27/12/2026).
local FOOD_STR = { 20452, 250071, 250070 } -- (Smoked Desert Dumplings: la que recomienda RankedBoost, 24/11)
local FOOD_AGI = { 250072, 250069 }
local FOOD_INT = { 13935, 13933, 250067, 250066 }
local FOOD_HEAL = { 249870, 249869, 250067, 250066 }
local FOOD_TANK = { 21023, 250068, 250081, 17222 }

ns.PREP = {
  str = {
    R("flask", "Frasco", "flask", { 274274, 274275, 13510 }),
    R("el1", "Elixir de fuerza o crítico", "elixir", { 250351, 13452 }),
    R("el2", "Elixir de poder de ataque", "elixir", { 246948 }),
    R("food", "Comida", "food", FOOD_STR),
    R("oil", "Piedra de afilar", "oil", { 18262, 287980 }),
    R("pot1", "Poción de poder de ataque", "potion", { 250943 }, true),
    R("pot2", "Poción de curación", "potion", { 13446, 282011 }, true),
  },
  agi = {
    R("flask", "Frasco", "flask", { 274274, 274275, 13510 }),
    R("el1", "Elixir de agilidad o crítico", "elixir", { 13452, 250350 }),
    R("el2", "Elixir de poder de ataque", "elixir", { 246948 }),
    R("food", "Comida", "food", FOOD_AGI),
    R("oil", "Piedra de afilar", "oil", { 18262, 287980 }),
    R("pot1", "Poción de poder de ataque", "potion", { 250943 }, true),
    R("pot2", "Poción de curación", "potion", { 13446, 282011 }, true),
  },
  hunter = {
    R("flask", "Frasco", "flask", { 13510, 274274, 274273 }),
    R("el1", "Elixir de agilidad", "elixir", { 13452, 250328 }),
    R("food", "Comida", "food", FOOD_AGI),
    R("pot1", "Poción de poder de ataque", "potion", { 250943 }, true),
    R("pot2", "Poción de curación", "potion", { 13446, 282011 }, true),
  },
  caster = {
    R("flask", "Frasco", "flask", { 13512 }),
    R("el1", "Elixir de daño de hechizos", "elixir", { 13454 }),
    R("el2", "Elixir de intelecto", "elixir", { 250337 }),
    R("food", "Comida", "food", FOOD_INT),
    R("oil", "Aceite de mago", "oil", { 20750 }),
    R("pot1", "Poción de maná", "potion", { 13444, 282013 }, true),
    R("pot2", "Poción de daño de hechizos", "potion", { 250937 }, true),
  },
  heal = {
    R("flask", "Frasco", "flask", { 13511 }),
    R("el1", "Elixir de sanación", "elixir", { 250333 }),
    R("el2", "Elixir de maná", "elixir", { 250341 }),
    R("el3", "Elixir de intelecto o espíritu", "elixir", { 250337, 250338 }),
    R("food", "Comida", "food", FOOD_HEAL),
    R("oil", "Aceite de mago", "oil", { 20750, 20747 }),
    R("pot1", "Poción de maná", "potion", { 13444, 282013 }, true),
    R("pot2", "Poción de sanación (jefes duros)", "potion", { 250949 }, true),
    R("rejuv", "Poción de rejuvenecimiento", "potion", { 18253 }, true),
  },
  tank = {
    R("flask", "Frasco", "flask", { 13510, 274275 }),
    R("el1", "Elixir de salud y armadura", "elixir", { 250329 }),
    R("el2", "Elixir de regeneración de salud", "elixir", { 3826 }, true),
    R("el3", "Elixir de fuerza", "elixir", { 13453 }),
    R("food", "Comida", "food", FOOD_TANK),
    R("pot1", "Poción de curación", "potion", { 13446, 282011 }, true),
    R("pot2", "Poción de armadura", "potion", { 13455 }, true),
  },
}

-- Nombres en español de cada objeto (se usan mientras el juego no ha cargado el suyo)
ns.PREP_NAMES = {
  [8008]="Mana Ruby", [7676]="Thistle Tea", [8411]="Lung Juice Cocktail", [250340]="Lesser Mageblood Elixir",
  [3829] = "Frost Oil",
  [5510] = "Greater Healthstone",
  [5633] = "Great Rage Potion",
  [6887] = "Spotted Yellowtail",
  [8410] = "R.O.I.D.S.",
  [8412] = "Ground Scorpok Assay",
  [8928] = "Instant Poison VI",
  [8985] = "Deadly Poison IV",
  [9155] = "Arcane Elixir",
  [9179] = "Elixir of Greater Intellect",
  [9224] = "Potion of Demon Slaying",
  [9421] = "Major Healthstone",
  [12404] = "Dense Sharpening Stone",
  [12451] = "Juju Power",
  [12460] = "Juju Might",
  [12643] = "Dense Weightstone",
  [12662] = "Demonic Rune",
  [12820] = "Winterfall Firewater",
  [13442] = "Mighty Rage Potion",
  [13445] = "Elixir of Greater Defense",
  [13603] = "Major Spellstone",
  [13701] = "Major Firestone",
  [13810] = "Blessed Sunfruit",
  [13928] = "Grilled Squid",
  [13931] = "Nightfin Soup",
  [13932] = "Poached Sunscale Salmon",
  [13934] = "Mightfish Steak",
  [16766] = "Undermine Clam Chowder",
  [18254] = "Runn Tum Tuber Surprise",
  [19010] = "Greater Healthstone",
  [19011] = "Greater Healthstone",
  [19012] = "Major Healthstone",
  [19013] = "Major Healthstone",
  [20520] = "Dark Rune",
  [21546] = "Elixir of Holy Power",
  [250065] = "Savory Stag Sliders",
  [250335] = "Elixir of Greater Fortitude",
  [250951] = "Caustic Smog Potion",
  [250953] = "Dragonfire Potion",
  [250955] = "Potion of Beast Slaying",
  [274387] = "Swiftfeather Arrow",
  [274388] = "Swiftstrike Shot",
  [13510] = "Frasco de los Titanes", [13511] = "Frasco de sabiduría destilada", [13512] = "Frasco de poder supremo",
  [250351] = "Elixir de Grizzly", [13452] = "Elixir de la mangosta", [250350] = "Elixir de ferocidad", [250328] = "Elixir de astucia",
  [246948] = "Aguafuego destilada", [13454] = "Elixir arcano superior", [250337] = "Elixir del búho",
  [250333] = "Elixir de sanador superior", [250341] = "Elixir de sangre de mago superior", [250329] = "Elixir de la falange",
  [3826] = "Elixir de sangre de trol", [13453] = "Elixir de fuerza bruta", [9264] = "Elixir de poder de las sombras",
  [17708] = "Elixir de poder de escarcha", [250343] = "Elixir de poder de la naturaleza", [13446] = "Poción de sanación mayor", [282011] = "Poción de sanación restaurada",
  [13444] = "Poción de maná mayor", [282013] = "Poción de maná restaurada", [287980] = "Piedra de afilar elemental", [287974] = "Calamar a la parrilla", [250937] = "Poción de espectáculo de hechizos mayor", [250943] = "Poción de frenesí mayor",
  [250949] = "Poción de sanador mayor", [13455] = "Poción de escudo de piedra superior", [18262] = "Piedra de afilar elemental",
  [20747] = "Aceite de maná inferior",
  [250071] = "Filete de ciervo humeante", [250070] = "Bruscitti de oso", [250072] = "Filete de golpe veloz",
  [250069] = "Flanco al pimienta", [13935] = "Salmón asado", [13933] = "Estofado de langosta", [250067] = "Hachee de murciélago",
  [250066] = "Pamplona volador", [249870] = "Té de sabio", [249869] = "Té soleado", [250068] = "Estofado de tortuga sabroso",
  [17222] = "Salchicha de araña", [250081] = "Linguine de almejas", [20452] = "Smoked Desert Dumplings",
  [250338] = "Elixir de los sabios", [250348] = "Elixir de la ballena", [20750] = "Aceite de zahorí", [277502] = "Scroll of Imbue Precision",
  [277500] = "Scroll of Imbue Greater Flame", [277493] = "Scroll of Cat Familiar", [6373] = "Elixir de poder de fuego",
  [8423] = "Compuesto de corteza cerebral", [274274] = "Flask of Natural Aggression", [12217] = "Chile de aliento de dragón",
  [274273] = "Flask of Natural Accuracy", [274275] = "Flask of Natural Precision", [274276] = "Flask of Natural Swiftness",
  [21023] = "Dirge's Kickin' Chimaerok Chops", [20844] = "Deadly Poison V", [9206] = "Elixir de fuerza superior",
  [18253] = "Poción de rejuvenecimiento sublime",
  [9187] = "Elixir de agilidad superior", [3824] = "Aceite de sombras",
}

-- elixir de escuela del lanzador, segun clase y spec (opcional)
local SCHOOL = {
  WARLOCK = { [1] = 9264, [2] = 9264, [3] = 9264 }, PRIEST = { [3] = 9264 }, MAGE = { [3] = 17708 },
  DRUID = { [1] = 250343 }, SHAMAN = { [1] = 250343 },
}

-- rol de preparacion a partir de la clase, la spec (1..4 como en ns.SPEC_NAMES) y el rol del roster (tank/heal/dps)
function ns.PrepRole(cls, spec, rosterRole)
  if rosterRole == "tank" then return "tank" end
  if rosterRole == "heal" then return "heal" end
  spec = tonumber(spec) or 1
  if cls == "WARRIOR" then return (spec == 3) and "tank" or "str" end
  if cls == "PALADIN" then
    if spec == 1 then return "heal" elseif spec == 2 then return "tank" else return "str" end -- (Shockadin = 4: cuerpo a cuerpo con daño sagrado)
  end
  if cls == "HUNTER" then return "hunter" end
  if cls == "ROGUE" then return "agi" end
  if cls == "PRIEST" then return (spec == 3) and "caster" or "heal" end
  if cls == "SHAMAN" then
    if spec == 1 then return "caster" elseif spec == 2 then return "str" else return "heal" end
  end
  if cls == "DRUID" then
    if spec == 1 then return "caster" elseif spec == 2 then return "agi" elseif spec == 4 then return "tank" else return "heal" end
  end
  return "caster" -- mago, brujo y desconocidos
end

-- Listas propias de una spec (guias de Wowhead para WoW Forever, apartado de consumibles de banda, revisadas el
-- 06/12/2026, ampliadas con Method y OneForAll 6.15.0 el 13/12/2026). Solo las specs cuya guia ya trae consumibles de banda; el resto usa la del rol (RankedBoost) con el
-- elixir de escuela. Cada fila: cualquiera de sus ids vale.
do
  local CRIT = { 250337, 250338, 250348, 250351, 13452 } -- +2% crit (no se suman entre si); primero el del buho: +25 int, lo unico que le sirve al mago
  local WIZ = { 20750 }                                   -- Wizard Oil (la Brillante pide reputacion Zandalar = Zul'Gurub, que no esta en Forever)
  -- (las guias de Wowhead listan a veces tambien los rangos bajos para subir de nivel, p. ej. Minor/Lesser Wizard Oil
  -- o Minor/Lesser Arcane Elixir: aqui solo van los de banda, el mejor primero, que es el que se muestra)
  local SPELL_FOOD = { 13933, 13935 }
  local function mage(school, scroll)
    local t = {
      R("flask", "Frasco", "flask", { 13512 }),
      R("crit", "Elixir del búho (+2% crítico)", "elixir", CRIT),
      R("gae", "Elixir de daño de hechizos", "elixir", { 13454 }),
      R("mana", "Elixir de maná", "elixir", { 250341 }, true),
      R("food", "Comida", "food", SPELL_FOOD),
      R("oil", "Aceite de mago", "oil", WIZ),
      R("scroll", "Pergamino", "other", scroll, true),
      R("pot1", "Poción de maná", "potion", { 13444, 282013 }, true),
      R("pot2", "Poción de daño de hechizos", "potion", { 250937 }, true),
    }
    if school then table.insert(t, 5, R("school", "Elixir de tu escuela de magia", "elixir", { school }, true)) end
    return t
  end
  local STR_FOOD = { 20452, 250071, 250070 }
  local function hunter(surv)
    local t = {}
    local function add(r) if r then t[#t + 1] = r end end
    for _, r in ipairs({
      R("flask", "Frasco", "flask", surv and { 274274, 274275, 274273, 13510 } or { 274274, 274273, 13510 }),
      R("agi", "Elixir de agilidad", "elixir", { 13452, 250328 }),
      R("str", "Elixir de fuerza", "elixir", { 12451, 9206 }, true),
      R("ap", "Poder de ataque (Juju)", "other", { 12460 }, true),
      R("bl", "Tierras Devastadas (agilidad)", "other", { 8412 }, true),
      R("crit", "Elixir de +2% crítico", "elixir", { 250337, 250338 }, true),
      R("mana", "Elixir de maná", "elixir", { 250341 }, true),
      R("food", "Comida", "food", { 250069, 250072 }),
      surv and R("oil", "Piedra de afilar", "oil", { 287980, 12404, 18262 }) or R("oil", "Aceite de maná (arma cuerpo a cuerpo)", "oil", { 20747 }, true),
      R("pot1", "Poción de poder de ataque", "potion", { 250943 }, true),
      R("pot2", "Poción de maná o runa", "potion", { 13444, 282013, 12662 }, true),
      R("ammo", "Munición", "potion", { 274387, 274388 }),
    }) do add(r) end
    return t
  end
  local function rogue(assassination)
    return {
      R("flask", "Frasco", "flask", assassination and { 274274, 274275, 274273, 274276, 13510 } or { 274275, 274274, 274273, 274276, 13510 }),
      R("agi", "Elixir de agilidad", "elixir", { 13452, 9187 }),
      R("str", "Elixir de fuerza", "elixir", { 12451, 9206 }, true),
      R("ap", "Poder de ataque (Juju)", "other", { 12460, 12820, 246948 }, true),
      R("bl", "Tierras Devastadas", "other", { 8412, 8410 }, true),
      R("hp", "Elixir de salud", "elixir", { 250335, 250329 }, true),
      R("food", "Comida", "food", assassination and { 250069, 250072, 13934, 13932 } or { 13932, 13934, 250072, 250069 }),
      R("oil", "Venenos", "oil", { 8928, 20844, 8985 }),
      R("pot1", "Poción de combate", "potion", { 250943, 250953, 250951 }, true),
    }
  end
  local function lock(schools, stones)
    return {
      R("flask", "Frasco", "flask", { 13512 }),
      R("gae", "Elixir de daño de hechizos", "elixir", { 13454 }),
      R("school", "Elixir de tu escuela de magia", "elixir", schools),
      R("owl", "Elixir del búho", "elixir", { 250337 }),
      R("food", "Comida", "food", SPELL_FOOD),
      R("oil", "Aceite de mago", "oil", WIZ),
      R("stone", "Piedra de hechizo o de fuego (va junto al aceite)", "potion", stones),
      R("pot1", "Poción de daño de hechizos", "potion", { 250937 }),
      R("hs", "Piedra de salud", "potion", { 9421, 19012, 19013, 5510, 19010, 19011 }),
      R("pot2", "Poción de maná o runa", "potion", { 13444, 282013, 12662, 20520 }, true),
      R("cortex", "Compuesto de corteza cerebral", "other", { 8423 }, true),
    }
  end
  ns.PREP_SPEC = {
    MAGE = { mage(nil, { 277502, 277493 }), mage(6373, { 277500, 277493 }), mage(17708, { 277502, 277493 }) },
    -- (guias de brujo revisadas el 02/12: piedra de hechizo/fuego + aceite, poción de daño y piedra de salud de base)
    WARLOCK = { lock({ 9264 }, { 13603 }), lock({ 9264, 6373 }, { 13603, 13701 }), lock({ 9264, 6373 }, { 13701 }) },
    PRIEST = {
      [2] = {
        R("flask", "Frasco", "flask", { 13511 }),
        R("heal", "Elixir de sanación", "elixir", { 250333 }),
        R("mana", "Elixir de maná", "elixir", { 250341 }),
        R("owl", "Elixir de intelecto o espíritu", "elixir", { 250337, 250338 }, true),
        R("food", "Comida", "food", { 249870, 249869, 18254 }),
        R("mender", "Poción de sanación (jefes duros)", "potion", { 250949 }, true),
        R("rejuv", "Poción de rejuvenecimiento", "potion", { 18253 }, true),
        R("oil", "Aceite de mago", "oil", { 20750, 20747 }),
        R("pot1", "Poción de maná", "potion", { 13444, 282013 }, true),
        R("rune", "Runa", "potion", { 20520, 12662 }, true),
        R("pot2", "Poción de salud", "potion", { 13446, 282011 }, true),
      },
      [3] = {
        R("flask", "Frasco", "flask", { 13512 }),
        R("gae", "Elixir de daño de hechizos", "elixir", { 13454 }),
        R("school", "Elixir de poder de las sombras", "elixir", { 9264 }),
        R("owl", "Elixir del búho", "elixir", { 250337 }),
        R("mana", "Elixir de maná", "elixir", { 250341 }, true),
        R("food", "Comida", "food", SPELL_FOOD),
        R("oil", "Aceite de mago", "oil", WIZ),
        R("pot1", "Poción de maná", "potion", { 13444, 282013 }, true),
        R("pot2", "Poción de daño de hechizos", "potion", { 250937 }, true),
      },
    },
    HUNTER = { hunter(), hunter(), hunter(true), hunter(true) },
    ROGUE = { rogue(true), rogue(), rogue() },
    WARRIOR = {
      [2] = {
        R("flask", "Frasco", "flask", { 274274, 274275, 13510 }),
        R("str", "Elixir de fuerza", "elixir", { 12451, 9206 }),
        R("agi", "Elixir de agilidad o crítico", "elixir", { 13452 }),
        R("ap", "Poder de ataque (Juju)", "other", { 12460 }, true),
        R("hp", "Elixir de salud y armadura", "elixir", { 250329 }, true),
        R("bl", "Tierras Devastadas (fuerza)", "other", { 8410 }, true),
        R("food", "Comida", "food", STR_FOOD),
        R("oil", "Piedra de afilar", "oil", { 287980, 12404, 18262 }),
        R("pot1", "Poción de ira", "potion", { 13442 }, true),
      },
      [3] = {
        R("flask", "Frasco", "flask", { 13510, 274275 }),
        R("str", "Elixir de fuerza", "elixir", { 12451, 9206, 250351 }),
        R("hp", "Elixir de salud", "elixir", { 250329, 250335 }),
        R("armor", "Elixir de armadura", "elixir", { 13445 }, true),
        R("agi", "Elixir de agilidad", "elixir", { 13452, 9187, 250328 }, true),
        R("ap", "Poder de ataque (Juju)", "other", { 12460, 12820, 246948 }, true),
        R("food", "Comida (aguante o fuerza)", "food", { 21023, 250081, 250068, 16766, 17222, 250070, 250071, 250065, 13810 }),
        R("oil", "Piedra de afilar o de peso", "oil", { 287980, 12643, 12404, 3829, 3824 }),
        R("pot1", "Poción de ira", "potion", { 13442, 5633 }, true),
        R("pot2", "Poción de salud", "potion", { 13446, 282011 }, true),
      },
    },
    PALADIN = {
      [2] = {
        R("flask", "Frasco", "flask", { 13510, 274275, 13512 }),
        R("gae", "Elixir de daño de hechizos", "elixir", { 13454, 9155 }),
        R("hp", "Elixir de salud", "elixir", { 250329, 250335 }),
        R("str", "Elixir de fuerza", "elixir", { 12451, 9206, 250351 }, true),
        R("armor", "Elixir de armadura", "elixir", { 13445 }, true),
        R("food", "Comida (aguante o daño de hechizos)", "food", { 250081, 250068, 16766, 17222, 13933, 13935, 6887 }),
        R("oil", "Aceite o piedra para el arma", "oil", { 3829, 3824, 20750 }),
        R("pot1", "Poción de maná", "potion", { 13444, 282013 }, true),
        R("pot2", "Poción de salud", "potion", { 13446, 282011 }, true),
      },
      [3] = {
        R("flask", "Frasco", "flask", { 13512 }),
        R("gae", "Elixir de daño de hechizos", "elixir", { 13454 }),
        R("str", "Elixir de fuerza o crítico", "elixir", { 250351 }),
        R("holy", "Elixir de poder sagrado", "elixir", { 21546 }, true),
        R("hp", "Elixir de salud", "elixir", { 250329 }, true),
        R("other", "Juju o Tierras Devastadas", "other", { 8410, 8412, 8423, 12460, 12820 }, true),
        R("food", "Comida", "food", { 13933, 13935, 20452 }), -- (el chile, el ron y el grog de la guia no dan "bien alimentado")
        R("oil", "Aceite o piedra para el arma", "oil", { 3824, 3829, 20750, 12404, 18262, 287980, 12643 }),
        R("pot1", "Poción de daño de hechizos", "potion", { 250937 }, true),
        R("pot2", "Poción de maná", "potion", { 13444, 282013 }, true),
      },
    },
    SHAMAN = {
      [1] = {
        R("flask", "Frasco", "flask", { 13512 }),
        R("gae", "Elixir de daño de hechizos", "elixir", { 13454 }),
        R("school", "Elixir de naturaleza o de fuego", "elixir", { 250343, 6373 }),
        R("mana", "Elixir de maná", "elixir", { 250341 }, true),
        R("int", "Elixir de intelecto", "elixir", { 9179 }, true),
        R("food", "Comida", "food", SPELL_FOOD),
        R("oil", "Aceite de mago", "oil", WIZ),
        R("cortex", "Compuesto de corteza cerebral", "other", { 8423 }, true),
        R("pot1", "Poción de maná o runa", "potion", { 13444, 282013, 12662 }, true),
      },
      [2] = {
        R("flask", "Frasco", "flask", { 13512 }),
        R("el1", "Elixir de fuerza o crítico", "elixir", { 250351 }),
        R("el2", "Elixir de agilidad", "elixir", { 250328, 9187 }),
        R("gae", "Elixir de daño de hechizos", "elixir", { 13454 }),
        R("hp", "Elixir de salud", "elixir", { 250329 }, true),
        R("mana", "Elixir de maná", "elixir", { 250341 }, true),
        R("ap", "Poder de ataque (Juju)", "other", { 12820, 246948, 12460 }, true),
        R("bl", "Tierras Devastadas (fuerza)", "other", { 8410 }, true),
        R("food", "Comida", "food", { 20452, 250070, 250071, 13928, 287974, 250067 }),
        R("oil", "Aceite de mago", "oil", { 20750, 3824 }),
        R("pot1", "Poción de maná", "potion", { 13444, 282013 }, true),
        R("rune", "Runa", "potion", { 12662, 20520 }, true),
      },
    },
    DRUID = {
      [1] = {
        R("flask", "Frasco", "flask", { 13512, 274273, 274274, 274276 }),
        R("gae", "Elixir de daño de hechizos", "elixir", { 13454, 9155 }),
        R("school", "Elixir de naturaleza", "elixir", { 250343 }),
        R("crit", "Elixir de +2% crítico", "elixir", { 250337, 250338, 250348 }),
        R("mana", "Elixir de maná", "elixir", { 250341 }, true),
        R("int", "Elixir de intelecto", "elixir", { 9179 }, true),
        R("food", "Comida", "food", { 13935, 13933, 250066, 13931 }),
        R("oil", "Aceite de mago", "oil", WIZ),
        R("pot1", "Poción de daño de hechizos", "potion", { 250937 }, true),
        R("pot2", "Poción de maná o runa", "potion", { 13444, 282013, 20520, 12662 }, true),
      },
      [2] = {
        R("flask", "Frasco", "flask", { 274274, 274275, 274276, 13510 }),
        R("agi", "Elixir de agilidad", "elixir", { 13452, 9187 }),
        R("str", "Elixir de fuerza", "elixir", { 12451, 9206 }, true),
        R("ap", "Poder de ataque (Juju)", "other", { 12460, 12820 }, true),
        R("hp", "Elixir de salud", "elixir", { 250329, 250335 }, true),
        R("food", "Comida", "food", { 250072, 250069, 250070, 250071, 20452 }),
        R("oil", "Piedra de afilar o de peso", "oil", { 12643, 12404, 3829 }, true),
        R("pot1", "Poción de combate", "potion", { 13442, 13444, 282013, 250955, 9224, 250943, 13446, 282011 }, true),
      },
    },
  }
  ns.PREP_SPEC.WARRIOR[1] = ns.PREP_SPEC.WARRIOR[2]
  ns.PREP_SPEC.PRIEST[1] = ns.PREP_SPEC.PRIEST[2]
  ns.PREP_SPEC.DRUID[4] = {
    R("flask", "Frasco", "flask", { 13510 }),
    R("agi", "Elixir de agilidad", "elixir", { 13452, 9187 }),
    R("hp", "Elixir de salud y armadura", "elixir", { 250329 }),
    R("str", "Elixir de fuerza", "elixir", { 12451, 9206 }, true),
    R("food", "Comida", "food", FOOD_TANK),
    R("oil", "Piedra de afilar o de peso", "oil", { 287980, 12643, 12404 }, true),
    R("pot1", "Poción de armadura", "potion", { 13455 }, true),
  }
  ns.PREP_SPEC.PALADIN[4] = ns.PREP_SPEC.PALADIN[3] -- Shockadin: cuerpo a cuerpo con daño sagrado, lo mismo que Reprensión
end

-- Opciones adicionales de las guías de Forever. Solo en recomendaciones de
-- especialización: nunca se exigen ni se añaden a listas importadas.
local extras={}
do
  local rune=R("extraRune", "Runa", "other", {20520,12662},true)
  local int=R("extraInt","Cerebral Cortex Compound","other",{8423},true)
  local stam=R("extraStam","Lung Juice Cocktail","other",{8411},true)
  local attack=R("extraAP","Poder de ataque (Juju)","other",{12460,12820},true)
  local regen=R("extraMana","Elixir de maná","elixir",{250341,250340},true)
  local fire=R("extraFire","Elixir de fuego","elixir",{6373},true)
  local shadow=R("extraShadow","Elixir de sombras","elixir",{9264},true)
  local spell=R("extraSpell","Poción de daño de hechizos","potion",{250937},true)
  local function assign(cls,specs,rows)
    extras[cls]=extras[cls] or {}
    for _,spec in ipairs(specs) do extras[cls][spec]=rows end
  end
  assign("WARRIOR",{3},{stam})
  assign("MAGE",{1,2,3},{R("ruby","Mana Ruby","other",{8008},true),int})
  assign("ROGUE",{1,2,3},{R("tea","Thistle Tea","other",{7676},true),
    R("stones","Piedra de afilar","oil",{12404,287980},true)})
  assign("WARLOCK",{1,2,3},{regen})
  assign("PRIEST",{1,2},{int})
  assign("PRIEST",{3},{int,rune})
  assign("DRUID",{1},{int})
  assign("DRUID",{2},{regen,R("extraAgi","Ground Scorpok Assay","other",{8412},true),rune})
  assign("DRUID",{3},{int,rune})
  assign("DRUID",{4},{stam,attack})
  assign("HUNTER",{3},{R("extraArcane","Elixir de daño de hechizos","elixir",{13454,9155},true),fire})
  assign("SHAMAN",{1},{R("extraCrit","Elixir de +2% crítico","elixir",{250337,250338,13452,9206},true),spell,
    R("firestone","Major Firestone","other",{13701},true)})
  assign("SHAMAN",{2},{R("extraNature","Elixir de naturaleza","elixir",{250343},true),fire,spell})
  assign("SHAMAN",{3},{int,rune})
  assign("PALADIN",{1},{rune,int})
  assign("PALADIN",{2},{R("extraHoly","Elixir de poder sagrado","elixir",{21546},true),shadow,regen,
    R("extraPot","Poción de combate","potion",{250937,250943},true),rune,R("extraStr","R.O.I.D.S.","other",{8410},true),attack})
  assign("PALADIN",{3},{shadow,regen,R("extraStr","Elixir de fuerza","elixir",{12451,9206,250350,9187},true),rune})
end
local function withExtras(rows,cls,spec)
  local more=extras[cls] and extras[cls][spec]
  if more then for _,r in ipairs(more) do rows[#rows+1]=r end end
  return rows
end

-- filas de preparacion para esa clase y spec: la lista propia de la spec si la hay; si no (o si se pide otro rol),
-- copia de la tabla del rol (mas el elixir de escuela si toca)
function ns.PrepRows(cls, spec, role)
  spec = tonumber(spec) or 1
  local own = ns.PREP_SPEC[cls or ""] and ns.PREP_SPEC[cls][spec]
  if own and (role == nil or role == ns.PrepRole(cls, spec)) then
    local out = {}
    for i, r in ipairs(own) do out[i] = r end
    return withExtras(out,cls,spec)
  end
  role = role or ns.PrepRole(cls, spec)
  local base = ns.PREP[role] or ns.PREP.caster
  local out = {}
  for i, r in ipairs(base) do out[i] = r end
  if role == "caster" then
    local sid = SCHOOL[cls or ""] and SCHOOL[cls][tonumber(spec) or 1]
    if sid then
      -- va despues de los elixires, antes de la comida
      local pos = 1
      for i, r in ipairs(out) do if r.kind == "elixir" then pos = i + 1 end end
      table.insert(out, pos, R("school", "Elixir de tu escuela de magia", "elixir", { sid }, true))
    end
  end
  if role==ns.PrepRole(cls,spec) then return withExtras(out,cls,spec) end
  return out
end

-- nombre para mostrar de un objeto: el del juego si ya lo tiene; si no, el nuestro
function ns.PrepName(id)
  local n = ns.ItemInfoName and ns.ItemInfoName(id)
  if n then return n, true end
  return L(ns.PREP_NAMES[id] or ("#" .. id)), false
end

-- cuantos hay en las bolsas
local function bagCount(id)
  local n
  if C_Item and C_Item.GetItemCount then local ok, v = pcall(C_Item.GetItemCount, id); if ok then n = v end end
  if n == nil and type(GetItemCount) == "function" then local ok, v = pcall(GetItemCount, id); if ok then n = v end end
  if issecretvalue and issecretvalue(n) then return 0,false end
  return tonumber(n) or 0,tonumber(n)~=nil
end

local function notSecret(v) return not (issecretvalue and issecretvalue(v)) end

-- nombres de los buffs que tienes puestos (y si alguno es de "bien alimentado")
local function playerAuras()
  local names = {}
  local readable=true
  for i = 1, 40 do
    local nm
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
      local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
      if ok and d and notSecret(d.name) then nm = d.name
      elseif not ok or d then readable=false end
      if ok and not d then break end
    elseif type(UnitBuff) == "function" then
      local ok, n = pcall(UnitBuff, "player", i)
      if ok and n and notSecret(n) then nm = n
      elseif not ok or n then readable=false end
      if ok and not n then break end
    else
      readable=false
      break
    end
    if nm then names[nm] = true end
  end
  return names,readable
end

local function useSpellName(id)
  local n
  if C_Item and C_Item.GetItemSpell then local ok, v = pcall(C_Item.GetItemSpell, id); if ok then n = v end end
  if not n and type(GetItemSpell) == "function" then local ok, v = pcall(GetItemSpell, id); if ok then n = v end end
  if type(n) == "string" and n ~= "" and notSecret(n) then return n end
  return ns.ItemInfoName and ns.ItemInfoName(id) or nil
end

local function wellFedNames()
  local set = { ["Well Fed"] = true, ["Bien alimentado"] = true, ["Bien alimentada"] = true }
  if C_Spell and C_Spell.GetSpellName then
    local ok, v = pcall(C_Spell.GetSpellName, 19705)
    if ok and type(v) == "string" and v ~= "" then set[v] = true end
  end
  return set
end

-- Efectos temporales de la base de equipo de Forever. Una mejora sin ID
-- comprobable no demuestra que se haya usado el consumible recomendado.
local imbue={[3824]=25,[3829]=26,[8928]=625,[8985]=627,[12404]=1643,[12643]=1703,
  [18262]=2506,[20747]=2625,[20750]=2627,[20844]=2630}
local function weaponEffects()
  if type(GetWeaponEnchantInfo)~="function" then return end
  local ok,mh,_,_,mi,oh,_,_,oi=pcall(GetWeaponEnchantInfo)
  if not ok or not notSecret(mh) or not notSecret(oh) or not notSecret(mi) or not notSecret(oi) then return end
  local function value(on,id)
    if not on or on==0 then return 0 end
    return (tonumber(id) or 0)>0 and tonumber(id) or -1
  end
  return value(mh,mi),value(oh,oi)
end
local function oilState(ids,mh,oh)
  local function hand(effect)
    if effect==nil or effect<0 then return "?" end
    if effect==0 then return "-" end
    local known=true
    for _,id in ipairs(ids) do
      if imbue[id]==effect then return "ok" end
      if not imbue[id] then known=false end
    end
    return known and "other" or "?"
  end
  local a,b=hand(mh),hand(oh)
  local off=false
  if type(GetInventoryItemID)=="function" then
    local ok,id=pcall(GetInventoryItemID,"player",17)
    local f=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if ok and notSecret(id) and id and f then
      local valid,_,_,_,loc=pcall(f,id)
      off=valid and notSecret(loc) and (loc=="INVTYPE_WEAPON" or loc=="INVTYPE_WEAPONOFFHAND")
    end
  end
  local function desc(state)
    if state=="other" then return ns.lang=="en" and "other" or "otro" end
    return state
  end
  local text=(ns.lang=="en" and "MH " or "MD ")..desc(a)
  if off or b~="-" then text=text.." / "..(ns.lang=="en" and "OH " or "MI ")..desc(b) end
  if a=="?" or (off and b=="?") then return nil,text end
  return a=="ok" and (not off or b=="ok"),text
end
local supplies={[274387]=true,[274388]=true,[13603]=true,[13701]=true,[9421]=true,
  [19012]=true,[19013]=true,[5510]=true,[19010]=true,[19011]=true,[20520]=true,[12662]=true}

-- estado de cada fila: "active" (puesto), "bag" (lo tienes en las bolsas), "missing". Devuelve lista paralela a rows con
-- { status, id, count } (id = el que tienes en bolsas o el primero de la lista para mostrarlo)
function ns.PrepScan(rows)
  local auras,readable = playerAuras()
  local fed = wellFedNames()
  local mh,oh=weaponEffects()
  local potSeen,res={},{pots=0}

  for i, r in ipairs(rows) do
    local status, showId, count = "missing", r.ids[1] or 0, 0
    local bagsKnown=true
    local oiled,hands
    for _, id in ipairs(r.ids) do
      local c,ok = bagCount(id)
      if not ok then bagsKnown=false end
      if r.kind=="potion" and not supplies[id] and not potSeen[id] then
        potSeen[id]=true
        res.pots=res.pots+c
        if not ok then res.potsUnknown=true end
      end
      if c > 0 and count == 0 then showId, count = id, c end
    end
    if r.kind == "food" then
      for nmf in pairs(fed) do if auras[nmf] then status = "active"; break end end
    elseif r.kind == "oil" then
      oiled,hands=oilState(r.ids,mh,oh)
      if oiled then status = "active" end
    elseif r.kind == "flask" or r.kind == "elixir" or r.kind == "other" then
      for _, id in ipairs(r.ids) do
        local sn = useSpellName(id)
        if sn and auras[sn] then status = "active"; showId = id; break end
      end
    end
    if status ~= "active" and count > 0 then status = "bag" end
    local unknown=(not bagsKnown and count==0) or (r.kind=="oil" and oiled==nil)
      or (r.kind~="oil" and r.kind~="potion" and not readable)
    res[i] = { status = status, id = showId, count = count, hands=hands, unchecked=unknown and status~="active" }
  end
  -- consumibles puestos que no son los de tu lista (otro frasco u otro elixir): cuentan para el hueco de su tipo
  -- que te falte, con estado "other"
  local others = ns.PrepOthersActive(rows, auras)
  for _, o in ipairs(others) do
    local slot
    for i, r in ipairs(rows) do
      if not res[i].unchecked and r.kind == o.kind and res[i].status ~= "active" and res[i].status ~= "other" then
        slot = i
        if not r.opt then break end
      end
    end
    if slot then
      res[slot] = { status = "other", id = o.id, count = res[slot].count, wanted = res[slot].id }
      o.used = true
    end
  end
  res.auras,res.readable=auras,readable
  res.others = others
  return res
end

-- todos los frascos y elixires que conoce el addon (de todas las listas) y los que llevas en la mochila
local knownCons
local function allConsumables()
  if not knownCons then
    knownCons = {}
    local function addRows(rows)
      for _, r in ipairs(rows or {}) do
        if r.kind == "flask" or r.kind == "elixir" then
          for _, id in ipairs(r.ids or {}) do knownCons[id] = r.kind end
        end
      end
    end
    for _,specs in pairs(extras) do for _,rows in pairs(specs) do addRows(rows) end end
    for _, rows in pairs(ns.PREP or {}) do addRows(rows) end -- orden indiferente: se junta
    for _, specs in pairs(ns.PREP_SPEC or {}) do
      for _, rows in pairs(specs) do addRows(rows) end -- orden indiferente: se junta
    end
  end
  local out = {}
  for id, k in pairs(knownCons) do out[id] = k end -- orden indiferente: copia
  -- de la mochila: consumibles de tipo elixir (subclase 2) o frasco (3)
  local C = C_Container
  local nb = (C and C.GetContainerNumSlots and C.GetContainerItemID) and 4 or -1
  for bag = 0, nb do
    local ok, n = pcall(C.GetContainerNumSlots, bag)
    for slot = 1, (ok and tonumber(n) or 0) do
      local ok2, id = pcall(C.GetContainerItemID, bag, slot)
      if ok2 and tonumber(id) and not out[id] and C_Item and C_Item.GetItemInfoInstant then
        local ok3, _, _, _, _, _, classID, subID = pcall(C_Item.GetItemInfoInstant, id)
        if ok3 and classID == 0 and (subID == 2 or subID == 3) then out[id] = (subID == 3) and "flask" or "elixir" end
      end
    end
  end
  return out
end

-- consumibles puestos que no salen en rows: lista { id, kind } ordenada por id
function ns.PrepOthersActive(rows, auras)
  auras = auras or playerAuras()
  local mine, seenSpell, out = {}, {}, {}
  for _, r in ipairs(rows or {}) do
    for _, id in ipairs(r.ids or {}) do
      mine[id] = true
      local sn = useSpellName(id)
      if sn then seenSpell[sn] = true end -- (el mismo buff que uno de tu lista ya cuenta como el tuyo)
    end
  end
  local all = allConsumables()
  local ids = {}
  for id in pairs(all) do ids[#ids + 1] = id end -- orden indiferente: se ordena
  table.sort(ids)
  for _, id in ipairs(ids) do
    if not mine[id] then
      local sn = useSpellName(id)
      if sn and auras[sn] and not seenSpell[sn] then
        seenSpell[sn] = true
        out[#out + 1] = { id = id, kind = all[id] }
      end
    end
  end
  return out
end

-- Encantamientos recomendados por clase y spec: ns.PREP_ENCH y ns.PREP_ENCH_IDS estan en PrepEnch.lua, generado de las
-- listas de BiS de WoW Forever de wowtbc.gg (tools/prep/encantamientos.py). Huecos: head, neck, shoulder, back, chest, wrist,
-- hands, legs, feet, weapon, offhand, ranged.
ns.PREP_ENCH_SLOT = { head = 1, neck = 2, shoulder = 3, back = 15, chest = 5, wrist = 9, hands = 10, legs = 7, feet = 8, weapon = 16, offhand = 17, ranged = 18 }
ns.PREP_ENCH_ORDER = { "head", "neck", "shoulder", "back", "chest", "wrist", "hands", "legs", "feet", "weapon", "offhand", "ranged" }
ns.PREP_ENCH = ns.PREP_ENCH or {}
-- encantamientos de la lista elegida en Guild > BiS: banda (PREP_ENCH_T1) o pre-raid (PREP_ENCH)
function ns.PrepEnchBase(cls, spec)
  local t = (ns.BisPhase and ns.BisPhase() == "t1" and ns.PREP_ENCH_T1) or ns.PREP_ENCH
  local r = t and t[cls or ""] and t[cls or ""][spec]
  if not r and t ~= ns.PREP_ENCH then r = ns.PREP_ENCH[cls or ""] and ns.PREP_ENCH[cls or ""][spec] end
  return r
end
ns.PREP_ENCH_IDS = ns.PREP_ENCH_IDS or {}

-- nombre, icono y como ensenar el tooltip de una entrada de ns.PREP_ENCH. nil si no se conoce el id.
function ns.PrepEnchInfo(en)
  local d = ns.PREP_ENCH_IDS[en]
  if not d then return nil end
  local stat=en:match(" %((%a+)%)$")
  en = string.gsub(en, " %((%a+)%)$", "")
  if d.i then
    local nm = ns.ItemInfoName and ns.ItemInfoName(d.i)
    return { name = nm or en, loaded = nm ~= nil, icon = ns.ItemIcon and ns.ItemIcon(d.i), item = d.i, quality = ns.ItemQuality and ns.ItemQuality(d.i),
      note = d.variants and true or nil }
  end
  local name, icon
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, inf = pcall(C_Spell.GetSpellInfo, d.s)
    if ok and type(inf) == "table" then name, icon = inf.name, inf.iconID end
  end
  if not name and type(GetSpellInfo) == "function" then
    local ok, nm, _, ic = pcall(GetSpellInfo, d.s)
    if ok then name, icon = nm, ic end
  end
  if name ~= nil and (type(name) ~= "string" or name == "" or not notSecret(name)) then name = nil end
  if icon ~= nil and (not notSecret(icon) or icon == 134400 or icon == 136235) then icon = nil end
  local label=name or en
  if stat then
    local es={Strength="Fuerza",Agility="Agilidad",Stamina="Aguante",Intellect="Intelecto",Spirit="Espíritu"}
    label=label.." ("..(ns.lang=="en" and stat or es[stat] or stat)..")"
  end
  return { name = label, loaded = name ~= nil, icon = icon, ench = d.s }
end

-- el hueco lleva encantamiento? true / false, o nil si no hay objeto o no se puede leer
function ns.PrepSlotEnchanted(slot)
  if type(GetInventoryItemLink) ~= "function" then return nil end
  local ok, link = pcall(GetInventoryItemLink, "player", slot)
  if not (ok and type(link) == "string" and notSecret(link)) then return nil end
  local ench = string.match(link, "item:%d+:(%d*)")
  return not (ench == nil or ench == "" or ench == "0")
end

-- huecos que se suelen encantar (id de hueco de inventario)
ns.PREP_ENCHANT_SLOTS = { 1, 2, 3, 5, 7, 8, 9, 10, 15, 16 }

-- equipo: lista de huecos sin encantar, y la durabilidad mas baja (en %) con su hueco. Devuelve nil si no hay API.
function ns.PrepGear()
  if type(GetInventoryItemLink) ~= "function" then return nil end
  local noEnchant = {}
  for _, slot in ipairs(ns.PREP_ENCHANT_SLOTS) do
    local ok, link = pcall(GetInventoryItemLink, "player", slot)
    if ok and type(link) == "string" and notSecret(link) then
      local ench = string.match(link, "item:%d+:(%d*)")
      if ench == nil or ench == "" or ench == "0" then noEnchant[#noEnchant + 1] = slot end
    end
  end
  local lowest, lowSlot
  if type(GetInventoryItemDurability) == "function" then
    for slot = 1, 18 do
      local ok, cur, max = pcall(GetInventoryItemDurability, slot)
      if ok and tonumber(cur) and tonumber(max) and max > 0 then
        local pct = math.floor(cur * 100 / max + 0.5)
        if not lowest or pct < lowest then lowest, lowSlot = pct, slot end
      end
    end
  end
  return noEnchant, lowest, lowSlot
end

-- ids de la tabla que el juego no reconoce (para detectar ids erroneos)
function ns.PrepUnknown()
  local seen, out = {}, {}
  for _, role in ipairs(ns.PREP_ROLES) do
    for _, r in ipairs(ns.PREP[role]) do
      for _, id in ipairs(r.ids) do
        if not seen[id] then
          seen[id] = true
          if not (ns.ItemInfoName and ns.ItemInfoName(id)) then out[#out + 1] = id end
        end
      end
    end
  end
  table.sort(out)
  return out
end
