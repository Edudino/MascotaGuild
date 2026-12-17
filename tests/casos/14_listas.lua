print("153. Listas de raid, consumibles y encantamientos")
local n = eva.ns
local seen, valid = {}, true
local want = { [16871]=53, [16597]=226, [249]=20 }
for _,raid in ipairs(n.RAID_SEED) do
  local count = 0
  for _,boss in ipairs(raid.bosses) do
    for _,id in ipairs(boss[2]) do
      if seen[id] or n.LootBossOf(id) ~= boss[1] or n.RAID_SEED_ITEM[id][1] ~= raid.id then valid=false end
      seen[id]=true
      count=count+1
    end
  end
  check(count >= (want[raid.id] or 1),raid.name.." objetos "..count)
end
check(valid,"sin duplicados ni conflictos en el indice de reservas")
check(n.LootBossOf(278488)=="The Wild King" and n.LootBossOf(272403)=="Ancient of Decay","corona y cinturon de Hyjal")
check(n.LootBossOf(278553)=="Onyxia","botas de Onyxia")
local function has(cls,spec,key,id,opt)
  for _,r in ipairs(n.PrepRows(cls,spec)) do
    if r.key==key and (not opt or r.opt) then
      for _,v in ipairs(r.ids) do if v==id then return true end end
    end
  end
end
check(has("WARRIOR",2,"flask",274274) and has("WARRIOR",2,"flask",13510),"frascos alternativos sin perder el original")
check(has("HUNTER",1,"agi",250328) and has("SHAMAN",2,"el2",250328),"elixir de astucia")
check(has("PRIEST",2,"mender",250949,true) and has("DRUID",3,"rejuv",18253,true),"pociones de sanador opcionales")
check(n.PrepEnchInfo(n.PREP_ENCH.MAGE[3].hands).ench==13948,"guantes de escarcha: prisa menor (wowtbc 17/12)")
check(n.PrepEnchInfo(n.PREP_ENCH.MAGE[2].hands).ench==25078,"guantes de fuego")
local featured = {
  [279493]="Chillhowl", [279496]="Khalith the Dreadspinner", [279494]="Amethrax",
  [279497]="Elder Tangleclaw", [279495]="Well of Sorrow", [278496]="Bandalar",
  [278497]="Ancient of Decay", [278498]="Time-Lost Battalion", [278499]="Sylvestris Dusksong",
  [278503]="Old Gloomlurker", [278504]="Gharalis the Abyssal", [278505]="Kathris the Haunted",
  [278500]="Anara Chillwind", [278501]="Elder Minderel", [278502]="Tracker Stillwind",
  [278506]="Council of Thorns", [278507]="Nythus the Dreambound", [278488]="The Wild King",
  [279047]="Onyxia",
}
for id,boss in pairs(featured) do check(n.LootBossOf(id)==boss,"objeto "..id.." de "..boss) end
