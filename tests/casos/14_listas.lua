print("153. Listas de raid, consumibles y encantamientos")
-- El caso 08 sustituye las listas de guerrero en los clientes compartidos.
local h=dofile("harness.lua")
local player=h.Client("Listas",3)
h.Login(player);h.Settle(20,.25)
local n=player.ns
check(n.BisSource("item:270037:0")== "Q" and n.BisSource("286645")=="P" and n.BisSource(5423)=="Z","fuentes complementarias, enlaces e identificadores de texto")
local prior=n.S
n.S={raidLoot={["16597"]={name="Hyjal Summit",items={["990099"]=true}}}}
local observed,place=n.BisSource(990099)
check(observed=="A" and place:find("Hyjal Summit",1,true),"origen observado de una pieza sin catálogo")
n.S=prior
check(not n.BisSource(990099),"cambiar el estado descarta el botín anterior")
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
check(has("MAGE",2,"ruby",8008,true) and has("ROGUE",2,"tea",7676,true) and has("WARRIOR",3,"extraStam",8411,true),"complementos opcionales por especialización")
check(not has("PALADIN",4,"extraStr",12451) and not has("HUNTER",4,"extraFire",6373),"las variantes sin guía no heredan extras")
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

-- Cobertura de todas las listas publicadas, incluidas las alternativas.
local all, specsChecked = {}, 0
for cls, specs in pairs(n.BIS_BASE) do
  for spec in pairs(specs) do
    specsChecked=specsChecked+1
    for _,pool in ipairs({n.BIS_BASE,n.BIS_T1,n.BIS_ALT,n.BIS_T1_ALT}) do
      for _,entry in pairs(pool[cls][spec]) do
        if type(entry)=="number" then all[entry]=true
        else for _,id in ipairs(entry) do all[id]=true end end
      end
    end
    for _,row in ipairs(n.PrepRows(cls,spec)) do
      for _,id in ipairs(row.ids) do assert(n.PREP_NAMES[id],id) end
    end
    for _,phase in ipairs({n.PREP_ENCH,n.PREP_ENCH_T1}) do
      local rec=phase[cls][spec]
      assert(rec.shoulder and n.PREP_ENCH_SLOT.shoulder==3)
      for key,name in pairs(rec) do assert(n.PREP_ENCH_SLOT[key] and n.PREP_ENCH_IDS[name],name) end
    end
    for _,row in ipairs(n.DayFarm(cls,spec,false)) do
      local function eligible(id)
        if id then assert(not n.RAID_SEED_ITEM[id] and n.BisSource(id):match("^[DQPW]$"),id) end
      end
      eligible(row.pre); eligible(row.bis)
      for _,id in ipairs(row.options) do eligible(id) end
    end
  end
end
local known,missing=0,0
for id in pairs(all) do
  local kind,name=n.BisSource(id)
  if kind and name and name~="" then known=known+1 else missing=missing+1;print("Falta origen",id) end
end
check(specsChecked==30 and known>=1600 and missing==0,"orígenes verificados en las 30 especializaciones ("..known..")")
check(n.BisSource(18348)=="A" and n.BisSource(19107)=="J" and n.BisSource(18404)=="A" and n.BisSource(266153)=="A","misiones de Onyxia e Hyjal no son farmeables")
check(n.LootBossOf(278987)=="Umbrinoth" and n.LootBossOf(278948)=="Umbrinoth","botín de Umbrinoth")
check(n.PrepRows("ROGUE",1)[1].ids[1]==274274 and n.PrepRows("ROGUE",2)[1].ids[1]==274275,"frasco según la rama de pícaro")
check(has("DRUID",4,"food",21023) and has("WARRIOR",1,"pot1",13442),"comida de oso y poción de Armas")
