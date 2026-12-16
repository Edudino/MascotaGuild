-- Botin de las bandas de Forever conocido de antemano (Guild > Botin), para poder reservar sin haber entrado.
-- Fuentes publicas: wowtbc.gg (tablas de botin) y Wowhead Forever (quien lo suelta), revisadas el 13/12/2026 y el 16/12/2026 (jefes nuevos de Barrow Deeps).
-- id = identificador propio de la banda (el de la zona en Wowhead); en el juego se asocia solo a la instancia real
-- (Botin.lua, ns.LootCanon) por el nombre o por el botin que se ve. Lo que caiga y no este aqui se sigue aprendiendo.
-- wowtbc.gg /warcraftforever/loot-tables/raids/ y OneForAll 6.15.0. Unknown = banda conocida sin jefe confirmado.
-- Se conserva 272403 (Ancient of Decay) por Wowhead Forever y 278991 (Barrow, basura: Enslaved Felhunter). No mezclar recompensas de mision con drops.
local _, ns = ...
ns.RAID_SEED = {
  { id = 16871, name = "Barrow Deeps", size = 10, bosses = {
    { "Chillhowl", { 18204, 278555, 278607, 278611, 278615, 278616, 278656, 278657, 278666, 279493 } },
    { "Khalith the Dreadspinner", { 278659, 278660, 278664, 278934, 278935, 278936, 278938, 278939, 278942, 279496 } },
    { "Elder Tangleclaw", { 278668, 278669, 278947, 278958, 278959, 278960, 278961, 278962, 278963, 279497 } },
    { "Well of Sorrow", { 278661, 278667, 278927, 278928, 278929, 278930, 278931, 278932, 278933, 279495 } },
    { "Amethrax", { 278614, 278658, 278662, 278663, 278914, 278918, 278919, 278920, 278921, 279494 } },
    { "Del'lynar Songwood", { 278937, 278975 } },
    { "Ravus and Darlissa", { 278916, 278964, 278969 } },
    { "Sonya Darkhallow", { 278977 } },
    { "Umbrinoth", { 278913, 278946, 278988 } },
    { "Trash", { 278991, 278992, 279511, 279512 } },
  } },
  { id = 16597, name = "Hyjal Summit", size = 20, bosses = {
    { "Bandalar", { 18202, 278202, 278203, 278204, 278205, 278206, 278207, 278208, 278209, 278210, 278211, 278212, 278213, 278214, 278215, 278496, 278509, 278513, 278519 } },
    { "Ancient of Decay", { 272403, 278216, 278217, 278236, 278237, 278238, 278239, 278240, 278247, 278248, 278250, 278251, 278253, 278270, 278271, 278497, 278511, 279484, 279485, 279486 } },
    { "Time-Lost Battalion", { 278218, 278254, 278255, 278256, 278257, 278258, 278259, 278260, 278263, 278264, 278266, 278267, 278268, 278269, 278498, 278520, 278526, 278539, 279489 } },
    { "Sylvestris Dusksong", { 18203, 278219, 278220, 278272, 278273, 278274, 278275, 278277, 278278, 278280, 278294, 278295, 278296, 278297, 278298, 278499, 278537, 278546, 278547 } },
    { "Old Gloomlurker", { 278226, 278227, 278413, 278414, 278416, 278417, 278418, 278419, 278420, 278421, 278422, 278424, 278425, 278426, 278503, 278508, 278510, 278514 } },
    { "Gharalis the Abyssal", { 278228, 278428, 278430, 278431, 278432, 278433, 278434, 278435, 278436, 278438, 278439, 278440, 278442, 278504, 278545, 279491, 279492, 280206 } },
    { "Kathris the Haunted", { 278229, 278445, 278449, 278450, 278453, 278463, 278474, 278505, 279028, 279029, 279030 } },
    { "Elder Minderel", { 278222, 278312, 278313, 278314, 278315, 278316, 278317, 278318, 278319, 278320, 278321, 278322, 278323, 278480, 278501, 278541, 278542, 278544 } },
    { "Anara Chillwind", { 278221, 278299, 278300, 278301, 278302, 278303, 278304, 278305, 278306, 278307, 278308, 278309, 278310, 278311, 278500, 278524, 278538, 279487 } },
    { "Tracker Stillwind", { 278224, 278389, 278390, 278410, 278411, 278412, 278451, 278502, 279040, 279041, 279042 } },
    { "Council of Thorns", { 278407, 278408, 278409, 278443, 278447, 278454, 278455, 278456, 278457, 278458, 278506, 279488, 279490 } },
    { "The Wild King", { 278427, 278477, 278481, 278486, 278487, 278488, 279024, 279025, 279026, 279482, 280205, 280207, 280209, 280210, 280211, 280213, 291869 } },
    { "Nythus the Dreambound", { 266151, 278394, 278395, 278405, 278429, 278441, 278448, 278461, 278464, 278473, 278475, 278507 } },
    { "Unknown", { 278223, 278392, 278393, 278444, 278446, 278452, 278460, 278476, 278478, 278495, 278522, 278540 } },
    { "Trash", { 279513, 279514, 279515, 279516, 279517, 279518 } },
  } },
  { id = 249, name = "Onyxia\'s Lair", size = 40, bosses = {
    { "Onyxia", { 17064, 17067, 17068, 17075, 17078, 18205, 18813, 228162, 228165, 228166, 278548, 278549, 278550, 278551, 278552, 278553, 279031, 279032, 279033, 279047 } },
  } },
}

ns.RAID_SEED_ITEM = {} -- [objeto] = { banda, jefe }
for _, r in ipairs(ns.RAID_SEED) do
  for _, b in ipairs(r.bosses) do
    for _, id in ipairs(b[2]) do ns.RAID_SEED_ITEM[id] = { r.id, b[1] } end
  end
end
