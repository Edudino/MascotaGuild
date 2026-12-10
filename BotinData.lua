-- Botin de las bandas de Forever conocido de antemano (Guild > Botin), para poder reservar sin haber entrado.
-- Fuentes publicas: wowtbc.gg (tablas de botin) y Wowhead Forever (quien lo suelta), revisadas el 10/12/2026.
-- id = identificador propio de la banda (el de la zona en Wowhead); en el juego se asocia solo a la instancia real
-- (Botin.lua, ns.LootCanon) por el nombre o por el botin que se ve. Lo que caiga y no este aqui se sigue aprendiendo.
-- Para regenerar: tools/botin/ (no hay script; la lista se hizo a mano con esas fuentes).
local _, ns = ...
ns.RAID_SEED = {
  { id = 16871, name = "Barrow Deeps", size = 10, bosses = {
    { "Chillhowl", { 18204, 278555, 278611, 278616, 278656, 278657, 278666, 279493 } },
    { "Khalith the Dreadspinner", { 278664, 278934, 278936, 278938, 278939, 278942, 279496 } },
    { "Elder Tangleclaw", { 278668, 278669, 278947, 278958, 278960, 278961, 278962, 278963 } },
    { "Well of Sorrow", { 278931, 278932 } },
    { "Amethrax", { 278662, 278914, 278918, 278920, 278921 } },
    { "Del'lynar Songwood", {  } },
    { "Ravus and Darlissa", {  } },
    { "Sonya Darkhallow", {  } },
    { "Trash", { 278992, 279511, 279512 } },
  } },
  { id = 16597, name = "Hyjal Summit", size = 20, bosses = {
    { "Bandalar", { 18202, 278202, 278203, 278204, 278205, 278206, 278207, 278208, 278209, 278210, 278211, 278212, 278213, 278214, 278215, 278496, 278509, 278513, 278519 } },
    { "Ancient of Decay", { 272403, 278236, 278238, 278240, 278247, 278248, 278251, 278253, 278270, 278271, 278511, 279484, 279485, 279486 } },
    { "Time-Lost Battalion", { 278264, 278266, 278267, 278269, 278526 } },
    { "Sylvestris Dusksong", { 18203, 278219, 278220, 278275, 278278, 278280, 278546 } },
    { "Old Gloomlurker", { 278226, 278227, 278413, 278414, 278416, 278417, 278418, 278419, 278420, 278421, 278422, 278424, 278425, 278426, 278503, 278508, 278510, 278514 } },
    { "Gharalis the Abyssal", { 278228, 278428, 278430, 278431, 278432, 278433, 278434, 278435, 278436, 278438, 278439, 278440, 278442, 278504, 279491, 280206 } },
    { "Kathris the Haunted", { 278229, 278449, 278450, 278463, 279028, 279029, 279030 } },
    { "Elder Minderel", { 278312, 278313, 278317, 278319, 278480, 278541 } },
    { "Anara Chillwind", { 278221, 278299, 278301, 278302, 278303, 278304, 278305, 278306, 278309, 278311, 278500, 278524 } },
    { "Tracker Stillwind", { 278224, 278390, 278412, 278451, 279040, 279041, 279042 } },
    { "Council of Thorns", { 278443, 278456 } },
    { "Nythus the Dreambound", { 278405, 278429, 278473, 278475 } },
    { "The Wild King", { 278477, 280213 } },
    { "Trash", { 279513, 279516, 279517, 279518 } },
  } },
  { id = 249, name = "Onyxia\'s Lair", size = 40, bosses = {
    { "Onyxia", { 17064, 17067, 17068, 17075, 17078, 18205, 18813, 228162, 228165, 228166, 278548, 278549, 278550, 278551, 278552, 279031, 279032, 279033, 279047 } },
  } },
}

ns.RAID_SEED_ITEM = {} -- [objeto] = { banda, jefe }
for _, r in ipairs(ns.RAID_SEED) do
  for _, b in ipairs(r.bosses) do
    for _, id in ipairs(b[2]) do ns.RAID_SEED_ITEM[id] = { r.id, b[1] } end
  end
end
