-- Guild Helper - lista base de BiS (mejor equipo) por clase y spec.
-- Formato: ns.BIS_BASE[CLASE][spec][hueco] = id del objeto
--   CLASE: WARRIOR, PALADIN, HUNTER, ROGUE, PRIEST, SHAMAN, MAGE, WARLOCK, DRUID...
--   spec: 1, 2 o 3 (el orden de ns.SPEC_NAMES en Data.lua)
--   hueco: el numero de hueco de equipo de ns.GEAR_SLOTS (1 cabeza, 2 cuello, 3 hombros, 15 espalda, 5 pecho,
--          9 muñecas, 10 manos, 6 cintura, 7 piernas, 8 pies, 11 y 12 anillos, 13 y 14 abalorios,
--          16 mano derecha, 17 mano izquierda, 18 a distancia)
-- Cada jugador puede cambiar cualquier hueco para su personaje desde Guild > BiS; esta lista es solo el punto de partida.
-- Ejemplo (no es una lista real):
--   ns.BIS_BASE.WARRIOR = { [2] = { [1] = 16963, [2] = 18404 } }  -- Furia: cabeza y cuello
local ADDON, ns = ...
ns.BIS_BASE = ns.BIS_BASE or {}
